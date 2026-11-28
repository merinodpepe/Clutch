-- 20261128001100_helpers.sql — helpers de identidad y ámbito usados por vistas, funciones y políticas RLS.
-- Todos son SECURITY DEFINER con search_path vacío (se saltan RLS a propósito, para evitar recursión)
-- y SOLO devuelven datos sobre el usuario que llama (auth.uid()).

-- Claim del JWT (compatible con PostgREST antiguo y nuevo)
create function app.jwt_claim(p_name text) returns text
language sql stable set search_path = '' as $$
  select coalesce(
    nullif(current_setting('request.jwt.claim.' || p_name, true), ''),
    (nullif(current_setting('request.jwt.claims', true), '')::jsonb) ->> p_name)
$$;

-- ¿Backend de confianza? = rol de base de datos service_role (PostgREST lo fija tras validar el JWT)
-- o sesión administrativa directa (migraciones, SQL Editor, seed). `role` es el GUC que cambian
-- SET ROLE y PostgREST; no lo puede alterar un usuario `authenticated`.
create function app.is_service() returns boolean
language sql stable set search_path = '' as $$
  select coalesce(current_setting('role', true), 'none') in ('service_role', 'none', 'postgres', 'supabase_admin')
$$;

-- Quién actúa: 'ai_agent' si el backend firmó el JWT con el claim actor_kind=ai_agent;
-- 'system' si no hay usuario; 'user' en el resto. El usuario final no puede añadir claims a su JWT.
create function app.actor_kind() returns public.actor_kind
language sql stable set search_path = '' as $$
  select case
    when app.jwt_claim('actor_kind') = 'ai_agent' then 'ai_agent'::public.actor_kind
    when auth.uid() is null then 'system'::public.actor_kind
    else 'user'::public.actor_kind end
$$;

create function app.my_role() returns public.user_role
language sql stable security definer set search_path = '' as $$
  select p.role from public.profiles p
  where p.id = auth.uid() and p.is_active and p.deleted_at is null
$$;

-- is_staff = personal de gestión de la autoescuela = rol secretaria (el director está diferido; cuando exista, se amplía aquí).
create function app.is_staff()     returns boolean language sql stable set search_path = '' as $$ select coalesce(app.my_role() = 'secretaria', false) $$;
create function app.is_profesor()  returns boolean language sql stable set search_path = '' as $$ select coalesce(app.my_role() = 'profesor', false) $$;
create function app.is_alumno()    returns boolean language sql stable set search_path = '' as $$ select coalesce(app.my_role() = 'alumno', false) $$;

create function app.my_student_id() returns uuid
language sql stable security definer set search_path = '' as $$
  select s.id from public.students s
  where s.profile_id = auth.uid() and s.deleted_at is null
    and app.my_role() = 'alumno'
$$;

create function app.my_secretary_id() returns uuid
language sql stable security definer set search_path = '' as $$
  select s.id from public.secretaries s
  where s.profile_id = auth.uid() and s.deleted_at is null and s.is_active
    and app.my_role() = 'secretaria'
$$;

create function app.my_instructor_id() returns uuid
language sql stable security definer set search_path = '' as $$
  select i.id from public.instructors i
  where i.profile_id = auth.uid() and i.deleted_at is null and i.is_active
    and app.my_role() = 'profesor'
$$;

-- Ámbito `rel`: el profesor tiene o ha tenido prácticas con ese alumno.
create function app.instructor_has_student(p_student_id uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.lessons l
    where l.student_id = p_student_id
      and l.instructor_id = app.my_instructor_id()
      and l.deleted_at is null)
$$;

-- ¿Puede el usuario actual ver datos de este alumno? (staff: todos · alumno: él · profesor: rel)
create function app.can_read_student(p_student_id uuid) returns boolean
language sql stable set search_path = '' as $$
  select app.is_staff()
      or (app.is_alumno() and p_student_id = app.my_student_id())
      or (app.is_profesor() and app.instructor_has_student(p_student_id))
$$;

create function app.school_tz() returns text
language sql stable security definer set search_path = '' as $$
  select coalesce((select timezone from public.school_profile where id = 1), 'Europe/Madrid')
$$;

create function app.school_today() returns date
language sql stable set search_path = '' as $$
  select (now() at time zone app.school_tz())::date
$$;

-- Permiso de vehículo que corresponde a cada permiso de conducir
create function app.vehicle_type_for(p_license public.license_type) returns public.vehicle_type
language sql immutable set search_path = '' as $$
  select case
    when p_license in ('AM','A1','A2','A') then 'motorcycle'::public.vehicle_type
    when p_license in ('B','BE')           then 'car'::public.vehicle_type
    when p_license in ('C1','C','CE')      then 'truck'::public.vehicle_type
    else 'bus'::public.vehicle_type end
$$;

-- Evaluaciones: el alumno no lee la tabla (tiene notas internas) pero sí las puntuaciones de sus evaluaciones.
-- Estas funciones evitan depender del RLS de lesson_evaluations dentro de las políticas de lesson_evaluation_items.
create function app.evaluation_is_mine(p_evaluation_id uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.lesson_evaluations e
                 where e.id = p_evaluation_id and e.deleted_at is null
                   and (e.instructor_id = app.my_instructor_id() or e.student_id = app.my_student_id()))
$$;
create function app.evaluation_is_editable_by_me(p_evaluation_id uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.lesson_evaluations e join public.lessons l on l.id = e.lesson_id
                 where e.id = p_evaluation_id and e.instructor_id = app.my_instructor_id()
                   and l.ends_at + interval '48 hours' > now())
$$;
create function app.evaluation_is_by_me(p_evaluation_id uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.lesson_evaluations e
                 where e.id = p_evaluation_id and e.instructor_id = app.my_instructor_id())
$$;
