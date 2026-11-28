-- 40_views_audit.sql: vistas derivadas, auditoría, student.created, documentos y otros alcances.

begin;
do $$
begin
  perform test_support.login(test_support.id('DIR'));
  perform test_support.expect_value('v_student_balance STU1 = 10000', $q$select balance_cents::text from public.v_student_balance where student_id = test_support.id('STU1')$q$, '10000');
  perform test_support.expect_value('v_student_balance STU1 cargado/pagado', $q$select charged_cents || '/' || paid_cents from public.v_student_balance where student_id = test_support.id('STU1')$q$, '50000/40000');
  perform test_support.expect_value('v_student_balance STU4 sin movimientos = 0', $q$select balance_cents::text from public.v_student_balance where student_id = test_support.id('STU4')$q$, '0');
  perform test_support.expect_value('v_charge_status paid', $q$select status::text from public.v_charge_status where charge_id = test_support.id('C1')$q$, 'paid');
  perform test_support.expect_value('v_charge_status overdue (vencido con pendiente)', $q$select status::text from public.v_charge_status where charge_id = test_support.id('C2')$q$, 'overdue');
  perform test_support.expect_value('v_charge_status pending', $q$select status::text from public.v_charge_status where charge_id = test_support.id('C3')$q$, 'pending');
  perform test_support.expect_value('v_charge_status partially_paid', $q$select status::text from public.v_charge_status where charge_id = test_support.id('C4')$q$, 'partially_paid');
  perform test_support.expect_value('v_charge_status pendiente de C2', $q$select pending_cents::text from public.v_charge_status where charge_id = test_support.id('C2')$q$, '10000');
  perform test_support.expect_value('v_pack_usage PK1 usadas/restantes/programadas', $q$select lessons_used || '/' || lessons_remaining || '/' || lessons_scheduled || '/' || lessons_unbooked from public.v_pack_usage where pack_id = test_support.id('PK1')$q$, '1/9/1/8');
  perform test_support.expect_value('v_pack_usage PK2 (no_show consume)', $q$select lessons_used::text from public.v_pack_usage where pack_id = test_support.id('PK2')$q$, '1');
  perform test_support.expect_value('v_student_progress media', $q$select avg_score::text from public.v_student_progress where student_id = test_support.id('STU1') and skill = 'vehicle_control'$q$, '4.00');
  perform test_support.expect_value('v_student_progress última nota', $q$select last_score::text from public.v_student_progress where student_id = test_support.id('STU1') and skill = 'steering'$q$, '3');
  perform test_support.as_admin();
  insert into public.payments (student_id, amount_cents, method, paid_at, registered_by_profile_id)
  values (test_support.id('STU1'), -5000, 'refund', now(), test_support.id('SEC'));
  perform test_support.login(test_support.id('DIR'));
  perform test_support.expect_value('devolución aumenta la deuda', $q$select balance_cents::text from public.v_student_balance where student_id = test_support.id('STU1')$q$, '15000');
  perform test_support.as_admin();
  update public.lessons set deleted_at = now() where id = test_support.id('L1');
  perform test_support.login(test_support.id('DIR'));
  perform test_support.expect_value('prácticas borradas no cuentan en el bono', $q$select lessons_used::text from public.v_pack_usage where pack_id = test_support.id('PK1')$q$, '0');
end $$;
rollback;

-- student.created
begin;
do $$
declare v uuid := gen_random_uuid();
begin
  perform test_support.login(test_support.id('SEC'));
  insert into public.students (id, first_name, last_name, national_id, phone, license_type, enrolled_at)
  values (v, 'Nueva', 'Alumna', '99999999R', '600111222', 'B', current_date);
  perform test_support.as_admin();
  perform test_support.check('student.created: 5 documentos obligatorios missing', (select count(*) from public.documents where student_id = v and status = 'missing'
    and doc_type in ('id_document', 'medical_certificate', 'dgt_fee_receipt', 'photo', 'enrollment_contract')) = 5);
  perform test_support.check('student.created: sin documentos opcionales', (select count(*) from public.documents where student_id = v) = 5);
  perform test_support.check('student.created: theory_access pending', (select status = 'pending' from public.theory_access where student_id = v));
  perform test_support.check('alta de alumno no audita datos personales', not exists (select 1 from public.audit_log where entity_id = v));
  -- borrar y reutilizar DNI
  update public.students set deleted_at = now() where id = v;
  insert into public.students (first_name, last_name, national_id, phone, license_type, enrolled_at)
  values ('Otra', 'Vez', '99999999R', '600111223', 'B', current_date);
  perform test_support.check('DNI reutilizable tras borrado lógico', true);
