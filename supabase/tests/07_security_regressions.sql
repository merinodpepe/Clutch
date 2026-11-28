\o /dev/null
-- Regresiones de la auditoría de seguridad (migración 20261128001700_security_fixes.sql).
begin;
select test.reset();

-- [A1] el alumno no elige vehículo: se ignora y se asigna uno válido
select test.as_service();
update public.vehicles set status = 'in_maintenance' where id = test.id('veh2');
select test.login(test.id('u_ana'));
select test.keep('l', public.book_lesson(test.id('s_ana'), test.id('ins1'), test.slot(2, 10), test.id('veh_moto')));
select test.eq((select vehicle_id from public.lessons where id = test.last('l')), test.id('veh1'), 'A1: el vehículo pedido por el alumno (moto/taller) se ignora; se asigna uno válido');

-- [M5] bono ajeno y autoría
select test.login(test.id('u_sec'));
select test.throws($q$insert into public.lessons (student_id, instructor_id, starts_at, ends_at, status, booking_source, pack_id) values (test.id('s_beto'), test.id('ins2'), now() - interval '2 hours', now() - interval '1 hour', 'completed', 'secretaria', test.id('pack_ana'))$q$, 'pack_student_mismatch', 'M5: no se vincula el bono de otro alumno');
with ins as (insert into public.lessons (student_id, instructor_id, starts_at, ends_at, booking_source, booked_by_profile_id)
  values (test.id('s_beto'), test.id('ins2'), test.slot(4, 10), test.slot(4, 10) + interval '45 minutes', 'alumno_portal', test.id('u_beto')) returning id)
select test.keep('l', id) from ins;
select test.eq((select booking_source::text || '/' || booked_by_profile_id::text from public.lessons where id = test.last('l')), 'secretaria/' || test.id('u_sec')::text, 'M5: origen y autoría no falsificables por el cliente');

-- [M3] recibo, external_ref y fecha
with ins as (insert into public.payments (student_id, amount_cents, method, registered_by_profile_id, receipt_number, external_ref)
  values (test.id('s_beto'), 100, 'cash', test.id('u_sec'), 'R-2026-000003', 'pi_forzado') returning id)
select test.keep('pay', id) from ins;
select test.is_true((select receipt_number <> 'R-2026-000003' and external_ref is null from public.payments where id = test.last('pay')), 'M3: recibo y external_ref los pone el servidor');
select test.throws($q$insert into public.payments (student_id, amount_cents, method, registered_by_profile_id, paid_at) values (test.id('s_beto'), 100, 'cash', test.id('u_sec'), now() - interval '400 days')$q$, 'paid_at_out_of_range', 'M3: fecha de pago retroactiva acotada');

-- [M4] audit_log sin texto libre
select test.login(test.id('u_ana'));
select public.cancel_lesson(test.ref('l',1), 'Baja médica: ansiedad');
select test.login(test.id('u_sec'));
select test.eq((select count(*) from public.audit_log where after::text like '%ansiedad%' or after::text like '%pi_forzado%'), 0::bigint, 'M4: el audit_log no copia motivos de cancelación ni refs de pasarela');

-- [M6] teléfono duplicado
select test.login(test.id('u_ana'));
select test.throws($q$select public.update_my_contact(p_phone => '600 000 022')$q$, 'phone_in_use', 'M6: no se puede usar el teléfono de otro alumno');

-- [B1] evaluación fuera de plazo
select test.as_service();
with ins as (insert into public.lessons (student_id, instructor_id, starts_at, ends_at, status, booking_source)
  values (test.id('s_ana'), test.id('ins1'), now() - interval '60 days', now() - interval '60 days' + interval '45 minutes', 'completed', 'secretaria') returning id)
select test.keep('old', id) from ins;
select test.login(test.id('u_pro1'));
select test.throws($q$insert into public.lesson_evaluations (lesson_id, instructor_id, student_id, overall_score) values (test.last('old'), test.id('ins1'), test.id('s_ana'), 4)$q$, '42501', 'B1: no se evalúa una práctica de hace 60 días');

-- [B2] el alumno no falsea la revisión al subir un documento nuevo
select test.login(test.id('u_ana'));
with ins as (insert into public.documents (id, student_id, doc_type, status, file_path, reviewed_by_profile_id, reviewed_at, expires_at)
  values ('11111111-1111-4111-8111-111111111111', test.id('s_ana'), 'other', 'uploaded', test.id('s_ana')::text || '/11111111-1111-4111-8111-111111111111', test.id('u_sec'), now(), '2099-01-01') returning id)
select test.keep('d', id) from ins;
select test.is_true((select reviewed_by_profile_id is null and reviewed_at is null and expires_at is null from public.documents where id = test.last('d')), 'B2: campos de revisión y caducidad anulados en la subida del alumno');

-- [B4] oferta con entrada cancelada
select test.as_service();
with o as (insert into public.waitlist_offers (instructor_id, starts_at, ends_at, expires_at) values (test.id('ins2'), test.slot(5, 11), test.slot(5, 11) + interval '45 minutes', now() + interval '30 minutes') returning id)
select test.keep('o', id) from o;
create temp table tk (t text); grant all on tk to public;
insert into tk select public.create_waitlist_offer_recipient(test.last('o'), test.id('entry_carla'));
select test.login(test.id('u_carla'));
update public.waitlist_entries set status = 'cancelled' where id = test.id('entry_carla');
select test.eq((select result from public.accept_waitlist_offer((select t from tk))), 'invalid', 'B4: una entrada cancelada no puede aceptar la oferta');

-- [B7] límite de disponibilidad
select test.as_service();
select test.throws($q$insert into public.instructor_availability (instructor_id, kind, starts_at, ends_at) select test.id('ins1'), 'block', now() + make_interval(days => g), now() + make_interval(days => g, hours => 1) from generate_series(1, 500) g$q$, 'availability_limit_reached', 'B7: máximo 400 filas de disponibilidad por profesor');

-- [B8] privilegios por defecto
select test.is_true(not exists (select 1 from pg_default_acl d, aclexplode(d.defaclacl) a where d.defaclnamespace = 'public'::regnamespace and a.grantee = (select oid from pg_roles where rolname = 'anon')), 'B8: anon no recibe privilegios por defecto en objetos futuros');
select test.is_true(not has_sequence_privilege('authenticated', 'public.payments_receipt_seq', 'usage'), 'B8: authenticated sin uso de la secuencia de recibos');

-- Info: el backend ve las vistas filtradas
select test.as_service();
select test.is_true((select count(*) from public.v_pack_usage) > 0, 'Info: service_role ve v_pack_usage');
rollback;
