-- 20261128120200_tables.sql
-- Capa 3: tablas (ENT-*) de core/entities.md en orden de dependencias.
-- Decisión: UNA BASE DE DATOS POR AUTOESCUELA. Ninguna tabla lleva school_id; el aislamiento entre
-- autoescuelas es físico. `schools` y `school_settings` son singletons (una sola fila).
-- Única FK circular real: students.lead_id <-> leads.converted_student_id (ALTER al final).

-- Las tablas nuevas no heredan privilegios para anon/authenticated (mínimo privilegio).
alter default privileges in schema public revoke all on tables from anon, authenticated;

-- ENT-SCH
create table public.schools (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  legal_name text,
  tax_id text,
  address text,
  city text,
  postal_code text,
  province text,
  phone text,
  email text,
  timezone text not null default 'Europe/Madrid',
  logo_path text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);
create unique index schools_singleton on public.schools ((true));

-- ENT-USR
create table public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  role public.app_role not null,
  full_name text not null,
  email text not null,
  phone text,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);
create index profiles_role_idx on public.profiles (role);

-- ENT-SET
create table public.school_settings (
  id uuid primary key default gen_random_uuid(),
  default_lesson_minutes integer not null default 45,
  cancellation_notice_hours integer not null default 24,
  no_show_consumes_credit boolean not null default true,
  late_cancellation_consumes_credit boolean not null default true,
  max_active_bookings_per_student integer not null default 3,
  booking_window_days integer not null default 14,
  student_self_booking_enabled boolean not null default true,
  waitlist_offer_expiry_minutes integer not null default 30,
  waitlist_assignment_mode public.waitlist_assignment not null default 'first_come',
  reminders_enabled boolean not null default true,
  lesson_reminder_hours_before integer not null default 24,
  payment_reminder_days_after_due integer not null default 3,
  document_expiry_alert_days integer not null default 30,
  vehicle_alert_days integer not null default 30,
  business_hours jsonb,
  theory_platform_name text,
  theory_platform_url text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  constraint school_settings_lesson_minutes_pos check (default_lesson_minutes > 0),
  constraint school_settings_notice_nonneg check (cancellation_notice_hours >= 0),
  constraint school_settings_max_active_nonneg check (max_active_bookings_per_student >= 0),
  constraint school_settings_window_nonneg check (booking_window_days >= 0),
  constraint school_settings_offer_expiry_pos check (waitlist_offer_expiry_minutes > 0)
);
create unique index school_settings_singleton on public.school_settings ((true));

-- ENT-PRC
create table public.price_items (
  id uuid primary key default gen_random_uuid(),
  code text not null,
  name text not null,
  kind public.price_kind not null,
  amount_cents integer not null,
  lessons_included integer,
  license_type public.license_type,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  constraint price_items_amount_nonneg check (amount_cents >= 0),
  constraint price_items_lessons_included_pack check (lessons_included is null or (kind = 'pack' and lessons_included > 0))
);
create unique index price_items_code_key on public.price_items (code) where deleted_at is null;

-- ENT-TPL
create table public.message_templates (
  id uuid primary key default gen_random_uuid(),
  code text not null,
  channel public.channel not null,
  body text not null,
  meta_template_name text,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);
create unique index message_templates_code_key on public.message_templates (code) where deleted_at is null;

-- ENT-VEH
create table public.vehicles (
  id uuid primary key default gen_random_uuid(),
  plate text not null,
  brand text,
  model text,
  vehicle_type public.vehicle_type not null,
  transmission public.transmission not null,
  status public.vehicle_status not null default 'available',
  itv_expires_at date,
  insurance_expires_at date,
  next_maintenance_at date,
  odometer_km integer,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  constraint vehicles_odometer_nonneg check (odometer_km is null or odometer_km >= 0)
);
create unique index vehicles_plate_key on public.vehicles (upper(plate)) where deleted_at is null;

