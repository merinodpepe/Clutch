\o /dev/null
begin;

-- ========== anon ==========
select test.as_anon();
select test.throws($q$select * from public.students$q$, '42501', 'anon: sin acceso a students');
select test.throws($q$select * from public.v_school_public$q$, '42501', 'anon: sin acceso a vistas');
select test.throws($q$select public.book_lesson(test.id('s_ana'), test.id('ins1'), now() + interval '3 days')$q$, '42501', 'anon: no ejecuta book_lesson');

-- ========== alumno (Ana) ==========
select test.login(test.id('u_ana'));
select test.rows($q$select 1 from public.students$q$, 0, 'alumno: la tabla students es invisible (usa v_my_student)');
select test.rows($q$select 1 from public.v_my_student$q$, 1, 'alumno: ve su propia ficha');
select test.is_true(not exists (select 1 from information_schema.columns where table_name = 'v_my_student' and column_name = 'notes'), 'alumno: v_my_student no incluye notas internas');
select test.rows($q$select 1 from public.leads$q$, 0, 'alumno: sin acceso a leads');
select test.rows($q$select 1 from public.lessons where student_id <> test.id('s_ana')$q$, 0, 'alumno: no ve prácticas de otros');
select test.rows($q$select 1 from public.lessons$q$, 4, 'alumno: ve sus 4 prácticas');
select test.rows($q$select 1 from public.charges$q$, 2, 'alumno: ve sus cargos');
select test.rows($q$select 1 from public.payments where student_id <> test.id('s_ana')$q$, 0, 'alumno: no ve pagos ajenos');
select test.rows($q$select 1 from public.documents where student_id <> test.id('s_ana')$q$, 0, 'alumno: no ve documentos ajenos');
select test.rows($q$select 1 from public.audit_log$q$, 0, 'alumno: sin acceso al audit log');
select test.rows($q$select 1 from public.lesson_evaluations$q$, 0, 'alumno: la tabla de evaluaciones es invisible (usa v_my_evaluations)');
select test.rows($q$select 1 from public.v_my_evaluations$q$, 2, 'alumno: ve sus evaluaciones');
select test.is_true(not exists (select 1 from information_schema.columns where table_name = 'v_my_evaluations' and column_name = 'internal_notes'), 'alumno: v_my_evaluations oculta internal_notes');
select test.rows($q$select 1 from public.lesson_evaluation_items$q$, 4, 'alumno: ve las puntuaciones de sus evaluaciones');
select test.rows($q$select 1 from public.messages$q$, 1, 'alumno: ve sus mensajes');
select test.rows($q$select 1 from public.price_items$q$, 4, 'alumno: ve precios activos');
select test.rows($q$select 1 from public.message_templates$q$, 0, 'alumno: sin plantillas');
select test.rows($q$select 1 from public.profiles$q$, 1, 'alumno: solo ve su perfil');
select test.rows($q$select 1 from public.v_instructors_public$q$, 2, 'alumno: ve nombre de profesores (vista pública)');
select test.rows($q$select 1 from public.instructors$q$, 0, 'alumno: tabla instructors invisible');
select test.rows($q$select 1 from public.vehicles$q$, 0, 'alumno: tabla vehicles invisible');
select test.rows($q$select 1 from public.v_vehicles_public$q$, 3, 'alumno: vehículos públicos (marca/modelo/transmisión)');
select test.rows($q$select 1 from public.v_school_settings_public$q$, 1, 'alumno: ajustes públicos');
select test.rows($q$select 1 from public.school_settings$q$, 0, 'alumno: ajustes completos invisibles');
select test.throws($q$insert into public.payments (student_id, amount_cents, method, registered_by_profile_id) values (test.id('s_ana'), 100, 'cash', test.id('u_ana'))$q$, '42501', 'alumno: no registra pagos');
select test.throws($q$insert into public.lessons (student_id, instructor_id, starts_at, ends_at, booking_source) values (test.id('s_ana'), test.id('ins1'), now() + interval '9 days', now() + interval '9 days 1 hour', 'alumno_portal')$q$, '42501', 'alumno: no inserta prácticas directamente');
select test.affects($q$update public.lessons set status = 'completed'$q$, 0, 'alumno: no actualiza prácticas directamente');
select test.throws($q$delete from public.lessons$q$, '42501', 'alumno: no borra');
select test.throws($q$select token_hash from public.waitlist_offer_recipients$q$, '42501', 'alumno: no lee token_hash');
select test.affects($q$update public.profiles set full_name = 'Ana Renombrada', phone = '611111111' where id = test.id('u_ana')$q$, 1, 'alumno: edita nombre y teléfono propios');
select test.throws($q$update public.profiles set role = 'secretaria' where id = test.id('u_ana')$q$, 'only_backend_can_change_roles', 'alumno: no se asciende a secretaría');
select test.throws($q$update public.profiles set is_active = false where id = test.id('u_ana')$q$, 'cannot_change_account_status', 'alumno: no se desactiva');
select test.rows($q$select 1 from public.secretaries$q$, 0, 'alumno: no ve la tabla de secretarias');
select test.affects($q$update public.profiles set full_name = 'Hackeado' where id = test.id('u_beto')$q$, 0, 'alumno: no edita perfil ajeno');
select test.throws($q$select public.expire_waitlist_offers()$q$, 'forbidden', 'alumno: no ejecuta expire_waitlist_offers');
select test.throws($q$select public.create_waitlist_offer_recipient(gen_random_uuid(), gen_random_uuid())$q$, 'forbidden', 'alumno: no crea destinatarios de oferta');
select public.update_my_contact(p_phone => '622222222');
select test.eq((select phone from public.v_my_student), '622222222', 'alumno: update_my_contact cambia su teléfono');

