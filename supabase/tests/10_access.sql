-- 10_access.sql: aislamiento entre roles, alumnos y profesores; anon; guards; constraints; estructura.

-- ===== ALUMNO 1: solo ve lo suyo =====
begin;
do $$
begin
  perform test_support.login(test_support.id('ALU1'));
  perform test_support.check('alumno ve solo su ficha', (select count(*) from public.students) = 1
    and (select id from public.students) = test_support.id('STU1'));
  perform test_support.expect_value('alumno no ve a otro alumno', $q$select count(*)::text from public.students where id = test_support.id('STU2')$q$, '0');
  perform test_support.expect_value('alumno ve solo sus prácticas', $q$select count(*)::text from public.lessons$q$, '2');
  perform test_support.expect_value('alumno ve solo sus cargos', $q$select count(*)::text from public.charges$q$, '2');
  perform test_support.expect_value('alumno ve solo sus pagos', $q$select count(*)::text from public.payments$q$, '2');
  perform test_support.expect_value('alumno ve solo sus bonos', $q$select count(*)::text from public.lesson_packs$q$, '1');
  perform test_support.expect_value('alumno ve solo sus mensajes', $q$select count(*)::text from public.messages$q$, '1');
  perform test_support.expect_value('alumno ve solo su documentación', $q$select count(*)::text from public.documents where student_id <> test_support.id('STU1')$q$, '0');
  perform test_support.expect_error('alumno no puede leer students.notes', $q$select notes from public.students$q$, '42501');
  perform test_support.expect_value('alumno no lee v_students_full', $q$select count(*)::text from public.v_students_full$q$, '0');
  perform test_support.expect_error('alumno no puede leer internal_notes', $q$select internal_notes from public.lesson_evaluations$q$, '42501');
  perform test_support.expect_value('alumno ve su evaluación sin notas internas', $q$select count(*)::text from public.lesson_evaluations$q$, '1');
  perform test_support.expect_value('alumno no lee v_lesson_evaluations_internal', $q$select count(*)::text from public.v_lesson_evaluations_internal$q$, '0');
  perform test_support.expect_error('alumno no puede leer token_hash', $q$select token_hash from public.waitlist_offer_recipients$q$, '42501');
  perform test_support.expect_value('alumno no ve school_settings directa', $q$select count(*)::text from public.school_settings$q$, '0');
  perform test_support.expect_value('alumno ve ajustes públicos', $q$select count(*)::text from public.v_school_settings_public$q$, '1');
  perform test_support.expect_value('alumno ve escuela pública', $q$select count(*)::text from public.v_school_public$q$, '1');
  perform test_support.expect_value('alumno no ve leads', $q$select count(*)::text from public.leads$q$, '0');
  perform test_support.expect_value('alumno no ve exámenes', $q$select count(*)::text from public.exams$q$, '0');
  perform test_support.expect_value('alumno no ve audit_log', $q$select count(*)::text from public.audit_log$q$, '0');
  perform test_support.expect_value('alumno solo ve precios activos', $q$select count(*)::text from public.price_items$q$, '3');
  perform test_support.expect_value('alumno ve saldo propio', $q$select balance_cents::text from public.v_student_balance$q$, '10000');
  perform test_support.expect_value('alumno ve profesores (nombre) vía vista pública', $q$select count(*)::text from public.v_instructors_public$q$, '2');
  perform test_support.expect_value('alumno no lee la tabla instructors', $q$select count(*)::text from public.instructors$q$, '0');
  perform test_support.expect_value('alumno ve solo su perfil', $q$select count(*)::text from public.profiles$q$, '1');
  -- escrituras
  perform test_support.expect_error('alumno NO inserta en lessons', $q$insert into public.lessons (student_id, instructor_id, starts_at, ends_at, booking_source) values (test_support.id('STU1'), test_support.id('INS1'), now() + interval '9 days', now() + interval '9 days 1 hour', 'alumno_portal')$q$, '42501');
  perform test_support.expect_affected('alumno NO actualiza lessons', $q$update public.lessons set status = 'cancelled_by_student'$q$, 0);
  perform test_support.expect_error('alumno no borra (sin DELETE)', $q$delete from public.students$q$, '42501');
  perform test_support.expect_error('alumno no inserta pagos', $q$insert into public.payments (student_id, amount_cents, method, paid_at, registered_by_profile_id) values (test_support.id('STU1'), 100, 'cash', now(), test_support.id('ALU1'))$q$, '42501');
  perform test_support.expect_error('alumno no inserta cargos', $q$insert into public.charges (student_id, concept, amount_cents, due_date) values (test_support.id('STU1'), 'other', 100, current_date)$q$, '42501');
  perform test_support.expect_affected('alumno edita su contacto', $q$update public.students set phone = '699999999', whatsapp_opt_in = false$q$, 1);
  perform test_support.expect_error('alumno no edita su nombre', $q$update public.students set first_name = 'X'$q$, 'CL403', 'column_not_editable');
  perform test_support.expect_error('alumno no edita notes', $q$update public.students set notes = 'x'$q$, 'CL403', 'column_not_editable');
  perform test_support.expect_error('alumno no se cambia el estado', $q$update public.students set status = 'licensed'$q$, 'CL403', 'column_not_editable');
  perform test_support.expect_affected('alumno edita su nombre de perfil', $q$update public.profiles set full_name = 'Alberto A.'$q$, 1);
  perform test_support.expect_error('alumno no cambia su rol', $q$update public.profiles set role = 'director'$q$, 'CL403', 'column_not_editable');
  perform test_support.expect_affected('alumno no edita perfil ajeno', $q$update public.profiles set full_name = 'x' where id = test_support.id('ALU2')$q$, 0);
  perform test_support.expect_error('alumno no inserta perfiles', $q$insert into public.profiles (id, role, full_name, email) values (gen_random_uuid(), 'director', 'x', 'x@x.invalid')$q$, '42501');
  perform test_support.expect_error('alumno no inserta plantillas', $q$insert into public.message_templates (code, channel, body) values ('x', 'email', 'x')$q$, '42501');
  perform test_support.expect_affected('alumno no edita configuración', $q$update public.school_settings set booking_window_days = 99$q$, 0);