-- ENT-INS
create table public.instructors (
  id uuid primary key default gen_random_uuid(),
  profile_id uuid not null references public.profiles (id),
  first_name text not null,
  last_name text not null,
  phone text,
  license_types public.license_type[] not null,
  default_vehicle_id uuid references public.vehicles (id),
  is_active boolean not null default true,
  color text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  constraint instructors_license_types_nonempty check (cardinality(license_types) > 0)
);
create unique index instructors_profile_key on public.instructors (profile_id) where deleted_at is null;
create index instructors_default_vehicle_idx on public.instructors (default_vehicle_id);

-- ENT-LEA (converted_student_id se añade al final: FK circular con students)
create table public.leads (
  id uuid primary key default gen_random_uuid(),
  full_name text not null,
  phone text,
  email text,
  source public.lead_source not null,
  status public.lead_status not null default 'new',
  license_type_interest public.license_type,
  assigned_to_profile_id uuid references public.profiles (id),
  next_follow_up_at timestamptz,
  converted_student_id uuid,
  notes text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);
create index leads_assigned_idx on public.leads (assigned_to_profile_id);
create index leads_status_idx on public.leads (status);
create index leads_follow_up_idx on public.leads (next_follow_up_at) where deleted_at is null;

-- ENT-STU
create table public.students (
  id uuid primary key default gen_random_uuid(),
  profile_id uuid references public.profiles (id),
  lead_id uuid references public.leads (id),
  first_name text not null,
  last_name text not null,
  national_id text,
  birth_date date,
  phone text not null,
  email text,
  address text,
  city text,
  postal_code text,
  license_type public.license_type not null,
  transmission_preference public.transmission,
  status public.student_status not null default 'active',
  enrolled_at date not null,
  assigned_instructor_id uuid references public.instructors (id),
  whatsapp_opt_in boolean not null default false,
  notes text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);
create unique index students_profile_key on public.students (profile_id) where deleted_at is null and profile_id is not null;
create unique index students_national_id_key on public.students (upper(btrim(national_id))) where deleted_at is null and national_id is not null;
create index students_lead_idx on public.students (lead_id);
create index students_instructor_idx on public.students (assigned_instructor_id);
create index students_status_idx on public.students (status);
create index students_name_idx on public.students (last_name, first_name);

alter table public.leads
  add constraint leads_converted_student_fk foreign key (converted_student_id) references public.students (id);
create index leads_converted_student_idx on public.leads (converted_student_id);

-- ENT-VIN
create table public.vehicle_incidents (
  id uuid primary key default gen_random_uuid(),
  vehicle_id uuid not null references public.vehicles (id),
  reported_by_profile_id uuid not null references public.profiles (id),
  kind public.incident_kind not null,
  description text,
  odometer_km integer,
  reported_at timestamptz not null default now(),
  resolved_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  constraint vehicle_incidents_odometer_nonneg check (odometer_km is null or odometer_km >= 0)
);
create index vehicle_incidents_vehicle_idx on public.vehicle_incidents (vehicle_id);
create index vehicle_incidents_reporter_idx on public.vehicle_incidents (reported_by_profile_id);

-- ENT-AVA
create table public.instructor_availability (
  id uuid primary key default gen_random_uuid(),
  instructor_id uuid not null references public.instructors (id),
  kind public.availability_kind not null,
  weekday smallint,
  start_time time,
  end_time time,
  valid_from date,
  valid_until date,
  starts_at timestamptz,
  ends_at timestamptz,
  reason text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  constraint availability_fields_by_kind check (
    (kind = 'recurring'
      and weekday is not null and weekday between 1 and 7
      and start_time is not null and end_time is not null and end_time > start_time
      and (valid_from is null or valid_until is null or valid_until >= valid_from)
      and starts_at is null and ends_at is null)
    or
    (kind in ('extra', 'block')
      and starts_at is not null and ends_at is not null and ends_at > starts_at
      and weekday is null and start_time is null and end_time is null
      and valid_from is null and valid_until is null)
  )
);
create index availability_instructor_kind_idx on public.instructor_availability (instructor_id, kind) where deleted_at is null;
create index availability_starts_idx on public.instructor_availability (starts_at) where starts_at is not null;

