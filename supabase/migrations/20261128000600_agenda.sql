-- 20261128000600_agenda.sql — MOD-AGE: ENT-AVA, ENT-LES

-- ENT-AVA · instructor_availability
create table public.instructor_availability (
  id            uuid primary key default gen_random_uuid(),
  instructor_id uuid not null references public.instructors(id),
  kind          public.availability_kind not null,
  weekday       smallint check (weekday between 1 and 7),   -- 1=lunes … 7=domingo (ISO)
  start_time    time,
  end_time      time,
  valid_from    date,
  valid_until   date,
  starts_at     timestamptz,
  ends_at       timestamptz,
  reason        text,
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now(),
  deleted_at    timestamptz,
  constraint availability_shape check (
    (kind = 'recurring'
       and weekday is not null and start_time is not null and end_time is not null and end_time > start_time
       and valid_from is not null and (valid_until is null or valid_until >= valid_from)
       and starts_at is null and ends_at is null)
    or
    (kind in ('extra','block')
       and starts_at is not null and ends_at is not null and ends_at > starts_at
       and weekday is null and start_time is null and end_time is null))
);
create index availability_instructor_idx on public.instructor_availability (instructor_id) where deleted_at is null;

-- ENT-LES · lessons
create table public.lessons (
  id                     uuid primary key default gen_random_uuid(),
  student_id             uuid not null references public.students(id),
  instructor_id          uuid not null references public.instructors(id),
  vehicle_id             uuid references public.vehicles(id),
  pack_id                uuid references public.lesson_packs(id),
  starts_at              timestamptz not null,
  ends_at                timestamptz not null,
  status                 public.lesson_status not null default 'scheduled',
  pickup_location        text,
  late_minutes           integer check (late_minutes >= 0),
  booking_source         public.booking_source not null,
  booked_by_profile_id   uuid references public.profiles(id),
  cancelled_at           timestamptz,
  cancelled_by_profile_id uuid references public.profiles(id),
  cancellation_reason    text,
  consumes_credit        boolean,   -- resultado de cierre calculado por trigger; NO editable a mano
  created_at             timestamptz not null default now(),
  updated_at             timestamptz not null default now(),
  deleted_at             timestamptz,
  constraint lessons_time_order check (ends_at > starts_at),
  -- No solapamiento de profesor, vehículo y alumno entre prácticas programadas.
  constraint lessons_no_overlap_instructor exclude using gist (
    instructor_id with =, tstzrange(starts_at, ends_at) with &&)
    where (status = 'scheduled' and deleted_at is null),
  constraint lessons_no_overlap_vehicle exclude using gist (
    vehicle_id with =, tstzrange(starts_at, ends_at) with &&)
    where (status = 'scheduled' and deleted_at is null and vehicle_id is not null),
  constraint lessons_no_overlap_student exclude using gist (
    student_id with =, tstzrange(starts_at, ends_at) with &&)
    where (status = 'scheduled' and deleted_at is null)
);
create index lessons_student_idx on public.lessons (student_id, starts_at) where deleted_at is null;
create index lessons_instructor_idx on public.lessons (instructor_id, starts_at) where deleted_at is null;
create index lessons_vehicle_idx on public.lessons (vehicle_id);
create index lessons_pack_idx on public.lessons (pack_id);
create index lessons_booked_by_idx on public.lessons (booked_by_profile_id);
create index lessons_cancelled_by_idx on public.lessons (cancelled_by_profile_id);
create index lessons_starts_idx on public.lessons (starts_at) where status = 'scheduled' and deleted_at is null;

select app.attach_updated_at('public.instructor_availability');
select app.attach_updated_at('public.lessons');
