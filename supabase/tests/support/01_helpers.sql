-- Helpers de aserción para los tests SQL. Cada aserción emite 'PASS: <nombre>' o lanza 'FAIL: <nombre>'.
create schema test;
grant usage on schema test to public;

create function test.reset() returns void language plpgsql as $$
begin
  reset role;
  perform set_config('request.jwt.claims', '', false);
  perform set_config('request.jwt.claim.sub', '', false);
  perform set_config('request.jwt.claim.role', '', false);
end $$;

-- Actúa como un usuario autenticado de la app. p_claims permite añadir claims (p. ej. actor_kind).
create function test.login(p_uid uuid, p_claims jsonb default '{}') returns void language plpgsql as $$
begin
  perform test.reset();
  perform set_config('request.jwt.claims', (jsonb_build_object('sub', p_uid, 'role', 'authenticated') || p_claims)::text, false);
  perform set_config('request.jwt.claim.sub', p_uid::text, false);
  perform set_config('request.jwt.claim.role', 'authenticated', false);
  set role authenticated;
end $$;

create function test.as_service() returns void language plpgsql as $$
begin
  perform test.reset();
  perform set_config('request.jwt.claims', '{"role":"service_role"}', false);
  perform set_config('request.jwt.claim.role', 'service_role', false);
  set role service_role;
end $$;

create function test.as_anon() returns void language plpgsql as $$
begin
  perform test.reset();
  perform set_config('request.jwt.claims', '{"role":"anon"}', false);
  set role anon;
end $$;

create function test.is_true(p_cond boolean, p_name text) returns void language plpgsql as $$
begin
  if p_cond is true then raise notice 'PASS: %', p_name;
  else raise exception 'FAIL: %', p_name; end if;
end $$;

create function test.eq(p_actual anyelement, p_expected anyelement, p_name text) returns void language plpgsql as $$
begin
  if p_actual is not distinct from p_expected then raise notice 'PASS: %', p_name;
  else raise exception 'FAIL: % (esperado %, obtenido %)', p_name, p_expected, p_actual; end if;
end $$;

-- La sentencia debe fallar y el mensaje (o SQLSTATE) debe contener p_expected.
create function test.throws(p_sql text, p_expected text, p_name text) returns void language plpgsql as $$
begin
  begin
    execute p_sql;
  exception when others then
    if sqlerrm like '%' || p_expected || '%' or sqlstate = p_expected then
      raise notice 'PASS: %', p_name; return;
    end if;
    raise exception 'FAIL: % (error inesperado: [%] %)', p_name, sqlstate, sqlerrm;
  end;
  raise exception 'FAIL: % (no lanzó error; se esperaba %)', p_name, p_expected;
end $$;

-- La sentencia (select) debe devolver exactamente p_expected filas.
create function test.rows(p_sql text, p_expected bigint, p_name text) returns void language plpgsql as $$
declare n bigint;
begin
  execute 'select count(*) from (' || p_sql || ') q' into n;
  if n = p_expected then raise notice 'PASS: %', p_name;
  else raise exception 'FAIL: % (esperadas % filas, obtenidas %)', p_name, p_expected, n; end if;
end $$;

-- UPDATE/DELETE bajo RLS: debe afectar a p_expected filas.
create function test.affects(p_sql text, p_expected bigint, p_name text) returns void language plpgsql as $$
declare n bigint;
begin
  execute p_sql; get diagnostics n = row_count;
  if n = p_expected then raise notice 'PASS: %', p_name;
  else raise exception 'FAIL: % (afectadas % filas, esperadas %)', p_name, n, p_expected; end if;
end $$;

-- Ids fijos del seed (supabase/seed.sql)
create table test.ids (name text primary key, id uuid not null);
insert into test.ids values
 ('u_sec','a0000000-0000-4000-8000-000000000002'),('u_sec2','a0000000-0000-4000-8000-000000000003'),
 ('sec1','a1000000-0000-4000-8000-000000000001'),
 ('u_pro1','a0000000-0000-4000-8000-000000000011'),('u_pro2','a0000000-0000-4000-8000-000000000012'),
 ('u_ana','a0000000-0000-4000-8000-000000000021'),('u_beto','a0000000-0000-4000-8000-000000000022'),('u_carla','a0000000-0000-4000-8000-000000000023'),
 ('ins1','b0000000-0000-4000-8000-000000000001'),('ins2','b0000000-0000-4000-8000-000000000002'),
 ('s_ana','c0000000-0000-4000-8000-000000000001'),('s_beto','c0000000-0000-4000-8000-000000000002'),
 ('s_carla','c0000000-0000-4000-8000-000000000003'),('s_dani','c0000000-0000-4000-8000-000000000004'),
 ('veh1','d0000000-0000-4000-8000-000000000001'),('veh2','d0000000-0000-4000-8000-000000000002'),('veh_moto','d0000000-0000-4000-8000-000000000003'),
 ('charge_matricula','f0000000-0000-4000-8000-000000000001'),('charge_bono','f0000000-0000-4000-8000-000000000002'),('charge_beto','f0000000-0000-4000-8000-000000000003'),
 ('pack_ana','f1000000-0000-4000-8000-000000000001'),('eval1','f3000000-0000-4000-8000-000000000001'),
 ('entry_carla','f4000000-0000-4000-8000-000000000001');
grant select on test.ids to public;
create function test.id(p_name text) returns uuid language sql stable as $$ select id from test.ids where name = p_name $$;

-- Instante local (Europe/Madrid) del primer día con ese día ISO (1=lunes…7) que esté al menos p_min_days en el futuro.
create function test.slot(p_isodow int, p_hour int, p_min_days int default 2, p_min int default 0) returns timestamptz
language sql stable as $$
  select (d + make_time(p_hour, p_min, 0)) at time zone 'Europe/Madrid'
  from (select ((now() at time zone 'Europe/Madrid')::date + g) as d
        from generate_series(p_min_days, p_min_days + 6) g
        where extract(isodow from (now() at time zone 'Europe/Madrid')::date + g) = p_isodow limit 1) x
$$;

-- Referencias a filas creadas durante un test (uuid no tiene max/min): keep('x', id) y ref('x', n) / last('x')
create table test.refs (tag text not null, n int not null, id uuid not null, primary key (tag, n));
grant all on test.refs to public;
create function test.keep(p_tag text, p_id uuid) returns void language sql as $$
  insert into test.refs select p_tag, coalesce(max(n), 0) + 1, p_id from test.refs where tag = p_tag $$;
create function test.ref(p_tag text, p_n int) returns uuid language sql stable as $$ select id from test.refs where tag = p_tag and n = p_n $$;
create function test.last(p_tag text) returns uuid language sql stable as $$ select id from test.refs where tag = p_tag order by n desc limit 1 $$;
