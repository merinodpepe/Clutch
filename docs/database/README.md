# Base de datos de Clutch (Postgres / Supabase) — v1

> **Para otro Claude**: este documento describe la IMPLEMENTACIÓN de la base de datos. La fuente única de verdad del modelo sigue siendo `core/` (entidades, campos, enums, módulos, permisos). Si algo de aquí contradice `core/`, manda `core/`. Si hace falta un dato nuevo, primero se añade a `core/` y en el MISMO PR se crea la migración y se actualiza este documento.

## 1. Decisión de arquitectura: una base de datos por autoescuela

Cada autoescuela tiene **su propia instancia de base de datos** (proyecto Supabase propio), creada a partir de una plantilla. Las migraciones de `supabase/migrations/` son **idénticas** y se aplican a cada instancia; la personalización es solo por datos (`school_settings`, `price_items`, `message_templates`).

Consecuencias:
- **Ninguna tabla lleva `school_id`.** El aislamiento entre autoescuelas es físico (otra BD), no por RLS. Por eso no hay `current_school_id()`, ni FKs compuestas, ni triggers anti-cruce.
- `schools` (ENT-SCH) y `school_settings` (ENT-SET) son **singletons**: un índice único sobre la expresión constante `((true))` impide una segunda fila.
- Los únicos "por escuela" de `core/` pasan a ser globales: `price_items.code`, `message_templates.code`, `vehicles.plate`, `payments.receipt_number`, `students.national_id` (parcial `where deleted_at is null`).
- La ruta de Storage es `{student_id}/{document_id}` (constraint en `documents.file_path`).
- Las políticas RLS filtran solo por **rol y ámbito** (`all` / `own` / `rel`) y usuario activo.
- Despliegue: aplicar las mismas migraciones a cada instancia (CLI `supabase db push` por proyecto). Nunca divergen entre clientes.
- `core/conventions.md`, `core/entities.md` y `core/permissions.md` se actualizan en el mismo PR que adopta este diseño (los actualiza el responsable de `core/`; este lote no los toca).

## 2. Archivos

| Archivo | Contenido |
|---|---|
| `supabase/migrations/20261128120000_extensions_helpers.sql` | `pgcrypto`, `btree_gist` (schema `extensions`); `set_updated_at()`, `forbid_identity_change()`, `is_end_user()`, `clutch_error()` |
| `..._120100_enums.sql` | 33 tipos `enum` (un tipo por ENUM-*) con `COMMENT ON TYPE` |
| `..._120200_tables.sql` | 26 tablas ENT-*, constraints, índices, triggers estándar, comentarios |
| `..._120300_rls_helpers.sql` | Helpers de identidad/rol (SECURITY DEFINER, `search_path = ''`) |
| `..._120400_views.sql` | `v_student_balance`, `v_pack_usage`, `v_charge_status`, `v_student_progress` (+ contadores de bono) |
| `..._120500_rls.sql` | `ENABLE ROW LEVEL SECURITY`, grants, políticas, triggers *guard*, vistas de campos públicos/ocultos |
| `..._120600_functions.sql` | Triggers de negocio, auditoría, API (`book_lesson`, `cancel_lesson`, `close_lesson`, lista de espera) |
| `supabase/seed.sql` | Datos ficticios (una autoescuela, 7 usuarios, 4 alumnos…) |
| `supabase/tests/*.sql` | Tests SQL en psql puro + stub de Supabase (`00_supabase_stub.sql`, solo efímero) |
| `scripts/db-test.sh` | Postgres 16 efímero + migraciones + seed + tests |

Nota de orden: los helpers de rol (`120300`) van antes de las vistas (`120400`) porque las vistas `security_invoker` los usan y Postgres valida las funciones al crear la vista.

## 3. Mapa ID → tabla / tipo / archivo

| ID | Tabla | Módulo | Migración |
|---|---|---|---|
| ENT-SCH | `public.schools` | MOD-CFG | `20261128120200_tables.sql` |
| ENT-USR | `public.profiles` | MOD-CFG | `20261128120200_tables.sql` |
| ENT-SET | `public.school_settings` | MOD-CFG | `20261128120200_tables.sql` |
| ENT-PRC | `public.price_items` | MOD-CFG | `20261128120200_tables.sql` |
| ENT-TPL | `public.message_templates` | MOD-COM | `20261128120200_tables.sql` |
| ENT-STU | `public.students` | MOD-CRM | `20261128120200_tables.sql` |
| ENT-LEA | `public.leads` | MOD-CRM | `20261128120200_tables.sql` |
| ENT-INS | `public.instructors` | MOD-STF | `20261128120200_tables.sql` |
| ENT-VEH | `public.vehicles` | MOD-STF | `20261128120200_tables.sql` |
| ENT-VIN | `public.vehicle_incidents` | MOD-STF | `20261128120200_tables.sql` |
| ENT-AVA | `public.instructor_availability` | MOD-AGE | `20261128120200_tables.sql` |
| ENT-LES | `public.lessons` | MOD-AGE | `20261128120200_tables.sql` |
| ENT-WAI | `public.waitlist_entries` | MOD-WAI | `20261128120200_tables.sql` |
| ENT-WOF | `public.waitlist_offers` | MOD-WAI | `20261128120200_tables.sql` |
| ENT-WOR | `public.waitlist_offer_recipients` | MOD-WAI | `20261128120200_tables.sql` |
| ENT-EVA | `public.lesson_evaluations` | MOD-EVA | `20261128120200_tables.sql` |
| ENT-EVI | `public.lesson_evaluation_items` | MOD-EVA | `20261128120200_tables.sql` |
| ENT-PCK | `public.lesson_packs` | MOD-PAY | `20261128120200_tables.sql` |
| ENT-CHG | `public.charges` | MOD-PAY | `20261128120200_tables.sql` |
| ENT-PAY | `public.payments` | MOD-PAY | `20261128120200_tables.sql` |
| ENT-DOC | `public.documents` | MOD-DOC | `20261128120200_tables.sql` |
| ENT-THA | `public.theory_access` | MOD-THE | `20261128120200_tables.sql` |
| ENT-THR | `public.theory_results` | MOD-THE | `20261128120200_tables.sql` |
| ENT-EXA | `public.exams` | MOD-EXA | `20261128120200_tables.sql` |
| ENT-MSG | `public.messages` | MOD-COM | `20261128120200_tables.sql` |
| ENT-AUD | `public.audit_log` | MOD-CFG | `20261128120200_tables.sql` |
### Enums (ENUM-* → tipo Postgres)

Todos en `20261128120100_enums.sql`, con los valores EXACTOS de `core/enums.md`. El nombre del tipo es el ID en minúsculas sin prefijo salvo `ENUM-ROLE` → `public.app_role`.

`app_role, license_type, transmission, student_status, lead_source, lead_status, vehicle_type, vehicle_status, incident_kind, availability_kind, lesson_status, booking_source, waitlist_status, waitlist_assignment, waitlist_offer_status, waitlist_recipient_status, skill, price_kind, charge_concept, charge_status, payment_method, document_type, document_status, theory_access_status, theory_source, exam_type, exam_result, channel, message_direction, message_trigger, message_status, actor_kind, entity_ref`.

`charge_status` existe como tipo aunque nunca se almacena (lo devuelve `v_charge_status`).

## 4. Diagrama ER (Mermaid)

### 4.1 Configuración, usuarios y personas
```mermaid
erDiagram
  schools ||--|| school_settings : "singleton"
  profiles ||--o| students : "profile_id"
  profiles ||--o| instructors : "profile_id"
  leads ||--o| students : "lead_id / converted_student_id"
  instructors ||--o{ students : "assigned_instructor_id"
  vehicles ||--o{ instructors : "default_vehicle_id"
  vehicles ||--o{ vehicle_incidents : "vehicle_id"
  profiles ||--o{ vehicle_incidents : "reported_by_profile_id"
  profiles ||--o{ leads : "assigned_to_profile_id"
  instructors ||--o{ instructor_availability : "instructor_id"
```

### 4.2 Agenda y lista de espera
```mermaid
erDiagram
  students ||--o{ lessons : "student_id"
  instructors ||--o{ lessons : "instructor_id"
  vehicles ||--o{ lessons : "vehicle_id"
  lesson_packs ||--o{ lessons : "pack_id"
  profiles ||--o{ lessons : "booked_by / cancelled_by"
  students ||--o{ waitlist_entries : "student_id"
  instructors ||--o{ waitlist_entries : "preferred_instructor_id"
  lessons ||--o| waitlist_entries : "resulting_lesson_id"
  instructors ||--o{ waitlist_offers : "instructor_id"
  vehicles ||--o{ waitlist_offers : "vehicle_id"
  lessons ||--o| waitlist_offers : "filled_lesson_id"
  waitlist_offers ||--o{ waitlist_offer_recipients : "offer_id"
  waitlist_entries ||--o{ waitlist_offer_recipients : "entry_id"
  messages ||--o| waitlist_offer_recipients : "message_id"
```

### 4.3 Evaluaciones, pagos, documentos, teoría, mensajes
```mermaid
erDiagram
  lessons ||--o| lesson_evaluations : "lesson_id (unique)"
  instructors ||--o{ lesson_evaluations : "instructor_id"
  students ||--o{ lesson_evaluations : "student_id"
  lesson_evaluations ||--o{ lesson_evaluation_items : "evaluation_id"
  students ||--o{ charges : "student_id"
  price_items ||--o{ charges : "price_item_id"
  students ||--o{ lesson_packs : "student_id"
  price_items ||--o{ lesson_packs : "price_item_id"
  charges ||--o| lesson_packs : "charge_id"
  students ||--o{ payments : "student_id"
  charges ||--o{ payments : "charge_id"
  profiles ||--o{ payments : "registered_by_profile_id"
  students ||--o{ documents : "student_id"
  students ||--o| theory_access : "student_id (unique)"
  students ||--o{ theory_results : "student_id"
  students ||--o{ exams : "student_id"
  students ||--o{ messages : "recipient_student_id"
  instructors ||--o{ messages : "recipient_instructor_id"
  leads ||--o{ messages : "recipient_lead_id"
  profiles ||--o{ messages : "recipient_profile_id / sent_by"
  message_templates ||--o{ messages : "template_id"
  audit_log }o..o{ profiles : "actor_profile_id (sin FK)"
```

