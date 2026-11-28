-- 20261128001000_documents_theory_exams.sql — MOD-DOC: ENT-DOC · MOD-THE: ENT-THA, ENT-THR · MOD-EXA: ENT-EXA

create table public.documents (
  id                     uuid primary key default gen_random_uuid(),
  student_id             uuid not null references public.students(id),
  doc_type               public.document_type not null,
  status                 public.document_status not null default 'missing',
  file_path              text,        -- ruta en Storage: {student_id}/{document_id}
  expires_at             date,
  uploaded_by_profile_id uuid references public.profiles(id),
  reviewed_by_profile_id uuid references public.profiles(id),
  reviewed_at            timestamptz,
  rejection_reason       text,
  created_at             timestamptz not null default now(),
  updated_at             timestamptz not null default now(),
  deleted_at             timestamptz,
  constraint documents_file_required check (status in ('missing','rejected') or file_path is not null),
  -- La ruta SIEMPRE es {student_id}/{document_id}: un alumno no puede apuntar a ficheros de otro.
  constraint documents_path_shape check (file_path is null or file_path = student_id::text || '/' || id::text)
);
-- Un documento por tipo y alumno (salvo 'other', que admite varios)
create unique index documents_student_type_key on public.documents (student_id, doc_type)
  where doc_type <> 'other' and deleted_at is null;
create index documents_student_idx on public.documents (student_id) where deleted_at is null;
create index documents_uploader_idx on public.documents (uploaded_by_profile_id);
create index documents_reviewer_idx on public.documents (reviewed_by_profile_id);
create index documents_expiry_idx on public.documents (expires_at) where expires_at is not null and deleted_at is null;

create table public.theory_access (
  id                uuid primary key default gen_random_uuid(),
  student_id        uuid not null unique references public.students(id),
  external_user_ref text,       -- usuario/ID en la plataforma externa. NUNCA contraseñas.
  access_url        text,
  status            public.theory_access_status not null default 'pending',
  activated_at      timestamptz,
  created_at        timestamptz not null default now(),
  updated_at        timestamptz not null default now(),
  deleted_at        timestamptz
);

create table public.theory_results (
  id                       uuid primary key default gen_random_uuid(),
  student_id               uuid not null references public.students(id),
  taken_at                 timestamptz not null,
  score                    integer not null check (score >= 0),
  total                    integer not null check (total > 0),
  passed                   boolean not null,
  source                   public.theory_source not null,
  registered_by_profile_id uuid references public.profiles(id),
  created_at               timestamptz not null default now(),
  updated_at               timestamptz not null default now(),
  deleted_at               timestamptz,
  constraint theory_results_score check (score <= total)
);
create index theory_results_student_idx on public.theory_results (student_id, taken_at desc) where deleted_at is null;
create index theory_results_registered_by_idx on public.theory_results (registered_by_profile_id);

create table public.exams (
  id           uuid primary key default gen_random_uuid(),
  student_id   uuid not null references public.students(id),
  exam_type    public.exam_type not null,
  scheduled_at timestamptz,
  location     text,
  result       public.exam_result not null default 'pending',
  notes        text,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  deleted_at   timestamptz
);
create index exams_student_idx on public.exams (student_id) where deleted_at is null;

select app.attach_updated_at('public.documents');
select app.attach_updated_at('public.theory_access');
select app.attach_updated_at('public.theory_results');
select app.attach_updated_at('public.exams');
