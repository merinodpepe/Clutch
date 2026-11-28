# Base de datos de Clutch

Esquema PostgreSQL (pensado para Supabase) que implementa `core/`. Este documento explica **qué hay, por qué y cómo se usa**. Las columnas exactas de cada tabla están en [REFERENCE.md](REFERENCE.md) (generado del esquema real). El flujo de trabajo entre los dos Claude está en [WORKFLOW.md](WORKFLOW.md).

> **Estado:** v1 completa y probada en un Postgres 16 efímero (301 aserciones). **No se ha aplicado a ningún proyecto de Supabase**: falta el OK de Pepe (ver §11). Auditado por Opus; ver §8.1 para lo corregido y lo abierto.

## 1. Cómo probarlo (30 segundos)

```bash
scripts/db-test.sh              # crea un Postgres temporal, aplica migraciones + seed + tests; solo muestra fallos y totales
scripts/db-test.sh -v           # además, cada aserción que pasa
scripts/db-test.sh --reference  # además, regenera docs/database/REFERENCE.md
```

Necesita los binarios de Postgres 16 (`/usr/lib/postgresql/16/bin`, o `PGBIN=...`). No toca ningún Supabase ni usa datos reales.

## 2. Estructura del repo

| Ruta | Qué es |
|---|---|
| `supabase/migrations/` | **Fuente del esquema.** 17 archivos, se aplican por orden de nombre. Inmutables una vez en `main`. |
| `supabase/seed.sql` | Datos 100 % ficticios (1 autoescuela, 7 usuarios, 4 alumnos, bono, pagos, prácticas…). Solo local/staging/tests. |
| `supabase/tests/NN_*.sql` | Tests SQL (esquema, permisos, reservas, lista de espera, pagos, documentos/auditoría). |
| `supabase/tests/support/` | Stub de Supabase (roles, `auth`, `storage`) y helpers de aserción. **Nunca** se aplica en Supabase real. |
| `scripts/db-test.sh`, `scripts/reference.sql` | Runner de tests y generador de REFERENCE.md. |

| Migración | Contenido |
|---|---|
| `…000100_foundation` | Extensión `btree_gist`, esquema privado `app`, trigger `updated_at`, **33 enums** |
| `…000200_config` | MOD-CFG: `school_profile`, `profiles`, `secretaries`, `school_settings`, `price_items`, `message_templates`, `audit_log` |
| `…000300_staff_vehicles` | MOD-STF: `vehicles`, `instructors`, `vehicle_incidents` |
| `…000400_crm` | MOD-CRM: `leads`, `students` |
| `…000500_payments` | MOD-PAY: `charges`, `lesson_packs`, `payments` |
| `…000600_agenda` | MOD-AGE: `instructor_availability`, `lessons` (con no-solapamiento) |
| `…000700_communication` | MOD-COM: `messages` |
| `…000800_waitlist` | MOD-WAI: `waitlist_entries`, `waitlist_offers`, `waitlist_offer_recipients` |
| `…000900_evaluations` | MOD-EVA: `lesson_evaluations`, `lesson_evaluation_items` |
| `…001000_documents_theory_exams` | MOD-DOC/THE/EXA: `documents`, `theory_access`, `theory_results`, `exams` |
| `…001100_helpers` | Funciones de identidad/ámbito (`app.my_role()`, `app.can_read_student()`…) |
| `…001200_views` | Datos derivados y vistas de columnas restringidas |
| `…001300_business_logic` | Triggers de integridad + RPC: reservar, cancelar, cerrar, lista de espera |
| `…001400_audit` | Trigger genérico de auditoría (ENT-AUD) |
| `…001500_rls` | Grants + políticas RLS (implementa `core/permissions.md`) |
| `…001600_storage` | Bucket privado `documents` y sus políticas |
| `…001700_security_fixes` | Correcciones de la auditoría de Opus (ver §8.1) |

## 3. Modelo (diagrama ER)

Sin `school_id`: **cada autoescuela tiene su propia base de datos** (decisión de Pepe, 2026-11-28; ver `core/conventions.md`). Las 27 entidades de `core/entities.md` son 27 tablas, 1:1 (`ENT-SCH` → `school_profile`, singleton). Las **tres personas principales** tienen ficha propia ligada a su usuario: `secretaries` (Secretaría), `instructors` (Profesor) y `students` (Alumno).

