-- 20261128000800_waitlist.sql — MOD-WAI: ENT-WAI, ENT-WOF, ENT-WOR

-- ENT-WAI · waitlist_entries
create table public.waitlist_entries (
  id                       uuid primary key default gen_random_uuid(),
  student_id               uuid not null references public.students(id),
  status                   public.waitlist_status not null default 'waiting',
  preferred_instructor_id  uuid references public.instructors(id),
  preferred_weekdays       smallint[],
  preferred_time_ranges    jsonb,   -- [{"start":"HH:MM","end":"HH:MM"}]
  earliest_date            date,
  latest_date              date,
  resulting_lesson_id      uuid references public.lessons(id),
  created_at               timestamptz not null default now(),
  updated_at               timestamptz not null default now(),
  deleted_at               timestamptz,
  constraint waitlist_entries_dates check (latest_date is null or earliest_date is null or latest_date >= earliest_date),
  constraint waitlist_entries_weekdays check (preferred_weekdays is null or preferred_weekdays <@ array[1,2,3,4,5,6,7]::smallint[])
);
create index waitlist_entries_student_idx on public.waitlist_entries (student_id) where deleted_at is null;
create index waitlist_entries_status_idx on public.waitlist_entries (status, created_at) where deleted_at is null;
create index waitlist_entries_instructor_idx on public.waitlist_entries (preferred_instructor_id);
create index waitlist_entries_lesson_idx on public.waitlist_entries (resulting_lesson_id);

-- ENT-WOF · waitlist_offers
create table public.waitlist_offers (
  id                    uuid primary key default gen_random_uuid(),
  instructor_id         uuid not null references public.instructors(id),
  vehicle_id            uuid references public.vehicles(id),
  starts_at             timestamptz not null,
  ends_at               timestamptz not null,
  status                public.waitlist_offer_status not null default 'open',
  created_by_profile_id uuid references public.profiles(id),   -- null = automático
  expires_at            timestamptz not null,
  filled_lesson_id      uuid references public.lessons(id),
  created_at            timestamptz not null default now(),
  updated_at            timestamptz not null default now(),
  deleted_at            timestamptz,
  constraint waitlist_offers_time_order check (ends_at > starts_at),
  constraint waitlist_offers_filled check ((status = 'filled') = (filled_lesson_id is not null))
);
create index waitlist_offers_status_idx on public.waitlist_offers (status, expires_at) where deleted_at is null;
create index waitlist_offers_instructor_idx on public.waitlist_offers (instructor_id);
create index waitlist_offers_vehicle_idx on public.waitlist_offers (vehicle_id);
create index waitlist_offers_creator_idx on public.waitlist_offers (created_by_profile_id);
create index waitlist_offers_lesson_idx on public.waitlist_offers (filled_lesson_id);

-- ENT-WOR · waitlist_offer_recipients
-- token_hash = sha256 hex del token en claro. El token en claro SOLO existe en el enlace enviado al alumno.
create table public.waitlist_offer_recipients (
  id           uuid primary key default gen_random_uuid(),
  offer_id     uuid not null references public.waitlist_offers(id),
  entry_id     uuid not null references public.waitlist_entries(id),
  token_hash   text not null,
  message_id   uuid references public.messages(id),
  status       public.waitlist_recipient_status not null default 'notified',
  responded_at timestamptz,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  deleted_at   timestamptz,
  constraint waitlist_recipients_hash check (token_hash ~ '^[0-9a-f]{64}$')
);
create unique index waitlist_recipients_token_key on public.waitlist_offer_recipients (token_hash);
create unique index waitlist_recipients_offer_entry_key on public.waitlist_offer_recipients (offer_id, entry_id) where deleted_at is null;
create index waitlist_recipients_entry_idx on public.waitlist_offer_recipients (entry_id);
create index waitlist_recipients_message_idx on public.waitlist_offer_recipients (message_id);

select app.attach_updated_at('public.waitlist_entries');
select app.attach_updated_at('public.waitlist_offers');
select app.attach_updated_at('public.waitlist_offer_recipients');