end $$;
rollback;

-- ===== ALUMNO 2 =====
begin;
do $$
begin
  perform test_support.login(test_support.id('ALU2'));
  perform test_support.expect_value('alumno2 ve su ficha', $q$select id::text from public.students$q$, test_support.id('STU2')::text);
  perform test_support.expect_value('alumno2 ve sus 2 prácticas', $q$select count(*)::text from public.lessons$q$, '2');
  perform test_support.expect_value('alumno2 no ve el bono de otro', $q$select count(*)::text from public.lesson_packs where student_id <> test_support.id('STU2')$q$, '0');
  perform test_support.expect_value('alumno2 saldo propio', $q$select balance_cents::text from public.v_student_balance$q$, '30000');
  perform test_support.expect_value('alumno2 no ve la evaluación de otro', $q$select count(*)::text from public.lesson_evaluations$q$, '0');
  perform test_support.expect_value('alumno2 no ve items de otro', $q$select count(*)::text from public.lesson_evaluation_items$q$, '0');
end $$;
rollback;

-- ===== PROFESOR 1: solo sus alumnos (rel), sin pagos ni notes =====
begin;
do $$
begin
  perform test_support.login(test_support.id('PRO1'));
  perform test_support.expect_value('profesor ve alumnos rel (2)', $q$select count(*)::text from public.students$q$, '2');
  perform test_support.expect_value('profesor no ve alumno sin prácticas suyas', $q$select count(*)::text from public.students where id in (test_support.id('STU3'), test_support.id('STU4'))$q$, '0');
  perform test_support.expect_error('profesor no lee students.notes', $q$select notes from public.students$q$, '42501');
  perform test_support.expect_value('profesor no lee v_students_full', $q$select count(*)::text from public.v_students_full$q$, '0');
  perform test_support.expect_value('profesor no ve pagos', $q$select count(*)::text from public.payments$q$, '0');
  perform test_support.expect_value('profesor no ve cargos', $q$select count(*)::text from public.charges$q$, '0');
  perform test_support.expect_value('profesor no ve deuda', $q$select count(*)::text from public.v_student_balance$q$, '0');
  perform test_support.expect_value('profesor no ve documentos', $q$select count(*)::text from public.documents$q$, '0');
  perform test_support.expect_value('profesor ve solo sus prácticas', $q$select count(*)::text from public.lessons$q$, '3');
  perform test_support.expect_value('profesor ve todos los vehículos', $q$select count(*)::text from public.vehicles$q$, '2');
  perform test_support.expect_value('profesor ve bonos rel', $q$select count(*)::text from public.lesson_packs$q$, '2');
  perform test_support.expect_value('profesor ve créditos totales del bono (v_pack_usage)', $q$select lessons_remaining::text from public.v_pack_usage where pack_id = test_support.id('PK1')$q$, '9');
  perform test_support.expect_value('profesor ve teoría rel', $q$select count(*)::text from public.theory_access$q$, '2');
  perform test_support.expect_value('profesor solo ve su ficha de profesor', $q$select count(*)::text from public.instructors$q$, '1');
  perform test_support.expect_value('profesor no ve leads', $q$select count(*)::text from public.leads$q$, '0');
  perform test_support.expect_value('profesor no ve lista de espera', $q$select count(*)::text from public.waitlist_entries$q$, '0');
  perform test_support.expect_value('profesor no ve audit_log', $q$select count(*)::text from public.audit_log$q$, '0');
  perform test_support.expect_value('profesor ve sus evaluaciones', $q$select count(*)::text from public.lesson_evaluations$q$, '1');
  perform test_support.expect_error('profesor no lee internal_notes de la tabla', $q$select internal_notes from public.lesson_evaluations$q$, '42501');
  perform test_support.expect_value('profesor lee internal_notes propias por vista', $q$select count(*)::text from public.v_lesson_evaluations_internal where internal_notes is not null$q$, '1');
  perform test_support.expect_value('profesor ve solo mensajes internos propios', $q$select count(*)::text from public.messages$q$, '1');
  perform test_support.expect_affected('profesor no edita alumnos', $q$update public.students set phone = '1'$q$, 0);
  perform test_support.expect_error('profesor no inserta lessons', $q$insert into public.lessons (student_id, instructor_id, starts_at, ends_at, booking_source) values (test_support.id('STU1'), test_support.id('INS1'), now() + interval '9 days', now() + interval '9 days 1 hour', 'profesor')$q$, '42501');
  perform test_support.expect_error('profesor no mueve prácticas', $q$update public.lessons set starts_at = starts_at + interval '1 hour' where id = test_support.id('L2')$q$, 'CL403', 'column_not_editable');
  perform test_support.expect_error('profesor no toca consumes_credit', $q$update public.lessons set consumes_credit = true where id = test_support.id('L2')$q$, 'CL403');
  perform test_support.expect_error('profesor solo edita teléfono/color propios', $q$update public.instructors set last_name = 'X'$q$, 'CL403', 'column_not_editable');
  perform test_support.expect_affected('profesor edita su teléfono', $q$update public.instructors set phone = '611111111'$q$, 1);
  perform test_support.expect_error('profesor no inserta pagos', $q$insert into public.payments (student_id, amount_cents, method, paid_at, registered_by_profile_id) values (test_support.id('STU1'), 100, 'cash', now(), test_support.id('PRO1'))$q$, '42501');