```mermaid
erDiagram
  profiles ||--o| secretaries : "profile_id"
  profiles ||--o| students : "profile_id"
  profiles ||--o| instructors : "profile_id"
  leads ||--o| students : "lead_id / converted_student_id"
  instructors ||--o{ students : "assigned_instructor_id"
  vehicles ||--o{ instructors : "default_vehicle_id"
  vehicles ||--o{ vehicle_incidents : ""
  instructors ||--o{ instructor_availability : ""
  students ||--o{ lessons : ""
  instructors ||--o{ lessons : ""
  vehicles ||--o{ lessons : ""
  lesson_packs ||--o{ lessons : "pack_id"
  lessons ||--o| lesson_evaluations : "1 por práctica"
  lesson_evaluations ||--o{ lesson_evaluation_items : ""
  students ||--o{ lesson_packs : ""
  students ||--o{ charges : ""
  charges ||--o{ payments : "charge_id"
  charges ||--o| lesson_packs : "charge_id"
  price_items ||--o{ charges : ""
  price_items ||--o{ lesson_packs : ""
  students ||--o{ payments : ""
  students ||--o{ documents : ""
  students ||--|| theory_access : ""
  students ||--o{ theory_results : ""
  students ||--o{ exams : ""
  students ||--o{ waitlist_entries : ""
  waitlist_offers ||--o{ waitlist_offer_recipients : ""
  waitlist_entries ||--o{ waitlist_offer_recipients : ""
  waitlist_offers ||--o| lessons : "filled_lesson_id"
  waitlist_entries ||--o| lessons : "resulting_lesson_id"
  messages ||--o{ waitlist_offer_recipients : "message_id"
  message_templates ||--o{ messages : "template_id"
  school_profile ||--|| school_settings : "singletons (id = 1)"
```

`audit_log` referencia genéricamente cualquier entidad (`entity` + `entity_id`) y a `profiles` (autor).

**Mapa de IDs de `core/` → Postgres:** tabla = columna "Tabla" de `core/entities.md`; enum `ENUM-X` = tipo `x` en minúsculas (excepción: `ENUM-ROLE` → `user_role`). Ejemplo: `ENUM-LESSON_STATUS` → `public.lesson_status`.

## 4. Decisiones de diseño (y por qué)

1. **Una BD por autoescuela, sin `school_id`.** Aislamiento físico, imposible mezclar datos entre clientes. Coste: cada migración se aplica N veces (ver §9). `school_profile` y `school_settings` son singletons (`id smallint = 1` con `check`).
2. **Enums como tipos Postgres** (no `text + check`): valores exactos de `core/enums.md`, validados en BD. Añadir un valor = migración `alter type … add value`.
3. **Borrado lógico** (`deleted_at`) en todas las tablas; `authenticated` no tiene `DELETE` (solo `service_role`). Los índices únicos son parciales (`where deleted_at is null`) para poder reutilizar matrículas, códigos, etc.
4. **Lo derivado no se guarda** (deuda, estado de cargo, créditos, progreso): vistas `v_*`. Excepción prevista por core: `lessons.consumes_credit`, resultado de cierre calculado por trigger (no editable a mano).
5. **Dinero en céntimos (`integer`)**, EUR. `payments.amount_cents`: positivo salvo `method = 'refund'` (negativo, check).
6. **Reglas de negocio en servidor, no en la UI.** `book_lesson`, `cancel_lesson`, `close_lesson`, `accept_waitlist_offer`… validan ventana de reserva, máximo de reservas, plazo de cancelación, disponibilidad, permiso del profesor, vehículo libre, solapamientos. Los solapamientos (profesor, vehículo, alumno) los garantiza un **exclusion constraint GiST**, a prueba de carreras. **Reservar no descuenta crédito**; `consumes_credit` se calcula al cerrar según `core/conventions.md`.
7. **El agente IA no tiene camino propio.** Actúa con un JWT del alumno que firma el backend con el claim `actor_kind: "ai_agent"`; llama a las mismas funciones, con las mismas reglas, y queda marcado `ai_agent` en `lessons.booking_source` y `audit_log.actor_kind`. El cliente final no puede añadir claims a su JWT.
8. **RLS solo separa roles y ámbitos** (`all`/`own`/`rel`), no autoescuelas. Donde un rol ve solo algunas columnas (notas internas, `token_hash`, `internal_notes`) **no accede a la tabla**: usa una vista (`v_my_student`, `v_instructor_students`, `v_my_evaluations`, `v_my_waitlist_offers`) o una función (`update_my_contact`). Es más seguro que confiar en que la UI no pida esa columna.
9. **Tokens de lista de espera:** 244 bits aleatorios, en BD solo el hash SHA-256 (`token_hash`, columna no legible ni por staff), un solo uso, caducan con la oferta. El token en claro solo lo devuelve `create_waitlist_offer_recipient` una vez. Un token ajeno, repetido o inexistente devuelve `invalid`, sin revelar cuál.
10. **Idempotencia de webhooks:** `payments.external_ref` y `messages.provider_message_id` son únicos → un webhook repetido no duplica.
11. **Auditoría (`audit_log`) append-only**, incluso para el propietario (trigger). En tablas con datos personales (`profiles`, `students`) solo registra columnas no personales (rol, estado), y en `UPDATE` solo lo que cambia.
12. **Sin lógica de WhatsApp en la BD.** Los eventos de `core/modules.md` (recordatorios, `welcome`, ofertas) los dispara el backend/n8n; la BD solo guarda `messages`. Excepción: al crear un alumno, un trigger crea sus documentos obligatorios (`missing`) y su `theory_access` (`pending`), porque es integridad de datos, no mensajería.

