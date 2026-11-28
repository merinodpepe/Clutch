\o /dev/null
-- Reservas, cancelaciones, cierre, regla de consumo de crédito y huecos.
begin;
select test.reset();

-- Estado inicial del bono de Ana (seed): 3 realizadas + 1 no presentada (consume por defecto) = 4 usados
select test.login(test.id('u_ana'));
select test.eq((select lessons_remaining from public.v_pack_usage), 6, 'bono: quedan 6 créditos antes de reservar');

-- ---------- Reservar ----------
select test.keep('l', public.book_lesson(test.id('s_ana'), test.id('ins1'), test.slot(2, 10)));   -- martes 10:00
select test.eq((select status::text from public.lessons where id = test.ref('l',1)), 'scheduled', 'reserva: queda programada');
select test.eq((select booking_source::text from public.lessons where id = test.ref('l',1)), 'alumno_portal', 'reserva: origen alumno_portal');
select test.is_true((select vehicle_id is not null from public.lessons where id = test.ref('l',1)), 'reserva: se asigna vehículo libre');
select test.eq((select pack_id from public.lessons where id = test.ref('l',1)), test.id('pack_ana'), 'reserva: se vincula al bono con créditos');
select test.is_true((select consumes_credit is null from public.lessons where id = test.ref('l',1)), 'reserva: consumes_credit sin decidir');
select test.eq((select lessons_remaining from public.v_pack_usage), 6, 'RESERVAR NO DESCUENTA CRÉDITO (quedan 6)');
select test.eq((select lessons_reserved from public.v_pack_usage), 1, 'bono: 1 práctica reservada pendiente');

-- Reglas de rechazo
select test.throws($q$select public.book_lesson(test.id('s_ana'), test.id('ins1'), test.slot(2, 10))$q$, 'slot_unavailable', 'no se puede reservar el mismo hueco dos veces');
select test.throws($q$select public.book_lesson(test.id('s_ana'), test.id('ins2'), test.slot(2, 10))$q$, 'slot_unavailable', 'el alumno no puede tener dos prácticas a la vez');
select test.throws($q$select public.book_lesson(test.id('s_ana'), test.id('ins1'), test.slot(7, 11))$q$, 'slot_unavailable', 'fuera de disponibilidad del profesor (domingo)');
select test.throws($q$select public.book_lesson(test.id('s_ana'), test.id('ins1'), test.slot(3, 15))$q$, 'slot_unavailable', 'hueco sin disponibilidad (15:00 es descanso)');
select test.throws($q$select public.book_lesson(test.id('s_ana'), test.id('ins1'), now() + interval '40 days')$q$, 'outside_booking_window', 'fuera de la ventana de reserva');
select test.throws($q$select public.book_lesson(test.id('s_ana'), test.id('ins1'), now() - interval '1 day')$q$, 'slot_in_the_past', 'no se reserva en el pasado');
select test.throws($q$select public.book_lesson(test.id('s_beto'), test.id('ins1'), test.slot(4, 10))$q$, '42501', 'el alumno no reserva por otro alumno');
select test.login(test.id('u_pro1'));
select test.throws($q$select public.book_lesson(test.id('s_ana'), test.id('ins1'), test.slot(4, 10))$q$, '42501', 'el profesor no reserva');

-- Reglas configurables (se prueban como backend y se vuelve a alumno)
select test.as_service();
update public.school_settings set max_active_bookings_per_student = 1;
select test.login(test.id('u_ana'));
select test.throws($q$select public.book_lesson(test.id('s_ana'), test.id('ins1'), test.slot(4, 10))$q$, 'max_active_bookings_reached', 'máximo de reservas activas');
select test.as_service();
update public.school_settings set max_active_bookings_per_student = 3, student_self_booking_enabled = false;
select test.login(test.id('u_ana'));
select test.throws($q$select public.book_lesson(test.id('s_ana'), test.id('ins1'), test.slot(4, 10))$q$, 'self_booking_disabled', 'autorreserva desactivada');
select test.throws($q$select * from public.get_available_slots(now(), now() + interval '3 days')$q$, 'self_booking_disabled', 'sin huecos si la autorreserva está desactivada');
select test.login(test.id('u_sec'));
select test.keep('l', public.book_lesson(test.id('s_beto'), test.id('ins1'), test.slot(7, 11)));   -- staff puede reservar fuera de disponibilidad
select test.eq((select booking_source::text from public.lessons where id = test.last('l')), 'secretaria', 'staff: origen secretaria (puede saltarse disponibilidad)');
select test.as_service();
update public.school_settings set student_self_booking_enabled = true;

-- Licencia incompatible
update public.students set license_type = 'A2' where id = test.id('s_carla');
select test.login(test.id('u_carla'));
select test.throws($q$select public.book_lesson(test.id('s_carla'), test.id('ins1'), test.slot(4, 10))$q$, 'instructor_license_mismatch', 'profesor sin el permiso del alumno');
select test.as_service();
update public.students set status = 'paused' where id = test.id('s_carla');
update public.students set license_type = 'B' where id = test.id('s_carla');
select test.login(test.id('u_carla'));
select test.throws($q$select public.book_lesson(test.id('s_carla'), test.id('ins1'), test.slot(4, 10))$q$, 'student_not_bookable', 'alumno en pausa no reserva');