## 5. Tablas

Generado a partir del esquema real (columnas, tipos, defaults y comentarios `COMMENT ON COLUMN`). Todas las tablas llevan además `id`, `created_at`, `updated_at`, `deleted_at` (estándar de conventions) y los triggers `trg_00_immutable_id` (id inmutable) y `trg_90_updated_at`.

### ENT-SCH · `schools`

**Módulo** MOD-CFG · **Descripción** Autoescuela. Singleton: una sola fila por base de datos (una BD por autoescuela).

| Columna | Tipo | Null | Default | Descripción |
|---|---|---|---|---|
| `id` | `uuid` | no | `gen_random_uuid()` | Clave primaria uuid (convención) |
| `name` | `text` | no |  | Nombre comercial |
| `legal_name` | `text` | sí |  | Razón social |
| `tax_id` | `text` | sí |  | CIF |
| `address` | `text` | sí |  |  |
| `city` | `text` | sí |  |  |
| `postal_code` | `text` | sí |  |  |
| `province` | `text` | sí |  |  |
| `phone` | `text` | sí |  |  |
| `email` | `text` | sí |  |  |
| `timezone` | `text` | no | `'Europe/Madrid'::text` | Zona horaria IANA; por defecto Europe/Madrid |
| `logo_path` | `text` | sí |  | Ruta del logo en Storage |
| `created_at` | `timestamp with time zone` | no | `now()` | Fecha de creación (columna estándar) |
| `updated_at` | `timestamp with time zone` | no | `now()` | Última modificación; la mantiene el trigger set_updated_at |
| `deleted_at` | `timestamp with time zone` | sí |  | Borrado lógico: no nulo = eliminado (columna estándar) |

**Constraints/triggers clave:** Singleton: índice único sobre `((true))`. Trigger `trg_50_school_created` crea `school_settings` por defecto.

**Índices:** `schools_pkey`, `schools_singleton`

**RLS:** DIR: R/U. SEC: R. PRO/ALU: solo vista `v_school_public`. Sin INSERT/DELETE para usuarios (alta por service_role). `deleted_at` bloqueado por trigger.

### ENT-USR · `profiles`

**Módulo** MOD-CFG · **Descripción** Usuario que inicia sesión; id = auth.users.id.

| Columna | Tipo | Null | Default | Descripción |
|---|---|---|---|---|
| `id` | `uuid` | no |  | Clave primaria uuid (convención) |
| `role` | `app_role` | no |  | ENUM-ROLE (app_role). Solo el director lo cambia; nadie el suyo propio |
| `full_name` | `text` | no |  | Nombre completo |
| `email` | `text` | no |  | Email (coincide con auth.users) |
| `phone` | `text` | sí |  |  |
| `is_active` | `boolean` | no | `true` | false = sin acceso a la plataforma |
| `created_at` | `timestamp with time zone` | no | `now()` | Fecha de creación (columna estándar) |
| `updated_at` | `timestamp with time zone` | no | `now()` | Última modificación; la mantiene el trigger set_updated_at |
| `deleted_at` | `timestamp with time zone` | sí |  | Borrado lógico: no nulo = eliminado (columna estándar) |

**Relaciones (FK):** `id` → `auth.users`

**Constraints/triggers clave:** Triggers `trg_10_guard` (roles asignables, no cambiar el propio rol), `trg_11_guard_deleted`, `trg_95_audit` (rol/activación).

**Índices:** `profiles_pkey`, `profiles_role_idx`

**RLS:** DIR: R todos, C (cualquier rol), U todos (no su propio rol, no autodesactivarse). SEC: R todos, C solo `alumno`/`profesor`, U propio. PRO/ALU: R/U propio (solo `full_name`, `phone`; trigger `guard_profiles`). Borrado lógico solo DIR.

### ENT-SET · `school_settings`

**Módulo** MOD-CFG · **Descripción** Configuración de la autoescuela. Singleton (una sola fila).

| Columna | Tipo | Null | Default | Descripción |
|---|---|---|---|---|
| `id` | `uuid` | no | `gen_random_uuid()` | Clave primaria uuid (convención) |
| `default_lesson_minutes` | `integer` | no | `45` | Duración por defecto de una práctica (min) |
| `cancellation_notice_hours` | `integer` | no | `24` | Preaviso mínimo para cancelar sin coste (h) |
| `no_show_consumes_credit` | `boolean` | no | `true` | No presentado consume crédito |
| `late_cancellation_consumes_credit` | `boolean` | no | `true` | Cancelación tardía consume crédito |
| `max_active_bookings_per_student` | `integer` | no | `3` | Máx. reservas scheduled futuras por alumno |
| `booking_window_days` | `integer` | no | `14` | Días vista que puede reservar el alumno |
| `student_self_booking_enabled` | `boolean` | no | `true` | El alumno puede reservar por su cuenta |
| `waitlist_offer_expiry_minutes` | `integer` | no | `30` | Caducidad de una oferta de lista de espera (min) |
| `waitlist_assignment_mode` | `waitlist_assignment` | no | `'first_come'::waitlist_assignment` | ENUM-WAITLIST_ASSIGNMENT |
| `reminders_enabled` | `boolean` | no | `true` | Recordatorios automáticos activos |
| `lesson_reminder_hours_before` | `integer` | no | `24` | Horas antes de la práctica para el recordatorio |
| `payment_reminder_days_after_due` | `integer` | no | `3` | Días tras vencimiento para recordar pago |
| `document_expiry_alert_days` | `integer` | no | `30` | Días de antelación para alertar caducidad de documentos |
| `vehicle_alert_days` | `integer` | no | `30` | Días de antelación para alertar ITV/seguro/mantenimiento |
| `business_hours` | `jsonb` | sí |  | jsonb {"1":{"open":"09:00","close":"20:00"},...} clave = isodow 1..7; null = sin restricción |
| `theory_platform_name` | `text` | sí |  | Plataforma externa de teoría |
| `theory_platform_url` | `text` | sí |  | URL de la plataforma externa de teoría |
| `created_at` | `timestamp with time zone` | no | `now()` | Fecha de creación (columna estándar) |
| `updated_at` | `timestamp with time zone` | no | `now()` | Última modificación; la mantiene el trigger set_updated_at |
| `deleted_at` | `timestamp with time zone` | sí |  | Borrado lógico: no nulo = eliminado (columna estándar) |

**Constraints/triggers clave:** Singleton: índice único sobre `((true))`. Checks de positividad en minutos/días/horas.

**Índices:** `school_settings_pkey`, `school_settings_singleton`

**RLS:** DIR: R/U. SEC: R. PRO/ALU: vista `v_school_settings_public`. Sin INSERT (lo crea el trigger de `schools`).

### ENT-PRC · `price_items`

**Módulo** MOD-CFG · **Descripción** Catálogo de precios.

| Columna | Tipo | Null | Default | Descripción |
|---|---|---|---|---|
| `id` | `uuid` | no | `gen_random_uuid()` | Clave primaria uuid (convención) |
| `code` | `text` | no |  | Código (único entre no borrados) |
| `name` | `text` | no |  |  |
| `kind` | `price_kind` | no |  | ENUM-PRICE_KIND |
| `amount_cents` | `integer` | no |  | Importe en céntimos EUR |
| `lessons_included` | `integer` | sí |  | Prácticas incluidas (solo kind=pack) |
| `license_type` | `license_type` | sí |  | null = aplica a todos los permisos |
| `is_active` | `boolean` | no | `true` |  |
| `created_at` | `timestamp with time zone` | no | `now()` | Fecha de creación (columna estándar) |
| `updated_at` | `timestamp with time zone` | no | `now()` | Última modificación; la mantiene el trigger set_updated_at |
| `deleted_at` | `timestamp with time zone` | sí |  | Borrado lógico: no nulo = eliminado (columna estándar) |

**Índices:** `price_items_code_key`, `price_items_pkey`

**RLS:** DIR: CRU (D lógico). SEC: R. ALU: R solo activos. PRO: sin acceso.

### ENT-TPL · `message_templates`

**Módulo** MOD-COM · **Descripción** Plantillas de mensajes.

| Columna | Tipo | Null | Default | Descripción |
|---|---|---|---|---|
| `id` | `uuid` | no | `gen_random_uuid()` | Clave primaria uuid (convención) |
| `code` | `text` | no |  | Código único entre no borrados |
| `channel` | `channel` | no |  |  |
| `body` | `text` | no |  | Texto con variables {{...}} |
| `meta_template_name` | `text` | sí |  | Nombre aprobado en WhatsApp Business |
| `is_active` | `boolean` | no | `true` |  |
| `created_at` | `timestamp with time zone` | no | `now()` | Fecha de creación (columna estándar) |
| `updated_at` | `timestamp with time zone` | no | `now()` | Última modificación; la mantiene el trigger set_updated_at |
| `deleted_at` | `timestamp with time zone` | sí |  | Borrado lógico: no nulo = eliminado (columna estándar) |

**Índices:** `message_templates_code_key`, `message_templates_pkey`

**RLS:** DIR: CRU. SEC: R y U solo `body` (guard). PRO/ALU: sin acceso.

### ENT-STU · `students`

**Módulo** MOD-CRM · **Descripción** Ficha del alumno.

