-- 20261128000300_staff_vehicles.sql — MOD-STF: ENT-VEH, ENT-INS, ENT-VIN

-- ENT-VEH · vehicles
create table public.vehicles (
  id                    uuid primary key default gen_random_uuid(),
  plate                 text not null,
  brand                 text, model text,
  vehicle_type          public.vehicle_type not null,
  transmission          public.transmission not null,
  status                public.vehicle_status not null default 'available',
  itv_expires_at        date,
  insurance_expires_at  date,
  next_maintenance_at   date,
  odometer_km           integer check (odometer_km >= 0),
  created_at            timestamptz not null default now(),
  updated_at            timestamptz not null default now(),
  deleted_at            timestamptz
);
create unique index vehicles_plate_key on public.vehicles (upper(plate)) where deleted_at is null;

-- ENT-INS · instructors
create table public.instructors (
  id                 uuid primary key default gen_random_uuid(),
  profile_id         uuid not null references public.profiles(id),
  first_name         text not null,
  last_name          text not null,
  phone              text,
  license_types      public.license_type[] not null check (cardinality(license_types) > 0),
  default_vehicle_id uuid references public.vehicles(id),
  is_active          boolean not null default true,
  color              text,
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  deleted_at         timestamptz
);
create unique index instructors_profile_key on public.instructors (profile_id) where deleted_at is null;
create index instructors_default_vehicle_idx on public.instructors (default_vehicle_id);

-- ENT-VIN · vehicle_incidents
create table public.vehicle_incidents (
  id                   uuid primary key default gen_random_uuid(),
  vehicle_id           uuid not null references public.vehicles(id),
  reported_by_profile_id uuid not null references public.profiles(id),
  kind                 public.incident_kind not null,
  description          text,
  odometer_km          integer check (odometer_km >= 0),
  reported_at          timestamptz not null default now(),
  resolved_at          timestamptz,
  created_at           timestamptz not null default now(),
  updated_at           timestamptz not null default now(),
  deleted_at           timestamptz
);
create index vehicle_incidents_vehicle_idx on public.vehicle_incidents (vehicle_id);
create index vehicle_incidents_reporter_idx on public.vehicle_incidents (reported_by_profile_id);

select app.attach_updated_at('public.vehicles');
select app.attach_updated_at('public.instructors');
select app.attach_updated_at('public.vehicle_incidents');
