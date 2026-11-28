\o /dev/null
-- Lista de espera: ofertas, tokens de un solo uso, carreras entre aspirantes.
begin;
select test.reset();

-- Beto también se apunta a la lista (Carla ya está en el seed)
select test.login(test.id('u_beto'));
select test.affects($q$insert into public.waitlist_entries (student_id) values (test.id('s_beto'))$q$, 1, 'alumno: se apunta a la lista de espera');
select test.throws($q$insert into public.waitlist_entries (student_id) values (test.id('s_ana'))$q$, '42501', 'alumno: no apunta a otro');
select test.throws($q$insert into public.waitlist_entries (student_id, status) values (test.id('s_beto'), 'booked')$q$, '42501', 'alumno: no se apunta ya como "booked"');
select test.as_service();
select test.keep('e', id) from public.waitlist_entries where student_id = test.id('s_beto');
select test.keep('e', test.id('entry_carla'));

-- Secretaría crea la oferta y avisa a los dos
select test.login(test.id('u_sec'));
with ins as (insert into public.waitlist_offers (instructor_id, vehicle_id, starts_at, ends_at, expires_at, created_by_profile_id)
  values (test.id('ins2'), test.id('veh2'), test.slot(3, 11), test.slot(3, 11) + interval '45 minutes', now() + interval '30 minutes', test.id('u_sec')) returning id)
select test.keep('o', id) from ins;
create temp table tok (who text primary key, token text);
grant all on tok to public;
insert into tok select 'carla', public.create_waitlist_offer_recipient(test.ref('o',1), test.ref('e',2));
insert into tok select 'beto',  public.create_waitlist_offer_recipient(test.ref('o',1), test.ref('e',1));
select test.eq((select length(token) from tok where who = 'carla'), 64, 'token: 64 caracteres aleatorios');
select test.as_service();
select test.is_true((select token <> r.token_hash and r.token_hash = encode(sha256(convert_to(token, 'utf8')), 'hex')
                     from tok join public.waitlist_offer_recipients r on r.entry_id = test.ref('e',2) where who = 'carla') is not distinct from true, 'token: en BD solo se guarda el hash sha256');
select test.login(test.id('u_sec'));
select test.eq((select status::text from public.waitlist_entries where id = test.ref('e',2)), 'offered', 'aviso: la entrada pasa a "offered"');
select test.throws($q$select public.create_waitlist_offer_recipient(test.ref('o',1), test.ref('e',2))$q$, '23505', 'no se avisa dos veces al mismo alumno por la misma oferta');

-- Carla acepta con su token
select test.login(test.id('u_beto'));
select test.eq((select result from public.accept_waitlist_offer((select token from tok where who = 'carla'))), 'invalid', 'token de otra persona: invalid (no revela nada)');
select test.eq((select result from public.accept_waitlist_offer('no-existe')), 'invalid', 'token inexistente: invalid');
select test.eq((select result from public.accept_waitlist_offer(null)), 'invalid', 'token nulo: invalid');
select test.login(test.id('u_carla'));
select test.keep('res', lesson_id) from public.accept_waitlist_offer((select token from tok where who = 'carla'));
select test.is_true(test.last('res') is not null, 'aceptar: se crea la práctica');
select test.eq((select booking_source::text from public.lessons where id = test.last('res')), 'waitlist', 'aceptar: origen waitlist');
select test.eq((select status::text from public.waitlist_entries where id = test.ref('e',2)), 'booked', 'aceptar: la entrada pasa a booked');
select test.eq((select result from public.accept_waitlist_offer((select token from tok where who = 'carla'))), 'invalid', 'el enlace es de un solo uso');

-- Beto llega tarde
select test.login(test.id('u_beto'));
select test.eq((select result from public.accept_waitlist_offer((select token from tok where who = 'beto'))), 'too_late', 'otro aspirante llega tarde: too_late');
select test.login(test.id('u_sec'));
select test.eq((select status::text from public.waitlist_offers where id = test.ref('o',1)), 'filled', 'oferta: filled');
select test.eq((select filled_lesson_id from public.waitlist_offers where id = test.ref('o',1)), test.last('res'), 'oferta: apunta a la práctica creada');
select test.eq((select status::text from public.waitlist_entries where id = test.ref('e',1)), 'waiting', 'el que llegó tarde vuelve a la cola (waiting)');
select test.throws($q$select public.create_waitlist_offer_recipient(test.ref('o',1), test.ref('e',1))$q$, 'offer_not_open', 'no se avisa para una oferta ya cubierta');

-- Visibilidad
select test.login(test.id('u_carla'));
select test.rows($q$select 1 from public.v_my_waitlist_offers$q$, 1, 'alumno: ve su oferta (sin token)');
select test.is_true(not exists (select 1 from information_schema.columns where table_name = 'v_my_waitlist_offers' and column_name like '%token%'), 'alumno: la vista de ofertas no expone token');
select test.rows($q$select 1 from public.waitlist_offers$q$, 0, 'alumno: sin acceso a la tabla de ofertas');

-- Cancelar la entrada propia
select test.login(test.id('u_beto'));
select test.throws($q$update public.waitlist_entries set status = 'booked' where id = test.ref('e',1)$q$, 'student_can_only_cancel_waitlist_entry', 'alumno: solo puede cancelar su entrada');
select test.affects($q$update public.waitlist_entries set status = 'cancelled' where id = test.ref('e',1)$q$, 1, 'alumno: cancela su entrada');
select test.affects($q$update public.waitlist_entries set status = 'cancelled' where id = test.ref('e',2)$q$, 0, 'alumno: no toca entradas ajenas');

-- Ofertas caducadas
select test.login(test.id('u_sec'));
with ins as (insert into public.waitlist_offers (instructor_id, starts_at, ends_at, expires_at) values (test.id('ins2'), test.slot(4, 11), test.slot(4, 11) + interval '45 minutes', now() + interval '10 minutes') returning id)
select test.keep('o', id) from ins;
select test.as_service();
update public.waitlist_entries set status = 'waiting' where id = test.ref('e',1);
select test.login(test.id('u_sec'));
insert into tok select 'beto2', public.create_waitlist_offer_recipient(test.ref('o',2), test.ref('e',1));
select test.as_service();
update public.waitlist_offers set expires_at = now() - interval '1 minute' where id = test.ref('o',2);
select test.login(test.id('u_beto'));
select test.eq((select result from public.accept_waitlist_offer((select token from tok where who = 'beto2'))), 'expired', 'oferta caducada: expired');
select test.as_service();
select test.eq(public.expire_waitlist_offers(), 1, 'cron: caduca la oferta vencida y devuelve a la cola');

-- Aceptar cuando ya tiene otra práctica a esa hora: unavailable (y el aviso sigue vivo)
select test.as_service();
with ins as (insert into public.waitlist_offers (instructor_id, starts_at, ends_at, expires_at)
  select test.id('ins1'), starts_at, ends_at, now() + interval '30 minutes' from public.lessons where id = test.last('res') returning id)
select test.keep('o', id) from ins;
select test.as_service();
update public.waitlist_entries set status = 'waiting' where id = test.ref('e',2);
insert into tok select 'carla2', public.create_waitlist_offer_recipient(test.ref('o',3), test.ref('e',2));
select test.login(test.id('u_carla'));
select test.eq((select result from public.accept_waitlist_offer((select token from tok where who = 'carla2'))), 'unavailable', 'solape con otra práctica propia: unavailable');
select test.reset();
rollback;