| Columna | Tipo | Null | Default | Descripción |
|---|---|---|---|---|
| `id` | `uuid` | no | `gen_random_uuid()` | Clave primaria uuid (convención) |
| `profile_id` | `uuid` | sí |  | Usuario del portal; null hasta dar acceso |
| `lead_id` | `uuid` | sí |  | Origen comercial |
| `first_name` | `text` | no |  |  |
| `last_name` | `text` | no |  |  |
| `national_id` | `text` | sí |  | DNI/NIE (único entre no borrados) |
| `birth_date` | `date` | sí |  |  |
| `phone` | `text` | no |  | Teléfono WhatsApp |
| `email` | `text` | sí |  |  |
| `address` | `text` | sí |  |  |
| `city` | `text` | sí |  |  |
| `postal_code` | `text` | sí |  |  |
| `license_type` | `license_type` | no |  |  |
| `transmission_preference` | `transmission` | sí |  |  |
| `status` | `student_status` | no | `'active'::student_status` | ENUM-STUDENT_STATUS; cambios auditados |
| `enrolled_at` | `date` | no |  |  |
| `assigned_instructor_id` | `uuid` | sí |  | Profesor por defecto |
| `whatsapp_opt_in` | `boolean` | no | `false` | Consentimiento WhatsApp |
| `notes` | `text` | sí |  | Notas internas. Columna oculta a profesor/alumno (REVOKE SELECT); staff lee v_students_full |
| `created_at` | `timestamp with time zone` | no | `now()` | Fecha de creación (columna estándar) |
| `updated_at` | `timestamp with time zone` | no | `now()` | Última modificación; la mantiene el trigger set_updated_at |
| `deleted_at` | `timestamp with time zone` | sí |  | Borrado lógico: no nulo = eliminado (columna estándar) |

**Relaciones (FK):** `assigned_instructor_id` → `instructors`, `lead_id` → `leads`, `profile_id` → `profiles`

**Constraints/triggers clave:** Trigger `trg_50_student_created` (documentos obligatorios `missing` + `theory_access pending`). Únicos parciales: `national_id` (normalizado) y `profile_id` entre no borrados.

**Índices:** `students_instructor_idx`, `students_lead_idx`, `students_name_idx`, `students_national_id_key`, `students_pkey`, `students_profile_key`, `students_status_idx`

**RLS:** DIR/SEC: CRU (D lógico). PRO: R rel (`instructor_has_student`), sin `notes`. ALU: R own, U own solo contacto (`phone, email, address, city, postal_code, whatsapp_opt_in`). `notes`: REVOKE SELECT; staff lee `v_students_full`.

### ENT-LEA · `leads`

**Módulo** MOD-CRM · **Descripción** Interesados aún no matriculados.

| Columna | Tipo | Null | Default | Descripción |
|---|---|---|---|---|
| `id` | `uuid` | no | `gen_random_uuid()` | Clave primaria uuid (convención) |
| `full_name` | `text` | no |  |  |
| `phone` | `text` | sí |  |  |
| `email` | `text` | sí |  |  |
| `source` | `lead_source` | no |  | ENUM-LEAD_SOURCE |
| `status` | `lead_status` | no | `'new'::lead_status` |  |
| `license_type_interest` | `license_type` | sí |  |  |
| `assigned_to_profile_id` | `uuid` | sí |  |  |
| `next_follow_up_at` | `timestamp with time zone` | sí |  |  |
| `converted_student_id` | `uuid` | sí |  | Alumno resultante de la conversión |
| `notes` | `text` | sí |  |  |
| `created_at` | `timestamp with time zone` | no | `now()` | Fecha de creación (columna estándar) |
| `updated_at` | `timestamp with time zone` | no | `now()` | Última modificación; la mantiene el trigger set_updated_at |
| `deleted_at` | `timestamp with time zone` | sí |  | Borrado lógico: no nulo = eliminado (columna estándar) |

**Relaciones (FK):** `assigned_to_profile_id` → `profiles`, `converted_student_id` → `students`

**Índices:** `leads_assigned_idx`, `leads_converted_student_idx`, `leads_follow_up_idx`, `leads_pkey`, `leads_status_idx`

**RLS:** DIR/SEC: CRU. Resto: sin acceso.

### ENT-INS · `instructors`

**Módulo** MOD-STF · **Descripción** Ficha del profesor.

| Columna | Tipo | Null | Default | Descripción |
|---|---|---|---|---|
| `id` | `uuid` | no | `gen_random_uuid()` | Clave primaria uuid (convención) |
| `profile_id` | `uuid` | no |  | Usuario del profesor (1-1) |
| `first_name` | `text` | no |  |  |
| `last_name` | `text` | no |  |  |
| `phone` | `text` | sí |  |  |
| `license_types` | `license_type[]` | no |  | Permisos que puede enseñar |
| `default_vehicle_id` | `uuid` | sí |  | Vehículo habitual |
| `is_active` | `boolean` | no | `true` |  |
| `color` | `text` | sí |  | Color en calendario |
| `created_at` | `timestamp with time zone` | no | `now()` | Fecha de creación (columna estándar) |
| `updated_at` | `timestamp with time zone` | no | `now()` | Última modificación; la mantiene el trigger set_updated_at |
| `deleted_at` | `timestamp with time zone` | sí |  | Borrado lógico: no nulo = eliminado (columna estándar) |

**Relaciones (FK):** `default_vehicle_id` → `vehicles`, `profile_id` → `profiles`

**Índices:** `instructors_default_vehicle_idx`, `instructors_pkey`, `instructors_profile_key`

**RLS:** DIR/SEC: CRU (D lógico solo DIR). PRO: R/U own (`phone`, `color`). ALU/PRO ajeno: vista `v_instructors_public` (id, nombre).

### ENT-VEH · `vehicles`

**Módulo** MOD-STF · **Descripción** Vehículos.

| Columna | Tipo | Null | Default | Descripción |
|---|---|---|---|---|
| `id` | `uuid` | no | `gen_random_uuid()` | Clave primaria uuid (convención) |
| `plate` | `text` | no |  | Matrícula (única, sin distinguir mayúsculas) |
| `brand` | `text` | sí |  |  |
| `model` | `text` | sí |  |  |
| `vehicle_type` | `vehicle_type` | no |  |  |
| `transmission` | `transmission` | no |  |  |
| `status` | `vehicle_status` | no | `'available'::vehicle_status` | ENUM-VEHICLE_STATUS |
| `itv_expires_at` | `date` | sí |  |  |
| `insurance_expires_at` | `date` | sí |  |  |
| `next_maintenance_at` | `date` | sí |  |  |
| `odometer_km` | `integer` | sí |  |  |
| `created_at` | `timestamp with time zone` | no | `now()` | Fecha de creación (columna estándar) |
| `updated_at` | `timestamp with time zone` | no | `now()` | Última modificación; la mantiene el trigger set_updated_at |
| `deleted_at` | `timestamp with time zone` | sí |  | Borrado lógico: no nulo = eliminado (columna estándar) |

**Índices:** `vehicles_pkey`, `vehicles_plate_key`

**RLS:** DIR/SEC: CRU (D solo DIR). PRO: R todos. ALU: vista `v_vehicles_public` (marca, modelo, transmisión).

### ENT-VIN · `vehicle_incidents`

**Módulo** MOD-STF · **Descripción** Incidencias de vehículo.

| Columna | Tipo | Null | Default | Descripción |
|---|---|---|---|---|
| `id` | `uuid` | no | `gen_random_uuid()` | Clave primaria uuid (convención) |
| `vehicle_id` | `uuid` | no |  |  |
| `reported_by_profile_id` | `uuid` | no |  | Quien reporta |
| `kind` | `incident_kind` | no |  |  |
| `description` | `text` | sí |  |  |
| `odometer_km` | `integer` | sí |  |  |
| `reported_at` | `timestamp with time zone` | no | `now()` |  |
| `resolved_at` | `timestamp with time zone` | sí |  |  |
| `created_at` | `timestamp with time zone` | no | `now()` | Fecha de creación (columna estándar) |
| `updated_at` | `timestamp with time zone` | no | `now()` | Última modificación; la mantiene el trigger set_updated_at |
| `deleted_at` | `timestamp with time zone` | sí |  | Borrado lógico: no nulo = eliminado (columna estándar) |

**Relaciones (FK):** `reported_by_profile_id` → `profiles`, `vehicle_id` → `vehicles`

**Índices:** `vehicle_incidents_pkey`, `vehicle_incidents_reporter_idx`, `vehicle_incidents_vehicle_idx`

**RLS:** DIR/SEC: CRU (D solo DIR). PRO: C y R own (`reported_by_profile_id = auth.uid()`).

### ENT-AVA · `instructor_availability`

**Módulo** MOD-AGE · **Descripción** Disponibilidad del profesor (recurrente, extra o bloqueo).

| Columna | Tipo | Null | Default | Descripción |
|---|---|---|---|---|
| `id` | `uuid` | no | `gen_random_uuid()` | Clave primaria uuid (convención) |
| `instructor_id` | `uuid` | no |  |  |
| `kind` | `availability_kind` | no |  | recurring \| extra \| block |
| `weekday` | `smallint` | sí |  | 1=lunes..7=domingo (solo recurring) |
| `start_time` | `time without time zone` | sí |  |  |
| `end_time` | `time without time zone` | sí |  |  |
| `valid_from` | `date` | sí |  | null = desde siempre (solo recurring) |
| `valid_until` | `date` | sí |  | null = indefinido (solo recurring) |
| `starts_at` | `timestamp with time zone` | sí |  | Inicio (solo extra/block) |
| `ends_at` | `timestamp with time zone` | sí |  | Fin (solo extra/block) |
| `reason` | `text` | sí |  |  |
| `created_at` | `timestamp with time zone` | no | `now()` | Fecha de creación (columna estándar) |
| `updated_at` | `timestamp with time zone` | no | `now()` | Última modificación; la mantiene el trigger set_updated_at |
| `deleted_at` | `timestamp with time zone` | sí |  | Borrado lógico: no nulo = eliminado (columna estándar) |

**Relaciones (FK):** `instructor_id` → `instructors`

**Constraints/triggers clave:** Check `availability_fields_by_kind`: recurring exige `weekday 1..7`, `start_time < end_time`, y nada de `starts_at/ends_at`; extra/block exigen `starts_at < ends_at` y nada de los campos recurrentes.