end $$;
rollback;

begin;
do $$
begin
  perform test_support.login(test_support.id('PRO2'));
  perform test_support.expect_value('profesor2 ve sus 2 alumnos', $q$select count(*)::text from public.students$q$, '2');
  perform test_support.expect_value('profesor2 no ve alumno de otro profesor', $q$select count(*)::text from public.students where id = test_support.id('STU1')$q$, '0');
  perform test_support.expect_value('profesor2 no ve evaluaciones de otro', $q$select count(*)::text from public.lesson_evaluations$q$, '0');
  perform test_support.expect_value('profesor2 no ve prácticas de otro', $q$select count(*)::text from public.lessons where instructor_id = test_support.id('INS1')$q$, '0');
end $$;
rollback;

-- ===== ANON: nada salvo funciones por token =====
begin;
do $$
begin
  perform test_support.as_anon();
  perform test_support.expect_error('anon no lee students', $q$select count(*) from public.students$q$, '42501');
  perform test_support.expect_error('anon no lee lessons', $q$select count(*) from public.lessons$q$, '42501');
  perform test_support.expect_error('anon no lee vistas', $q$select count(*) from public.v_school_public$q$, '42501');
  perform test_support.expect_error('anon no lee profiles', $q$select count(*) from public.profiles$q$, '42501');
  perform test_support.expect_error('anon no escribe', $q$insert into public.leads (full_name, source) values ('x', 'other')$q$, '42501');
  perform test_support.expect_error('anon no puede book_lesson', $q$select public.book_lesson(null, test_support.id('INS1'), now() + interval '3 days')$q$, '42501');
  perform test_support.expect_error('anon get token inválido', $q$select public.get_waitlist_offer_by_token('no-existe')$q$, 'CL404', 'token_invalid');
  perform test_support.expect_error('anon accept token inválido', $q$select public.accept_waitlist_offer('no-existe')$q$, 'CL404', 'token_invalid');
  perform test_support.expect_error('anon no ejecuta create_waitlist_offer_recipient', $q$select * from public.create_waitlist_offer_recipient(gen_random_uuid(), gen_random_uuid())$q$, '42501');
  perform test_support.expect_error('anon no ejecuta expire_waitlist_offers', $q$select public.expire_waitlist_offers()$q$, '42501');
