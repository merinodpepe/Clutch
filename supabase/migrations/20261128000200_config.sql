-- 20261128000200_config.sql — MOD-CFG: ENT-SCH, ENT-USR, ENT-SET, ENT-PRC, ENT-AUD, y ENT-TPL (MOD-COM)

-- ENT-SCH · school_profile (singleton)
create table public.school_profile (
  id          smallint primary key default 1 check (id = 1),
  name        text not null,
  legal_name  text,
  tax_id      text,
  address     text, city text, postal_code text, province text,
  phone       text, email text,
  timezone    text not null default 'Europe/Madrid',
  logo_path   text,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now(),
  deleted_at  timestamptz
);

-- ENT-USR · profiles (id = auth.users.id)
create table public.profiles (
  id          uuid primary key references auth.users(id),
  role        public.user_role not null,
  full_name   text not null,
  email       text not null,
  phone       text,
  is_active   boolean not null default true,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now(),
  deleted_at  timestamptz
);
create unique index profiles_email_key on public.profiles (lower(email)) where deleted_at is null;
create index profiles_role_idx on public.profiles (role) where deleted_at is null;

-- ENT-SEC · secretaries (ficha de la persona de secretaría; 1–1 con profiles de rol 'secretaria')
create table public.secretaries (
  id          uuid primary key default gen_random_uuid(),
  profile_id  uuid not null references public.profiles(id),
  first_name  text not null,
  last_name   text not null,
  phone       text,
  is_active   boolean not null default true,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now(),
  deleted_at  timestamptz
);
create unique index secretaries_profile_key on public.secretaries (profile_id) where deleted_at is null;

-- ENT-SET · school_settings (singleton)
create table public.school_settings (
  id                              smallint primary key default 1 check (id = 1),
  default_lesson_minutes          integer not null default 45 check (default_lesson_minutes between 10 and 240),
  cancellation_notice_hours       integer not null default 24 check (cancellation_notice_hours >= 0),
  no_show_consumes_credit         boolean not null default true,
  late_cancellation_consumes_credit boolean not null default true,
  max_active_bookings_per_student integer not null default 3 check (max_active_bookings_per_student >= 1),
  booking_window_days             integer not null default 14 check (booking_window_days between 1 and 90),
  student_self_booking_enabled    boolean not null default true,
  waitlist_offer_expiry_minutes   integer not null default 30 check (waitlist_offer_expiry_minutes >= 1),
  waitlist_assignment_mode        public.waitlist_assignment not null default 'first_come',
  reminders_enabled               boolean not null default true,
  lesson_reminder_hours_before    integer not null default 24 check (lesson_reminder_hours_before >= 0),
  payment_reminder_days_after_due integer not null default 3 check (payment_reminder_days_after_due >= 0),
  document_expiry_alert_days      integer not null default 30 check (document_expiry_alert_days >= 0),
  vehicle_alert_days              integer not null default 30 check (vehicle_alert_days >= 0),
  business_hours                  jsonb,   -- {"1":{"open":"09:00","close":"20:00"},...} clave = día ISO 1..7; null = sin restricción
  theory_platform_name            text,
  theory_platform_url             text,
  created_at                      timestamptz not null default now(),
  updated_at                      timestamptz not null default now(),
  deleted_at                      timestamptz
);
-- La fila única de configuración existe siempre (todo por defecto); el alta de la autoescuela la edita.
insert into public.school_settings (id) values (1);

-- ENT-PRC · price_items
create table public.price_items (
  id               uuid primary key default gen_random_uuid(),
  code             text not null,
  name             text not null,
  kind             public.price_kind not null,
  amount_cents     integer not null check (amount_cents >= 0),
  lessons_included integer check (lessons_included > 0),
  license_type     public.license_type,
  is_active        boolean not null default true,
  created_at       timestamptz not null default now(),
  updated_at       timestamptz not null default now(),
  deleted_at       timestamptz,
  constraint price_items_pack_lessons check (kind <> 'pack' or lessons_included is not null)
);
create unique index price_items_code_key on public.price_items (code) where deleted_at is null;

-- ENT-TPL · message_templates
create table public.message_templates (
  id                 uuid primary key default gen_random_uuid(),
  code               text not null,
  channel            public.channel not null,
  body               text not null,
  meta_template_name text,
  is_active          boolean not null default true,
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  deleted_at         timestamptz
);
create unique index message_templates_code_key on public.message_templates (code) where deleted_at is null;

-- ENT-AUD · audit_log (solo inserción)
create table public.audit_log (
  id               uuid primary key default gen_random_uuid(),
  actor_profile_id uuid references public.profiles(id),
  actor_kind       public.actor_kind not null,
  action           text not null,
  entity           public.entity_ref not null,
  entity_id        uuid not null,
  before           jsonb,
  after            jsonb,
  created_at       timestamptz not null default now(),
  updated_at       timestamptz not null default now(),
  deleted_at       timestamptz
);
create index audit_log_entity_idx on public.audit_log (entity, entity_id, created_at desc);
create index audit_log_created_idx on public.audit_log (created_at desc);
create index audit_log_actor_idx on public.audit_log (actor_profile_id);

-- audit_log es inmutable: nadie (ni el propietario) actualiza ni borra filas.
create function app.audit_log_immutable() returns trigger language plpgsql as $$
begin
  raise exception 'audit_log is append-only' using errcode = '42501';
end $$;
create trigger audit_log_no_update before update or delete on public.audit_log
  for each row execute function app.audit_log_immutable();
create trigger audit_log_no_truncate before truncate on public.audit_log
  for each statement execute function app.audit_log_immutable();

create trigger school_profile_updated_at before update on public.school_profile for each row execute function app.set_updated_at();
create trigger secretaries_updated_at     before update on public.secretaries    for each row execute function app.set_updated_at();
create trigger profiles_updated_at       before update on public.profiles       for each row execute function app.set_updated_at();
create trigger school_settings_updated_at before update on public.school_settings for each row execute function app.set_updated_at();
create trigger price_items_updated_at    before update on public.price_items    for each row execute function app.set_updated_at();
create trigger message_templates_updated_at before update on public.message_templates for each row execute function app.set_updated_at();