-- ========== profesor 1 (Pablo) ==========
select test.login(test.id('u_pro1'));
select test.rows($q$select 1 from public.lessons$q$, 4, 'profesor: solo ve sus prácticas (las 4 de Ana)');
select test.rows($q$select 1 from public.lessons where instructor_id <> test.id('ins1')$q$, 0, 'profesor: no ve prácticas de otro profesor');
select test.rows($q$select 1 from public.v_instructor_students$q$, 1, 'profesor: ve solo alumnos con los que ha tenido prácticas');
select test.is_true(not exists (select 1 from information_schema.columns where table_name = 'v_instructor_students' and column_name in ('notes','national_id','email','address')), 'profesor: v_instructor_students sin notas ni datos personales sensibles');
select test.rows($q$select 1 from public.students$q$, 0, 'profesor: tabla students invisible');
select test.rows($q$select 1 from public.charges$q$, 0, 'profesor: sin acceso a cargos');
select test.rows($q$select 1 from public.payments$q$, 0, 'profesor: sin acceso a pagos');
select test.rows($q$select 1 from public.v_student_balance$q$, 0, 'profesor: no ve deuda de alumnos');
select test.rows($q$select 1 from public.documents$q$, 0, 'profesor: sin acceso a documentos');
select test.rows($q$select 1 from public.leads$q$, 0, 'profesor: sin acceso a leads');
select test.rows($q$select 1 from public.messages$q$, 0, 'profesor: no ve mensajes de alumnos');
select test.rows($q$select 1 from public.vehicles$q$, 3, 'profesor: ve vehículos');
select test.rows($q$select 1 from public.lesson_packs$q$, 1, 'profesor: ve bono del alumno relacionado (créditos)');
select test.rows($q$select 1 from public.v_pack_usage$q$, 1, 'profesor: v_pack_usage de alumno relacionado');
select test.rows($q$select 1 from public.instructors$q$, 1, 'profesor: solo su ficha de profesor');
select test.rows($q$select 1 from public.audit_log$q$, 0, 'profesor: sin audit log');
select test.affects($q$update public.vehicles set odometer_km = 1$q$, 0, 'profesor: no edita vehículos');
select test.affects($q$update public.students set phone = '1'$q$, 0, 'profesor: no edita alumnos');
select test.throws($q$insert into public.instructor_availability (instructor_id, kind, starts_at, ends_at, reason) values (test.id('ins2'), 'block', now(), now() + interval '1 day', 'x')$q$, '42501', 'profesor: no toca disponibilidad de otro');
select test.affects($q$insert into public.instructor_availability (instructor_id, kind, starts_at, ends_at, reason) values (test.id('ins1'), 'block', now() + interval '30 days', now() + interval '31 days', 'vacaciones')$q$, 1, 'profesor: crea su bloqueo de disponibilidad');
select test.affects($q$insert into public.vehicle_incidents (vehicle_id, reported_by_profile_id, kind, description) values (test.id('veh1'), test.id('u_pro1'), 'fuel', 'reserva')$q$, 1, 'profesor: reporta incidencia');
select test.throws($q$insert into public.vehicle_incidents (vehicle_id, reported_by_profile_id, kind) values (test.id('veh1'), test.id('u_pro2'), 'fuel')$q$, '42501', 'profesor: no reporta en nombre de otro');
select public.update_my_instructor_profile(p_color => '#000000');
select test.eq((select color from public.instructors), '#000000', 'profesor: edita su color');

