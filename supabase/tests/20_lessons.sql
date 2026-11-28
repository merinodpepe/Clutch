-- 20_lessons.sql: book_lesson / cancel_lesson / close_lesson, regla de crédito, guards del profesor, evaluaciones.

-- ===== book_lesson: éxito, no consume crédito, auto-vínculo a bono =====
begin;
do $$
declare v_id uuid; v_used_before int; v_used_after int; v_rem_before int; v_rem_after int; v_row public.lessons;
begin
  perform test_support.as_admin();
  update public.school_settings set max_active_bookings_per_student = 2;
  perform test_support.login(test_support.id('ALU1'));
  select lessons_used, lessons_remaining into v_used_before, v_rem_before from public.v_pack_usage where pack_id = test_support.id('PK1');
  v_id := public.book_lesson(null, test_support.id('INS1'), test_support.at_local(5, 15));
  select * into v_row from public.lessons where id = v_id;
  perform test_support.check('reserva alumno: scheduled', v_row.status = 'scheduled');
  perform test_support.check('reserva alumno: origen alumno_portal', v_row.booking_source = 'alumno_portal');
  perform test_support.check('reserva alumno: duración por defecto 45 min', v_row.ends_at - v_row.starts_at = interval '45 minutes');
  perform test_support.check('reserva alumno: se vincula al bono', v_row.pack_id = test_support.id('PK1'));
  perform test_support.check('reserva alumno: vehículo habitual del profesor', v_row.vehicle_id = test_support.id('VEH1'));
  perform test_support.check('reserva alumno: consumes_credit sigue null', v_row.consumes_credit is null);
  select lessons_used, lessons_remaining into v_used_after, v_rem_after from public.v_pack_usage where pack_id = test_support.id('PK1');
  perform test_support.check('reservar NO consume crédito', v_used_before = v_used_after and v_rem_before = v_rem_after,
    format('antes %s/%s después %s/%s', v_used_before, v_rem_before, v_used_after, v_rem_after));
  perform test_support.expect_error('máximo de reservas activas', $q$select public.book_lesson(null, test_support.id('INS1'), test_support.at_local(6, 15))$q$, 'CL422', 'max_active_bookings');
end $$;
rollback;

-- ===== book_lesson: reglas de ENT-SET y validaciones =====
begin;
do $$
begin
  perform test_support.login(test_support.id('ALU1'));
  perform test_support.expect_error('ventana de reserva', $q$select public.book_lesson(null, test_support.id('INS1'), test_support.at_local(30, 10))$q$, 'CL422', 'booking_window_exceeded');
  perform test_support.expect_error('reserva en el pasado', $q$select public.book_lesson(null, test_support.id('INS1'), now() - interval '1 hour')$q$, 'CL422', 'booking_in_past');
  perform test_support.expect_error('vehículo en taller', $q$select public.book_lesson(null, test_support.id('INS1'), test_support.at_local(5, 15), p_vehicle_id => test_support.id('VEH2'))$q$, 'CL422', 'vehicle_unavailable');
  perform test_support.expect_error('alumno no reserva por otro', $q$select public.book_lesson(test_support.id('STU2'), test_support.id('INS1'), test_support.at_local(5, 15))$q$, 'CL403', 'forbidden');
  perform test_support.expect_error('solape de profesor', $q$select public.book_lesson(null, test_support.id('INS2'), test_support.at_local(3, 10))$q$, 'CL409', 'student_overlap');
  perform test_support.expect_error('fuera de disponibilidad (03:00)', $q$select public.book_lesson(null, test_support.id('INS1'), test_support.at_local(5, 3))$q$, 'CL422', 'outside_availability');
  perform test_support.login(test_support.id('ALU2'));
  perform test_support.expect_error('solape de profesor (otro alumno)', $q$select public.book_lesson(null, test_support.id('INS1'), test_support.at_local(3, 10))$q$, 'CL409', 'instructor_overlap');
  perform test_support.login(test_support.id('PRO1'));
  perform test_support.expect_error('profesor no reserva', $q$select public.book_lesson(test_support.id('STU1'), test_support.id('INS1'), test_support.at_local(5, 15))$q$, 'CL403', 'forbidden');
  perform test_support.login(test_support.id('SEC'));
  perform test_support.expect_error('staff debe indicar alumno', $q$select public.book_lesson(null, test_support.id('INS1'), test_support.at_local(5, 15))$q$, 'CL422', 'student_required');
  perform test_support.expect_error('solape de vehículo', $q$select public.book_lesson(test_support.id('STU3'), test_support.id('INS2'), test_support.at_local(3, 10), p_vehicle_id => test_support.id('VEH1'))$q$, 'CL409', 'vehicle_overlap');
