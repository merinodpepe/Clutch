-- 30_waitlist.sql: lista de espera con tokens de un solo uso.

begin;
do $$
declare v_offer uuid := gen_random_uuid(); v_r1 record; v_r2 record; r jsonb; v_lesson uuid; v_hash text;
begin
  perform test_support.as_admin();
  insert into public.waitlist_offers (id, instructor_id, starts_at, ends_at, expires_at)
  values (v_offer, test_support.id('INS2'), test_support.at_local(6, 16), test_support.at_local(6, 16.75), now() + interval '1 hour');
  perform test_support.login(test_support.id('SEC'));
  select * into v_r1 from public.create_waitlist_offer_recipient(v_offer, test_support.id('WE2'));
  select * into v_r2 from public.create_waitlist_offer_recipient(v_offer, test_support.id('WE3'));
  perform test_support.check('token en claro devuelto una vez (64 hex)', length(v_r1.token) = 64);
  perform test_support.as_admin();
  v_hash := encode(sha256(convert_to(v_r1.token, 'UTF8')), 'hex');
  perform test_support.check('solo se guarda sha256', (select token_hash from public.waitlist_offer_recipients where id = v_r1.recipient_id) = v_hash);
  perform test_support.check('el token en claro no está en BD', not exists (select 1 from public.waitlist_offer_recipients where token_hash = v_r1.token));
  perform test_support.check('entradas pasan a offered', (select count(*) from public.waitlist_entries where status = 'offered') = 2);
  -- visibilidad
  perform test_support.login(test_support.id('ALU2'));
  perform test_support.expect_value('alumno ve su destinatario', $q$select count(*)::text from public.waitlist_offer_recipients$q$, '1');
  perform test_support.expect_error('alumno no lee token_hash', $q$select token_hash from public.waitlist_offer_recipients$q$, '42501');
  perform test_support.expect_error('alumno no actualiza destinatarios', $q$update public.waitlist_offer_recipients set status = 'accepted'$q$, '42501');
  perform test_support.login(test_support.id('ALU1'));
  perform test_support.expect_value('otro alumno no ve destinatarios ajenos', $q$select count(*)::text from public.waitlist_offer_recipients$q$, '0');
  perform test_support.login(test_support.id('PRO1'));
  perform test_support.expect_value('profesor no ve destinatarios', $q$select count(*)::text from public.waitlist_offer_recipients$q$, '0');
  -- anon por token
  perform test_support.as_anon();
  r := public.get_waitlist_offer_by_token(v_r1.token);
  perform test_support.check('get por token: disponible', (r ->> 'available')::boolean and r ->> 'instructor_first_name' = 'Paula');
  perform test_support.expect_error('token inválido', $q$select public.get_waitlist_offer_by_token('xxxxxxxxxxxxxxxxxxxxxxxx')$q$, 'CL404', 'token_invalid');
  r := public.accept_waitlist_offer(v_r1.token);
  perform test_support.check('accept: accepted', r ->> 'result' = 'accepted');
  v_lesson := (r ->> 'lesson_id')::uuid;
  perform test_support.expect_error('token de un solo uso', format($f$select public.accept_waitlist_offer(%L)$f$, v_r1.token), 'CL410', 'token_used');
  r := public.accept_waitlist_offer(v_r2.token);
  perform test_support.check('first_come: el segundo recibe too_late', r ->> 'result' = 'too_late');
  perform test_support.as_admin();
  perform test_support.check('práctica creada vía waitlist', (select student_id = test_support.id('STU2') and booking_source = 'waitlist'
    and status = 'scheduled' and instructor_id = test_support.id('INS2') and pack_id = test_support.id('PK2') from public.lessons where id = v_lesson));
  perform test_support.check('reservar por lista de espera no consume crédito', (select consumes_credit is null from public.lessons where id = v_lesson));
  perform test_support.check('oferta filled', (select status = 'filled' and filled_lesson_id = v_lesson from public.waitlist_offers where id = v_offer));
  perform test_support.check('entrada ganadora booked', (select status = 'booked' and resulting_lesson_id = v_lesson from public.waitlist_entries where id = test_support.id('WE2')));
  perform test_support.check('destinatario perdedor too_late', (select status = 'too_late' from public.waitlist_offer_recipients where id = v_r2.recipient_id));
  perform test_support.check('perdedor sigue en lista (waiting)', (select status = 'waiting' from public.waitlist_entries where id = test_support.id('WE3')));
  perform test_support.as_anon();
  r := public.get_waitlist_offer_by_token(v_r2.token);
  perform test_support.check('get tras perder: no disponible', not (r ->> 'available')::boolean and r ->> 'recipient_status' = 'too_late');