-- ENT-CHG
create table public.charges (
  id uuid primary key default gen_random_uuid(),
  student_id uuid not null references public.students (id),
  price_item_id uuid references public.price_items (id),
  concept public.charge_concept not null,
  description text,
  amount_cents integer not null,
  due_date date not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  constraint charges_amount_pos check (amount_cents > 0)
);
create index charges_student_idx on public.charges (student_id);
create index charges_price_item_idx on public.charges (price_item_id);
create index charges_due_idx on public.charges (due_date) where deleted_at is null;

-- ENT-PCK
create table public.lesson_packs (
  id uuid primary key default gen_random_uuid(),
  student_id uuid not null references public.students (id),
  price_item_id uuid references public.price_items (id),
  charge_id uuid references public.charges (id),
  name text not null,
  lessons_total integer not null,
  purchased_at date not null,
  expires_at date,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  constraint lesson_packs_total_pos check (lessons_total > 0),
  constraint lesson_packs_expiry_order check (expires_at is null or expires_at >= purchased_at)
);
create index lesson_packs_student_idx on public.lesson_packs (student_id);
create index lesson_packs_price_item_idx on public.lesson_packs (price_item_id);
create index lesson_packs_charge_idx on public.lesson_packs (charge_id);

-- ENT-LES
create table public.lessons (
  id uuid primary key default gen_random_uuid(),
  student_id uuid not null references public.students (id),
  instructor_id uuid not null references public.instructors (id),
  vehicle_id uuid references public.vehicles (id),
  pack_id uuid references public.lesson_packs (id),
  starts_at timestamptz not null,
  ends_at timestamptz not null,
  status public.lesson_status not null default 'scheduled',
  pickup_location text,
  late_minutes integer,
  booking_source public.booking_source not null,
  booked_by_profile_id uuid references public.profiles (id),
  cancelled_at timestamptz,
  cancelled_by_profile_id uuid references public.profiles (id),
  cancellation_reason text,
  consumes_credit boolean,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  constraint lessons_time_order check (ends_at > starts_at),
  constraint lessons_late_minutes_nonneg check (late_minutes is null or late_minutes >= 0),
  -- No solapamiento de prácticas 'scheduled' por profesor, vehículo y alumno (conventions.md).
  -- Los NULL (vehicle_id) nunca entran en conflicto.
  constraint lessons_no_overlap_instructor exclude using gist
    (instructor_id with =, tstzrange(starts_at, ends_at, '[)') with &&)
    where (status = 'scheduled' and deleted_at is null),
  constraint lessons_no_overlap_vehicle exclude using gist
    (vehicle_id with =, tstzrange(starts_at, ends_at, '[)') with &&)
    where (status = 'scheduled' and deleted_at is null),
  constraint lessons_no_overlap_student exclude using gist
    (student_id with =, tstzrange(starts_at, ends_at, '[)') with &&)
    where (status = 'scheduled' and deleted_at is null)
);
create index lessons_student_starts_idx on public.lessons (student_id, starts_at);
create index lessons_instructor_starts_idx on public.lessons (instructor_id, starts_at);
create index lessons_vehicle_idx on public.lessons (vehicle_id);
create index lessons_pack_idx on public.lessons (pack_id);
create index lessons_starts_idx on public.lessons (starts_at) where deleted_at is null;
create index lessons_status_idx on public.lessons (status) where deleted_at is null;
create index lessons_booked_by_idx on public.lessons (booked_by_profile_id);
create index lessons_cancelled_by_idx on public.lessons (cancelled_by_profile_id);

-- ENT-MSG
create table public.messages (
  id uuid primary key default gen_random_uuid(),
  channel public.channel not null,
  direction public.message_direction not null,
  recipient_student_id uuid references public.students (id),
  recipient_instructor_id uuid references public.instructors (id),
  recipient_lead_id uuid references public.leads (id),
  recipient_profile_id uuid references public.profiles (id),
  template_id uuid references public.message_templates (id),
  trigger public.message_trigger not null,
  body text not null,
  status public.message_status not null default 'queued',
  related_entity public.entity_ref,
  related_id uuid,
  sent_by_profile_id uuid references public.profiles (id),
  provider_message_id text,
  sent_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);
