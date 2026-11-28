\o /dev/null
-- Pagos, deuda, estado de cargos, progreso. Todo lo derivado se calcula (no se guarda).
begin;
select test.reset();

select test.login(test.id('u_sec'));
select test.eq((select debt_cents from public.v_student_balance where student_id = test.id('s_ana')), 18000::bigint, 'deuda de Ana = 53.000 − 35.000 = 180 €');
select test.eq((select charged_cents from public.v_student_balance where student_id = test.id('s_ana')), 53000::bigint, 'cargos de Ana');
select test.eq((select status::text from public.v_charge_status where charge_id = test.id('charge_matricula')), 'paid', 'cargo pagado entero: paid');
select test.eq((select status::text from public.v_charge_status where charge_id = test.id('charge_bono')), 'overdue', 'cargo vencido con pago parcial: overdue');
select test.eq((select pending_cents from public.v_charge_status where charge_id = test.id('charge_bono')), 18000, 'pendiente del bono');
select test.eq((select status::text from public.v_charge_status where charge_id = test.id('charge_beto')), 'pending', 'cargo no vencido sin pagos: pending');

-- Registrar un pago: autor y recibo los pone la base de datos
with ins as (insert into public.payments (student_id, charge_id, amount_cents, method, registered_by_profile_id)
  values (test.id('s_beto'), test.id('charge_beto'), 10000, 'card', test.id('u_dir')) returning id)
select test.keep('pay', id) from ins;
select test.eq((select registered_by_profile_id from public.payments where id = test.ref('pay',1)), test.id('u_sec'), 'pago: el autor es quien lo registra (no falsificable)');
select test.is_true((select receipt_number ~ '^R-[0-9]{4}-[0-9]{6}$' from public.payments where id = test.ref('pay',1)), 'pago: recibo correlativo automático');
select test.eq((select status::text from public.v_charge_status where charge_id = test.id('charge_beto')), 'partially_paid', 'tras pago parcial: partially_paid');
select test.throws($q$insert into public.payments (student_id, charge_id, amount_cents, method, registered_by_profile_id) values (test.id('s_ana'), test.id('charge_beto'), 100, 'cash', test.id('u_sec'))$q$, 'charge_student_mismatch', 'pago sobre cargo de otro alumno');
select test.throws($q$insert into public.payments (student_id, amount_cents, method, registered_by_profile_id, external_ref) values (test.id('s_beto'), 100, 'online', test.id('u_sec'), 'pi_1'), (test.id('s_beto'), 100, 'online', test.id('u_sec'), 'pi_1')$q$, '23505', 'external_ref único: un webhook repetido no duplica el pago');
with ins as (insert into public.payments (student_id, charge_id, amount_cents, method, registered_by_profile_id)
  values (test.id('s_beto'), test.id('charge_beto'), -2000, 'refund', test.id('u_sec')) returning id)
select test.keep('pay', id) from ins;
select test.eq((select debt_cents from public.v_student_balance where student_id = test.id('s_beto')), 17000::bigint, 'devolución: la deuda sube');

-- Secretaría: solo corrige pagos del mismo día (los del seed se envejecen 3 días a propósito)
select test.as_service();
update public.payments set created_at = now() - interval '3 days' where student_id = test.id('s_ana');
select test.login(test.id('u_sec'));
select test.affects($q$update public.payments set amount_cents = 9000 where id = test.ref('pay',1)$q$, 1, 'secretaría corrige un pago de hoy');
select test.throws($q$update public.payments set receipt_number = 'R-MANIPULADO' where id = test.ref('pay',1)$q$, 'payment_fields_locked', 'secretaría no altera el número de recibo');
select test.affects($q$update public.payments set amount_cents = 1 where student_id = test.id('s_ana')$q$, 0, 'secretaría no toca pagos de días anteriores');
select test.affects($q$update public.payments set deleted_at = now() where student_id = test.id('s_ana')$q$, 0, 'secretaría no anula pagos de días anteriores');
select test.login(test.id('u_dir'));
select test.affects($q$update public.payments set amount_cents = 1 where student_id = test.id('s_ana') and charge_id = test.id('charge_bono')$q$, 1, 'director sí corrige pagos antiguos');

-- Pago anulado (borrado lógico) deja de contar
select test.affects($q$update public.payments set deleted_at = now() where id = test.ref('pay',1)$q$, 1, 'director anula un pago');
select test.eq((select paid_cents from public.v_charge_status where charge_id = test.id('charge_beto')), -2000, 'pago anulado no cuenta en el estado del cargo');