**Índices:** `availability_instructor_kind_idx`, `availability_starts_idx`, `instructor_availability_pkey`

**RLS:** DIR/SEC: CRUD. PRO: CRUD own (también ve sus filas borradas). ALU: sin acceso directo.

### ENT-LES · `lessons`

**Módulo** MOD-AGE · **Descripción** Prácticas. Exclusion constraints impiden solapamientos scheduled.

| Columna | Tipo | Null | Default | Descripción |
|---|---|---|---|---|
| `id` | `uuid` | no | `gen_random_uuid()` | Clave primaria uuid (convención) |
| `student_id` | `uuid` | no |  |  |
| `instructor_id` | `uuid` | no |  |  |
| `vehicle_id` | `uuid` | sí |  |  |
| `pack_id` | `uuid` | sí |  | Bono contra el que se descuenta |
| `starts_at` | `timestamp with time zone` | no |  |  |
| `ends_at` | `timestamp with time zone` | no |  |  |
| `status` | `lesson_status` | no | `'scheduled'::lesson_status` |  |
| `pickup_location` | `text` | sí |  |  |
| `late_minutes` | `integer` | sí |  | Retraso del alumno |
| `booking_source` | `booking_source` | no |  | ENUM-BOOKING_SOURCE |
| `booked_by_profile_id` | `uuid` | sí |  |  |
| `cancelled_at` | `timestamp with time zone` | sí |  |  |
| `cancelled_by_profile_id` | `uuid` | sí |  |  |
| `cancellation_reason` | `text` | sí |  |  |
| `consumes_credit` | `boolean` | sí |  | Resultado de cierre calculado por trigger (regla conventions.md); no editable a mano |
| `created_at` | `timestamp with time zone` | no | `now()` | Fecha de creación (columna estándar) |
| `updated_at` | `timestamp with time zone` | no | `now()` | Última modificación; la mantiene el trigger set_updated_at |
| `deleted_at` | `timestamp with time zone` | sí |  | Borrado lógico: no nulo = eliminado (columna estándar) |

**Relaciones (FK):** `booked_by_profile_id` → `profiles`, `cancelled_by_profile_id` → `profiles`, `instructor_id` → `instructors`, `pack_id` → `lesson_packs`, `student_id` → `students`, `vehicle_id` → `vehicles`

**Constraints/triggers clave:** Constraints: `lessons_no_overlap_instructor|vehicle|student` (exclusion gist sobre `tstzrange(starts_at, ends_at, '[)')` con `status='scheduled' and deleted_at is null`), `ends_at > starts_at`. Triggers: `trg_10_guard`, `trg_20_compute` (consumes_credit y datos de cancelación), `trg_30_validate` (profesor activo y habilitado, vehículo `available`, bono del alumno), `trg_95_audit`.

**Índices:** `lessons_booked_by_idx`, `lessons_cancelled_by_idx`, `lessons_instructor_starts_idx`, `lessons_no_overlap_instructor`, `lessons_no_overlap_student`, `lessons_no_overlap_vehicle`, `lessons_pack_idx`, `lessons_pkey`, `lessons_starts_idx`, `lessons_status_idx`, `lessons_student_starts_idx`, `lessons_vehicle_idx`

**RLS:** DIR/SEC: CRU (D lógico), con triggers de integridad y cálculo de crédito. PRO: R own; U own solo `status` (scheduled->completed/no_show) y `late_minutes`, desde `starts_at` hasta 48 h tras `ends_at`. ALU: R own; NO escribe (usa `book_lesson`/`cancel_lesson`).

### ENT-WAI · `waitlist_entries`

**Módulo** MOD-WAI · **Descripción** Alumno en lista de espera.

| Columna | Tipo | Null | Default | Descripción |
|---|---|---|---|---|
| `id` | `uuid` | no | `gen_random_uuid()` | Clave primaria uuid (convención) |
| `student_id` | `uuid` | no |  |  |
| `status` | `waitlist_status` | no | `'waiting'::waitlist_status` |  |
| `preferred_instructor_id` | `uuid` | sí |  |  |
| `preferred_weekdays` | `smallint[]` | sí |  | 1..7 |
| `preferred_time_ranges` | `jsonb` | sí |  | [{start:"HH:MM",end:"HH:MM"}] |
| `earliest_date` | `date` | sí |  |  |
| `latest_date` | `date` | sí |  |  |
| `resulting_lesson_id` | `uuid` | sí |  | Práctica resultante al aceptar |
| `created_at` | `timestamp with time zone` | no | `now()` | Fecha de creación (columna estándar) |
| `updated_at` | `timestamp with time zone` | no | `now()` | Última modificación; la mantiene el trigger set_updated_at |
| `deleted_at` | `timestamp with time zone` | sí |  | Borrado lógico: no nulo = eliminado (columna estándar) |

**Relaciones (FK):** `preferred_instructor_id` → `instructors`, `resulting_lesson_id` → `lessons`, `student_id` → `students`

**Índices:** `waitlist_entries_instructor_idx`, `waitlist_entries_lesson_idx`, `waitlist_entries_pkey`, `waitlist_entries_status_idx`, `waitlist_entries_student_idx`

**RLS:** DIR/SEC: CRU. ALU: C/R/U own (solo preferencias o cancelar; guard). PRO: sin acceso.

### ENT-WOF · `waitlist_offers`

**Módulo** MOD-WAI · **Descripción** Hueco ofrecido a la lista de espera.

| Columna | Tipo | Null | Default | Descripción |
|---|---|---|---|---|
| `id` | `uuid` | no | `gen_random_uuid()` | Clave primaria uuid (convención) |
| `instructor_id` | `uuid` | no |  |  |
| `vehicle_id` | `uuid` | sí |  |  |
| `starts_at` | `timestamp with time zone` | no |  |  |
| `ends_at` | `timestamp with time zone` | no |  |  |
| `status` | `waitlist_offer_status` | no | `'open'::waitlist_offer_status` |  |
| `created_by_profile_id` | `uuid` | sí |  | null = automático |
| `expires_at` | `timestamp with time zone` | no |  | Caducidad de la oferta |
| `filled_lesson_id` | `uuid` | sí |  |  |
| `created_at` | `timestamp with time zone` | no | `now()` | Fecha de creación (columna estándar) |
| `updated_at` | `timestamp with time zone` | no | `now()` | Última modificación; la mantiene el trigger set_updated_at |
| `deleted_at` | `timestamp with time zone` | sí |  | Borrado lógico: no nulo = eliminado (columna estándar) |

**Relaciones (FK):** `created_by_profile_id` → `profiles`, `filled_lesson_id` → `lessons`, `instructor_id` → `instructors`, `vehicle_id` → `vehicles`

**Índices:** `waitlist_offers_created_by_idx`, `waitlist_offers_instructor_idx`, `waitlist_offers_lesson_idx`, `waitlist_offers_pkey`, `waitlist_offers_status_idx`, `waitlist_offers_vehicle_idx`

**RLS:** DIR/SEC: CRU. Resto: sin acceso (el alumno entra por token).

### ENT-WOR · `waitlist_offer_recipients`

**Módulo** MOD-WAI · **Descripción** Alumno avisado de una oferta; solo se guarda el hash del token.

| Columna | Tipo | Null | Default | Descripción |
|---|---|---|---|---|
| `id` | `uuid` | no | `gen_random_uuid()` | Clave primaria uuid (convención) |
| `offer_id` | `uuid` | no |  |  |
| `entry_id` | `uuid` | no |  |  |
| `token_hash` | `text` | no |  | sha256 hex del token; el token en claro nunca se guarda |
| `message_id` | `uuid` | sí |  |  |
| `status` | `waitlist_recipient_status` | no | `'notified'::waitlist_recipient_status` |  |
| `responded_at` | `timestamp with time zone` | sí |  |  |
| `created_at` | `timestamp with time zone` | no | `now()` | Fecha de creación (columna estándar) |
| `updated_at` | `timestamp with time zone` | no | `now()` | Última modificación; la mantiene el trigger set_updated_at |
| `deleted_at` | `timestamp with time zone` | sí |  | Borrado lógico: no nulo = eliminado (columna estándar) |

**Relaciones (FK):** `entry_id` → `waitlist_entries`, `message_id` → `messages`, `offer_id` → `waitlist_offers`

**Constraints/triggers clave:** Únicos: `token_hash`, `(offer_id, entry_id)`.

**Índices:** `waitlist_offer_recipients_pkey`, `waitlist_recipients_entry_idx`, `waitlist_recipients_message_idx`, `waitlist_recipients_offer_entry_key`, `waitlist_recipients_status_idx`, `waitlist_recipients_token_key`

**RLS:** DIR/SEC: R. ALU: R own (vía su entrada). Sin INSERT/UPDATE directos: solo funciones. `token_hash`: REVOKE SELECT.

### ENT-EVA · `lesson_evaluations`

**Módulo** MOD-EVA · **Descripción** Evaluación de una práctica (1 por práctica).

| Columna | Tipo | Null | Default | Descripción |
|---|---|---|---|---|
| `id` | `uuid` | no | `gen_random_uuid()` | Clave primaria uuid (convención) |
| `lesson_id` | `uuid` | no |  |  |
| `instructor_id` | `uuid` | no |  |  |
| `student_id` | `uuid` | no |  |  |
| `overall_score` | `smallint` | no |  | 1..5 |
| `comment_for_student` | `text` | sí |  | Visible al alumno |
| `internal_notes` | `text` | sí |  | Solo personal interno. Columna oculta (REVOKE SELECT); ver v_lesson_evaluations_internal |
| `ready_for_exam_proposed` | `boolean` | no | `false` |  |
| `created_at` | `timestamp with time zone` | no | `now()` | Fecha de creación (columna estándar) |
| `updated_at` | `timestamp with time zone` | no | `now()` | Última modificación; la mantiene el trigger set_updated_at |
| `deleted_at` | `timestamp with time zone` | sí |  | Borrado lógico: no nulo = eliminado (columna estándar) |