-- ---------- Huecos ----------
select test.login(test.id('u_ana'));
select test.is_true((select count(*) from public.get_available_slots(now(), now() + interval '10 days')) > 0, 'huecos: hay huecos reservables');
select test.eq((select count(*) from public.get_available_slots(now(), now() + interval '10 days') where starts_at = test.slot(2, 10) and instructor_id = test.id('ins1')), 0::bigint, 'huecos: el hueco ya reservado desaparece');
select test.eq((select count(*) from public.get_available_slots(now(), now() + interval '30 days') where starts_at > now() + interval '14 days 1 hour'), 0::bigint, 'huecos: nunca más allá de la ventana de reserva');
select test.eq((select count(*) from public.get_available_slots(now(), now() + interval '13 days') where extract(isodow from starts_at at time zone 'Europe/Madrid') = 7), 0::bigint, 'huecos: ningún domingo (cerrado)');
select test.eq((select count(*) from public.get_available_slots(now(), now() + interval '13 days')
                where (starts_at at time zone 'Europe/Madrid')::time < time '09:00' or (ends_at at time zone 'Europe/Madrid')::time > time '20:00'), 0::bigint, 'huecos: dentro del horario de la autoescuela');
select test.eq((select count(*) from public.get_available_slots(now(), now() + interval '13 days') where instructor_id = test.id('ins1') and (starts_at at time zone 'Europe/Madrid')::time between time '13:30' and time '15:59'), 0::bigint, 'huecos: respeta el descanso 14–16 h');
select test.throws($q$select * from public.get_available_slots(now(), now() + interval '60 days', test.id('s_beto'))$q$, '42501', 'huecos: el alumno no consulta como otro alumno');
select test.login(test.id('u_pro1'));
select test.throws($q$select * from public.get_available_slots(now(), now() + interval '3 days')$q$, '42501', 'huecos: el profesor no usa la función');

-- ---------- Agente IA: mismas reglas, origen y auditoría distintos ----------
select test.login(test.id('u_beto'), '{"actor_kind":"ai_agent"}');
select test.keep('l', public.book_lesson(test.id('s_beto'), test.id('ins2'), test.slot(3, 10)));
select test.eq((select booking_source::text from public.lessons where id = test.last('l')), 'ai_agent', 'IA: la reserva queda con origen ai_agent');
select test.throws($q$select public.book_lesson(test.id('s_beto'), test.id('ins2'), test.slot(3, 10))$q$, 'slot_unavailable', 'IA: las mismas reglas de solapamiento');
select test.throws($q$select public.book_lesson(test.id('s_beto'), test.id('ins2'), test.slot(7, 10))$q$, 'slot_unavailable', 'IA: no reserva fuera de disponibilidad');
select test.throws($q$select public.book_lesson(test.id('s_ana'), test.id('ins2'), test.slot(3, 12))$q$, '42501', 'IA: solo actúa sobre el alumno al que atiende');
select test.reset();
select test.eq((select actor_kind::text from public.audit_log where action = 'lessons.insert' and entity_id = test.last('l') limit 1), 'ai_agent', 'IA: el audit log marca actor_kind = ai_agent');

-- ---------- Cancelar y consumo de crédito ----------
-- Cancelación con antelación (>24 h): no consume
select test.login(test.id('u_ana'));
select test.eq(public.cancel_lesson(test.ref('l',1), 'cambio de planes'), false, 'cancelar con antelación: no consume crédito');
select test.eq((select status::text from public.lessons where id = test.ref('l',1)), 'cancelled_by_student', 'cancelación del alumno: estado cancelled_by_student');
select test.eq((select lessons_remaining from public.v_pack_usage), 6, 'cancelar con antelación: el bono sigue en 6');
select test.throws($q$select public.cancel_lesson(test.ref('l',1))$q$, 'lesson_not_scheduled', 'no se cancela dos veces');
select test.login(test.id('u_beto'));
select test.throws($q$select public.cancel_lesson(gen_random_uuid())$q$, 'lesson_not_found', 'cancelar una práctica inexistente');
select test.throws($q$select public.cancel_lesson('f2000000-0000-4000-8000-000000000001')$q$, '42501', 'no se cancela la práctica de otro alumno');

-- Cancelación tardía (<24 h): consume según late_cancellation_consumes_credit
select test.login(test.id('u_sec'));
select test.keep('s', public.book_lesson(test.id('s_ana'), test.id('ins1'), now() + interval '5 hours'));
select test.login(test.id('u_ana'));
select test.eq(public.cancel_lesson(test.ref('s',1)), true, 'cancelación tardía: consume crédito (ajuste por defecto)');
select test.eq((select lessons_remaining from public.v_pack_usage), 5, 'cancelación tardía: el bono baja a 5');
select test.as_service();
update public.school_settings set late_cancellation_consumes_credit = false;
select test.login(test.id('u_sec'));
select test.keep('s', public.book_lesson(test.id('s_ana'), test.id('ins1'), now() + interval '7 hours'));
select test.login(test.id('u_ana'));
select test.eq(public.cancel_lesson(test.last('s')), false, 'cancelación tardía con ajuste desactivado: no consume');
select test.as_service();
update public.school_settings set late_cancellation_consumes_credit = true;