end $$;
rollback;

-- auditoría
begin;
do $$
declare v_pay uuid; v_log public.audit_log;
begin
  perform test_support.login(test_support.id('SEC'));
  insert into public.payments (student_id, charge_id, amount_cents, method, paid_at, registered_by_profile_id)
  values (test_support.id('STU2'), test_support.id('C3'), 5000, 'cash', now(), test_support.id('SEC')) returning id into v_pay;
  update public.students set status = 'paused' where id = test_support.id('STU2');
  update public.students set phone = '600000000' where id = test_support.id('STU3');
  perform public.cancel_lesson(test_support.id('L4'), 'test');
  perform test_support.login(test_support.id('DIR'));
  select * into v_log from public.audit_log where action = 'payment.create' and entity_id = v_pay;
  perform test_support.check('audit payment.create con actor user', v_log.actor_kind = 'user' and v_log.actor_profile_id = test_support.id('SEC') and v_log.entity = 'pay' and v_log.before is null);
  perform test_support.check('audit payment: después con importe', (v_log.after ->> 'amount_cents')::int = 5000);
  perform test_support.check('audit student.status_change', exists (select 1 from public.audit_log where action = 'student.status_change'
    and entity_id = test_support.id('STU2') and before ->> 'status' = 'active' and after ->> 'status' = 'paused'));
  perform test_support.check('audit student no incluye datos personales', not exists (select 1 from public.audit_log where entity = 'stu' and (after ? 'phone' or after ? 'first_name' or after ? 'notes')));
  perform test_support.check('cambio de contacto no genera audit', not exists (select 1 from public.audit_log where entity_id = test_support.id('STU3') and action like 'student.%'));
  perform test_support.check('audit lesson.cancel', exists (select 1 from public.audit_log where action = 'lesson.cancel' and entity_id = test_support.id('L4')
    and before ->> 'status' = 'scheduled' and after ->> 'status' = 'cancelled_by_school'));
  perform test_support.as_admin();
  update public.students set status = 'dropped' where id = test_support.id('STU4');
  perform test_support.check('audit como sistema sin JWT', exists (select 1 from public.audit_log where entity_id = test_support.id('STU4') and actor_kind = 'system' and actor_profile_id is null));
end $$;
rollback;

-- documentos
begin;
do $$
declare v_doc uuid; v_other uuid;
begin
  perform test_support.as_admin();
  select id into v_doc from public.documents where student_id = test_support.id('STU1') and doc_type = 'photo';
  select id into v_other from public.documents where student_id = test_support.id('STU2') and doc_type = 'photo';
  perform test_support.login(test_support.id('ALU1'));
  perform test_support.expect_error('alumno: ruta de archivo incorrecta', format($f$update public.documents set file_path = 'x/y', status = 'uploaded' where id = %L$f$, v_doc), '23514');
  perform test_support.expect_error('alumno no aprueba su documento', format($f$update public.documents set status = 'approved' where id = %L$f$, v_doc), 'CL403', 'invalid_status');
  perform test_support.expect_affected('alumno no toca documento ajeno', format($f$update public.documents set status = 'uploaded', file_path = test_support.id('STU2')::text || '/' || %L where id = %L$f$, v_other, v_other), 0);
  perform test_support.expect_affected('alumno sube su documento', format($f$update public.documents set status = 'uploaded', file_path = test_support.id('STU1')::text || '/' || id::text where id = %L$f$, v_doc), 1);
  perform test_support.expect_affected('alumno no edita tras subir (uploaded)', format($f$update public.documents set status = 'uploaded' where id = %L$f$, v_doc), 0);
  perform test_support.check('uploaded_by_profile_id fijado', (select uploaded_by_profile_id = test_support.id('ALU1') from public.documents where id = v_doc));
  perform test_support.login(test_support.id('SEC'));
  perform test_support.expect_error('rechazar exige motivo', format($f$update public.documents set status = 'rejected' where id = %L$f$, v_doc), 'CL422', 'rejection_reason_required');
  perform test_support.expect_affected('secretaría rechaza con motivo', format($f$update public.documents set status = 'rejected', rejection_reason = 'borrosa' where id = %L$f$, v_doc), 1);
  perform test_support.check('reviewed_by/at fijados', (select reviewed_by_profile_id = test_support.id('SEC') and reviewed_at is not null from public.documents where id = v_doc));
  perform test_support.login(test_support.id('ALU1'));
  perform test_support.expect_affected('alumno vuelve a subir si rejected', format($f$update public.documents set status = 'uploaded', file_path = test_support.id('STU1')::text || '/' || id::text where id = %L$f$, v_doc), 1);
  perform test_support.login(test_support.id('DIR'));
  perform test_support.check('audit document.status_change', exists (select 1 from public.audit_log where action = 'document.status_change' and entity_id = v_doc));