end $$;
rollback;

begin;
do $$
declare v_id uuid;
begin
  perform test_support.as_admin();
  update public.school_settings set student_self_booking_enabled = false;
  perform test_support.login(test_support.id('ALU1'));
  perform test_support.expect_error('autoreserva desactivada', $q$select public.book_lesson(null, test_support.id('INS1'), test_support.at_local(5, 15))$q$, 'CL422', 'self_booking_disabled');
  perform test_support.login(test_support.id('SEC'));
  v_id := public.book_lesson(test_support.id('STU3'), test_support.id('INS2'), test_support.at_local(8, 10));
  perform test_support.check('secretaría reserva con autoreserva desactivada (origen secretaria)',
    (select booking_source = 'secretaria' and booked_by_profile_id = test_support.id('SEC') from public.lessons where id = v_id));
end $$;
rollback;

begin;
do $$
begin
  perform test_support.as_admin();
  update public.instructors set license_types = array['A2']::public.license_type[] where id = test_support.id('INS2');
  perform test_support.login(test_support.id('ALU1'));
  perform test_support.expect_error('profesor no habilitado para el permiso', $q$select public.book_lesson(null, test_support.id('INS2'), test_support.at_local(5, 15))$q$, 'CL422', 'instructor_license_mismatch');
end $$;
rollback;

begin;
do $$
begin
  perform test_support.as_admin();
  insert into public.instructor_availability (instructor_id, kind, starts_at, ends_at, reason)
  values (test_support.id('INS1'), 'block', test_support.at_local(7, 14), test_support.at_local(7, 16), 'médico');
  perform test_support.login(test_support.id('ALU1'));
  perform test_support.expect_error('bloqueo del profesor', $q$select public.book_lesson(null, test_support.id('INS1'), test_support.at_local(7, 15))$q$, 'CL422', 'outside_availability');
end $$;
rollback;

begin;
do $$
declare v_id uuid;
begin
  perform test_support.as_admin();
  update public.school_settings set business_hours = '{"1":{"open":"09:00","close":"18:00"},"2":{"open":"09:00","close":"18:00"},"3":{"open":"09:00","close":"18:00"},"4":{"open":"09:00","close":"18:00"},"5":{"open":"09:00","close":"18:00"},"6":{"open":"09:00","close":"18:00"},"7":{"open":"09:00","close":"18:00"}}'::jsonb;
  perform test_support.login(test_support.id('ALU1'));
  perform test_support.expect_error('fuera de business_hours', $q$select public.book_lesson(null, test_support.id('INS1'), test_support.at_local(5, 19))$q$, 'CL422', 'outside_business_hours');
  v_id := public.book_lesson(null, test_support.id('INS1'), test_support.at_local(5, 10));
  perform test_support.check('dentro de business_hours reserva OK', v_id is not null);
end $$;
rollback;

-- ===== Agente IA: mismas reglas, origen ai_agent =====
begin;
do $$
declare v_id uuid;
begin
  perform test_support.login(test_support.id('ALU1'), '{"actor_kind":"ai_agent"}'::jsonb);
  v_id := public.book_lesson(null, test_support.id('INS1'), test_support.at_local(5, 15));
  perform test_support.check('agente IA: booking_source ai_agent', (select booking_source = 'ai_agent' from public.lessons where id = v_id));
  perform test_support.expect_error('agente IA: mismas reglas (ventana)', $q$select public.book_lesson(null, test_support.id('INS1'), test_support.at_local(30, 10))$q$, 'CL422', 'booking_window_exceeded');
  perform test_support.as_admin();
  perform test_support.check('agente IA: audit_log con actor_kind ai_agent', exists (
    select 1 from public.audit_log where action = 'lesson.create' and entity_id = v_id and actor_kind = 'ai_agent'));
