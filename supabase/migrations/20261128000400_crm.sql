-- 20261128000400_crm.sql — MOD-CRM: ENT-LEA, ENT-STU

-- ENT-LEA · leads (la FK converted_student_id se añade tras crear students: dependencia circular)
create table public.leads (
  id                    uuid primary key default gen_random_uuid(),
  full_name             text not null,
  phone                 text, email text,
  source                public.lead_source not null,
  status                public.lead_status not null default 'new',
  license_type_interest public.license_type,
  assigned_to_profile_id uuid references public.profiles(id),
  next_follow_up_at     timestamptz,
  converted_student_id  uuid,
  notes                 text,
  created_at            timestamptz not null default now(),
  updated_at            timestamptz not null default now(),
  deleted_at            timestamptz
);
create index leads_assigned_idx on public.leads (assigned_to_profile_id);
create index leads_status_idx on public.leads (status) where deleted_at is null;

-- ENT-STU · students
create table public.students (
  id                     uuid primary key default gen_random_uuid(),
  profile_id             uuid references public.profiles(id),
  lead_id                uuid references public.leads(id),
  first_name             text not null,
  last_name              text not null,
  national_id            text,
  birth_date             date,
  phone                  text not null,
  email                  text,
  address                text, city text, postal_code text,
  license_type           public.license_type not null,
  transmission_preference public.transmission,
  status                 public.student_status not null default 'active',
  enrolled_at            date not null default current_date,
  assigned_instructor_id uuid references public.instructors(id),
  whatsapp_opt_in        boolean not null default false,
  notes                  text,
  created_at             timestamptz not null default now(),
  updated_at             timestamptz not null default now(),
  deleted_at             timestamptz
);
create unique index students_profile_key on public.students (profile_id) where profile_id is not null and deleted_at is null;
create unique index students_national_id_key on public.students (upper(national_id)) where national_id is not null and deleted_at is null;
create index students_status_idx on public.students (status) where deleted_at is null;
create index students_instructor_idx on public.students (assigned_instructor_id);
create index students_lead_idx on public.students (lead_id);

alter table public.leads
  add constraint leads_converted_student_fk foreign key (converted_student_id) references public.students(id);
create index leads_converted_student_idx on public.leads (converted_student_id);

select app.attach_updated_at('public.leads');
select app.attach_updated_at('public.students');