**Relaciones (FK):** `instructor_id` → `instructors`, `lesson_id` → `lessons`, `student_id` → `students`

**Constraints/triggers clave:** Trigger `trg_40_validate`: la evaluación debe coincidir con profesor/alumno de la práctica y solo evalúa prácticas `completed`.

**Índices:** `lesson_evaluations_instructor_idx`, `lesson_evaluations_lesson_id_key`, `lesson_evaluations_pkey`, `lesson_evaluations_ready_idx`, `lesson_evaluations_student_idx`

**RLS:** DIR: CRU. SEC: R. PRO: C/R/U own hasta 48 h tras la práctica (guard). ALU: R own. `internal_notes`: REVOKE SELECT; lectura por `v_lesson_evaluations_internal` (staff y profesor autor).

### ENT-EVI · `lesson_evaluation_items`

**Módulo** MOD-EVA · **Descripción** Puntuación por habilidad.

| Columna | Tipo | Null | Default | Descripción |
|---|---|---|---|---|
| `id` | `uuid` | no | `gen_random_uuid()` | Clave primaria uuid (convención) |
| `evaluation_id` | `uuid` | no |  |  |
| `skill` | `skill` | no |  |  |
| `score` | `smallint` | no |  | 1..5 |
| `created_at` | `timestamp with time zone` | no | `now()` | Fecha de creación (columna estándar) |
| `updated_at` | `timestamp with time zone` | no | `now()` | Última modificación; la mantiene el trigger set_updated_at |
| `deleted_at` | `timestamp with time zone` | sí |  | Borrado lógico: no nulo = eliminado (columna estándar) |

**Relaciones (FK):** `evaluation_id` → `lesson_evaluations`

**Constraints/triggers clave:** Único parcial `(evaluation_id, skill) where deleted_at is null` (permite borrado lógico).

**Índices:** `lesson_evaluation_items_pkey`, `lesson_evaluation_items_skill_key`

**RLS:** Hereda la visibilidad de su evaluación. DIR: CRU. PRO: C/R/U own (48 h). ALU: R own. SEC: R.

### ENT-PCK · `lesson_packs`

**Módulo** MOD-PAY · **Descripción** Bono de clases. Créditos restantes: vista v_pack_usage.

| Columna | Tipo | Null | Default | Descripción |
|---|---|---|---|---|
| `id` | `uuid` | no | `gen_random_uuid()` | Clave primaria uuid (convención) |
| `student_id` | `uuid` | no |  |  |
| `price_item_id` | `uuid` | sí |  |  |
| `charge_id` | `uuid` | sí |  | Cargo asociado |
| `name` | `text` | no |  |  |
| `lessons_total` | `integer` | no |  | Prácticas del bono |
| `purchased_at` | `date` | no |  |  |
| `expires_at` | `date` | sí |  |  |
| `created_at` | `timestamp with time zone` | no | `now()` | Fecha de creación (columna estándar) |
| `updated_at` | `timestamp with time zone` | no | `now()` | Última modificación; la mantiene el trigger set_updated_at |
| `deleted_at` | `timestamp with time zone` | sí |  | Borrado lógico: no nulo = eliminado (columna estándar) |

**Relaciones (FK):** `charge_id` → `charges`, `price_item_id` → `price_items`, `student_id` → `students`

**Índices:** `lesson_packs_charge_idx`, `lesson_packs_pkey`, `lesson_packs_price_item_idx`, `lesson_packs_student_idx`

**RLS:** DIR/SEC: CRU. PRO: R rel. ALU: R own.

### ENT-CHG · `charges`

**Módulo** MOD-PAY · **Descripción** Importes que debe el alumno. Estado: vista v_charge_status.

| Columna | Tipo | Null | Default | Descripción |
|---|---|---|---|---|
| `id` | `uuid` | no | `gen_random_uuid()` | Clave primaria uuid (convención) |
| `student_id` | `uuid` | no |  |  |
| `price_item_id` | `uuid` | sí |  |  |
| `concept` | `charge_concept` | no |  | ENUM-CHARGE_CONCEPT |
| `description` | `text` | sí |  |  |
| `amount_cents` | `integer` | no |  | Importe > 0 en céntimos |
| `due_date` | `date` | no |  |  |
| `created_at` | `timestamp with time zone` | no | `now()` | Fecha de creación (columna estándar) |
| `updated_at` | `timestamp with time zone` | no | `now()` | Última modificación; la mantiene el trigger set_updated_at |
| `deleted_at` | `timestamp with time zone` | sí |  | Borrado lógico: no nulo = eliminado (columna estándar) |

**Relaciones (FK):** `price_item_id` → `price_items`, `student_id` → `students`

**Índices:** `charges_due_idx`, `charges_pkey`, `charges_price_item_idx`, `charges_student_idx`

**RLS:** DIR/SEC: CRU. ALU: R own. PRO: sin acceso.

### ENT-PAY · `payments`

**Módulo** MOD-PAY · **Descripción** Pagos recibidos (devolución = method refund, importe negativo).

| Columna | Tipo | Null | Default | Descripción |
|---|---|---|---|---|
| `id` | `uuid` | no | `gen_random_uuid()` | Clave primaria uuid (convención) |
| `student_id` | `uuid` | no |  |  |
| `charge_id` | `uuid` | sí |  |  |
| `amount_cents` | `integer` | no |  | >0; refund <0 |
| `method` | `payment_method` | no |  |  |
| `paid_at` | `timestamp with time zone` | no |  |  |
| `receipt_number` | `text` | sí |  | Correlativo R-000001; lo asigna un trigger |
| `registered_by_profile_id` | `uuid` | no |  |  |
| `external_ref` | `text` | sí |  | Id de pasarela |
| `created_at` | `timestamp with time zone` | no | `now()` | Fecha de creación (columna estándar) |
| `updated_at` | `timestamp with time zone` | no | `now()` | Última modificación; la mantiene el trigger set_updated_at |
| `deleted_at` | `timestamp with time zone` | sí |  | Borrado lógico: no nulo = eliminado (columna estándar) |

**Relaciones (FK):** `charge_id` → `charges`, `registered_by_profile_id` → `profiles`, `student_id` → `students`

**Constraints/triggers clave:** Constraints: `amount_cents > 0` salvo `refund` (< 0). Triggers: `trg_10_guard`, `trg_15_receipt` (R-000001 correlativo con advisory lock), `trg_95_audit`.

**Índices:** `payments_charge_idx`, `payments_paid_at_idx`, `payments_pkey`, `payments_receipt_number_key`, `payments_registered_by_idx`, `payments_student_idx`

**RLS:** DIR: CRU. SEC: C y U/D solo el mismo día local (por `created_at`). ALU: R own. PRO: sin acceso. `receipt_number` y `registered_by_profile_id` los fija el sistema.

### ENT-DOC · `documents`

**Módulo** MOD-DOC · **Descripción** Documentos del alumno (archivo en Storage).

| Columna | Tipo | Null | Default | Descripción |
|---|---|---|---|---|
| `id` | `uuid` | no | `gen_random_uuid()` | Clave primaria uuid (convención) |
| `student_id` | `uuid` | no |  |  |
| `doc_type` | `document_type` | no |  |  |
| `status` | `document_status` | no | `'missing'::document_status` |  |
| `file_path` | `text` | sí |  | {student_id}/{document_id} en bucket privado |
| `expires_at` | `date` | sí |  |  |
| `uploaded_by_profile_id` | `uuid` | sí |  |  |
| `reviewed_by_profile_id` | `uuid` | sí |  |  |
| `reviewed_at` | `timestamp with time zone` | sí |  |  |
| `rejection_reason` | `text` | sí |  | Obligatorio al rechazar |
| `created_at` | `timestamp with time zone` | no | `now()` | Fecha de creación (columna estándar) |
| `updated_at` | `timestamp with time zone` | no | `now()` | Última modificación; la mantiene el trigger set_updated_at |
| `deleted_at` | `timestamp with time zone` | sí |  | Borrado lógico: no nulo = eliminado (columna estándar) |

**Relaciones (FK):** `reviewed_by_profile_id` → `profiles`, `student_id` → `students`, `uploaded_by_profile_id` → `profiles`