-- Alumno: ve lo suyo, nunca lo ajeno
select test.login(test.id('u_ana'));
select test.eq((select count(*) from public.v_student_balance), 1::bigint, 'alumno: v_student_balance solo con su fila');
select test.eq((select debt_cents from public.v_student_balance), 27999::bigint, 'alumno: ve su deuda (tras la corrección del director: 53.000 − 25.001)');
select test.rows($q$select 1 from public.v_charge_status$q$, 2, 'alumno: ve el estado de sus cargos');
select test.rows($q$select 1 from public.v_student_progress$q$, 1, 'alumno: ve su progreso');
select test.eq((select evaluations_count from public.v_student_progress), 2, 'progreso: 2 evaluaciones');
select test.eq((select avg_overall_score from public.v_student_progress), 3.5, 'progreso: media 3,5');
select test.eq((select avg_score from public.v_student_skill_progress where skill = 'gear_changes'), 3.0, 'progreso por habilidad: cambios de marcha media 3');
select test.eq((select last_score from public.v_student_skill_progress where skill = 'gear_changes')::int, 4, 'progreso por habilidad: última nota');
select test.login(test.id('u_beto'));
select test.rows($q$select 1 from public.v_student_progress$q$, 0, 'otro alumno: no ve el progreso de Ana');
select test.rows($q$select 1 from public.v_pack_usage$q$, 0, 'otro alumno: no ve el bono de Ana');
select test.eq((select count(*) from public.v_student_balance where student_id = test.id('s_ana')), 0::bigint, 'otro alumno: no ve la deuda de Ana');

-- Profesor: ve progreso del alumno relacionado, no el de otros
select test.login(test.id('u_pro1'));
select test.rows($q$select 1 from public.v_student_progress$q$, 1, 'profesor 1: ve progreso de Ana');
select test.login(test.id('u_pro2'));
select test.rows($q$select 1 from public.v_student_progress$q$, 0, 'profesor 2: no ve progreso de Ana');

-- Evaluaciones: el profesor escribe las suyas
select test.as_service();
with ins as (insert into public.lessons (student_id, instructor_id, vehicle_id, pack_id, starts_at, ends_at, status, booking_source)
  values (test.id('s_ana'), test.id('ins1'), test.id('veh1'), test.id('pack_ana'), now() - interval '3 hours', now() - interval '2 hours 15 minutes', 'completed', 'secretaria') returning id)
select test.keep('les', id) from ins;
with ins as (insert into public.lessons (student_id, instructor_id, starts_at, ends_at, booking_source)
  values (test.id('s_beto'), test.id('ins2'), now() + interval '3 days', now() + interval '3 days 45 minutes', 'secretaria') returning id)
select test.keep('les', id) from ins;
with ins as (
  insert into public.lessons (student_id, instructor_id, starts_at, ends_at, status, booking_source)
  values (test.id('s_beto'), test.id('ins2'), now() - interval '5 hours', now() - interval '4 hours 15 minutes', 'completed', 'secretaria') returning id)
select test.keep('les', id) from ins;
select test.login(test.id('u_pro1'));
select test.affects($q$insert into public.lesson_evaluations (lesson_id, instructor_id, student_id, overall_score, internal_notes) values (test.ref('les',1), test.id('ins1'), test.id('s_ana'), 5, 'lista para examen')$q$, 1, 'profesor: evalúa su práctica realizada');
select test.throws($q$insert into public.lesson_evaluations (lesson_id, instructor_id, student_id, overall_score) values (test.ref('les',2), test.id('ins1'), test.id('s_beto'), 4)$q$, 'lesson_not_completed', 'no se evalúa una práctica no realizada');
select test.throws($q$insert into public.lesson_evaluations (lesson_id, instructor_id, student_id, overall_score) values (test.ref('les',3), test.id('ins2'), test.id('s_beto'), 4)$q$, '42501', 'profesor no evalúa prácticas de otro');
select test.throws($q$insert into public.lesson_evaluations (lesson_id, instructor_id, student_id, overall_score) values (test.ref('les',1), test.id('ins1'), test.id('s_ana'), 9)$q$, '23514', 'nota fuera de 1–5');
select test.login(test.id('u_ana'));
select test.rows($q$select 1 from public.v_my_evaluations where comment_for_student is null$q$, 1, 'alumno: ve la nueva evaluación sin notas internas');
select test.login(test.id('u_sec'));
select test.affects($q$update public.lesson_evaluations set overall_score = 1$q$, 0, 'secretaría: solo lee evaluaciones');
rollback;
