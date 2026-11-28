# core/entities.md — Registro de entidades (fuente única de verdad)

Todas las tablas incluyen además las columnas estándar de `core/conventions.md` (`id`, `created_at`, `updated_at`, `deleted_at`). NO existe `school_id`: cada autoescuela tiene su propia base de datos (ver `core/conventions.md`, Modelo de aislamiento). No se repiten abajo.

## Índice
| ID | Tabla | Módulo propietario | Estado |
|---|---|---|---|
| ENT-SCH | school_profile | MOD-CFG | active |
| ENT-USR | profiles | MOD-CFG | active |
| ENT-SEC | secretaries | MOD-CFG | active |
| ENT-SET | school_settings | MOD-CFG | active |
| ENT-PRC | price_items | MOD-CFG | active |
| ENT-TPL | message_templates | MOD-COM | active |
| ENT-STU | students | MOD-CRM | active |
| ENT-LEA | leads | MOD-CRM | active |
| ENT-INS | instructors | MOD-STF | active |
| ENT-VEH | vehicles | MOD-STF | active |
| ENT-VIN | vehicle_incidents | MOD-STF | active |
| ENT-AVA | instructor_availability | MOD-AGE | active |
| ENT-LES | lessons | MOD-AGE | active |
| ENT-WAI | waitlist_entries | MOD-WAI | active |
| ENT-WOF | waitlist_offers | MOD-WAI | active |
| ENT-WOR | waitlist_offer_recipients | MOD-WAI | active |
| ENT-EVA | lesson_evaluations | MOD-EVA | active |
| ENT-EVI | lesson_evaluation_items | MOD-EVA | active |
| ENT-PCK | lesson_packs | MOD-PAY | active |
| ENT-CHG | charges | MOD-PAY | active |
| ENT-PAY | payments | MOD-PAY | active |
| ENT-DOC | documents | MOD-DOC | active |
| ENT-THA | theory_access | MOD-THE | active |
| ENT-THR | theory_results | MOD-THE | active |
| ENT-EXA | exams | MOD-EXA | active (P2) |
| ENT-MSG | messages | MOD-COM | active |
| ENT-AUD | audit_log | MOD-CFG | active |

---

## ENT-SCH · school_profile
Datos de la autoescuela dueña de esta base de datos. Tabla singleton: exactamente 1 fila (`id smallint primary key default 1 check (id = 1)`).
- `name text not null`
- `legal_name text`
- `tax_id text` (CIF)
- `address text`, `city text`, `postal_code text`, `province text`
- `phone text`, `email text`
- `timezone text not null default 'Europe/Madrid'`
- `logo_path text`

## ENT-USR · profiles
Usuario que inicia sesión. `id` = `auth.users.id`.
- `role ENUM-ROLE not null`
- `full_name text not null`
- `email text not null`, `phone text`
- `is_active boolean not null default true`
- Relación: 1–1 opcional con `students.profile_id` o `instructors.profile_id`.

## ENT-SEC · secretaries
Ficha de la persona de secretaría (equivalente a `instructors` para el profesor y `students` para el alumno). Relación 1–1 con `profiles` de rol `secretaria`.
- `profile_id uuid not null → profiles.id` (unique)
- `first_name text not null`, `last_name text not null`, `phone text`
- `is_active boolean not null default true`
- Las altas/bajas las hace el backend (service role); la secretaría edita su propia ficha.