-- ========== profesor 2 (Paula) ==========
select test.login(test.id('u_pro2'));
select test.rows($q$select 1 from public.v_instructor_students$q$, 1, 'profesora 2: solo ve a Beto (su única práctica)');
select test.rows($q$select 1 from public.v_pack_usage$q$, 0, 'profesora 2: no ve el bono de Ana');
select test.rows($q$select 1 from public.lesson_evaluations$q$, 0, 'profesora 2: no ve evaluaciones de otro profesor');

-- ========== secretaría ==========
select test.login(test.id('u_sec'));
select test.rows($q$select 1 from public.students$q$, 4, 'secretaría: ve todos los alumnos');
select test.is_true((select count(*) from public.audit_log) > 0, 'secretaría: lee el audit log');
select test.rows($q$select 1 from public.secretaries$q$, 2, 'secretaría: ve a su equipo (ENT-SEC)');
select test.affects($q$update public.secretaries set phone = '699999999' where profile_id = test.id('u_sec')$q$, 1, 'secretaría: edita su propia ficha');
select test.affects($q$update public.secretaries set phone = '1' where profile_id = test.id('u_sec2')$q$, 0, 'secretaría: no edita la ficha de otra secretaria');
select test.throws($q$insert into public.secretaries (profile_id, first_name, last_name) values (test.id('u_pro1'), 'X', 'Y')$q$, '42501', 'secretaría: las altas de secretaría las hace el backend');
select test.rows($q$select 1 from public.school_settings$q$, 1, 'secretaría: lee ajustes');
select test.affects($q$update public.school_settings set booking_window_days = 7$q$, 1, 'secretaría: cambia ajustes');
select test.affects($q$update public.price_items set amount_cents = 1$q$, 4, 'secretaría: gestiona precios');
select test.throws($q$update public.profiles set role = 'alumno' where id = test.id('u_pro1')$q$, 'only_backend_can_change_roles', 'secretaría: no cambia roles (solo el backend)');
select test.affects($q$update public.profiles set is_active = false where id = test.id('u_sec2')$q$, 0, 'secretaría: no desactiva a otra secretaria (RLS)');
select test.affects($q$update public.profiles set is_active = false where id = test.id('u_pro2')$q$, 1, 'secretaría: desactiva a un profesor');
select test.throws($q$insert into public.profiles (id, role, full_name, email) values (gen_random_uuid(), 'secretaria', 'Falsa', 'f@demo.invalid')$q$, '42501', 'secretaría: no crea otras secretarias');
select test.affects($q$update public.vehicles set deleted_at = now() where id = test.id('veh1')$q$, 1, 'secretaría: da de baja (borrado lógico) vehículos');
select test.affects($q$update public.vehicles set odometer_km = 43000 where id = test.id('veh1')$q$, 1, 'secretaría: edita vehículos');
select test.affects($q$update public.message_templates set body = 'nuevo texto {{student_first_name}}' where code = 'lesson_reminder'$q$, 1, 'secretaría: edita el cuerpo de plantillas');
select test.affects($q$update public.message_templates set is_active = false where code = 'lesson_reminder'$q$, 1, 'secretaría: gestiona plantillas completas');
select test.throws($q$select * from public.waitlist_offer_recipients where token_hash is not null$q$, '42501', 'secretaría: tampoco ve token_hash');

-- ========== secretaría: protecciones propias ==========
select test.login(test.id('u_sec'));
select test.throws($q$delete from public.students$q$, '42501', 'secretaría: no borra físicamente');
select test.throws($q$update public.audit_log set action = 'x'$q$, '42501', 'secretaría: no modifica el audit log (sin permiso)');
select test.affects($q$update public.profiles set full_name = 'Sara Renombrada' where id = test.id('u_sec')$q$, 1, 'secretaría: edita su nombre');
select test.throws($q$update public.profiles set is_active = false where id = test.id('u_sec')$q$, 'cannot_change_account_status', 'secretaría: no se desactiva a sí misma');
select test.as_service();
update public.profiles set is_active = false where id = test.id('u_sec2');
select test.throws($q$update public.profiles set is_active = false where id = test.id('u_sec')$q$, 'last_secretary', 'service: no deja la escuela sin secretaría activa');
select test.throws($q$update public.profiles set deleted_at = now() where id = test.id('u_sec')$q$, 'last_secretary', 'service: tampoco con borrado lógico');

-- ========== service_role / superusuario ==========
select test.reset();
select test.throws($q$update public.audit_log set action = 'x'$q$, 'audit_log is append-only', 'audit_log inmutable incluso para el propietario');
select test.throws($q$delete from public.audit_log$q$, 'audit_log is append-only', 'audit_log no se borra');
select test.throws($q$truncate public.audit_log$q$, 'audit_log is append-only', 'audit_log no se vacía');
rollback;

