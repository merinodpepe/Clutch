-- 20261128000900_evaluations.sql — MOD-EVA: ENT-EVA, ENT-EVI

create table public.lesson_evaluations (
  id                       uuid primary key default gen_random_uuid(),
  lesson_id                uuid not null unique references public.lessons(id),
  instructor_id            uuid not null references public.instructors(id),
  student_id               uuid not null references public.students(id),
  overall_score            smallint not null check (overall_score between 1 and 5),
  comment_for_student      text,
  internal_notes           text,   -- solo staff; el alumno lee la vista v_my_evaluations
  ready_for_exam_proposed  boolean not null default false,
  created_at               timestamptz not null default now(),
  updated_at               timestamptz not null default now(),
  deleted_at               timestamptz
);
create index lesson_evaluations_student_idx on public.lesson_evaluations (student_id) where deleted_at is null;
create index lesson_evaluations_instructor_idx on public.lesson_evaluations (instructor_id);

create table public.lesson_evaluation_items (
  id            uuid primary key default gen_random_uuid(),
  evaluation_id uuid not null references public.lesson_evaluations(id),
  skill         public.skill not null,
  score         smallint not null check (score between 1 and 5),
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now(),
  deleted_at    timestamptz,
  unique (evaluation_id, skill)
);

select app.attach_updated_at('public.lesson_evaluations');
select app.attach_updated_at('public.lesson_evaluation_items');