## ENT-SET · school_settings
Configuración de la autoescuela. Tabla singleton: exactamente 1 fila (`id smallint primary key default 1 check (id = 1)`).
- `default_lesson_minutes integer not null default 45`
- `cancellation_notice_hours integer not null default 24`
- `no_show_consumes_credit boolean not null default true`
- `late_cancellation_consumes_credit boolean not null default true`
- `max_active_bookings_per_student integer not null default 3`
- `booking_window_days integer not null default 14` (cuántos días vista puede reservar el alumno)
- `student_self_booking_enabled boolean not null default true`
- `waitlist_offer_expiry_minutes integer not null default 30`
- `waitlist_assignment_mode ENUM-WAITLIST_ASSIGNMENT not null default 'first_come'`
- `reminders_enabled boolean not null default true`
- `lesson_reminder_hours_before integer not null default 24`
- `payment_reminder_days_after_due integer not null default 3`
- `document_expiry_alert_days integer not null default 30`
- `vehicle_alert_days integer not null default 30`
- `business_hours jsonb` (por día de la semana: apertura/cierre)
- `theory_platform_name text`, `theory_platform_url text` (plataforma externa de teoría de la autoescuela)

## ENT-PRC · price_items
Catálogo de precios de la autoescuela.
- `code text not null` (unique)
- `name text not null`
- `kind ENUM-PRICE_KIND not null`
- `amount_cents integer not null`
- `lessons_included integer` (solo `kind = pack`)
- `license_type ENUM-LICENSE_TYPE` (nullable = aplica a todos)
- `is_active boolean not null default true`

## ENT-TPL · message_templates
Plantillas de mensajes.
- `code text not null` (unique; ej. `lesson_reminder`, `payment_reminder`, `waitlist_offer`, `document_missing`)
- `channel ENUM-CHANNEL not null`
- `body text not null` (variables `{{student_first_name}}`, `{{lesson_starts_at}}`, `{{amount}}`, `{{link}}`…)
- `meta_template_name text` (nombre aprobado en WhatsApp Business, si aplica)
- `is_active boolean not null default true`

## ENT-STU · students
Ficha del alumno.
- `profile_id uuid null → profiles.id` (null hasta que se le da acceso)
- `lead_id uuid null → leads.id` (origen comercial)
- `first_name text not null`, `last_name text not null`
- `national_id text` (DNI/NIE), `birth_date date`
- `phone text not null` (WhatsApp), `email text`
- `address text`, `city text`, `postal_code text`
- `license_type ENUM-LICENSE_TYPE not null`
- `transmission_preference ENUM-TRANSMISSION`
- `status ENUM-STUDENT_STATUS not null default 'active'`
- `enrolled_at date not null`
- `assigned_instructor_id uuid null → instructors.id`
- `whatsapp_opt_in boolean not null default false`
- `notes text` (internas; no visibles al alumno)

## ENT-LEA · leads
Interesado aún no matriculado.
- `full_name text not null`, `phone text`, `email text`
- `source ENUM-LEAD_SOURCE not null`
- `status ENUM-LEAD_STATUS not null default 'new'`
- `license_type_interest ENUM-LICENSE_TYPE`
- `assigned_to_profile_id uuid null → profiles.id`
- `next_follow_up_at timestamptz`
- `converted_student_id uuid null → students.id`
- `notes text`

## ENT-INS · instructors
Ficha del profesor.
- `profile_id uuid not null → profiles.id`
- `first_name text not null`, `last_name text not null`, `phone text`
- `license_types ENUM-LICENSE_TYPE[] not null` (permisos que puede enseñar)
- `default_vehicle_id uuid null → vehicles.id`
- `is_active boolean not null default true`
- `color text` (para calendario)

## ENT-VEH · vehicles
- `plate text not null` (unique)
- `brand text`, `model text`
- `vehicle_type ENUM-VEHICLE_TYPE not null`
- `transmission ENUM-TRANSMISSION not null`
- `status ENUM-VEHICLE_STATUS not null default 'available'`
- `itv_expires_at date`, `insurance_expires_at date`, `next_maintenance_at date`
- `odometer_km integer`

## ENT-VIN · vehicle_incidents
- `vehicle_id uuid not null → vehicles.id`
- `reported_by_profile_id uuid not null → profiles.id`
- `kind ENUM-INCIDENT_KIND not null`
- `description text`
- `odometer_km integer`
- `reported_at timestamptz not null default now()`
- `resolved_at timestamptz`