end $$;
rollback;

-- ===== SECRETARÍA =====
begin;
do $$
declare v_uid uuid := gen_random_uuid(); v_uid2 uuid := gen_random_uuid(); v_pay uuid; v_rcpt text;
begin
  perform test_support.as_admin();
  insert into auth.users (id, email) values (v_uid, 'nuevo1@demo.example.invalid'), (v_uid2, 'nuevo2@demo.example.invalid');
  perform test_support.login(test_support.id('SEC'));
  perform test_support.expect_value('secretaría ve todos los alumnos', $q$select count(*)::text from public.students$q$, '4');
  perform test_support.expect_error('secretaría no lee notes directo', $q$select notes from public.students$q$, '42501');
  perform test_support.expect_value('secretaría lee notes por v_students_full', $q$select count(*)::text from public.v_students_full where notes is not null$q$, '4');
  perform test_support.expect_value('secretaría ve schools', $q$select count(*)::text from public.schools$q$, '1');
  perform test_support.expect_affected('secretaría no edita escuela', $q$update public.schools set name = 'X'$q$, 0);
  perform test_support.expect_affected('secretaría no edita configuración', $q$update public.school_settings set booking_window_days = 99$q$, 0);
  perform test_support.expect_value('secretaría no ve audit_log', $q$select count(*)::text from public.audit_log$q$, '0');
  perform test_support.expect_affected('secretaría no cambia rol ajeno', $q$update public.profiles set role = 'secretaria' where id = test_support.id('PRO1')$q$, 0);
  perform test_support.expect_error('secretaría no cambia su propio rol', $q$update public.profiles set role = 'director' where id = test_support.id('SEC')$q$, 'CL403', 'column_not_editable');
  perform test_support.expect_error('secretaría no crea director', format($f$insert into public.profiles (id, role, full_name, email) values (%L, 'director', 'x', 'x@x.invalid')$f$, v_uid), 'CL403', 'role_not_assignable');
  perform test_support.expect_error('secretaría no crea secretaría', format($f$insert into public.profiles (id, role, full_name, email) values (%L, 'secretaria', 'x', 'x@x.invalid')$f$, v_uid), 'CL403', 'role_not_assignable');
  perform test_support.expect_affected('secretaría crea alumno', format($f$insert into public.profiles (id, role, full_name, email) values (%L, 'alumno', 'Nuevo Alumno', 'n@x.invalid')$f$, v_uid), 1);
  perform test_support.expect_affected('secretaría crea profesor', format($f$insert into public.profiles (id, role, full_name, email) values (%L, 'profesor', 'Nuevo Prof', 'p@x.invalid')$f$, v_uid2), 1);
  perform test_support.expect_error('secretaría no inserta precios', $q$insert into public.price_items (code, name, kind, amount_cents) values ('X', 'x', 'other', 1)$q$, '42501');
  perform test_support.expect_affected('secretaría edita body de plantilla', $q$update public.message_templates set body = 'nuevo texto' where code = 'lesson_reminder'$q$, 1);
  perform test_support.expect_error('secretaría no edita code de plantilla', $q$update public.message_templates set code = 'otro' where code = 'lesson_reminder'$q$, 'CL403', 'column_not_editable');
  perform test_support.expect_error('secretaría no inserta plantillas', $q$insert into public.message_templates (code, channel, body) values ('x', 'email', 'x')$q$, '42501');
  perform test_support.expect_affected('secretaría edita vehículos', $q$update public.vehicles set odometer_km = 43000 where id = test_support.id('VEH1')$q$, 1);
  perform test_support.expect_error('secretaría no borra vehículos', $q$update public.vehicles set deleted_at = now() where id = test_support.id('VEH1')$q$, 'CL403', 'delete_not_allowed');
  perform test_support.expect_error('secretaría no borra profesores', $q$update public.instructors set deleted_at = now() where id = test_support.id('INS1')$q$, 'CL403', 'delete_not_allowed');
  perform test_support.expect_error('secretaría no inserta evaluaciones', $q$insert into public.lesson_evaluations (lesson_id, instructor_id, student_id, overall_score) values (test_support.id('L1'), test_support.id('INS1'), test_support.id('STU1'), 3)$q$, '42501');
  perform test_support.expect_affected('secretaría borra lógicamente alumnos', $q$update public.students set deleted_at = now() where id = test_support.id('STU4')$q$, 1);
  -- pagos: C y U/D solo el mismo día
  insert into public.payments (student_id, charge_id, amount_cents, method, paid_at, registered_by_profile_id)
  values (test_support.id('STU2'), test_support.id('C3'), 5000, 'cash', now(), test_support.id('SEC'))
  returning id, receipt_number into v_pay, v_rcpt;
  perform test_support.check('recibo correlativo asignado', v_rcpt = 'R-000004', 'recibo=' || coalesce(v_rcpt, 'null'));
  perform test_support.expect_affected('secretaría edita pago del mismo día', format($f$update public.payments set amount_cents = 6000 where id = %L$f$, v_pay), 1);
  perform test_support.expect_error('secretaría no cambia receipt_number', format($f$update public.payments set receipt_number = 'R-999999' where id = %L$f$, v_pay), 'CL403');
  perform test_support.expect_error('pago de importe 0 rechazado', $q$insert into public.payments (student_id, amount_cents, method, paid_at, registered_by_profile_id) values (test_support.id('STU2'), 0, 'cash', now(), test_support.id('SEC'))$q$, '23514');
  perform test_support.expect_error('refund positivo rechazado', $q$insert into public.payments (student_id, amount_cents, method, paid_at, registered_by_profile_id) values (test_support.id('STU2'), 100, 'refund', now(), test_support.id('SEC'))$q$, '23514');
  insert into public.payments (student_id, amount_cents, method, paid_at, registered_by_profile_id)
  values (test_support.id('STU2'), 100, 'cash', now(), test_support.id('DIR')) returning id into v_pay;
  perform test_support.check('registered_by se fuerza al usuario autenticado', (select registered_by_profile_id from public.payments where id = v_pay) = test_support.id('SEC'));
  perform test_support.as_admin();
  update public.payments set created_at = now() - interval '2 days' where id = test_support.id('P1');
  perform test_support.login(test_support.id('SEC'));
  perform test_support.expect_affected('secretaría NO edita pago de días anteriores', $q$update public.payments set amount_cents = 1 where id = test_support.id('P1')$q$, 0);
  perform test_support.login(test_support.id('DIR'));
  perform test_support.expect_affected('director SÍ edita pago de días anteriores', $q$update public.payments set external_ref = 'corr' where id = test_support.id('P1')$q$, 1);