create index messages_student_idx on public.messages (recipient_student_id);
create index messages_instructor_idx on public.messages (recipient_instructor_id);
create index messages_lead_idx on public.messages (recipient_lead_id);
create index messages_profile_idx on public.messages (recipient_profile_id);
create index messages_template_idx on public.messages (template_id);
create index messages_sent_by_idx on public.messages (sent_by_profile_id);
create index messages_status_idx on public.messages (status);
create index messages_related_idx on public.messages (related_entity, related_id);

-- ENT-WAI
create table public.waitlist_entries (
  id uuid primary key default gen_random_uuid(),
  student_id uuid not null references public.students (id),
  status public.waitlist_status not null default 'waiting',
  preferred_instructor_id uuid references public.instructors (id),
  preferred_weekdays smallint[],
  preferred_time_ranges jsonb,
  earliest_date date,
  latest_date date,
  resulting_lesson_id uuid references public.lessons (id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  constraint waitlist_entries_weekdays check (preferred_weekdays is null or preferred_weekdays <@ array[1,2,3,4,5,6,7]::smallint[]),
  constraint waitlist_entries_dates check (earliest_date is null or latest_date is null or latest_date >= earliest_date)
);
create index waitlist_entries_student_idx on public.waitlist_entries (student_id);
create index waitlist_entries_status_idx on public.waitlist_entries (status) where deleted_at is null;
create index waitlist_entries_instructor_idx on public.waitlist_entries (preferred_instructor_id);
create index waitlist_entries_lesson_idx on public.waitlist_entries (resulting_lesson_id);

-- ENT-WOF
create table public.waitlist_offers (
  id uuid primary key default gen_random_uuid(),
  instructor_id uuid not null references public.instructors (id),
  vehicle_id uuid references public.vehicles (id),
  starts_at timestamptz not null,
  ends_at timestamptz not null,
  status public.waitlist_offer_status not null default 'open',
  created_by_profile_id uuid references public.profiles (id),
  expires_at timestamptz not null,
  filled_lesson_id uuid references public.lessons (id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  constraint waitlist_offers_time_order check (ends_at > starts_at)
);
create index waitlist_offers_instructor_idx on public.waitlist_offers (instructor_id);
create index waitlist_offers_vehicle_idx on public.waitlist_offers (vehicle_id);
create index waitlist_offers_status_idx on public.waitlist_offers (status, expires_at);
create index waitlist_offers_created_by_idx on public.waitlist_offers (created_by_profile_id);
create index waitlist_offers_lesson_idx on public.waitlist_offers (filled_lesson_id);

-- ENT-WOR
create table public.waitlist_offer_recipients (
  id uuid primary key default gen_random_uuid(),
  offer_id uuid not null references public.waitlist_offers (id),
  entry_id uuid not null references public.waitlist_entries (id),
  token_hash text not null,
  message_id uuid references public.messages (id),
  status public.waitlist_recipient_status not null default 'notified',
  responded_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  constraint waitlist_recipients_token_key unique (token_hash),
  constraint waitlist_recipients_offer_entry_key unique (offer_id, entry_id)
);
create index waitlist_recipients_entry_idx on public.waitlist_offer_recipients (entry_id);
create index waitlist_recipients_message_idx on public.waitlist_offer_recipients (message_id);
create index waitlist_recipients_status_idx on public.waitlist_offer_recipients (status);

-- ENT-EVA
create table public.lesson_evaluations (
  id uuid primary key default gen_random_uuid(),
  lesson_id uuid not null unique references public.lessons (id),
  instructor_id uuid not null references public.instructors (id),
  student_id uuid not null references public.students (id),
  overall_score smallint not null,
  comment_for_student text,
  internal_notes text,
  ready_for_exam_proposed boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  constraint lesson_evaluations_score_range check (overall_score between 1 and 5)
);
create index lesson_evaluations_instructor_idx on public.lesson_evaluations (instructor_id);
create index lesson_evaluations_student_idx on public.lesson_evaluations (student_id);
create index lesson_evaluations_ready_idx on public.lesson_evaluations (ready_for_exam_proposed) where ready_for_exam_proposed;

-- ENT-EVI
create table public.lesson_evaluation_items (
  id uuid primary key default gen_random_uuid(),
  evaluation_id uuid not null references public.lesson_evaluations (id),
  skill public.skill not null,
  score smallint not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  constraint lesson_evaluation_items_score_range check (score between 1 and 5)
);
-- unique (evaluation_id, skill) de core: parcial para permitir borrado lógico y volver a puntuar.
create unique index lesson_evaluation_items_skill_key on public.lesson_evaluation_items (evaluation_id, skill) where deleted_at is null;

-- ENT-PAY
create table public.payments (
  id uuid primary key default gen_random_uuid(),
  student_id uuid not null references public.students (id),
  charge_id uuid references public.charges (id),
  amount_cents integer not null,
  method public.payment_method not null,
  paid_at timestamptz not null,
  receipt_number text,
  registered_by_profile_id uuid not null references public.profiles (id),
  external_ref text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  constraint payments_amount_by_method check (
    (method <> 'refund' and amount_cents > 0) or (method = 'refund' and amount_cents < 0)
  ),
  constraint payments_receipt_number_key unique (receipt_number)
);
create index payments_student_idx on public.payments (student_id);
create index payments_charge_idx on public.payments (charge_id);
create index payments_registered_by_idx on public.payments (registered_by_profile_id);
create index payments_paid_at_idx on public.payments (paid_at);

-- ENT-DOC
create table public.documents (
  id uuid primary key default gen_random_uuid(),
  student_id uuid not null references public.students (id),
  doc_type public.document_type not null,
  status public.document_status not null default 'missing',
  file_path text,
  expires_at date,
  uploaded_by_profile_id uuid references public.profiles (id),
  reviewed_by_profile_id uuid references public.profiles (id),
  reviewed_at timestamptz,
  rejection_reason text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  -- Ruta de Storage (conventions.md): {student_id}/{document_id}
  constraint documents_file_path_format check (file_path is null or file_path = student_id::text || '/' || id::text)
);
create index documents_student_idx on public.documents (student_id);
create index documents_status_idx on public.documents (status) where deleted_at is null;
create index documents_expires_idx on public.documents (expires_at) where expires_at is not null;
create index documents_uploaded_by_idx on public.documents (uploaded_by_profile_id);
create index documents_reviewed_by_idx on public.documents (reviewed_by_profile_id);

-- ENT-THA
create table public.theory_access (
  id uuid primary key default gen_random_uuid(),
  student_id uuid not null unique references public.students (id),
  external_user_ref text,
  access_url text,
  status public.theory_access_status not null default 'pending',
  activated_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);

-- ENT-THR
create table public.theory_results (
  id uuid primary key default gen_random_uuid(),
  student_id uuid not null references public.students (id),
  taken_at timestamptz not null,
  score integer not null,
  total integer not null,
  passed boolean not null,
  source public.theory_source not null,
  registered_by_profile_id uuid references public.profiles (id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  constraint theory_results_score_range check (total > 0 and score >= 0 and score <= total)
);
create index theory_results_student_idx on public.theory_results (student_id, taken_at);
create index theory_results_registered_by_idx on public.theory_results (registered_by_profile_id);

-- ENT-EXA (P2)
create table public.exams (
  id uuid primary key default gen_random_uuid(),
  student_id uuid not null references public.students (id),
  exam_type public.exam_type not null,
  scheduled_at timestamptz,
  location text,
  result public.exam_result not null default 'pending',
  notes text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);
create index exams_student_idx on public.exams (student_id);
create index exams_scheduled_idx on public.exams (scheduled_at);

-- ENT-AUD (solo inserción). actor_profile_id sin FK: el log debe sobrevivir a cualquier usuario.
create table public.audit_log (
  id uuid primary key default gen_random_uuid(),
  actor_profile_id uuid,
  actor_kind public.actor_kind not null,
  action text not null,
  entity public.entity_ref not null,
  entity_id uuid not null,
  before jsonb,
  after jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);
create index audit_log_created_idx on public.audit_log (created_at desc);
create index audit_log_entity_idx on public.audit_log (entity, entity_id);
create index audit_log_actor_idx on public.audit_log (actor_profile_id);
create index audit_log_action_idx on public.audit_log (action);

-- Triggers estándar en TODAS las tablas: id inmutable + updated_at.
do $$
declare
  t text;
begin
  foreach t in array array[
    'schools','profiles','school_settings','price_items','message_templates','vehicles','instructors',
    'leads','students','vehicle_incidents','instructor_availability','charges','lesson_packs','lessons',
    'messages','waitlist_entries','waitlist_offers','waitlist_offer_recipients','lesson_evaluations',
    'lesson_evaluation_items','payments','documents','theory_access','theory_results','exams','audit_log']
  loop
    execute format('create trigger trg_00_immutable_id before update on public.%I for each row execute function public.forbid_identity_change()', t);
    execute format('create trigger trg_90_updated_at before update on public.%I for each row execute function public.set_updated_at()', t);
    execute format('comment on column public.%I.id is %L', t, 'Clave primaria uuid (convención)');
    execute format('comment on column public.%I.created_at is %L', t, 'Fecha de creación (columna estándar)');
    execute format('comment on column public.%I.updated_at is %L', t, 'Última modificación; la mantiene el trigger set_updated_at');
    execute format('comment on column public.%I.deleted_at is %L', t, 'Borrado lógico: no nulo = eliminado (columna estándar)');
  end loop;
end $$;

-- COMMENT ON TABLE con el ID ENT-*.
comment on table public.schools is 'ENT-SCH · Autoescuela. Singleton: una sola fila por base de datos (una BD por autoescuela).';
comment on table public.profiles is 'ENT-USR · Usuario que inicia sesión; id = auth.users.id.';
comment on table public.school_settings is 'ENT-SET · Configuración de la autoescuela. Singleton (una sola fila).';
comment on table public.price_items is 'ENT-PRC · Catálogo de precios.';
comment on table public.message_templates is 'ENT-TPL · Plantillas de mensajes.';
comment on table public.vehicles is 'ENT-VEH · Vehículos.';
comment on table public.instructors is 'ENT-INS · Ficha del profesor.';
comment on table public.leads is 'ENT-LEA · Interesados aún no matriculados.';
comment on table public.students is 'ENT-STU · Ficha del alumno.';
comment on table public.vehicle_incidents is 'ENT-VIN · Incidencias de vehículo.';
comment on table public.instructor_availability is 'ENT-AVA · Disponibilidad del profesor (recurrente, extra o bloqueo).';
comment on table public.charges is 'ENT-CHG · Importes que debe el alumno. Estado: vista v_charge_status.';
comment on table public.lesson_packs is 'ENT-PCK · Bono de clases. Créditos restantes: vista v_pack_usage.';
comment on table public.lessons is 'ENT-LES · Prácticas. Exclusion constraints impiden solapamientos scheduled.';
comment on table public.messages is 'ENT-MSG · Registro de mensajes enviados/recibidos.';
comment on table public.waitlist_entries is 'ENT-WAI · Alumno en lista de espera.';
comment on table public.waitlist_offers is 'ENT-WOF · Hueco ofrecido a la lista de espera.';
comment on table public.waitlist_offer_recipients is 'ENT-WOR · Alumno avisado de una oferta; solo se guarda el hash del token.';
comment on table public.lesson_evaluations is 'ENT-EVA · Evaluación de una práctica (1 por práctica).';
comment on table public.lesson_evaluation_items is 'ENT-EVI · Puntuación por habilidad.';
comment on table public.payments is 'ENT-PAY · Pagos recibidos (devolución = method refund, importe negativo).';
comment on table public.documents is 'ENT-DOC · Documentos del alumno (archivo en Storage).';
comment on table public.theory_access is 'ENT-THA · Vínculo con la plataforma externa de teoría (nunca contraseñas).';
comment on table public.theory_results is 'ENT-THR · Resultados de tests teóricos.';
comment on table public.exams is 'ENT-EXA · Exámenes oficiales (P2, solo gestión interna).';
comment on table public.audit_log is 'ENT-AUD · Registro de auditoría. Solo inserción.';

-- COMMENT ON COLUMN de columnas no estándar.
do $$
declare
  r record;
begin
  for r in select * from (values
    ('schools','name','Nombre comercial'),('schools','legal_name','Razón social'),('schools','tax_id','CIF'),
    ('schools','timezone','Zona horaria IANA; por defecto Europe/Madrid'),('schools','logo_path','Ruta del logo en Storage'),
    ('profiles','role','ENUM-ROLE (app_role). Solo el director lo cambia; nadie el suyo propio'),
    ('profiles','full_name','Nombre completo'),('profiles','email','Email (coincide con auth.users)'),
    ('profiles','is_active','false = sin acceso a la plataforma'),
    ('school_settings','default_lesson_minutes','Duración por defecto de una práctica (min)'),
    ('school_settings','cancellation_notice_hours','Preaviso mínimo para cancelar sin coste (h)'),
    ('school_settings','no_show_consumes_credit','No presentado consume crédito'),
    ('school_settings','late_cancellation_consumes_credit','Cancelación tardía consume crédito'),
    ('school_settings','max_active_bookings_per_student','Máx. reservas scheduled futuras por alumno'),
    ('school_settings','booking_window_days','Días vista que puede reservar el alumno'),
    ('school_settings','student_self_booking_enabled','El alumno puede reservar por su cuenta'),
    ('school_settings','waitlist_offer_expiry_minutes','Caducidad de una oferta de lista de espera (min)'),
    ('school_settings','waitlist_assignment_mode','ENUM-WAITLIST_ASSIGNMENT'),
    ('school_settings','reminders_enabled','Recordatorios automáticos activos'),
    ('school_settings','lesson_reminder_hours_before','Horas antes de la práctica para el recordatorio'),
    ('school_settings','payment_reminder_days_after_due','Días tras vencimiento para recordar pago'),
    ('school_settings','document_expiry_alert_days','Días de antelación para alertar caducidad de documentos'),
    ('school_settings','vehicle_alert_days','Días de antelación para alertar ITV/seguro/mantenimiento'),
    ('school_settings','business_hours','jsonb {"1":{"open":"09:00","close":"20:00"},...} clave = isodow 1..7; null = sin restricción'),
    ('school_settings','theory_platform_name','Plataforma externa de teoría'),('school_settings','theory_platform_url','URL de la plataforma externa de teoría'),
    ('price_items','code','Código (único entre no borrados)'),('price_items','kind','ENUM-PRICE_KIND'),
    ('price_items','amount_cents','Importe en céntimos EUR'),('price_items','lessons_included','Prácticas incluidas (solo kind=pack)'),
    ('price_items','license_type','null = aplica a todos los permisos'),
    ('message_templates','code','Código único entre no borrados'),('message_templates','body','Texto con variables {{...}}'),
    ('message_templates','meta_template_name','Nombre aprobado en WhatsApp Business'),
    ('vehicles','plate','Matrícula (única, sin distinguir mayúsculas)'),('vehicles','status','ENUM-VEHICLE_STATUS'),
    ('instructors','profile_id','Usuario del profesor (1-1)'),('instructors','license_types','Permisos que puede enseñar'),
    ('instructors','default_vehicle_id','Vehículo habitual'),('instructors','color','Color en calendario'),
    ('leads','converted_student_id','Alumno resultante de la conversión'),('leads','source','ENUM-LEAD_SOURCE'),
    ('students','profile_id','Usuario del portal; null hasta dar acceso'),('students','lead_id','Origen comercial'),
    ('students','national_id','DNI/NIE (único entre no borrados)'),('students','phone','Teléfono WhatsApp'),
    ('students','status','ENUM-STUDENT_STATUS; cambios auditados'),
    ('students','assigned_instructor_id','Profesor por defecto'),('students','whatsapp_opt_in','Consentimiento WhatsApp'),
    ('students','notes','Notas internas. Columna oculta a profesor/alumno (REVOKE SELECT); staff lee v_students_full'),
    ('vehicle_incidents','reported_by_profile_id','Quien reporta'),
    ('instructor_availability','kind','recurring | extra | block'),
    ('instructor_availability','weekday','1=lunes..7=domingo (solo recurring)'),
    ('instructor_availability','valid_from','null = desde siempre (solo recurring)'),
    ('instructor_availability','valid_until','null = indefinido (solo recurring)'),
    ('instructor_availability','starts_at','Inicio (solo extra/block)'),('instructor_availability','ends_at','Fin (solo extra/block)'),
    ('charges','concept','ENUM-CHARGE_CONCEPT'),('charges','amount_cents','Importe > 0 en céntimos'),
    ('lesson_packs','lessons_total','Prácticas del bono'),('lesson_packs','charge_id','Cargo asociado'),
    ('lessons','pack_id','Bono contra el que se descuenta'),('lessons','late_minutes','Retraso del alumno'),
    ('lessons','booking_source','ENUM-BOOKING_SOURCE'),
    ('lessons','consumes_credit','Resultado de cierre calculado por trigger (regla conventions.md); no editable a mano'),
    ('messages','trigger','ENUM-MESSAGE_TRIGGER'),('messages','related_entity','ENUM-ENTITY_REF'),
    ('messages','sent_by_profile_id','null = automático/IA'),
    ('waitlist_entries','preferred_weekdays','1..7'),('waitlist_entries','preferred_time_ranges','[{start:"HH:MM",end:"HH:MM"}]'),
    ('waitlist_entries','resulting_lesson_id','Práctica resultante al aceptar'),
    ('waitlist_offers','expires_at','Caducidad de la oferta'),('waitlist_offers','created_by_profile_id','null = automático'),
    ('waitlist_offer_recipients','token_hash','sha256 hex del token; el token en claro nunca se guarda'),
    ('lesson_evaluations','overall_score','1..5'),('lesson_evaluations','comment_for_student','Visible al alumno'),
    ('lesson_evaluations','internal_notes','Solo personal interno. Columna oculta (REVOKE SELECT); ver v_lesson_evaluations_internal'),
    ('lesson_evaluation_items','score','1..5'),
    ('payments','amount_cents','>0; refund <0'),('payments','receipt_number','Correlativo R-000001; lo asigna un trigger'),
    ('payments','external_ref','Id de pasarela'),
    ('documents','file_path','{student_id}/{document_id} en bucket privado'),
    ('documents','rejection_reason','Obligatorio al rechazar'),
    ('theory_access','external_user_ref','Usuario en plataforma externa; NUNCA contraseña'),
    ('theory_access','access_url','Enlace directo; por defecto school_settings.theory_platform_url'),
    ('theory_results','score','Aciertos'),('theory_results','total','Preguntas'),
    ('exams','result','ENUM-EXAM_RESULT'),
    ('audit_log','actor_profile_id','null = sistema/IA; sin FK'),('audit_log','actor_kind','ENUM-ACTOR_KIND'),
    ('audit_log','action','p.ej. lesson.cancel, payment.create'),('audit_log','entity','ENUM-ENTITY_REF'),
    ('audit_log','before','Estado anterior (solo campos relevantes)'),('audit_log','after','Estado posterior')
  ) as v(t, c, d)
  loop
    execute format('comment on column public.%I.%I is %L', r.t, r.c, r.d);
  end loop;
end $$;