## ENT-AVA · instructor_availability
Disponibilidad del profesor. Dos tipos de fila según `kind`.
- `instructor_id uuid not null → instructors.id`
- `kind ENUM-AVAILABILITY_KIND not null`
- Recurrente (`kind = recurring`): `weekday smallint` (1=lunes…7=domingo), `start_time time`, `end_time time`, `valid_from date`, `valid_until date null`
- Puntual (`kind = extra` o `block`): `starts_at timestamptz`, `ends_at timestamptz`, `reason text`
- Huecos reservables = recurrente + extra − block − prácticas existentes − fuera de `business_hours`.

## ENT-LES · lessons
Una práctica. Registro compartido por alumno, profesor, secretaría y director.
- `student_id uuid not null → students.id`
- `instructor_id uuid not null → instructors.id`
- `vehicle_id uuid null → vehicles.id`
- `pack_id uuid null → lesson_packs.id`
- `starts_at timestamptz not null`, `ends_at timestamptz not null`
- `status ENUM-LESSON_STATUS not null default 'scheduled'`
- `pickup_location text`
- `late_minutes integer` (retraso del alumno, opcional)
- `booking_source ENUM-BOOKING_SOURCE not null`
- `booked_by_profile_id uuid null → profiles.id`
- `cancelled_at timestamptz`, `cancelled_by_profile_id uuid`, `cancellation_reason text`
- `consumes_credit boolean` (calculado por backend al cerrar la práctica según regla de conventions; se guarda como resultado de cierre, no se edita manualmente)
- Restricciones: no solapamiento por `instructor_id`, `vehicle_id`, `student_id` con `status = scheduled`.

## ENT-WAI · waitlist_entries
Alumno apuntado a lista de espera.
- `student_id uuid not null → students.id`
- `status ENUM-WAITLIST_STATUS not null default 'waiting'`
- `preferred_instructor_id uuid null → instructors.id`
- `preferred_weekdays smallint[]`
- `preferred_time_ranges jsonb` (lista de `{start:"HH:MM", end:"HH:MM"}`)
- `earliest_date date`, `latest_date date`
- `resulting_lesson_id uuid null → lessons.id`

## ENT-WOF · waitlist_offers
Hueco libre que la secretaría (o el sistema) ofrece a la lista de espera.
- `instructor_id uuid not null`, `vehicle_id uuid null`
- `starts_at timestamptz not null`, `ends_at timestamptz not null`
- `status ENUM-WAITLIST_OFFER_STATUS not null default 'open'`
- `created_by_profile_id uuid null` (null = automático)
- `expires_at timestamptz not null`
- `filled_lesson_id uuid null → lessons.id`

## ENT-WOR · waitlist_offer_recipients
Cada alumno avisado de una oferta.
- `offer_id uuid not null → waitlist_offers.id`
- `entry_id uuid not null → waitlist_entries.id`
- `token_hash text not null` (enlace seguro de un solo uso; se guarda solo el hash)
- `message_id uuid null → messages.id`
- `status ENUM-WAITLIST_RECIPIENT_STATUS not null default 'notified'`
- `responded_at timestamptz`

## ENT-EVA · lesson_evaluations
Evaluación de una práctica (1 por práctica).
- `lesson_id uuid not null unique → lessons.id`
- `instructor_id uuid not null`, `student_id uuid not null`
- `overall_score smallint not null` (1–5)
- `comment_for_student text` (visible al alumno)
- `internal_notes text` (solo staff)
- `ready_for_exam_proposed boolean not null default false`

## ENT-EVI · lesson_evaluation_items
Puntuación por habilidad.
- `evaluation_id uuid not null → lesson_evaluations.id`
- `skill ENUM-SKILL not null`
- `score smallint not null` (1–5)
- unique (`evaluation_id`, `skill`)