end $$;
rollback;

-- ===== Regla de consumo de crédito =====
begin;
do $$
declare v1 uuid; v2 uuid; v3 uuid; r jsonb;
begin
  v1 := test_support.mk_lesson('STU3', 'INS2', now() - interval '5 hours');
  v2 := test_support.mk_lesson('STU3', 'INS2', now() - interval '8 hours');
  v3 := test_support.mk_lesson('STU3', 'INS2', now() - interval '11 hours');
  perform test_support.login(test_support.id('PRO2'));
  r := public.close_lesson(v1, 'completed', 5);
  perform test_support.check('completed consume crédito', (r ->> 'consumes_credit')::boolean is true);
  r := public.close_lesson(v2, 'no_show');
  perform test_support.check('no_show con flag=true consume', (r ->> 'consumes_credit')::boolean is true);
  perform test_support.as_admin();
  update public.school_settings set no_show_consumes_credit = false;
  perform test_support.login(test_support.id('PRO2'));
  r := public.close_lesson(v3, 'no_show');
  perform test_support.check('no_show con flag=false NO consume', (r ->> 'consumes_credit')::boolean is false);
  perform test_support.as_admin();
  perform test_support.check('late_minutes guardado al cerrar', (select late_minutes from public.lessons where id = v1) = 5);
  perform test_support.check('audit: lesson.close registrado', exists (select 1 from public.audit_log where action = 'lesson.close' and entity_id = v1));
end $$;
rollback;

begin;
do $$
declare v1 uuid; v2 uuid; v3 uuid; v4 uuid; v5 uuid; r jsonb; p jsonb;
begin
  v1 := test_support.mk_lesson('STU3', 'INS2', now() + interval '2 hours');
  v2 := test_support.mk_lesson('STU3', 'INS2', now() + interval '5 hours');
  v3 := test_support.mk_lesson('STU3', 'INS2', test_support.at_local(9, 10));
  v4 := test_support.mk_lesson('STU3', 'INS2', now() + interval '7 hours');
  v5 := test_support.mk_lesson('STU3', 'INS2', now() + interval '9 hours');
  perform test_support.login(test_support.id('ALU3'));
  p := public.cancellation_preview(v1);
  perform test_support.check('preview: cancelación tardía consumiría crédito', (p ->> 'is_late')::boolean and (p ->> 'would_consume_credit')::boolean);
  r := public.cancel_lesson(v1, 'imprevisto');
  perform test_support.check('cancelación tardía (flag=true) consume', r ->> 'status' = 'cancelled_by_student' and (r ->> 'consumes_credit')::boolean is true);
  p := public.cancellation_preview(v3);
  perform test_support.check('preview: cancelación a tiempo no consume', not (p ->> 'is_late')::boolean and not (p ->> 'would_consume_credit')::boolean);
  r := public.cancel_lesson(v3);
  perform test_support.check('cancelación a tiempo NO consume', (r ->> 'consumes_credit')::boolean is false);
  perform test_support.as_admin();
  update public.school_settings set late_cancellation_consumes_credit = false;
  perform test_support.login(test_support.id('ALU3'));
  r := public.cancel_lesson(v2);
  perform test_support.check('cancelación tardía (flag=false) NO consume', (r ->> 'consumes_credit')::boolean is false);
  perform test_support.check('se guarda cancelled_by_profile_id', (select cancelled_by_profile_id = test_support.id('ALU3') and cancelled_at is not null from public.lessons where id = v2));
  perform test_support.expect_error('no se cancela dos veces', format($f$select public.cancel_lesson(%L)$f$, v2), 'CL422', 'lesson_not_scheduled');
  perform test_support.expect_error('alumno no cancela práctica ajena', $q$select public.cancel_lesson(test_support.id('L2'))$q$, 'CL404', 'not_found');
  perform test_support.login(test_support.id('SEC'));
  r := public.cancel_lesson(v4, 'avería');
  perform test_support.check('secretaría cancela: cancelled_by_school, no consume', r ->> 'status' = 'cancelled_by_school' and (r ->> 'consumes_credit')::boolean is false);
  perform test_support.as_admin();
  update public.school_settings set late_cancellation_consumes_credit = true;
  perform test_support.login(test_support.id('SEC'));
  r := public.cancel_lesson(v5, 'a petición del alumno', true);
  perform test_support.check('secretaría cancela por alumno tardío: consume', r ->> 'status' = 'cancelled_by_student' and (r ->> 'consumes_credit')::boolean is true);
  perform test_support.login(test_support.id('PRO1'));
  perform test_support.expect_error('profesor no cancela', $q$select public.cancel_lesson(test_support.id('L2'))$q$, 'CL403', 'forbidden');
