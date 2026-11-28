\o /dev/null
-- Documentos, almacenamiento privado, auditoría y alta de alumnos.
begin;
select test.reset();

-- Alta de alumno: documentos obligatorios en 'missing' + acceso a teoría 'pending'
select test.login(test.id('u_sec'));
with ins as (insert into public.students (first_name, last_name, phone, license_type, enrolled_at) values ('Elena','Prueba','600000077','B', current_date) returning id)
select test.keep('stu', id) from ins;
select test.eq((select count(*) from public.documents where student_id = test.ref('stu',1) and status = 'missing'), 5::bigint, 'alta: 5 documentos obligatorios en missing');
select test.eq((select count(*) from public.documents where student_id = test.ref('stu',1) and doc_type in ('previous_license','other')), 0::bigint, 'alta: los opcionales no se crean');
select test.eq((select status::text from public.theory_access where student_id = test.ref('stu',1)), 'pending', 'alta: acceso a teoría pending');
select test.eq((select access_url from public.theory_access where student_id = test.ref('stu',1)), 'https://teoria.demo.invalid', 'alta: URL de teoría por defecto de la autoescuela');

-- Alumno sube su documento
select test.login(test.id('u_ana'));
select test.eq((select count(*) from public.documents where status = 'missing'), 4::bigint, 'alumno: ve sus 4 documentos pendientes');
select test.keep('doc', id) from public.documents where doc_type = 'photo';
select test.affects($q$update public.documents set status = 'uploaded', file_path = test.id('s_ana')::text || '/' || test.ref('doc',1)::text where id = test.ref('doc',1)$q$, 1, 'alumno: sube su fotografía');
select test.eq((select uploaded_by_profile_id from public.documents where id = test.ref('doc',1)), test.id('u_ana'), 'alumno: el sistema registra quién subió');
select test.affects($q$update public.documents set status = 'uploaded' where id = test.ref('doc',1)$q$, 0, 'alumno: ya subido, no lo reedita (solo missing/rejected)');
select test.keep('doc', id) from public.documents where doc_type = 'medical_certificate';
select test.throws($q$update public.documents set status = 'approved' where id = test.ref('doc',2)$q$, 'student_can_only_upload', 'alumno: no se auto-valida');
select test.throws($q$update public.documents set status = 'uploaded', reviewed_by_profile_id = test.id('u_ana') where id = test.ref('doc',2)$q$, 'document_review_fields_locked', 'alumno: no falsea la revisión');
select test.throws($q$update public.documents set status = 'uploaded', file_path = 'ruta/mal' where id = test.ref('doc',2)$q$, '23514', 'la ruta debe ser {student_id}/{document_id}');
select test.throws($q$update public.documents set status = 'uploaded', file_path = test.id('s_beto')::text || '/' || test.ref('doc',2)::text where id = test.ref('doc',2)$q$, '23514', 'el alumno no puede apuntar a la carpeta de otro alumno');
select test.affects($q$update public.documents set status = 'uploaded' where student_id = test.id('s_beto')$q$, 0, 'alumno: no toca documentos de otro');
select test.is_true((select count(*) from public.documents where student_id = test.id('s_beto')) = 0, 'alumno: no ve documentos de otro');

-- Secretaría revisa
select test.login(test.id('u_sec'));
select test.affects($q$update public.documents set status = 'rejected', rejection_reason = 'Foto borrosa' where id = test.ref('doc',1)$q$, 1, 'secretaría rechaza el documento');
select test.eq((select reviewed_by_profile_id from public.documents where id = test.ref('doc',1)), test.id('u_sec'), 'revisión: queda el revisor');
select test.login(test.id('u_ana'));
select test.affects($q$update public.documents set status = 'uploaded', file_path = test.id('s_ana')::text || '/' || test.ref('doc',1)::text where id = test.ref('doc',1)$q$, 1, 'alumno: puede volver a subir un documento rechazado');

