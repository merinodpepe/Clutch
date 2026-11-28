-- 20261128120000_extensions_helpers.sql
-- Capa 1: extensiones y funciones técnicas genéricas (no son datos de negocio).
-- Una base de datos por autoescuela (sin school_id en ninguna tabla).
-- Fuente de verdad del modelo: core/ (ver docs/database/README.md).

-- En Supabase las extensiones viven en el schema `extensions`.
create schema if not exists extensions;
create extension if not exists pgcrypto  with schema extensions;  -- gen_random_bytes(), crypt() (seed)
create extension if not exists btree_gist with schema extensions; -- exclusion constraints (uuid + tstzrange)

-- Error de negocio con código estable.
--   p_code: SQLSTATE propio (clase 'CL'): CL401 no autenticado, CL403 prohibido,
--           CL404 no encontrado, CL409 conflicto (solapamiento), CL410 token/oferta ya no válida,
--           CL422 regla de negocio incumplida.
--   p_key : clave máquina estable (va en HINT) para que UI/agente IA distingan el motivo.
create or replace function public.clutch_error(p_code text, p_key text, p_message text)
returns void
language plpgsql
set search_path = ''
as $$
begin
  raise exception '%', p_message using errcode = p_code, hint = p_key;
end;
$$;

-- Trigger genérico: mantiene updated_at.
create or replace function public.set_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

-- Trigger genérico: el id de una fila es inmutable.
create or replace function public.forbid_identity_change()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.id is distinct from old.id then
    raise exception 'El id de una fila es inmutable' using errcode = 'CL422', hint = 'immutable_id';
  end if;
  return new;
end;
$$;

-- true cuando la sentencia la lanza un usuario final (rol de Postgres authenticated/anon).
-- Dentro de funciones SECURITY DEFINER current_user es el propietario => false.
-- Los triggers "guard" restringen solo a usuarios finales; el backend (service_role,
-- propietario, funciones de negocio) no queda restringido por ellos.
create or replace function public.is_end_user()
returns boolean
language sql
stable
set search_path = ''
as $$ select current_user in ('authenticated', 'anon') $$;

-- Funciones técnicas: nadie las ejecuta a mano (los triggers no comprueban EXECUTE).
revoke all on function public.clutch_error(text, text, text)  from public, anon, authenticated;
revoke all on function public.set_updated_at()                from public, anon, authenticated;
revoke all on function public.forbid_identity_change()        from public, anon, authenticated;
revoke all on function public.is_end_user() from public;
grant execute on function public.is_end_user() to authenticated, anon, service_role;