end $$;
rollback;

begin;
do $$
declare v uuid;
begin
  v := test_support.mk_lesson('STU3', 'INS2', now() - interval '1 hour');
  perform test_support.login(test_support.id('ALU3'));
  perform test_support.expect_error('alumno no cancela práctica ya empezada', format($f$select public.cancel_lesson(%L)$f$, v), 'CL422', 'lesson_started');
end $$;
rollback;

-- ===== Cierre por el profesor: ventana, propiedad, consumo en bono =====
begin;
do $$
declare v_ok uuid; v_old uuid; v_other uuid; v_pack uuid; r jsonb; v_used int;
begin
  v_ok := test_support.mk_lesson('STU1', 'INS1', now() - interval '5 hours');
  v_old := test_support.mk_lesson('STU1', 'INS1', now() - interval '10 days');
  v_other := test_support.mk_lesson('STU2', 'INS1', now() - interval '9 hours', 'PK2');
  perform test_support.login(test_support.id('PRO2'));
  perform test_support.expect_error('profesor ajeno no cierra', format($f$select public.close_lesson(%L, 'completed')$f$, v_ok), 'CL404', 'not_found');
  perform test_support.login(test_support.id('PRO1'));
  perform test_support.expect_error('no se cierra una práctica futura', $q$select public.close_lesson(test_support.id('L2'), 'completed')$q$, 'CL422', 'lesson_not_started');
  perform test_support.expect_error('estado de cierre inválido', format($f$select public.close_lesson(%L, 'cancelled_by_school')$f$, v_ok), 'CL422', 'invalid_status');
  perform test_support.expect_error('profesor: ventana de 48 h vencida', format($f$select public.close_lesson(%L, 'completed')$f$, v_old), 'CL403', 'close_window_expired');
  r := public.close_lesson(v_other, 'completed', 0);
  perform test_support.login(test_support.id('SEC'));
  select lessons_used into v_used from public.v_pack_usage where pack_id = test_support.id('PK2');
  perform test_support.check('cerrar completed consume 1 crédito del bono', v_used = 2, 'used=' || v_used);
  perform test_support.check('créditos restantes del bono', (select lessons_remaining from public.v_pack_usage where pack_id = test_support.id('PK2')) = 3);
  r := public.close_lesson(v_old, 'completed');
  perform test_support.check('secretaría sí cierra fuera de plazo', (r ->> 'consumes_credit')::boolean is true);
  perform test_support.login(test_support.id('ALU1'));
  perform test_support.expect_error('alumno no cierra', format($f$select public.close_lesson(%L, 'completed')$f$, v_ok), 'CL403');
end $$;
rollback;

begin;
do $$
declare v_ok uuid; v_old uuid;
begin
  v_ok := test_support.mk_lesson('STU1', 'INS1', now() - interval '5 hours');
  v_old := test_support.mk_lesson('STU1', 'INS1', now() - interval '10 days');
  perform test_support.login(test_support.id('PRO1'));
  perform test_support.expect_error('update directo: fuera de plazo', format($f$update public.lessons set status = 'completed' where id = %L$f$, v_old), 'CL403', 'close_window_expired');
  perform test_support.expect_error('update directo: no cambia consumes_credit', format($f$update public.lessons set consumes_credit = true where id = %L$f$, v_ok), 'CL403');
  perform test_support.expect_error('update directo: no cancela', format($f$update public.lessons set status = 'cancelled_by_school' where id = %L$f$, v_ok), 'CL403', 'invalid_status');
  perform test_support.expect_affected('update directo: cierra su práctica', format($f$update public.lessons set status = 'completed', late_minutes = 3 where id = %L$f$, v_ok), 1);
  perform test_support.as_admin();
  perform test_support.check('update directo: el trigger calcula consumes_credit', (select consumes_credit from public.lessons where id = v_ok) is true);