-- Storage: bucket privado, límite de tipo y tamaño, y carpeta propia
select test.reset();
select test.eq((select public from storage.buckets where id = 'documents'), false, 'bucket documents es privado');
select test.eq((select file_size_limit from storage.buckets where id = 'documents'), 5242880::bigint, 'bucket: límite 5 MB');
select test.eq((select allowed_mime_types from storage.buckets where id = 'documents'), array['application/pdf','image/jpeg','image/png'], 'bucket: solo pdf/jpeg/png');
select test.login(test.id('u_ana'));
select test.keep('sdoc', id) from public.documents where doc_type = 'dgt_fee_receipt';
select test.affects($q$insert into storage.objects (bucket_id, name) values ('documents', test.id('s_ana')::text || '/' || test.ref('sdoc',1)::text)$q$, 1, 'storage: el alumno sube al path de su documento');
select test.throws($q$insert into storage.objects (bucket_id, name) values ('documents', test.id('s_ana')::text || '/basura')$q$, '42501', 'storage: no sube nombres arbitrarios dentro de su carpeta');
select test.throws($q$insert into storage.objects (bucket_id, name) values ('documents', test.id('s_beto')::text || '/' || test.ref('sdoc',1)::text)$q$, '42501', 'storage: no sube a la carpeta de otro');
select test.throws($q$insert into storage.objects (bucket_id, name) values ('otro', test.id('s_ana')::text || '/' || test.ref('sdoc',1)::text)$q$, '42501', 'storage: otros buckets no tienen política para el alumno');
select test.login(test.id('u_sec'));
select test.rows($q$select 1 from storage.objects where bucket_id = 'documents'$q$, 1, 'storage: la secretaría lee documentos');
select test.login(test.id('u_beto'));
select test.rows($q$select 1 from storage.objects where bucket_id = 'documents'$q$, 0, 'storage: otro alumno no ve el fichero de Ana');
select test.login(test.id('u_pro1'));
select test.rows($q$select 1 from storage.objects where bucket_id = 'documents'$q$, 0, 'storage: el profesor no ve documentos');

-- Auditoría
select test.login(test.id('u_sec'));
with ins as (insert into public.payments (student_id, amount_cents, method, registered_by_profile_id) values (test.id('s_carla'), 5000, 'cash', test.id('u_sec')) returning id)
select test.keep('pay', id) from ins;
select test.eq((select count(*) from public.audit_log where entity = 'pay' and entity_id = test.ref('pay',1) and action = 'payments.insert' and actor_profile_id = test.id('u_sec') and actor_kind = 'user'), 1::bigint, 'auditoría: pago registrado con su autor');
update public.school_settings set booking_window_days = 30;
select test.eq((select (before ->> 'booking_window_days')::int from public.audit_log where entity = 'set' and action = 'school_settings.update' order by created_at desc limit 1), 14, 'auditoría: ajustes guardan valor anterior');
select test.eq((select (after ->> 'booking_window_days')::int from public.audit_log where entity = 'set' and action = 'school_settings.update' order by created_at desc limit 1), 30, 'auditoría: ajustes guardan valor nuevo');
update public.payments set deleted_at = now() where id = test.ref('pay',1);
select test.eq((select count(*) from public.audit_log where entity_id = test.ref('pay',1) and action = 'payments.soft_delete'), 1::bigint, 'auditoría: anulación de pago registrada como soft_delete');
update public.students set status = 'paused' where id = test.id('s_carla');
select test.eq((select after from public.audit_log where entity = 'stu' and entity_id = test.id('s_carla') and action = 'students.update' order by created_at desc limit 1), '{"status": "paused"}'::jsonb, 'auditoría: alumnos solo guardan campos no personales');
select test.eq((select count(*) from public.audit_log where action = 'profiles.insert' and after ? 'email'), 0::bigint, 'auditoría: sin emails de perfiles');
select test.as_service();
update public.profiles set role = 'secretaria' where id = test.id('u_pro1');
select test.eq((select after from public.audit_log where action = 'profiles.update' order by created_at desc limit 1), '{"role": "secretaria"}'::jsonb, 'auditoría: cambio de rol registrado');
select test.login(test.id('u_sec'));
select test.login(test.id('u_ana'));
select test.rows($q$select 1 from public.audit_log$q$, 0, 'auditoría: el alumno no la lee');
select test.login(test.id('u_pro2'));
select test.rows($q$select 1 from public.audit_log$q$, 0, 'auditoría: el profesor no la lee');
select test.reset();
select test.as_service();
update public.price_items set amount_cents = amount_cents + 100 where code = 'PRACTICA_B';
select test.eq((select actor_kind::text from public.audit_log where action = 'price_items.update' order by created_at desc limit 1), 'system', 'auditoría: backend = actor system');
rollback;
