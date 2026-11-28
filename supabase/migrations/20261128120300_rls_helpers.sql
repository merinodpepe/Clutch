-- 20261128120300_rls_helpers.sql
-- Capa 4: helpers de identidad/rol usados por vistas, políticas y funciones.
-- SECURITY DEFINER + STABLE + search_path vacío + nombres cualificados.
-- Usuario inactivo o borrado => sin acceso (todos devuelven null/false).
-- Van ANTES de las vistas porque las vistas security_invoker los usan.

create or replace function public.current_app_role()
returns public.app_role
language sql stable security definer set search_path = ''
as $$
  select p.role from public.profiles p
  where p.id = auth.uid() and p.is_active and p.deleted_at is null
$$;

create or replace function public.is_staff()
returns boolean
language sql stable security definer set search_path = ''
as $$ select coalesce(public.current_app_role() in ('director', 'secretaria'), false) $$;

create or replace function public.is_director()
returns boolean
language sql stable security definer set search_path = ''
as $$ select coalesce(public.current_app_role() = 'director', false) $$;

create or replace function public.is_secretaria()
returns boolean
language sql stable security definer set search_path = ''
as $$ select coalesce(public.current_app_role() = 'secretaria', false) $$;

-- students.id del alumno autenticado (solo rol alumno).
create or replace function public.current_student_id()
returns uuid
language sql stable security definer set search_path = ''
as $$
  select s.id from public.students s
  where s.profile_id = auth.uid() and s.deleted_at is null
    and public.current_app_role() = 'alumno'
  limit 1
$$;

-- instructors.id del profesor autenticado (solo rol profesor).
create or replace function public.current_instructor_id()
returns uuid
language sql stable security definer set search_path = ''
as $$
  select i.id from public.instructors i
  where i.profile_id = auth.uid() and i.deleted_at is null
    and public.current_app_role() = 'profesor'
  limit 1
$$;

-- Alcance "rel": el profesor tiene o ha tenido prácticas (no borradas) con el alumno.
create or replace function public.instructor_has_student(p_student_id uuid)
returns boolean
language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1 from public.lessons l
    where l.student_id = p_student_id
      and l.instructor_id = public.current_instructor_id()
      and l.deleted_at is null
  )
$$;

-- Zona horaria y fecha local de la autoescuela (singleton).
create or replace function public.school_timezone()
returns text
language sql stable security definer set search_path = ''
as $$ select coalesce((select s.timezone from public.schools s where s.deleted_at is null limit 1), 'Europe/Madrid') $$;

create or replace function public.school_local_date()
returns date
language sql stable security definer set search_path = ''
as $$ select (now() at time zone public.school_timezone())::date $$;

-- ¿ts cae hoy (día local de la autoescuela)? Para "ENT-PAY U/D solo mismo día".
create or replace function public.same_school_day(p_ts timestamptz)
returns boolean
language sql stable security definer set search_path = ''
as $$ select (p_ts at time zone public.school_timezone())::date = public.school_local_date() $$;

-- ¿El caller es el backend (service_role / propietario / conexión sin JWT de usuario)?
create or replace function public.is_service_caller()
returns boolean
language sql stable set search_path = ''
as $$
  select auth.uid() is null
     and (coalesce(nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'role', '') = 'service_role'
          or session_user in ('postgres', 'service_role', 'supabase_admin'))
$$;

-- Actor para auditoría: sin usuario => system; claim JWT actor_kind=ai_agent => ai_agent.
create or replace function public.current_actor_kind()
returns public.actor_kind
language sql stable set search_path = ''
as $$
  select case
    when auth.uid() is null then 'system'
    when coalesce(auth.jwt() ->> 'actor_kind', '') = 'ai_agent' then 'ai_agent'
    else 'user'
  end::public.actor_kind
$$;

do $$
declare f text;
begin
  foreach f in array array[
    'current_app_role()','is_staff()','is_director()','is_secretaria()','current_student_id()',
    'current_instructor_id()','instructor_has_student(uuid)','school_timezone()','school_local_date()',
    'same_school_day(timestamptz)','is_service_caller()','current_actor_kind()']
  loop
    execute format('revoke all on function public.%s from public, anon, authenticated', f);
    execute format('grant execute on function public.%s to authenticated, service_role', f);
  end loop;
end $$;