-- Cancela la autoescuela: nunca consume
select test.login(test.id('u_sec'));
select test.keep('s', public.book_lesson(test.id('s_ana'), test.id('ins1'), now() + interval '4 hours'));
select test.eq(public.cancel_lesson(test.last('s'), 'profesor enfermo'), false, 'cancela la autoescuela: no consume');
select test.eq((select status::text from public.lessons where id = test.last('s')), 'cancelled_by_school', 'cancelación de secretaría: cancelled_by_school');

-- ---------- Cerrar práctica ----------
select test.as_service();
with ins as (
  insert into public.lessons (student_id, instructor_id, vehicle_id, pack_id, starts_at, ends_at, booking_source)
  select test.id('s_ana'), test.id('ins1'), test.id('veh1'), test.id('pack_ana'), now() - make_interval(hours => h + 1), now() - make_interval(hours => h), 'secretaria'
  from generate_series(1, 3) h returning id, starts_at)
select test.keep('p', id) from ins order by starts_at;
select test.login(test.id('u_pro2'));
select test.throws($q$select public.close_lesson(test.ref('p',1), 'completed')$q$, '42501', 'otro profesor no cierra la práctica');
select test.login(test.id('u_pro1'));
select test.eq(public.close_lesson(test.ref('p',1), 'completed', 5), true, 'completada: consume crédito');
select test.eq((select late_minutes from public.lessons where id = test.ref('p',1)), 5, 'completada: guarda el retraso');
select test.eq((select lessons_remaining from public.v_pack_usage), 4, 'completada: el bono baja a 4');
select test.throws($q$select public.close_lesson(test.ref('p',1), 'no_show')$q$, 'lesson_not_scheduled', 'no se cierra dos veces');
select test.throws($q$select public.close_lesson(test.ref('p',3), 'cancelled_by_school')$q$, 'invalid_close_status', 'close_lesson solo admite completed/no_show');
select test.eq(public.close_lesson(test.ref('p',3), 'no_show'), true, 'no presentado: consume con el ajuste por defecto');
select test.as_service();
update public.school_settings set no_show_consumes_credit = false;
select test.login(test.id('u_pro1'));
select test.eq(public.close_lesson(test.ref('p',2), 'no_show'), false, 'no presentado con ajuste desactivado: no consume');
select test.throws($q$select public.close_lesson(test.ref('l',3), 'completed')$q$, '42501', 'el profesor no cierra prácticas de otro profesor (ni sobre futuras)');
select test.login(test.id('u_sec'));
select test.affects($q$update public.lessons set status = 'scheduled' where id = test.ref('p',1)$q$, 1, 'secretaría puede reabrir una práctica cerrada (queda auditado)');
select test.eq((select consumes_credit from public.lessons where id = test.ref('p',1)), null::boolean, 'al reabrir, consumes_credit vuelve a sin decidir');
select test.login(test.id('u_pro1'));
select test.affects($q$update public.lessons set status = 'no_show' where id = test.ref('p',2)$q$, 0, 'el profesor no actualiza prácticas directamente (sin política)');
select test.login(test.id('u_sec'));
select test.eq(public.close_lesson(test.ref('p',1), 'completed'), true, 'se vuelve a cerrar');
select test.affects($q$update public.lessons set consumes_credit = false where id = test.ref('p',1)$q$, 1, 'edición manual de consumes_credit: se acepta la fila pero se ignora');
select test.eq((select consumes_credit from public.lessons where id = test.ref('p',1)), true, 'consumes_credit no se puede editar a mano');

-- Plazo de cierre del profesor (PRO-004): 48 h desde starts_at; después, solo staff
select test.as_service();
with ins as (insert into public.lessons (student_id, instructor_id, starts_at, ends_at, booking_source)
  values (test.id('s_carla'), test.id('ins1'), now() - interval '3 days', now() - interval '3 days' + interval '45 minutes', 'secretaria') returning id)
select test.keep('old', id) from ins;
select test.login(test.id('u_pro1'));
select test.throws($q$select public.close_lesson(test.last('old'), 'completed')$q$, 'close_window_expired', 'profesor: no cierra pasadas 48 h');
select test.login(test.id('u_sec'));
select test.eq(public.close_lesson(test.last('old'), 'completed'), true, 'secretaría sí cierra fuera del plazo del profesor');

-- Una práctica futura no se puede cerrar
select test.login(test.id('u_sec'));
select test.keep('f', public.book_lesson(test.id('s_carla'), test.id('ins2'), test.slot(5, 12)));
select test.throws($q$select public.close_lesson(test.last('f'), 'completed')$q$, 'lesson_not_started', 'no se cierra una práctica futura');
rollback;
