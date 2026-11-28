# core/conventions.md

## Sistema de IDs del proyecto
| Prefijo | Significado | Definido en | Ejemplo |
|---|---|---|---|
| `ENT-XXX` | Entidad / tabla | `core/entities.md` | `ENT-STU` |
| `ENUM-XXX` | Tipo enumerado | `core/enums.md` | `ENUM-LESSON_STATUS` |
| `MOD-XXX` | Módulo funcional | `core/modules.md` | `MOD-PAY` |
| `ROLE-XXX` | Rol de usuario | `core/permissions.md` | `ROLE-SEC` |
| `DIR-NNN` | Funcionalidad director | `director/README.md` | `DIR-001` |
| `SEC-NNN` | Funcionalidad secretaría | `secretaria/README.md` | `SEC-004` |
| `PRO-NNN` | Funcionalidad profesor | `profesor/README.md` | `PRO-002` |
| `ALU-NNN` | Funcionalidad alumno | `alumno/README.md` | `ALU-007` |

- IDs inmutables. Un ID eliminado no se reutiliza; se marca `DEPRECATED` en su registro.
- Toda funcionalidad declara: `module`, `entities` con operaciones (`C` create, `R` read, `U` update, `D` delete lógico), `priority`.
- Prioridades: `P1` = núcleo de la primera versión; `P2` = posterior.

## Modelo de aislamiento (decisión 2026-11-28)
- **Una base de datos independiente por autoescuela** (un proyecto/instancia Postgres por cliente). El aislamiento entre autoescuelas es físico, no por filas.
- Por tanto NO existe `school_id` en ninguna tabla. Cada base de datos contiene los datos de una sola autoescuela.
- **Esquema idéntico en todas las instancias.** El esquema vive en este repo como migraciones versionadas y se aplica igual a todas las bases de datos. Prohibido modificar el esquema de una instancia concreta a mano.
- Personalización por autoescuela = solo datos (`ENT-SCH`, `ENT-SET`, `ENT-PRC`, `ENT-TPL`), nunca esquema.
- Usuarios (Auth), Storage y secretos también son independientes por instancia.
- Cualquier dato agregado entre autoescuelas (métricas de Clutch como negocio) se obtiene fuera de estas bases de datos; no se diseña nada que dependa de consultas cruzadas.

## Base de datos
1. Una sola base de datos y un solo esquema (`public`) para todos los roles. Los roles son vistas/permisos sobre las mismas filas; prohibido crear tablas por rol.
2. Sin `school_id` (ver Modelo de aislamiento). Las políticas RLS filtran por rol y propiedad (`own`/`rel`) según `core/permissions.md`.
3. Personalización por autoescuela SOLO vía datos (`ENT-SET`, `ENT-PRC`, `ENT-TPL`). Nunca columnas/tablas específicas de un cliente.
4. Claves primarias: `id uuid primary key default gen_random_uuid()`.
5. Nombres en inglés, `snake_case`, tablas en plural (excepto tablas singleton: `school_profile`, `school_settings`), FKs `<entidad_singular>_id`.
6. Columnas estándar en todas las tablas (no existe `school_id`): `created_at timestamptz not null default now()`, `updated_at timestamptz not null default now()`, `deleted_at timestamptz null` (borrado lógico). Las consultas por defecto excluyen `deleted_at is not null`.
7. Dinero: enteros en céntimos (`*_cents integer`), moneda EUR. Nunca float.
8. Fechas/horas: `timestamptz`; zona por defecto `Europe/Madrid` (en `school_profile.timezone`).
9. Enums: implementar como tipos Postgres `enum` o `text` + `check`, con EXACTAMENTE los valores de `core/enums.md`.
10. Datos derivados NO se almacenan; se exponen mediante vistas SQL:
    - `v_student_balance` → deuda = Σ`charges.amount_cents` − Σ`payments.amount_cents` por alumno.
    - `v_pack_usage` → créditos restantes = `lesson_packs.lessons_total` − prácticas que consumen crédito vinculadas al bono.
    - `v_charge_status` → estado de cada cargo (`ENUM-CHARGE_STATUS`) calculado a partir de pagos.
    - `v_student_progress` → agregados de evaluaciones.
11. Acciones sensibles (pagos, cambios de estado de práctica, cambios de rol, borrados, cambios de configuración) se registran en `ENT-AUD`.
12. Archivos (documentos) en Supabase Storage, bucket privado, ruta `{student_id}/{document_id}`. En BD solo `file_path`.

## Regla de consumo de crédito de bono
- Al reservar (`lessons.status = scheduled`): NO se consume crédito.
- `completed` → consume 1 crédito del bono vinculado (`lessons.pack_id`).
- `no_show` → consume crédito solo si `school_settings.no_show_consumes_credit = true`.
- `cancelled_by_student` dentro del plazo `school_settings.cancellation_notice_hours` → consume solo si `school_settings.late_cancellation_consumes_credit = true`; fuera de plazo no consume.
- `cancelled_by_school` → nunca consume.

## Validación
- Toda escritura pasa por validación del backend (RLS + funciones/edge functions). La UI y el agente IA usan los mismos endpoints.
- Reglas de solapamiento: un profesor y un vehículo no pueden tener dos prácticas `scheduled` solapadas; un alumno tampoco.
