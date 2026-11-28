-- 01_test_helpers.sql: utilidades de test (schema test_support). El script lo elimina al terminar.
-- Cada assert emite NOTICE 'CLUTCH_TEST|PASS|nombre' o 'CLUTCH_TEST|FAIL|nombre|detalle'.
drop schema if exists test_support cascade;
create schema test_support;
grant usage on schema test_support to public;

create function test_support.check(p_name text, p_cond boolean, p_detail text default null)
returns void language plpgsql as $$
begin
  if coalesce(p_cond, false) then
    raise notice 'CLUTCH_TEST|PASS|%', p_name;
  else
    raise notice 'CLUTCH_TEST|FAIL|%|%', p_name, coalesce(p_detail, 'condición falsa/nula');
  end if;
end $$;

-- Cambia a un usuario autenticado (rol authenticated + claims). Local a la transacción.
create function test_support.login(p_uid uuid, p_extra jsonb default '{}'::jsonb)
returns void language plpgsql as $$
begin
  execute 'reset role';
  perform set_config('request.jwt.claims',
    (jsonb_build_object('sub', p_uid, 'role', 'authenticated') || p_extra)::text, true);
  execute 'set local role authenticated';
end $$;

create function test_support.as_anon() returns void language plpgsql as $$
begin
  execute 'reset role';
  perform set_config('request.jwt.claims', '{"role":"anon"}', true);
  execute 'set local role anon';
end $$;

create function test_support.as_service() returns void language plpgsql as $$
begin
  execute 'reset role';
  perform set_config('request.jwt.claims', '{"role":"service_role"}', true);
  execute 'set local role service_role';
end $$;

-- Superusuario sin JWT.
create function test_support.as_admin() returns void language plpgsql as $$
begin
  execute 'reset role';
  perform set_config('request.jwt.claims', '', true);
end $$;

-- Espera un error. p_state: SQLSTATE exacto (opcional); p_key: HINT exacto (opcional).
create function test_support.expect_error(p_name text, p_sql text, p_state text default null, p_key text default null)
returns void language plpgsql as $$
declare v_state text; v_hint text; v_msg text;
begin
  begin
    execute p_sql;
  exception when others then
    get stacked diagnostics v_state = returned_sqlstate, v_hint = pg_exception_hint, v_msg = message_text;
    if (p_state is null or v_state = p_state) and (p_key is null or v_hint = p_key) then
      raise notice 'CLUTCH_TEST|PASS|%', p_name;
    else
      raise notice 'CLUTCH_TEST|FAIL|%|error distinto: state=% hint=% msg=%', p_name, v_state, v_hint, v_msg;
    end if;
    return;
  end;
  raise notice 'CLUTCH_TEST|FAIL|%|se esperaba un error y no hubo ninguno', p_name;
end $$;

-- Sentencia DML: filas afectadas esperadas.
create function test_support.expect_affected(p_name text, p_sql text, p_expected bigint)
returns void language plpgsql as $$
declare v_n bigint;
begin
  execute p_sql;
  get diagnostics v_n = row_count;
  if v_n = p_expected then
    raise notice 'CLUTCH_TEST|PASS|%', p_name;
  else
    raise notice 'CLUTCH_TEST|FAIL|%|filas afectadas=% esperado=%', p_name, v_n, p_expected;
  end if;
exception when others then
  raise notice 'CLUTCH_TEST|FAIL|%|excepción: % (%)', p_name, sqlerrm, sqlstate;
end $$;

-- SELECT que devuelve una fila/columna; compara con esperado (texto).
create function test_support.expect_value(p_name text, p_sql text, p_expected text)
returns void language plpgsql as $$
declare v text;
begin
  execute p_sql into v;
  if v is not distinct from p_expected then
    raise notice 'CLUTCH_TEST|PASS|%', p_name;
  else
    raise notice 'CLUTCH_TEST|FAIL|%|valor=% esperado=%', p_name, v, p_expected;
  end if;