## ENT-PCK · lesson_packs
Bono de clases comprado por un alumno.
- `student_id uuid not null`
- `price_item_id uuid null → price_items.id`
- `charge_id uuid null → charges.id`
- `name text not null`
- `lessons_total integer not null`
- `purchased_at date not null`
- `expires_at date null`
- Créditos restantes: vista `v_pack_usage` (no se almacena).

## ENT-CHG · charges
Importe que el alumno debe (matrícula, bono, práctica suelta, tasa…).
- `student_id uuid not null`
- `price_item_id uuid null → price_items.id`
- `concept ENUM-CHARGE_CONCEPT not null`
- `description text`
- `amount_cents integer not null`
- `due_date date not null`
- Estado: vista `v_charge_status` → `ENUM-CHARGE_STATUS` (no se almacena).

## ENT-PAY · payments
Pago recibido.
- `student_id uuid not null`
- `charge_id uuid null → charges.id`
- `amount_cents integer not null` (>0; devoluciones = `method refund` con importe negativo controlado por backend)
- `method ENUM-PAYMENT_METHOD not null`
- `paid_at timestamptz not null`
- `receipt_number text` (correlativo, unique)
- `registered_by_profile_id uuid not null`
- `external_ref text` (id de pasarela si aplica)

## ENT-DOC · documents
Documento del alumno.
- `student_id uuid not null`
- `doc_type ENUM-DOCUMENT_TYPE not null`
- `status ENUM-DOCUMENT_STATUS not null default 'missing'`
- `file_path text null`
- `expires_at date null`
- `uploaded_by_profile_id uuid null`
- `reviewed_by_profile_id uuid null`, `reviewed_at timestamptz`
- `rejection_reason text`
- Al dar de alta un alumno se crean filas `missing` para los `doc_type` obligatorios.

## ENT-THA · theory_access
Vínculo del alumno con la plataforma externa de teoría de la autoescuela.
- `student_id uuid not null unique`
- `external_user_ref text` (usuario/ID en la plataforma externa; NUNCA contraseña)
- `access_url text` (enlace directo; por defecto `school_settings.theory_platform_url`)
- `status ENUM-THEORY_ACCESS_STATUS not null default 'pending'`
- `activated_at timestamptz`

## ENT-THR · theory_results
Resultados de tests teóricos (introducidos o importados).
- `student_id uuid not null`
- `taken_at timestamptz not null`
- `score integer not null`, `total integer not null`
- `passed boolean not null`
- `source ENUM-THEORY_SOURCE not null`
- `registered_by_profile_id uuid null`

## ENT-EXA · exams (P2)
Exámenes oficiales DGT (solo gestión interna de secretaría/director).
- `student_id uuid not null`
- `exam_type ENUM-EXAM_TYPE not null`
- `scheduled_at timestamptz`, `location text`
- `result ENUM-EXAM_RESULT not null default 'pending'`
- `notes text`

## ENT-MSG · messages
Registro de todo mensaje enviado/recibido.
- `channel ENUM-CHANNEL not null`
- `direction ENUM-MESSAGE_DIRECTION not null`
- `recipient_student_id uuid null`, `recipient_instructor_id uuid null`, `recipient_lead_id uuid null`, `recipient_profile_id uuid null`
- `template_id uuid null → message_templates.id`
- `trigger ENUM-MESSAGE_TRIGGER not null`
- `body text not null`
- `status ENUM-MESSAGE_STATUS not null default 'queued'`
- `related_entity ENUM-ENTITY_REF null`, `related_id uuid null` (p. ej. `ENT-LES` + lesson id)
- `sent_by_profile_id uuid null` (null = automático/IA)
- `provider_message_id text`
- `sent_at timestamptz`

## ENT-AUD · audit_log
- `actor_profile_id uuid null` (null = sistema/IA)
- `actor_kind ENUM-ACTOR_KIND not null`
- `action text not null` (ej. `lesson.cancel`, `payment.create`)
- `entity ENUM-ENTITY_REF not null`, `entity_id uuid not null`
- `before jsonb`, `after jsonb`
- Solo inserción; nunca update/delete.