end $$;
rollback;

-- caducidad
begin;
do $$
declare v_offer uuid := gen_random_uuid(); v_r record; r jsonb;
begin
  perform test_support.as_admin();
  insert into public.waitlist_offers (id, instructor_id, starts_at, ends_at, expires_at)
  values (v_offer, test_support.id('INS2'), test_support.at_local(7, 16), test_support.at_local(7, 16.75), now() + interval '1 hour');
  perform test_support.login(test_support.id('SEC'));
  select * into v_r from public.create_waitlist_offer_recipient(v_offer, test_support.id('WE3'));
  perform test_support.as_admin();
  update public.waitlist_offers set expires_at = now() - interval '1 minute' where id = v_offer;
  perform test_support.as_anon();
  perform test_support.check('get caducada: no disponible', not (public.get_waitlist_offer_by_token(v_r.token) ->> 'available')::boolean);
  r := public.accept_waitlist_offer(v_r.token);
  perform test_support.check('accept con oferta caducada: expired', r ->> 'result' = 'expired');
  perform test_support.as_admin();
  perform test_support.check('oferta, destinatario y entrada caducados/liberados', (select status = 'expired' from public.waitlist_offers where id = v_offer)
    and (select status = 'expired' from public.waitlist_offer_recipients where id = v_r.recipient_id)
    and (select status = 'waiting' from public.waitlist_entries where id = test_support.id('WE3')));
  perform test_support.check('no se creó práctica', not exists (select 1 from public.lessons where booking_source = 'waitlist'));
  perform test_support.login(test_support.id('SEC'));
  perform test_support.expect_error('no se avisa en oferta caducada', format($f$select * from public.create_waitlist_offer_recipient(%L, test_support.id('WE2'))$f$, v_offer), 'CL410', 'offer_closed');
end $$;
rollback;

-- permisos, rechazo, priority_order, solape de alumno, expire_waitlist_offers
begin;
do $$
declare v_offer uuid := gen_random_uuid(); v_offer2 uuid := gen_random_uuid(); v_r record; v_r2 record; r jsonb; n int;
begin
  perform test_support.as_admin();
  insert into public.waitlist_offers (id, instructor_id, starts_at, ends_at, expires_at)
  values (v_offer, test_support.id('INS2'), test_support.at_local(6, 16), test_support.at_local(6, 16.75), now() + interval '1 hour');
  perform test_support.login(test_support.id('ALU2'));
  perform test_support.expect_error('alumno no crea destinatarios', format($f$select * from public.create_waitlist_offer_recipient(%L, test_support.id('WE2'))$f$, v_offer), 'CL403', 'forbidden');
  perform test_support.login(test_support.id('PRO1'));
  perform test_support.expect_error('profesor no crea destinatarios', format($f$select * from public.create_waitlist_offer_recipient(%L, test_support.id('WE2'))$f$, v_offer), 'CL403', 'forbidden');
  perform test_support.login(test_support.id('ALU2'));
  perform test_support.expect_error('alumno no crea ofertas', $q$insert into public.waitlist_offers (instructor_id, starts_at, ends_at, expires_at) values (test_support.id('INS2'), now(), now() + interval '1 hour', now())$q$, '42501');
end $$;
rollback;