end $$;
rollback;

-- alcances de profesor: disponibilidad, incidencias, mensajes internos
begin;
do $$
declare v_av uuid;
begin
  perform test_support.login(test_support.id('PRO1'));
  perform test_support.expect_affected('profesor crea su bloqueo', $q$insert into public.instructor_availability (instructor_id, kind, starts_at, ends_at, reason) values (test_support.id('INS1'), 'block', now() + interval '10 days', now() + interval '11 days', 'vacaciones')$q$, 1);
  perform test_support.expect_error('profesor no crea disponibilidad ajena', $q$insert into public.instructor_availability (instructor_id, kind, starts_at, ends_at) values (test_support.id('INS2'), 'block', now() + interval '10 days', now() + interval '11 days')$q$, '42501');
  perform test_support.expect_value('profesor ve solo su disponibilidad', $q$select count(*)::text from public.instructor_availability where instructor_id = test_support.id('INS2')$q$, '0');
  select id into v_av from public.instructor_availability where reason = 'vacaciones';
  perform test_support.expect_affected('profesor borra (lógico) su bloqueo', format($f$update public.instructor_availability set deleted_at = now() where id = %L$f$, v_av), 1);
  perform test_support.expect_affected('profesor reporta incidencia', $q$insert into public.vehicle_incidents (vehicle_id, reported_by_profile_id, kind, description) values (test_support.id('VEH1'), test_support.id('PRO1'), 'fuel', 'repostar')$q$, 1);
  perform test_support.expect_error('incidencia a nombre de otro', $q$insert into public.vehicle_incidents (vehicle_id, reported_by_profile_id, kind) values (test_support.id('VEH1'), test_support.id('PRO2'), 'fuel')$q$, '42501');
  perform test_support.expect_affected('profesor envía mensaje interno', $q$insert into public.messages (channel, direction, trigger, body, sent_by_profile_id, recipient_profile_id) values ('internal', 'outbound', 'manual', 'hola', test_support.id('PRO1'), test_support.id('SEC'))$q$, 1);
  perform test_support.expect_error('profesor no envía por WhatsApp', $q$insert into public.messages (channel, direction, trigger, body, sent_by_profile_id, recipient_student_id) values ('whatsapp', 'outbound', 'manual', 'hola', test_support.id('PRO1'), test_support.id('STU1'))$q$, '42501');
  perform test_support.login(test_support.id('PRO2'));
  perform test_support.expect_value('otro profesor no ve incidencias ajenas', $q$select count(*)::text from public.vehicle_incidents$q$, '0');
  perform test_support.login(test_support.id('SEC'));
  perform test_support.expect_value('secretaría ve incidencias', $q$select count(*)::text from public.vehicle_incidents$q$, '1');
  perform test_support.expect_value('secretaría ve mensajes internos', $q$select count(*)::text from public.messages where channel = 'internal'$q$, '2');
end $$;
rollback;

-- borrado lógico: el alumno no ve filas borradas; el staff sí
begin;
do $$
begin
  perform test_support.as_admin();
  update public.messages set deleted_at = now() where id = test_support.id('M1');
  perform test_support.login(test_support.id('ALU1'));
  perform test_support.expect_value('alumno no ve mensajes borrados', $q$select count(*)::text from public.messages$q$, '0');
  perform test_support.login(test_support.id('SEC'));
  perform test_support.expect_value('staff ve filas borradas (papelera)', $q$select count(*)::text from public.messages where id = test_support.id('M1')$q$, '1');
end $$;
rollback;