exception when others then
  raise notice 'CLUTCH_TEST|FAIL|%|excepción: % (%)', p_name, sqlerrm, sqlstate;
end $$;

-- Hora local Madrid + n días + h horas, como timestamptz.
create function test_support.at_local(p_days int, p_hour numeric)
returns timestamptz language sql stable as $$
  select ((date_trunc('day', now() at time zone 'Europe/Madrid') + make_interval(days => p_days) + make_interval(secs => (p_hour * 3600)::int))
          at time zone 'Europe/Madrid')
$$;

-- IDs fijos del seed.
create function test_support.id(p_key text) returns uuid language sql immutable as $$
  select case p_key
    when 'DIR'  then 'a1000000-0000-0000-0000-000000000001'
    when 'SEC'  then 'a1000000-0000-0000-0000-000000000002'
    when 'PRO1' then 'a1000000-0000-0000-0000-000000000011'
    when 'PRO2' then 'a1000000-0000-0000-0000-000000000012'
    when 'ALU1' then 'a1000000-0000-0000-0000-000000000021'
    when 'ALU2' then 'a1000000-0000-0000-0000-000000000022'
    when 'ALU3' then 'a1000000-0000-0000-0000-000000000023'
    when 'INS1' then 'a2000000-0000-0000-0000-000000000001'
    when 'INS2' then 'a2000000-0000-0000-0000-000000000002'
    when 'STU1' then 'a3000000-0000-0000-0000-000000000001'
    when 'STU2' then 'a3000000-0000-0000-0000-000000000002'
    when 'STU3' then 'a3000000-0000-0000-0000-000000000003'
    when 'STU4' then 'a3000000-0000-0000-0000-000000000004'
    when 'VEH1' then 'a4000000-0000-0000-0000-000000000001'
    when 'VEH2' then 'a4000000-0000-0000-0000-000000000002'
    when 'L1' then 'a5000000-0000-0000-0000-000000000001'
    when 'L2' then 'a5000000-0000-0000-0000-000000000002'
    when 'L3' then 'a5000000-0000-0000-0000-000000000003'
    when 'L4' then 'a5000000-0000-0000-0000-000000000004'
    when 'L5' then 'a5000000-0000-0000-0000-000000000005'
    when 'PK1' then 'a6000000-0000-0000-0000-000000000001'
    when 'PK2' then 'a6000000-0000-0000-0000-000000000002'
    when 'C1' then 'a7000000-0000-0000-0000-000000000001'
    when 'C2' then 'a7000000-0000-0000-0000-000000000002'
    when 'C3' then 'a7000000-0000-0000-0000-000000000003'
    when 'C4' then 'a7000000-0000-0000-0000-000000000004'
    when 'P1' then 'a8000000-0000-0000-0000-000000000001'
    when 'EV1' then 'aa000000-0000-0000-0000-000000000001'
    when 'WE2' then 'ab000000-0000-0000-0000-000000000002'
    when 'WE3' then 'ab000000-0000-0000-0000-000000000003'
    when 'M1' then 'ac000000-0000-0000-0000-000000000001'
  end::uuid
$$;

-- Crea (como admin) una práctica scheduled y devuelve su id.
create function test_support.mk_lesson(p_student text, p_instr text, p_start timestamptz,
                                       p_pack text default null, p_vehicle text default null)
returns uuid language plpgsql as $$
declare v_id uuid;
begin
  perform test_support.as_admin();
  insert into public.lessons (student_id, instructor_id, vehicle_id, pack_id, starts_at, ends_at, status, booking_source)
  values (test_support.id(p_student), test_support.id(p_instr),
          case when p_vehicle is null then null else test_support.id(p_vehicle) end,
          case when p_pack is null then null else test_support.id(p_pack) end,
          p_start, p_start + interval '45 minutes', 'scheduled', 'secretaria')
  returning id into v_id;
  return v_id;
end $$;