**Constraints/triggers clave:** Check `file_path = student_id || '/' || id` (conventions #12 sin school_id).

**Índices:** `documents_expires_idx`, `documents_pkey`, `documents_reviewed_by_idx`, `documents_status_idx`, `documents_student_idx`, `documents_uploaded_by_idx`

**RLS:** DIR/SEC: CRU. ALU: C/R own; U own solo si `missing`/`rejected` y solo para subir (`uploaded` + `file_path`). PRO: sin acceso.

### ENT-THA · `theory_access`

**Módulo** MOD-THE · **Descripción** Vínculo con la plataforma externa de teoría (nunca contraseñas).

| Columna | Tipo | Null | Default | Descripción |
|---|---|---|---|---|
| `id` | `uuid` | no | `gen_random_uuid()` | Clave primaria uuid (convención) |
| `student_id` | `uuid` | no |  |  |
| `external_user_ref` | `text` | sí |  | Usuario en plataforma externa; NUNCA contraseña |
| `access_url` | `text` | sí |  | Enlace directo; por defecto school_settings.theory_platform_url |
| `status` | `theory_access_status` | no | `'pending'::theory_access_status` |  |
| `activated_at` | `timestamp with time zone` | sí |  |  |
| `created_at` | `timestamp with time zone` | no | `now()` | Fecha de creación (columna estándar) |
| `updated_at` | `timestamp with time zone` | no | `now()` | Última modificación; la mantiene el trigger set_updated_at |
| `deleted_at` | `timestamp with time zone` | sí |  | Borrado lógico: no nulo = eliminado (columna estándar) |

**Relaciones (FK):** `student_id` → `students`

**Índices:** `theory_access_pkey`, `theory_access_student_id_key`

**RLS:** DIR/SEC: CRU (D solo DIR). PRO: R rel. ALU: R own.

### ENT-THR · `theory_results`

**Módulo** MOD-THE · **Descripción** Resultados de tests teóricos.

| Columna | Tipo | Null | Default | Descripción |
|---|---|---|---|---|
| `id` | `uuid` | no | `gen_random_uuid()` | Clave primaria uuid (convención) |
| `student_id` | `uuid` | no |  |  |
| `taken_at` | `timestamp with time zone` | no |  |  |
| `score` | `integer` | no |  | Aciertos |
| `total` | `integer` | no |  | Preguntas |
| `passed` | `boolean` | no |  |  |
| `source` | `theory_source` | no |  |  |
| `registered_by_profile_id` | `uuid` | sí |  |  |
| `created_at` | `timestamp with time zone` | no | `now()` | Fecha de creación (columna estándar) |
| `updated_at` | `timestamp with time zone` | no | `now()` | Última modificación; la mantiene el trigger set_updated_at |
| `deleted_at` | `timestamp with time zone` | sí |  | Borrado lógico: no nulo = eliminado (columna estándar) |

**Relaciones (FK):** `registered_by_profile_id` → `profiles`, `student_id` → `students`

**Índices:** `theory_results_pkey`, `theory_results_registered_by_idx`, `theory_results_student_idx`

**RLS:** DIR/SEC: CRU (D solo DIR). PRO: R rel. ALU: R own.

### ENT-EXA · `exams`

**Módulo** MOD-EXA · **Descripción** Exámenes oficiales (P2, solo gestión interna).

| Columna | Tipo | Null | Default | Descripción |
|---|---|---|---|---|
| `id` | `uuid` | no | `gen_random_uuid()` | Clave primaria uuid (convención) |
| `student_id` | `uuid` | no |  |  |
| `exam_type` | `exam_type` | no |  |  |
| `scheduled_at` | `timestamp with time zone` | sí |  |  |
| `location` | `text` | sí |  |  |
| `result` | `exam_result` | no | `'pending'::exam_result` | ENUM-EXAM_RESULT |
| `notes` | `text` | sí |  |  |
| `created_at` | `timestamp with time zone` | no | `now()` | Fecha de creación (columna estándar) |
| `updated_at` | `timestamp with time zone` | no | `now()` | Última modificación; la mantiene el trigger set_updated_at |
| `deleted_at` | `timestamp with time zone` | sí |  | Borrado lógico: no nulo = eliminado (columna estándar) |

**Relaciones (FK):** `student_id` → `students`

**Índices:** `exams_pkey`, `exams_scheduled_idx`, `exams_student_idx`

**RLS:** DIR/SEC: CRU. PRO: R rel. ALU: sin acceso (decisión de producto).

### ENT-MSG · `messages`

**Módulo** MOD-COM · **Descripción** Registro de mensajes enviados/recibidos.

| Columna | Tipo | Null | Default | Descripción |
|---|---|---|---|---|
| `id` | `uuid` | no | `gen_random_uuid()` | Clave primaria uuid (convención) |
| `channel` | `channel` | no |  |  |
| `direction` | `message_direction` | no |  |  |
| `recipient_student_id` | `uuid` | sí |  |  |
| `recipient_instructor_id` | `uuid` | sí |  |  |
| `recipient_lead_id` | `uuid` | sí |  |  |
| `recipient_profile_id` | `uuid` | sí |  |  |
| `template_id` | `uuid` | sí |  |  |
| `trigger` | `message_trigger` | no |  | ENUM-MESSAGE_TRIGGER |
| `body` | `text` | no |  |  |
| `status` | `message_status` | no | `'queued'::message_status` |  |
| `related_entity` | `entity_ref` | sí |  | ENUM-ENTITY_REF |
| `related_id` | `uuid` | sí |  |  |
| `sent_by_profile_id` | `uuid` | sí |  | null = automático/IA |
| `provider_message_id` | `text` | sí |  |  |
| `sent_at` | `timestamp with time zone` | sí |  |  |
| `created_at` | `timestamp with time zone` | no | `now()` | Fecha de creación (columna estándar) |
| `updated_at` | `timestamp with time zone` | no | `now()` | Última modificación; la mantiene el trigger set_updated_at |
| `deleted_at` | `timestamp with time zone` | sí |  | Borrado lógico: no nulo = eliminado (columna estándar) |

**Relaciones (FK):** `recipient_instructor_id` → `instructors`, `recipient_lead_id` → `leads`, `recipient_profile_id` → `profiles`, `recipient_student_id` → `students`, `sent_by_profile_id` → `profiles`, `template_id` → `message_templates`

**Índices:** `messages_instructor_idx`, `messages_lead_idx`, `messages_pkey`, `messages_profile_idx`, `messages_related_idx`, `messages_sent_by_idx`, `messages_status_idx`, `messages_student_idx`, `messages_template_idx`

**RLS:** DIR/SEC: R y C. PRO: R/C own (`channel = internal`). ALU: R own. Sin UPDATE para usuarios (estado lo actualiza service_role).

### ENT-AUD · `audit_log`

**Módulo** MOD-CFG · **Descripción** Registro de auditoría. Solo inserción.

| Columna | Tipo | Null | Default | Descripción |
|---|---|---|---|---|
| `id` | `uuid` | no | `gen_random_uuid()` | Clave primaria uuid (convención) |
| `actor_profile_id` | `uuid` | sí |  | null = sistema/IA; sin FK |
| `actor_kind` | `actor_kind` | no |  | ENUM-ACTOR_KIND |
| `action` | `text` | no |  | p.ej. lesson.cancel, payment.create |
| `entity` | `entity_ref` | no |  | ENUM-ENTITY_REF |
| `entity_id` | `uuid` | no |  |  |
| `before` | `jsonb` | sí |  | Estado anterior (solo campos relevantes) |
| `after` | `jsonb` | sí |  | Estado posterior |
| `created_at` | `timestamp with time zone` | no | `now()` | Fecha de creación (columna estándar) |
| `updated_at` | `timestamp with time zone` | no | `now()` | Última modificación; la mantiene el trigger set_updated_at |
| `deleted_at` | `timestamp with time zone` | sí |  | Borrado lógico: no nulo = eliminado (columna estándar) |

**Constraints/triggers clave:** Triggers `trg_00_audit_immutable` y `trg_01_audit_no_truncate`.

**Índices:** `audit_log_action_idx`, `audit_log_actor_idx`, `audit_log_created_idx`, `audit_log_entity_idx`, `audit_log_pkey`

**RLS:** DIR: R. Nadie escribe desde la API; solo triggers SECURITY DEFINER insertan. UPDATE/DELETE/TRUNCATE bloqueados por trigger incluso para el propietario.

## 6. Vistas

| Vista | Tipo | Qué devuelve | Quién la ve |
|---|---|---|---|
| `v_student_balance` | `security_invoker` | por alumno: `charged_cents`, `paid_cents`, `balance_cents` (deuda = Σcharges − Σpayments, pagos incluyen devoluciones negativas; excluye borrados) | staff y el propio alumno; el profesor no ve filas |
| `v_pack_usage` | `security_invoker` | por bono: `lessons_used` (prácticas con `consumes_credit = true`), `lessons_remaining = total − used`, `lessons_scheduled`, `lessons_unbooked`, fechas | staff, alumno own, profesor rel (los contadores usan `pack_consumed()/pack_scheduled()` SECURITY DEFINER para que el profesor vea el total real) |
| `v_charge_status` | `security_invoker` | por cargo: `paid_cents`, `pending_cents`, `status` (`charge_status`). Precedencia: `paid` > `overdue` (`due_date` < hoy local con pendiente) > `partially_paid` > `pending` | staff, alumno own |
| `v_student_progress` | `security_invoker` | por alumno y habilidad: `evaluations_count`, `avg_score`, `last_score`, `last_evaluated_at`, `avg_score_last3` | según RLS de evaluaciones (staff, alumno own, profesor: sus evaluaciones) |
| `v_school_public` | propietario | campos públicos de ENT-SCH | cualquier usuario activo |
| `v_school_settings_public` | propietario | reglas visibles de ENT-SET (duración, plazos, ventana, autoreserva, horario, plataforma de teoría) | cualquier usuario activo |
| `v_instructors_public` | propietario | `id, first_name, last_name` de profesores activos | cualquier usuario activo |
| `v_vehicles_public` | propietario | `id, brand, model, transmission` | cualquier usuario activo |
| `v_students_full` | propietario | `students.*` incluida `notes` | solo staff |
| `v_lesson_evaluations_internal` | propietario | `lesson_evaluations.*` incluida `internal_notes` | staff y profesor autor |

Las vistas "propietario" no son `security_invoker`: se ejecutan con los privilegios del propietario (que ignora RLS) y filtran a mano con los helpers (`current_app_role()`, `is_staff()`…). Supabase Advisor las marcará como "security definer view"; es intencionado. `v_students_full` y `v_lesson_evaluations_internal` fijan su lista de columnas al crearse: al añadir columnas a esas tablas hay que recrear la vista en la misma migración.

## 7. Funciones

### 7.1 Helpers de identidad (`20261128120300_rls_helpers.sql`)
Todas SECURITY DEFINER, STABLE, `set search_path = ''`, EXECUTE solo `authenticated` y `service_role`. Un usuario con `profiles.is_active = false` o `deleted_at` no nulo es tratado como sin sesión (devuelven `null`/`false`).

| Función | Devuelve |
|---|---|
| `current_app_role()` | `app_role` del usuario activo (`auth.uid()`) o null |
| `is_staff()`, `is_director()`, `is_secretaria()` | booleanos |
| `current_student_id()` | `students.id` si el rol es alumno |
| `current_instructor_id()` | `instructors.id` si el rol es profesor |
| `instructor_has_student(uuid)` | alcance `rel`: el profesor tiene/tuvo prácticas con ese alumno |
| `school_timezone()`, `school_local_date()`, `same_school_day(ts)` | zona/fecha local de la autoescuela (singleton) |
| `is_service_caller()` | llamada del backend (sin JWT de usuario y `role=service_role` o conexión propietaria) |
| `current_actor_kind()` | `system` (sin usuario), `ai_agent` (claim JWT `actor_kind=ai_agent`) o `user` |

### 7.2 API de negocio (`20261128120600_functions.sql`)
Todas SECURITY DEFINER con `search_path = ''`; `REVOKE ... FROM public, anon, authenticated` y GRANT explícito. Errores con `errcode` `CL4xx` y `HINT` = clave máquina (la UI/agente IA deben usar el HINT, no el texto).

| Código | Significado |
|---|---|
| `CL401` | no autenticado / usuario inactivo |
| `CL403` | rol sin permiso o columna no editable |
| `CL404` | no encontrado (también para filas ajenas: no se filtra existencia) |
| `CL409` | conflicto de solapamiento / hueco ocupado |
| `CL410` | token/oferta ya usada, cerrada o no válida |
| `CL422` | regla de negocio incumplida |

**`book_lesson(p_student_id, p_instructor_id, p_starts_at, p_ends_at=null, p_vehicle_id=null, p_pack_id=null, p_pickup_location=null) → uuid`** · GRANT `authenticated`.
Quién: alumno (`p_student_id` null; el agente IA con el JWT del alumno + claim `actor_kind=ai_agent`), secretaría, director.
Validaciones (HINT): `not_authenticated`, `forbidden`, `student_required`, `not_found`, `settings_missing`, alumno: `self_booking_disabled`, `student_not_active` (solo `active`/`ready_for_exam`), `booking_window_exceeded`, `max_active_bookings`, `outside_availability` (recurrente/extra menos bloqueos); todos: `booking_in_past`, `invalid_interval`, `instructor_inactive`, `instructor_license_mismatch`, `outside_business_hours`, `instructor_overlap`/`student_overlap`/`vehicle_overlap` (409), `vehicle_unavailable`, `pack_invalid`/`pack_expired`/`pack_exhausted`, `slot_taken` (carrera: exclusion constraint). La duración del alumno es siempre `default_lesson_minutes`; staff puede indicar `p_ends_at` y no se le exige disponibilidad del profesor. Si no se indica vehículo se usa el habitual del profesor si está disponible y libre. Si no se indica bono se vincula el más antiguo vigente con créditos libres. **No consume créditos.** `booking_source`: `alumno_portal` / `ai_agent` / `secretaria` / `director`.

**`cancel_lesson(p_lesson_id, p_reason=null, p_by_student=false) → jsonb {lesson_id,status,consumes_credit}`** · `authenticated`. Alumno (solo la suya y no empezada → `cancelled_by_student`) o staff (`cancelled_by_school`, o `cancelled_by_student` con `p_by_student=true`). Errores: `forbidden`, `not_found`, `lesson_not_scheduled`, `lesson_started`. El trigger `lessons_compute` aplica la regla de crédito.
**`cancellation_preview(p_lesson_id) → jsonb {is_late, would_consume_credit, notice_hours}`** para avisar al alumno antes de confirmar.

**`close_lesson(p_lesson_id, p_status, p_late_minutes=null) → jsonb`** · `authenticated`. Profesor (la suya, `scheduled`, desde `starts_at` hasta `ends_at + 48 h`) o staff (cualquier momento tras `starts_at`; puede corregir `completed`↔`no_show`). `p_status` solo `completed`/`no_show`. Errores: `invalid_status`, `invalid_late_minutes`, `lesson_not_started`, `close_window_expired`, `lesson_not_scheduled`.
Regla de crédito (`lesson_consumes_credit`, conventions.md): `completed` → true; `no_show` → `no_show_consumes_credit`; `cancelled_by_student` → tardía (`starts_at − cancelled_at < cancellation_notice_hours`) y `late_cancellation_consumes_credit`; `cancelled_by_school` → false; `scheduled` → null.

**`create_waitlist_offer_recipient(p_offer_id, p_entry_id) → table(recipient_id, token)`** · `authenticated` (solo staff) y `service_role`. Genera un token aleatorio de 32 bytes (hex, 64 caracteres) con `gen_random_bytes`, guarda solo `sha256` en `token_hash` y devuelve el token en claro UNA vez. Pasa la entrada a `offered`. Errores: `offer_closed`, `entry_not_waiting`, `instructor_license_mismatch`, `recipient_exists`, `previous_recipient_pending` (modo `priority_order`: uno a uno).
**`get_waitlist_offer_by_token(p_token) → jsonb`** · `anon`. Hueco ofrecido, estado y `available`; sin datos personales. `token_invalid` si no existe.
**`accept_waitlist_offer(p_token) → jsonb {result,...}`** · `anon`. Bloquea oferta y destinatario (serializa); `result`: `accepted` (crea práctica `booking_source=waitlist`, oferta `filled`, entrada `booked`, el resto `too_late` y sus entradas vuelven a `waiting`), `too_late`, `expired` (caduca oferta/destinatarios), `cancelled`. Excepciones: `token_invalid` (CL404), `token_used` (CL410, ya aceptado/rechazado), `max_active_bookings`, `student_overlap`, `slot_taken`. No consume crédito.
**`decline_waitlist_offer(p_token)`** · `anon`. **`expire_waitlist_offers() → int`** · solo `service_role` (cron/n8n).

### 7.3 Triggers de negocio
| Trigger | Tabla | Qué hace |
|---|---|---|
| `trg_10_guard` | varias | restricciones por rol (ver §9) |
| `trg_11_guard_deleted` | varias | soft delete solo director (o nadie en singletons) |
| `trg_15_receipt` | payments | `receipt_number` correlativo `R-000001` (advisory lock) |
| `trg_20_compute` | lessons | `consumes_credit`, `cancelled_at`, `cancelled_by_profile_id` al cambiar `status` |
| `trg_30_validate` | lessons | profesor activo y habilitado, vehículo `available`, bono del alumno (cualquier escritor, también staff directo) |
| `trg_40_validate` | lesson_evaluations | coherencia evaluación↔práctica, práctica `completed` |
| `trg_50_student_created` | students | 5 documentos obligatorios `missing` + `theory_access pending` (evento `student.created`) |
| `trg_50_school_created` | schools | crea `school_settings` por defecto |
| `trg_95_audit` | lessons, payments, charges, profiles, school_settings, price_items, students (status), documents (status) | inserta en `audit_log` |

## 8. Estrategia RLS

- **RLS activado en las 26 tablas.** `anon` no tiene ningún privilegio sobre tablas ni vistas; solo EXECUTE sobre las 3 funciones por token. `authenticated` **no tiene DELETE** en ninguna tabla (borrado lógico vía UPDATE de `deleted_at`).
- Privilegios por defecto de `anon/authenticated` en `public` revocados (`alter default privileges`), y `revoke all ... from public, anon, authenticated` explícito en cada función: la regla para nuevas migraciones es **REVOKE explícito + GRANT explícito**.
- Políticas por operación y rol, con `(select public.helper())` para que Postgres cachee el helper (initPlan). Resumen por tabla en §5.
- **Borrado lógico y visibilidad**: staff ve también filas con `deleted_at` (papelera); profesor/alumno no (salvo disponibilidad propia del profesor). Motivo: un `UPDATE ... RETURNING` de soft delete exige que la fila nueva pase la política SELECT.
- **Columnas ocultas**: `students.notes`, `lesson_evaluations.internal_notes`, `waitlist_offer_recipients.token_hash` tienen `REVOKE SELECT` y grants por columna. Consecuencia: `select *` falla sobre esas tablas; el cliente debe listar columnas. Staff lee `v_students_full`; staff y profesor autor leen `v_lesson_evaluations_internal`.
- **Campos públicos** (`pub`): vistas `v_school_public`, `v_school_settings_public`, `v_instructors_public`, `v_vehicles_public`.
- **Restricciones por columna** mediante triggers *guard* BEFORE (§9), porque RLS no puede comparar OLD/NEW.
- Las políticas del alumno sobre `waitlist_offer_recipients` y de `lesson_evaluation_items` usan subconsultas que heredan la RLS de la tabla padre.

### Aislamiento
No hay aislamiento entre autoescuelas dentro de una BD (cada una tiene la suya). Los tests (`10_access.sql`) verifican el aislamiento que sí existe: **alumno↔alumno**, **profesor↔profesor** (alcance `rel`), **entre roles**, usuario inactivo/borrado sin acceso y `anon` sin acceso salvo las funciones por token.

## 9. Triggers *guard* (BEFORE) — restricciones por columna

Solo restringen a **usuarios finales** (`current_user in ('authenticated','anon')`, función `is_end_user()`). Dentro de una función SECURITY DEFINER (o con `service_role`/propietario) `current_user` es otro, así que `book_lesson`, `close_lesson`, el seed o n8n no quedan limitados. Los guards corren antes que el WITH CHECK de RLS: un rol sin política puede recibir `CL403` o `42501` según el caso.

| Guard | Regla |
|---|---|
| `guard_profiles` | nadie cambia su propio rol (director incluido) ni se autodesactiva; secretaría solo crea `alumno`/`profesor`; no-director solo edita `full_name`, `phone` |
| `guard_students` | alumno solo edita contacto + `whatsapp_opt_in` |
| `guard_instructors` | profesor solo `phone`, `color` |
| `guard_message_templates` | secretaría solo `body` |
| `guard_lessons` | INSERT staff: `scheduled`, `booking_source` = su rol, sin cierre; `consumes_credit` y `booking_source` no editables; profesor: solo `status` (scheduled→completed/no_show, tras `starts_at`) y `late_minutes`, hasta `ends_at + 48 h` |
| `guard_waitlist_entries` | alumno: nace `waiting`; solo preferencias o cancelar |
| `guard_documents` | alumno solo sube (`uploaded` + `file_path`), fija `uploaded_by`; staff: aprobar/rechazar fija `reviewed_by/at`, rechazar exige motivo |
| `guard_payments` | `registered_by_profile_id` = usuario; `receipt_number` no editable; `student_id` solo director |
| `guard_lesson_evaluations` / `_items` | profesor: hasta 48 h tras la práctica; ids inmutables |
| `guard_deleted_at` | soft delete: solo director (instructors, vehicles, vehicle_incidents, theory_*, lesson_evaluations, message_templates, profiles, price_items); nadie en schools/school_settings |
| `audit_log_immutable` | UPDATE/DELETE/TRUNCATE siempre bloqueados, incluso para el propietario |

## 10. Auditoría (ENT-AUD)

Trigger genérico `audit_row_change` (SECURITY DEFINER) en: `lessons` (`lesson.create/cancel/close/status_change/update/delete`), `payments` (`payment.create/update/delete`), `charges`, `profiles` (`user.create`, `user.role_change`, `user.activation_change`), `school_settings` (`settings.create/update`), `price_items`, `students` (solo `student.status_change`/delete), `documents` (solo `document.status_change`). Guarda en `before`/`after` solo campos relevantes (sin teléfono, nombre, notas ni `file_path`), y no registra cambios sin efecto en esos campos. `actor_kind`: `system` si no hay usuario, `ai_agent` si el JWT lleva el claim `actor_kind=ai_agent`, `user` en otro caso; `actor_profile_id` = `auth.uid()`. El director lee; nadie escribe desde la API.

Hueco conocido: conventions pide registrar "borrados" y "motivo" en correcciones de pagos; no hay columna de motivo en `payments` (ver Pendiente de añadir a core/).

## 11. Decisiones de diseño y porqué

1. **Una BD por autoescuela** (decisión de producto): aislamiento físico; esquema más simple y rápido; sin `school_id`. Contrapartida: operar N instancias con migraciones idénticas.
2. **Enums Postgres en vez de `text + check`**: valores exactos, tipado en funciones y vistas, orden estable. Añadir un valor = `alter type ... add value` en una migración nueva (no se puede borrar un valor; se deprecia).
3. **Borrado lógico**: `deleted_at` en todas las tablas, sin DELETE para `authenticated`. Los únicos parciales (`where deleted_at is null`) permiten reutilizar códigos/DNI/matrículas. Excepciones de unicidad total: `payments.receipt_number`, `theory_access.student_id`, `lesson_evaluations.lesson_id` (como en core).
4. **Guards en triggers** en lugar de políticas por columna: RLS no ve OLD/NEW; los triggers comparan jsonb (`(old - allowed) is distinct from (new - allowed)`).
5. **Guards solo para usuarios finales** (`current_user`) en vez de GUCs de bypass: un usuario no puede falsificar `current_user`; las funciones de negocio quedan exentas sin flags manipulables.
6. **`consumes_credit` lo calcula un trigger** (no solo `close_lesson`): así el cierre directo del profesor, el de secretaría y las funciones aplican siempre la misma regla; ningún usuario puede editarlo.
7. **Reservar no toca créditos**: `v_pack_usage` cuenta solo `consumes_credit = true`; el vínculo `pack_id` se fija al reservar para que el cierre sepa de qué bono descontar.
8. **Tokens**: 32 bytes aleatorios, solo `sha256` en BD, un solo uso, caducidad = `waitlist_offers.expires_at`, `FOR UPDATE` para serializar el first-come.
9. **Exclusion constraints** (`btree_gist`) como garantía final de no solapamiento; las funciones comprueban antes para dar mensajes claros.
10. **Vistas "propietario" para campos ocultos/públicos** en lugar de duplicar tablas (prohibido por conventions #1).
11. **Soft delete visible para staff**: ver §8.
12. **Orden de migraciones**: helpers antes de vistas. Una migración por capa; **nunca editar una migración ya aplicada** (esto es v1 sin desplegar: las correcciones previas al primer despliegue se han hecho en el propio archivo).

## 12. Cómo ejecutar los tests

```bash
scripts/db-test.sh                       # Postgres 16 efímero (socket unix, dir temporal), stub de Supabase + migraciones + seed + tests
scripts/db-test.sh --keep                # no borra el directorio temporal
scripts/db-test.sh --url postgresql://postgres:postgres@127.0.0.1:54322/postgres   # Supabase local real (sin stub)
scripts/db-test.sh --url ... --apply     # además aplica migraciones+seed (BD vacía)
```
Requisitos: binarios en `/usr/lib/postgresql/16/bin` (o `PG_BIN=`). Como root usa `runuser -u postgres`. Salida: solo fallos y totales; código de salida ≠ 0 si hay fallos o errores SQL. Cada test se ejecuta en `begin; ... rollback;` (no deja datos), emite `NOTICE CLUTCH_TEST|PASS/FAIL|...` y los helpers viven en el schema temporal `test_support` (se elimina al terminar). Tests: `10_access` (aislamiento por rol/alumno/profesor, anon, guards, constraints, estructura), `20_lessons` (book/cancel/close, regla de crédito, evaluaciones), `30_waitlist` (token, un solo uso, caducidad, too_late), `40_views_audit` (vistas, auditoría, student.created, documentos).
Con Supabase real: `supabase db reset` aplica migraciones y `seed.sql`; el seed crea usuarios en `auth.users` pero no en `auth.identities` (para login real crear usuarios por la API de Auth).

## 13. Cómo crear una nueva migración

1. Actualiza primero `core/` (entities/enums/permissions/conventions) en el mismo PR.
2. `supabase migration new nombre` (formato `YYYYMMDDHHMMSS_nombre.sql`, posterior a la última). Una migración por cambio.
3. **Nunca edites una migración ya aplicada** en alguna instancia; añade otra.
4. Toda tabla nueva: columnas estándar, triggers `trg_00_immutable_id` y `trg_90_updated_at`, `ENABLE ROW LEVEL SECURITY`, grants mínimos, políticas, índices en FKs, `COMMENT ON TABLE` con el ID ENT-*, y añadirla al test de estructura (`26 tablas`).
5. Toda función SECURITY DEFINER: `set search_path = ''`, nombres cualificados, `REVOKE ... FROM public, anon, authenticated` + GRANT explícito. Errores con `clutch_error`.
6. Si añades columnas a `students` o `lesson_evaluations`, recrea `v_students_full` / `v_lesson_evaluations_internal` y revisa los grants por columna.
7. Actualiza este README y ejecuta `scripts/db-test.sh`.

## 14. Pendiente de añadir a core/

Cambios derivados de la decisión "una BD por autoescuela" (los hace el responsable de `core/`): quitar `school_id` de conventions/entities, `ENT-SCH`/`ENT-SET` singleton, uniques globales, ruta Storage `{student_id}/{document_id}`, políticas sin `school_id`.

Huecos detectados al implementar (no se han añadido como columnas):
1. **`business_hours` (jsonb)**: formato no definido. Implementado `{"1":{"open":"09:00","close":"20:00"},...}` (clave = día ISO 1..7; día ausente = cerrado; null/`{}` = sin restricción). Proponer documentarlo en `core/entities.md`.
2. **Definición de campos `pub`** (ENT-SCH, ENT-SET, ENT-INS, ENT-VEH): implementada en las vistas `v_*_public`; fijarla en core.
3. **Motivo de correcciones/anulaciones de pagos** (DIR-003 "siempre con motivo"): falta columna (p. ej. `payments.void_reason`) o campo `reason` en `audit_log`.
4. **Formato de `receipt_number`**: implementado `R-000001` global; core solo dice "correlativo".
5. **Caducidad por destinatario en `priority_order`**: `waitlist_offer_recipients` no tiene `expires_at`; hoy caduca con la oferta y el avance al siguiente es manual (`decline`/staff).
6. **Función de huecos reservables** (ALU-002 "huecos calculados por backend"): no implementada en este lote; hace falta una función `get_bookable_slots(...)`.
7. **Tareas/alertas** (profesor bloquea con prácticas `scheduled`; propuestas "listo para examen"): sin entidad en core; hoy se derivan por consulta.
8. **Unicidad de `documents (student_id, doc_type)`** para tipos obligatorios: no definida en core; no impuesta.
9. **Política de Storage** del bucket privado: no incluida (no existe `storage` en el stub); ruta `{student_id}/{document_id}`; falta definir políticas por rol.
10. **Destinatario en `messages`**: al menos un destinatario no se exige (mensajes `inbound` sin destinatario claro).

## 15. Preguntas abiertas

1. **ENT-EVA/EVI para profesor**: `permissions.md` dice `C/R/U own`, pero PRO-006 pide ver evaluaciones de otros profesores del alumno (`R rel`). Implementado `own` (core manda); cambiar a `rel` es solo una política de lectura. ¿Cuál es la intención?
2. **Secretaría y alumnos de baja/`licensed`** en `book_lesson`: hoy staff solo bloquea `dropped`; el alumno exige `active`/`ready_for_exam`. ¿Correcto?
3. **Ventana de 48 h**: se mide desde `ends_at` (cierre y evaluación). PRO-004 dice "desde `starts_at` hasta 48 h después". ¿Desde inicio o fin?
4. **Alumno cancelando práctica ya empezada**: bloqueado (`lesson_started`). ¿Debe poder cancelar hasta el inicio exacto solo?
5. **Staff y disponibilidad**: secretaría/director pueden reservar fuera de la disponibilidad del profesor (sí se validan solapes, permiso, vehículo y horario del centro). ¿Se prefiere exigirla también?
6. **Lectura de filas borradas por staff**: elegido por la limitación de `RETURNING`; alternativa: función `soft_delete(...)` y ocultarlas.
7. **Creación de usuarios**: `profiles.id` referencia `auth.users`; el alta real de usuarios (invitación) la hace el backend con la API de Auth (service_role) y después se inserta el perfil; no se ha implementado una función de invitación.
8. **Agente IA**: se identifica por el claim JWT `actor_kind=ai_agent` emitido por el backend con el JWT del alumno. Hay que garantizar que solo el backend pueda emitir ese claim.