end $$;
rollback;

-- ===== DIRECTOR =====
begin;
do $$
declare v_uid uuid := gen_random_uuid();
begin
  perform test_support.as_admin();
  insert into auth.users (id, email) values (v_uid, 'nuevo3@demo.example.invalid');
  perform test_support.login(test_support.id('DIR'));
  perform test_support.expect_error('director no cambia su propio rol', $q$update public.profiles set role = 'secretaria' where id = test_support.id('DIR')$q$, 'CL403', 'own_role_change');
  perform test_support.expect_error('director no se desactiva', $q$update public.profiles set is_active = false where id = test_support.id('DIR')$q$, 'CL403', 'self_deactivation');
  perform test_support.expect_affected('director cambia rol de otro', $q$update public.profiles set role = 'secretaria' where id = test_support.id('PRO2')$q$, 1);
  perform test_support.expect_affected('director crea director', format($f$insert into public.profiles (id, role, full_name, email) values (%L, 'director', 'Otro Dir', 'od@x.invalid')$f$, v_uid), 1);
  perform test_support.expect_value('cambio de rol auditado', $q$select count(*)::text from public.audit_log where action = 'user.role_change' and entity_id = test_support.id('PRO2') and actor_profile_id = test_support.id('DIR') and actor_kind = 'user'$q$, '1');
  perform test_support.expect_value('director lee notes por vista', $q$select count(*)::text from public.v_students_full where notes like 'NOTA%'$q$, '4');
  perform test_support.expect_affected('director edita escuela', $q$update public.schools set phone = '911111111'$q$, 1);
  perform test_support.expect_error('nadie borra la escuela', $q$update public.schools set deleted_at = now()$q$, 'CL403', 'delete_not_allowed');
  perform test_support.expect_affected('director edita configuración', $q$update public.school_settings set booking_window_days = 21$q$, 1);
  perform test_support.expect_value('cambio de configuración auditado', $q$select count(*)::text from public.audit_log where action = 'settings.update' and actor_kind = 'user'$q$, '1');
  perform test_support.expect_affected('director borra lógicamente profesor', $q$update public.vehicles set deleted_at = now() where id = test_support.id('VEH2')$q$, 1);
  perform test_support.expect_affected('director inserta precio', $q$insert into public.price_items (code, name, kind, amount_cents) values ('NUEVO', 'Nuevo', 'other', 100)$q$, 1);
  perform test_support.expect_affected('director inserta evaluación solo director/profesor', $q$update public.lesson_evaluations set overall_score = 5$q$, 1);
  -- audit_log: solo inserción
  perform test_support.expect_error('audit_log: authenticated no inserta', $q$insert into public.audit_log (actor_kind, action, entity, entity_id) values ('user', 'x', 'les', gen_random_uuid())$q$, '42501');
  perform test_support.expect_error('audit_log: authenticated no actualiza', $q$update public.audit_log set action = 'x'$q$, '42501');
  perform test_support.expect_error('audit_log: authenticated no borra', $q$delete from public.audit_log$q$, '42501');
  perform test_support.as_admin();
  perform test_support.expect_error('audit_log: ni el propietario actualiza', $q$update public.audit_log set action = 'x'$q$, 'CL403', 'audit_immutable');
  perform test_support.expect_error('audit_log: ni el propietario borra', $q$delete from public.audit_log$q$, 'CL403', 'audit_immutable');
  perform test_support.expect_error('audit_log: ni truncate', $q$truncate public.audit_log$q$, 'CL403', 'audit_immutable');
  -- usuario desactivado = sin acceso
  update public.profiles set is_active = false where id = test_support.id('PRO1');
  perform test_support.login(test_support.id('PRO1'));
  perform test_support.expect_value('profesor desactivado no ve nada', $q$select count(*)::text from public.lessons$q$, '0');
  perform test_support.expect_value('profesor desactivado no ve su perfil', $q$select count(*)::text from public.profiles$q$, '0');
  perform test_support.as_admin();
  update public.profiles set is_active = true, deleted_at = now() where id = test_support.id('ALU3');
  perform test_support.login(test_support.id('ALU3'));
  perform test_support.expect_value('usuario borrado no ve nada', $q$select count(*)::text from public.students$q$, '0');