begin;
do $$
declare v_offer uuid := gen_random_uuid(); v_r record; v_r2 record; r jsonb;
begin
  perform test_support.as_admin();
  insert into public.waitlist_offers (id, instructor_id, starts_at, ends_at, expires_at)
  values (v_offer, test_support.id('INS2'), test_support.at_local(6, 16), test_support.at_local(6, 16.75), now() + interval '1 hour');
  perform test_support.login(test_support.id('SEC'));
  select * into v_r from public.create_waitlist_offer_recipient(v_offer, test_support.id('WE2'));
  perform test_support.as_anon();
  r := public.decline_waitlist_offer(v_r.token);
  perform test_support.check('decline: declined', r ->> 'result' = 'declined');
  perform test_support.expect_error('tras rechazar el token no sirve', format($f$select public.accept_waitlist_offer(%L)$f$, v_r.token), 'CL410', 'token_used');
  perform test_support.as_admin();
  perform test_support.check('decline libera la entrada', (select status = 'waiting' from public.waitlist_entries where id = test_support.id('WE2')));
  -- priority_order: un destinatario a la vez
  update public.school_settings set waitlist_assignment_mode = 'priority_order';
  perform test_support.login(test_support.id('SEC'));
  select * into v_r2 from public.create_waitlist_offer_recipient(v_offer, test_support.id('WE3'));
  perform test_support.expect_error('priority_order: uno a uno', format($f$select * from public.create_waitlist_offer_recipient(%L, test_support.id('WE2'))$f$, v_offer), 'CL422', 'previous_recipient_pending');
end $$;
rollback;

begin;
do $$
declare v_offer uuid := gen_random_uuid(); v_e uuid := gen_random_uuid(); v_r record;
begin
  perform test_support.as_admin();
  insert into public.waitlist_entries (id, student_id) values (v_e, test_support.id('STU1'));
  -- hueco que coincide con la práctica L2 del alumno 1 (con otro profesor)
  insert into public.waitlist_offers (id, instructor_id, starts_at, ends_at, expires_at)
  select v_offer, test_support.id('INS2'), starts_at, ends_at, now() + interval '1 hour' from public.lessons where id = test_support.id('L2');
  perform test_support.login(test_support.id('SEC'));
  select * into v_r from public.create_waitlist_offer_recipient(v_offer, v_e);
  perform test_support.as_anon();
  perform test_support.expect_error('aceptar con solape de alumno', format($f$select public.accept_waitlist_offer(%L)$f$, v_r.token), 'CL409', 'student_overlap');
  perform test_support.as_admin();
  perform test_support.check('solape: nada cambia (sigue notified)', (select status = 'notified' from public.waitlist_offer_recipients where id = v_r.recipient_id));
end $$;
rollback;

begin;
do $$
declare v_offer uuid := gen_random_uuid(); n int;
begin
  perform test_support.as_admin();
  insert into public.waitlist_offers (id, instructor_id, starts_at, ends_at, expires_at, status)
  values (v_offer, test_support.id('INS2'), test_support.at_local(6, 16), test_support.at_local(6, 16.75), now() - interval '5 minutes', 'open');
  perform test_support.login(test_support.id('SEC'));
  perform test_support.expect_error('expire solo backend (sin EXECUTE)', $q$select public.expire_waitlist_offers()$q$, '42501');
  perform test_support.as_service();
  n := public.expire_waitlist_offers();
  perform test_support.check('service_role caduca ofertas vencidas', n = 1);
  perform test_support.as_admin();
  perform test_support.check('oferta marcada expired', (select status = 'expired' from public.waitlist_offers where id = v_offer));
end $$;
rollback;

-- Lista de espera del alumno (C/R/U own, solo cancelar)
begin;
do $$
begin
  perform test_support.login(test_support.id('ALU1'));
  perform test_support.expect_affected('alumno se apunta a la lista', $q$insert into public.waitlist_entries (student_id, preferred_weekdays) values (test_support.id('STU1'), array[2,4]::smallint[])$q$, 1);
  perform test_support.expect_error('alumno no apunta a otro', $q$insert into public.waitlist_entries (student_id) values (test_support.id('STU2'))$q$, '42501');
  perform test_support.expect_error('alumno no se crea la entrada ya reservada', $q$insert into public.waitlist_entries (student_id, status) values (test_support.id('STU1'), 'booked')$q$, 'CL422', 'invalid_new_entry');
  perform test_support.login(test_support.id('ALU2'));
  perform test_support.expect_error('alumno no se marca como booked', $q$update public.waitlist_entries set status = 'booked' where id = test_support.id('WE2')$q$, 'CL403', 'invalid_status');
  perform test_support.expect_affected('alumno no toca entrada ajena', $q$update public.waitlist_entries set status = 'cancelled' where id = test_support.id('WE3')$q$, 0);
  perform test_support.expect_affected('alumno cancela su entrada', $q$update public.waitlist_entries set status = 'cancelled' where id = test_support.id('WE2')$q$, 1);
end $$;
rollback;