## 5. Permisos (resumen; la verdad es `core/permissions.md`)

> **Director: diferido.** Por decisión de Pepe (2026-11-28) el rol `director` no existe en la BD v1 (ni en `user_role` ni en `booking_source`). Se añadirá más adelante (`alter type user_role add value 'director'`, ampliar `app.is_staff()` y reintroducir sus límites). Mientras tanto, **la secretaría ejerce la gestión**.

| Rol | Ficha | Acceso |
|---|---|---|
| **anon** | — | Nada. |
| **secretaria** | `secretaries` | Gestión completa: alumnos, profesores, vehículos, pagos (corrige o anula cualquier pago, queda en `audit_log`), agenda, documentos, lista de espera, ajustes, precios, plantillas, borrado lógico y lectura del `audit_log`. Puede reabrir una práctica cerrada. Puede (des)activar cuentas de alumnos y profesores y dar de alta alumnos y profesores; **no** cambia roles ni da de alta/baja otras secretarias (lo hace el backend con `service_role`). Nunca se queda la BD sin una secretaria activa (`last_secretary`). |
| **profesor** | `instructors` | Sus prácticas, su disponibilidad, sus incidencias, evaluaciones propias (editables 48 h), alumnos con prácticas suyas (vista sin notas). Cierra sus prácticas hasta 48 h tras `starts_at`. |
| **alumno** | `students` | Solo lo suyo. No escribe en `lessons`: usa `book_lesson` / `cancel_lesson` / `accept_waitlist_offer`. |