end $$;
rollback;

-- ===== Evaluaciones: profesor C/R/U own, 48 h, coherencia =====
begin;
do $$
declare v_done uuid; v_old uuid; v_ev uuid;
begin
  v_done := test_support.mk_lesson('STU1', 'INS1', now() - interval '5 hours');
  v_old := test_support.mk_lesson('STU1', 'INS1', now() - interval '5 days');
  update public.lessons set status = 'completed' where id in (v_done, v_old);
  perform test_support.login(test_support.id('PRO1'));
  insert into public.lesson_evaluations (lesson_id, instructor_id, student_id, overall_score, comment_for_student, internal_notes)
  values (v_done, test_support.id('INS1'), test_support.id('STU1'), 4, 'Bien', 'nota interna') returning id into v_ev;
  perform test_support.check('profesor crea evaluación de su práctica', v_ev is not null);
  perform test_support.expect_affected('profesor crea item', format($f$insert into public.lesson_evaluation_items (evaluation_id, skill, score) values (%L, 'roundabouts', 3)$f$, v_ev), 1);
  perform test_support.expect_error('item duplicado por habilidad', format($f$insert into public.lesson_evaluation_items (evaluation_id, skill, score) values (%L, 'roundabouts', 2)$f$, v_ev), '23505');
  perform test_support.expect_affected('profesor edita evaluación dentro de 48 h', format($f$update public.lesson_evaluations set overall_score = 5 where id = %L$f$, v_ev), 1);
  perform test_support.expect_error('puntuación fuera de rango', format($f$update public.lesson_evaluations set overall_score = 6 where id = %L$f$, v_ev), '23514');
  perform test_support.expect_error('profesor no evalúa tras 48 h', format($f$insert into public.lesson_evaluations (lesson_id, instructor_id, student_id, overall_score) values (%L, test_support.id('INS1'), test_support.id('STU1'), 3)$f$, v_old), 'CL403', 'evaluation_window_closed');
  perform test_support.expect_error('profesor no edita evaluación vencida', $q$update public.lesson_evaluations set overall_score = 1 where id = test_support.id('EV1')$q$, 'CL403', 'evaluation_window_closed');
  perform test_support.expect_error('profesor no edita items vencidos', $q$update public.lesson_evaluation_items set score = 1 where evaluation_id = test_support.id('EV1')$q$, 'CL403', 'evaluation_window_closed');
  perform test_support.expect_error('no se evalúa una práctica no completada', $q$insert into public.lesson_evaluations (lesson_id, instructor_id, student_id, overall_score) values (test_support.id('L2'), test_support.id('INS1'), test_support.id('STU1'), 3)$q$, 'CL422', 'evaluation_requires_completed');
  perform test_support.login(test_support.id('PRO2'));
  perform test_support.expect_error('otro profesor no evalúa práctica ajena', format($f$insert into public.lesson_evaluations (lesson_id, instructor_id, student_id, overall_score) values (%L, test_support.id('INS2'), test_support.id('STU1'), 3)$f$, v_old), 'CL404');
  perform test_support.login(test_support.id('SEC'));
  perform test_support.expect_error('secretaría no inserta evaluaciones', format($f$insert into public.lesson_evaluations (lesson_id, instructor_id, student_id, overall_score) values (%L, test_support.id('INS1'), test_support.id('STU1'), 3)$f$, v_old), '42501');
  perform test_support.login(test_support.id('ALU1'));
  perform test_support.expect_affected('alumno no edita evaluaciones', $q$update public.lesson_evaluations set overall_score = 5$q$, 0);
  perform test_support.expect_value('alumno ve habilidades evaluadas de su evaluación', $q$select count(*)::text from public.lesson_evaluation_items$q$, '3');
  perform test_support.login(test_support.id('DIR'));
  perform test_support.expect_affected('director inserta evaluación fuera de plazo', format($f$insert into public.lesson_evaluations (lesson_id, instructor_id, student_id, overall_score) values (%L, test_support.id('INS1'), test_support.id('STU1'), 3)$f$, v_old), 1);
end $$;
rollback;