end $$;
rollback;

-- ===== CONSTRAINTS, ESTRUCTURA Y ENUMS (como propietario) =====
begin;
do $$
begin
  perform test_support.as_admin();
  perform test_support.expect_error('singleton schools', $q$insert into public.schools (name) values ('Otra')$q$, '23505');
  perform test_support.expect_error('singleton school_settings', $q$insert into public.school_settings default values$q$, '23505');
  perform test_support.expect_error('national_id único', $q$insert into public.students (first_name, last_name, national_id, phone, license_type, enrolled_at) values ('a', 'b', '00000001r', '1', 'B', current_date)$q$, '23505');
  perform test_support.expect_error('plate única (sin mayúsculas)', $q$insert into public.vehicles (plate, vehicle_type, transmission) values ('0000aaa', 'car', 'manual')$q$, '23505');
  perform test_support.expect_error('price_items.code único', $q$insert into public.price_items (code, name, kind, amount_cents) values ('MATRICULA_B', 'x', 'other', 1)$q$, '23505');
  perform test_support.expect_error('message_templates.code único', $q$insert into public.message_templates (code, channel, body) values ('lesson_reminder', 'email', 'x')$q$, '23505');
  perform test_support.expect_error('lessons: solapa profesor', format($f$insert into public.lessons (student_id, instructor_id, starts_at, ends_at, booking_source) select test_support.id('STU4'), instructor_id, starts_at + interval '10 minutes', ends_at, 'secretaria' from public.lessons where id = %L$f$, test_support.id('L2')), '23P01');
  perform test_support.expect_error('lessons: solapa vehículo', format($f$insert into public.lessons (student_id, instructor_id, vehicle_id, starts_at, ends_at, booking_source) select test_support.id('STU4'), test_support.id('INS2'), vehicle_id, starts_at, ends_at, 'secretaria' from public.lessons where id = %L$f$, test_support.id('L2')), '23P01');
  perform test_support.expect_error('lessons: solapa alumno', format($f$insert into public.lessons (student_id, instructor_id, starts_at, ends_at, booking_source) select student_id, test_support.id('INS2'), starts_at, ends_at, 'secretaria' from public.lessons where id = %L$f$, test_support.id('L2')), '23P01');
  perform test_support.check('lessons: no hay solape si una está cancelada', (
    select count(*) = 0 from public.lessons a join public.lessons b on a.id < b.id and a.instructor_id = b.instructor_id
    and a.status = 'scheduled' and b.status = 'scheduled' and tstzrange(a.starts_at, a.ends_at) && tstzrange(b.starts_at, b.ends_at)));
  perform test_support.expect_error('ends_at > starts_at', $q$insert into public.lessons (student_id, instructor_id, starts_at, ends_at, booking_source) values (test_support.id('STU4'), test_support.id('INS1'), now(), now(), 'secretaria')$q$, '23514');
  perform test_support.expect_error('score 1-5', $q$update public.lesson_evaluations set overall_score = 6$q$, '23514');
  perform test_support.expect_error('item score 1-5', $q$update public.lesson_evaluation_items set score = 0$q$, '23514');
  perform test_support.expect_error('charges amount > 0', $q$insert into public.charges (student_id, concept, amount_cents, due_date) values (test_support.id('STU1'), 'other', 0, current_date)$q$, '23514');
  perform test_support.expect_error('availability recurring exige weekday', $q$insert into public.instructor_availability (instructor_id, kind, start_time, end_time) values (test_support.id('INS1'), 'recurring', '08:00', '09:00')$q$, '23514');
  perform test_support.expect_error('availability weekday 1-7', $q$insert into public.instructor_availability (instructor_id, kind, weekday, start_time, end_time) values (test_support.id('INS1'), 'recurring', 8, '08:00', '09:00')$q$, '23514');
  perform test_support.expect_error('availability block exige starts/ends', $q$insert into public.instructor_availability (instructor_id, kind, weekday, start_time, end_time) values (test_support.id('INS1'), 'block', 1, '08:00', '09:00')$q$, '23514');
  perform test_support.expect_error('availability ends > starts', $q$insert into public.instructor_availability (instructor_id, kind, starts_at, ends_at) values (test_support.id('INS1'), 'extra', now(), now() - interval '1 hour')$q$, '23514');
  perform test_support.expect_error('documents.file_path formato', $q$update public.documents set file_path = 'otra/ruta' where student_id = test_support.id('STU1') and doc_type = 'photo'$q$, '23514');
  perform test_support.expect_error('waitlist weekdays 1-7', $q$update public.waitlist_entries set preferred_weekdays = array[8]::smallint[]$q$, '23514');
  perform test_support.expect_error('theory score <= total', $q$insert into public.theory_results (student_id, taken_at, score, total, passed, source) values (test_support.id('STU1'), now(), 31, 30, true, 'manual')$q$, '23514');
  perform test_support.expect_error('FK: cargo con alumno inexistente', $q$insert into public.charges (student_id, concept, amount_cents, due_date) values (gen_random_uuid(), 'other', 100, current_date)$q$, '23503');
  perform test_support.expect_error('id inmutable', $q$update public.students set id = gen_random_uuid() where id = test_support.id('STU1')$q$, 'CL422');
  perform test_support.expect_error('instructor sin permisos de carnet', $q$update public.instructors set license_types = '{}' where id = test_support.id('INS1')$q$, '23514');
  -- estructura
  perform test_support.expect_value('ninguna tabla lleva school_id', $q$select count(*)::text from information_schema.columns where table_schema = 'public' and column_name = 'school_id'$q$, '0');
  perform test_support.expect_value('RLS activo en todas las tablas', $q$select count(*)::text from pg_tables where schemaname = 'public' and not rowsecurity$q$, '0');
  perform test_support.expect_value('26 tablas ENT', $q$select count(*)::text from pg_tables where schemaname = 'public'$q$, '26');
  perform test_support.expect_value('definer sin search_path fijo = 0', $q$select count(*)::text from pg_proc p join pg_namespace n on n.oid = p.pronamespace where n.nspname = 'public' and p.prosecdef and not coalesce(p.proconfig::text like '%search_path=%', false)$q$, '0');
  perform test_support.expect_value('anon sin EXECUTE sobre book_lesson', $q$select has_function_privilege('anon', 'public.book_lesson(uuid,uuid,timestamptz,timestamptz,uuid,uuid,text)', 'execute')::text$q$, 'false');
  perform test_support.expect_value('anon con EXECUTE sobre accept_waitlist_offer', $q$select has_function_privilege('anon', 'public.accept_waitlist_offer(text)', 'execute')::text$q$, 'true');
  perform test_support.expect_value('authenticated sin DELETE en tablas', $q$select count(*)::text from information_schema.role_table_grants where grantee = 'authenticated' and table_schema = 'public' and privilege_type = 'DELETE'$q$, '0');
  perform test_support.expect_value('enum lesson_status 5', $q$select count(*)::text from pg_enum where enumtypid = 'public.lesson_status'::regtype$q$, '5');
  perform test_support.expect_value('enum skill 20', $q$select count(*)::text from pg_enum where enumtypid = 'public.skill'::regtype$q$, '20');
  perform test_support.expect_value('enum license_type 12', $q$select count(*)::text from pg_enum where enumtypid = 'public.license_type'::regtype$q$, '12');
  perform test_support.expect_value('enum entity_ref 25', $q$select count(*)::text from pg_enum where enumtypid = 'public.entity_ref'::regtype$q$, '25');
  perform test_support.expect_value('enum message_trigger 11', $q$select count(*)::text from pg_enum where enumtypid = 'public.message_trigger'::regtype$q$, '11');
  perform test_support.expect_value('enum charge_status 4', $q$select count(*)::text from pg_enum where enumtypid = 'public.charge_status'::regtype$q$, '4');
end $$;
rollback;