Todas las políticas, con su condición exacta, están listadas en [REFERENCE.md](REFERENCE.md#políticas-rls).

## 6. Funciones y errores

Funciones RPC (esquema `public`): `get_available_slots`, `book_lesson`, `cancel_lesson`, `close_lesson`, `create_waitlist_offer_recipient`, `accept_waitlist_offer`, `expire_waitlist_offers`, `update_my_contact`, `update_my_instructor_profile`.

- Errores de **negocio**: SQLSTATE `CL001`, el **mensaje** es una clave estable: `slot_unavailable`, `outside_booking_window`, `max_active_bookings_reached`, `self_booking_disabled`, `slot_in_the_past`, `student_not_bookable`, `instructor_license_mismatch`, `no_vehicle_available`, `lesson_not_scheduled`, `close_window_expired`, `last_secretary`, `lesson_already_started`, `lesson_not_started`, `lesson_already_closed`, `offer_not_open`, `charge_student_mismatch`… El frontend y el agente IA deben reaccionar a la clave, no al texto.
- Errores de **permiso**: SQLSTATE `42501`.
- `accept_waitlist_offer` no lanza error por perder la carrera: devuelve `result` ∈ `booked | too_late | expired | unavailable | invalid`.
- `cancel_lesson` / `close_lesson` devuelven si la práctica **consume crédito**, para avisar al alumno.

### Interpretaciones que he tenido que tomar (revisar)

- **Cancelación "dentro/fuera de plazo"** (`core/conventions.md`): el texto es ambiguo. Implementado: cancelar con **menos** de `cancellation_notice_hours` de antelación = tardía → consume solo si `late_cancellation_consumes_credit`; con antelación suficiente → nunca consume.
- **Reserva y vehículo:** se asigna uno libre del tipo que exige el permiso (B→coche…), prefiriendo el del profesor y la transmisión del alumno. Si el centro **no tiene** vehículos de ese tipo registrados, la práctica se crea sin vehículo (`vehicle_id` es nullable en core); si los tiene y ninguno está libre, `no_vehicle_available`.
- **La secretaría puede reservar fuera de disponibilidad, ventana y límite de reservas** (override humano), pero nunca solapar. Alumno, agente IA y lista de espera tienen todas las reglas (la lista de espera no exige disponibilidad: la oferta ya es el hueco).
- **Bono:** una reserva se vincula al bono con créditos libres descontando las prácticas ya reservadas (para no sobre-reservar). Sin bono = práctica suelta (se cobra con un cargo).

## 7. Peticiones para `core/` (lo posee el otro Claude)

No las he aplicado; son huecos o decisiones que `core/` debería recoger:

1. `school_settings.business_hours`: core solo dice "por día de la semana". Implementado como `{"1":{"open":"09:00","close":"20:00"},…}` (clave = día ISO 1–7; día ausente = cerrado; `null` = sin restricción). Conviene fijarlo en `core/entities.md`.
2. Restricciones añadidas que core no menciona: DNI único entre alumnos activos; `payments.external_ref` y `receipt_number` únicos; signo de importe según método; `documents.file_path = {student_id}/{document_id}`; un documento por tipo y alumno (salvo `other`); `messages` con exactamente un destinatario.
3. `ENT-WOR`: la matriz dice "alumno `U own` vía token". Implementado como función `accept_waitlist_offer(token)`; el alumno no actualiza la tabla.
4. `ENT-STU`: la matriz dice "R rel (sin `notes` de pago)"; `students.notes` no tiene notas de pago separadas. Implementado: el profesor no ve **ningún** campo `notes`, ni DNI, email ni dirección.
5. `ENT-PAY`: "devoluciones = `method refund` con importe negativo" (contradice `>0`); implementado con check por método.

### Huecos de `core/` a pactar con el otro Claude (cruce con la rama `claude/project-thread-ve7h36`)

Esa rama (otro intento de esquema v1, ya sin cambios) detectó los mismos huecos. Estado en **este** esquema:

| Hueco | Estado aquí | Qué hace falta decidir |
|---|---|---|
| Profesor ve solo sus evaluaciones (`permissions.md`: *own*) pero PRO-006 pide ver las de otros profesores del alumno (*rel*) | Implementado **own** (core manda). Pasar a *rel* es una política de lectura sobre `lesson_evaluations` + vista sin `internal_notes` ajenas | ¿own o rel? |
| Ventana de 48 h | **Cierre** (PRO-004): desde `starts_at` hasta `starts_at + 48 h`, como dice core (`close_window_expired`; staff sin plazo). **Evaluación** (permissions.md "hasta 48 h tras la práctica"): se mide desde `ends_at` | Unificar el criterio en core |
| Formato de `business_hours` | Implementado y probado (§7.1) | Fijarlo en `core/entities.md` |
| Campos públicos (*pub*) de ENT-SCH/SET/INS/VEH | Definidos en las vistas `v_school_public`, `v_school_settings_public`, `v_instructors_public`, `v_vehicles_public` | Confirmar la lista en core |
| Motivo en correcciones/anulaciones de pagos (DIR-003: "siempre con motivo") | **No cubierto**: no hay columna `reason`; el audit solo guarda qué cambió | Añadir a core p. ej. `payments.void_reason` o `audit_log.reason`, y exigirlo en el trigger |
| Función de huecos reservables (ALU-002) | **Cubierto**: `get_available_slots` | — |
| Políticas de Storage | **Cubierto**: bucket `documents` privado, staff todo, alumno su carpeta (migración `…001600`) | — |
| Caducidad por destinatario en `priority_order` | **No cubierto**: caduca con la oferta (`waitlist_offers.expires_at`); avanzar al siguiente aspirante lo decide el backend creando el siguiente destinatario | Si se quiere caducidad individual, añadir `expires_at` a ENT-WOR en core |
| Tareas/alertas (profesor, "listo para examen") | Sin entidad en core; se derivan por consulta | Decidir si hacen falta |

## 8. Seguridad: lo que está hecho y lo que NO

Hecho: RLS en las 27 tablas (test lo exige), `anon` sin permisos, sin `DELETE`, vistas para columnas sensibles, helpers de ámbito `SECURITY DEFINER` con `search_path` vacío, lógica interna del esquema `app` no ejecutable por clientes, guards contra escalada (rol, estado, firma de pagos, revisión de documentos, ruta de ficheros de otro alumno), auditoría inmutable, bucket de documentos privado (5 MB, pdf/jpeg/png, carpeta propia).

**Límites conocidos / pendiente:**
- **Auditoría de seguridad hecha por Opus (2026-11-28)**: ver §8.1. Los hallazgos corregibles en BD están arreglados en `…001700_security_fixes` (con tests en `07_security_regressions.sql`); el resto sigue abierto y bloquea producción.
- Los guards `app.is_service()` tratan como "backend" el rol `service_role` y las sesiones administrativas directas (`role = none/postgres`). La `service_role` key **no** debe llegar nunca al frontend ni al repo.
- Las políticas RLS llaman a funciones por fila; con el volumen de una autoescuela es irrelevante, pero si hace falta se envuelven en `(select app.is_staff())` para cachear.
- DNI y datos de contacto van en claro en columnas (cifrado en reposo lo da Supabase; cifrado por columna queda como decisión RGPD). Los certificados médicos solo viven en Storage privado. Plazos de conservación y borrado definitivo: **sin implementar**, a definir con el asesor RGPD.
- Sin límite por alumno al apuntarse a la lista de espera (posible spam menor); sin MFA (es de Supabase Auth, no de la BD).
- `profiles` se crea desde el backend (hace falta el usuario en `auth.users` antes); no hay trigger de alta automática.
- Recordatorios/avisos y job de caducidad (`expire_waitlist_offers`) los lanza n8n/backend: no hay `pg_cron`.

### 8.1 Auditoría de seguridad (Opus, 2026-11-28)

Sin hallazgos críticos: no hay escalada de rol, ni lectura cruzada entre alumnos, ni profesor→alumno no relacionado. Veredicto: **staging con datos ficticios, sí; producción con datos reales, todavía no.**

**Corregido en `20261128001700_security_fixes.sql` (con tests de regresión):**
A1 el alumno elegía vehículo (ahora lo asigna el servidor) · M1/M2 carreras de límite de reservas y bono (bloqueo por alumno) · M3 recibo/`external_ref` los fija el servidor y `paid_at` acotado a 60 días · M4 `audit_log` con listas blancas (sin motivos de cancelación ni domicilios) · M5 bono ajeno y autoría de prácticas falsificables · M6 teléfono duplicado (`phone_in_use`) · B1 plazo de 48 h también al crear evaluaciones · B2 revisión/caducidad falsificables al subir documento · B3 Storage: solo la ruta de un documento propio · B4 oferta aceptada con entrada cancelada · B5 mensajes internos del profesor sin campos de pasarela · B7 máximo 400 filas de disponibilidad por profesor · B8 privilegios por defecto revocados · `service_role` ve las vistas filtradas.

**Abierto (bloquea producción, no es solo SQL):**
- **M7 Identidad del agente IA.** Firmar un JWT con `sub` del alumno exige el secreto JWT del proyecto, equivalente a la service key. Hay que decidir el diseño (backend que ejecuta las RPC con `set_config` local en conexión dedicada, o emisor de tokens con claves asimétricas y caducidad corta). Mientras tanto, el §9 es orientativo.
- **M6 (resto)** Cambio de teléfono con verificación por OTP y que el backend rechace teléfonos ambiguos.
- **M8 Anulación de pagos:** cualquier secretaria corrige o anula pagos de cualquier fecha sin motivo (decisión temporal por no haber director). Antes de producción: `void_reason` obligatorio (hay que añadirlo a `core/`), "mismo día" salvo backend, o doble aprobación.
- **B6** El profesor ve de su alumno relacionado más de lo que dice la matriz (`theory_access` completo, `lesson_packs` con `charge_id`, progreso agregado de otros profesores) y la relación dura aunque la práctica se cancele: pasar a vistas de columnas acotadas.
- **B3 (resto)** Límite de número de ficheros por alumno y comprobación de MIME real (la declara el cliente).
- **RGPD:** plazos de conservación y purga (el `audit_log` es inmutable y la supresión exige un procedimiento de seudonimización del propietario), menores y tutor, cifrado del DNI, contrato de encargado con Supabase (UE), acceso registrado a certificados médicos.
- Repetir las pruebas de RLS y Storage a través de PostgREST/Storage reales (el stub difiere) y una prueba de penetración contra el proyecto Supabase real. Registro público de Auth desactivado.
- Rendimiento: limitar frecuencia de `get_available_slots` en el backend y fijar `statement_timeout`.

## 9. Guía de uso para backend y frontend

**Llamar a la BD** (supabase-js; el JWT del usuario decide el rol):

```ts
// Huecos y reserva (alumno o secretaría)
const { data: slots } = await supabase.rpc('get_available_slots', { p_from: desde, p_to: hasta });
const { data: lessonId, error } = await supabase.rpc('book_lesson', {
  p_student_id: studentId, p_instructor_id: instructorId, p_starts_at: slot.starts_at });
if (error?.code === 'CL001') mostrar(error.message);   // 'slot_unavailable', 'max_active_bookings_reached', …

// Datos propios del alumno: vistas, nunca la tabla students
await supabase.from('v_my_student').select('*').single();
await supabase.from('v_pack_usage').select('*');         // créditos restantes
await supabase.from('v_student_balance').select('*');    // deuda en céntimos
```

- **Filtra `deleted_at is null`** en las consultas del personal (RLS no lo oculta para ellos, ver `20261128001500_rls.sql`).
- `select *` sobre `waitlist_offer_recipients` falla a propósito (`token_hash` no es legible): pide las columnas o usa `v_my_waitlist_offers`.
- Importes siempre en céntimos; fechas `timestamptz` (mostrar en `Europe/Madrid`).

**Agente de IA (WhatsApp):** el backend verifica quién escribe (teléfono → alumno), firma un JWT corto con `sub` = `profiles.id` del alumno y el claim `actor_kind: "ai_agent"`, y llama a las mismas RPC. No tiene permisos propios ni usa `service_role` para operar por el alumno.

**Backend / n8n (`service_role`):** solo para tareas del sistema: crear usuarios y perfiles, `create_waitlist_offer_recipient` (para construir el enlace con el token), `expire_waitlist_offers` (cron cada minuto), insertar `messages` y procesar webhooks (idempotentes por `provider_message_id` / `external_ref`).

**Alta de una autoescuela nueva:** (1) proyecto Supabase en la UE; (2) aplicar todas las migraciones; (3) con `service_role`: crear el usuario de la primera secretaria en Auth y sus filas en `profiles` (rol `secretaria`) y `secretaries`; (4) insertar `school_profile` (id 1) y editar `school_settings` (ya existe con valores por defecto); (5) cargar `price_items` y `message_templates`. **No cargar `seed.sql` en producción.**

**Añadir una tabla** (checklist): `core/entities.md` → migración (columnas estándar, `select app.attach_updated_at(...)`, índices en FKs) → `enable row level security` + políticas + grants → vista/función si hay columnas restringidas → tests en `supabase/tests/` → `scripts/db-test.sh --reference`. El test `01_schema` falla si falta RLS, política o índice de FK.

## 10. Cómo se cambia y se despliega

Léase [WORKFLOW.md](WORKFLOW.md). Resumen: `core/` primero → migración nueva (nunca editar una ya mergeada, excepto en esta v1 antes del primer merge) → `scripts/db-test.sh` verde → PR. Para añadir una tabla: crearla, `select app.attach_updated_at('public.x')`, habilitar RLS + políticas + grants (el test `01_schema` falla si falta RLS o política), y regenerar REFERENCE.md.

Con varias autoescuelas: se aplican las **mismas** migraciones en el mismo orden a cada instancia (`supabase db push --db-url …`), idealmente con una lista de instancias sin claves y una Action con aprobación manual.

## 11. Pendiente de Pepe

1. ¿Proyecto de staging en Supabase ya, o seguimos solo en local hasta tener la primera pantalla?
2. ¿Quién aplica migraciones a producción: Pepe a mano o una GitHub Action con su aprobación?
3. ¿Hay tablas creadas a mano en el proyecto Supabase "Clutch" que conservar? Si las hay: `supabase db pull` para compararlas antes de empezar limpio.
