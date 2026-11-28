-- seed.sql: datos 100% FICTICIOS para desarrollo y tests (una sola autoescuela: una BD por autoescuela).
-- Contraseña de desarrollo de todos los usuarios: 'clutch-dev-1234' (solo local; nunca en producción).
-- Para iniciar sesión real hace falta además auth.identities (créala vía Auth API); el seed vale para BD/tests/Studio.
--
-- IDs fijos (los usan los tests):
--   escuela a0000000-...-01 | usuarios a1000000-...: 01 director, 02 secretaría, 11/12 profesores, 21/22/23 alumnos
--   profesores a2000000-...-01/02 | alumnos a3000000-...-01..04 (04 sin acceso al portal)
--   vehículos a4000000-...-01 (disponible) / 02 (en taller) | prácticas a5000000-...-01..05
--   bonos a6000000-...-01/02 | cargos a7000000-...-01..04 | pagos a8000000-...-01..03 | precios a9000000-...-01..04

create function pg_temp.at_local(p_days int, p_hour numeric) returns timestamptz language sql stable as $$
  select ((date_trunc('day', now() at time zone 'Europe/Madrid') + make_interval(days => p_days)
           + make_interval(secs => (p_hour * 3600)::int)) at time zone 'Europe/Madrid')
$$;

-- Autoescuela (el trigger crea school_settings por defecto)
insert into public.schools (id, name, legal_name, tax_id, address, city, postal_code, province, phone, email)
values ('a0000000-0000-0000-0000-000000000001', 'Autoescuela Demo Clutch', 'Demo Clutch S.L.', 'B00000000',
        'Calle Ficticia 1', 'Madrid', '28001', 'Madrid', '910000000', 'demo@example.invalid');
update public.school_settings set theory_platform_name = 'Plataforma Teoría Demo', theory_platform_url = 'https://teoria.example.invalid';

-- Usuarios de auth
insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
                        raw_app_meta_data, raw_user_meta_data, confirmation_token, recovery_token,
                        email_change, email_change_token_new, created_at, updated_at)
select '00000000-0000-0000-0000-000000000000', u.id::uuid, 'authenticated', 'authenticated', u.email,
       extensions.crypt('clutch-dev-1234', extensions.gen_salt('bf')), now(),
       '{"provider":"email","providers":["email"]}'::jsonb, '{}'::jsonb, '', '', '', '', now(), now()
from (values
  ('a1000000-0000-0000-0000-000000000001', 'director@demo.example.invalid'),
  ('a1000000-0000-0000-0000-000000000002', 'secretaria@demo.example.invalid'),
  ('a1000000-0000-0000-0000-000000000011', 'profesor1@demo.example.invalid'),
  ('a1000000-0000-0000-0000-000000000012', 'profesor2@demo.example.invalid'),
  ('a1000000-0000-0000-0000-000000000021', 'alumno1@demo.example.invalid'),
  ('a1000000-0000-0000-0000-000000000022', 'alumno2@demo.example.invalid'),
  ('a1000000-0000-0000-0000-000000000023', 'alumno3@demo.example.invalid')
) as u(id, email);

insert into public.profiles (id, role, full_name, email, phone) values
  ('a1000000-0000-0000-0000-000000000001', 'director',   'Diana Directora',  'director@demo.example.invalid',   '600000001'),
  ('a1000000-0000-0000-0000-000000000002', 'secretaria', 'Sara Secretaria',  'secretaria@demo.example.invalid', '600000002'),
  ('a1000000-0000-0000-0000-000000000011', 'profesor',   'Pablo Profesor',   'profesor1@demo.example.invalid',  '600000011'),
  ('a1000000-0000-0000-0000-000000000012', 'profesor',   'Paula Profesora',  'profesor2@demo.example.invalid',  '600000012'),
  ('a1000000-0000-0000-0000-000000000021', 'alumno',     'Alberto Alumno',   'alumno1@demo.example.invalid',    '600000021'),
  ('a1000000-0000-0000-0000-000000000022', 'alumno',     'Alicia Alumna',    'alumno2@demo.example.invalid',    '600000022'),
  ('a1000000-0000-0000-0000-000000000023', 'alumno',     'Andrés Alumno',    'alumno3@demo.example.invalid',    '600000023');

insert into public.price_items (id, code, name, kind, amount_cents, lessons_included, license_type, is_active) values
  ('a9000000-0000-0000-0000-000000000001', 'MATRICULA_B', 'Matrícula permiso B', 'enrollment', 30000, null, 'B', true),
  ('a9000000-0000-0000-0000-000000000002', 'PRACTICA_B',  'Práctica suelta B',   'single_lesson', 3000, null, 'B', true),
  ('a9000000-0000-0000-0000-000000000003', 'BONO_10_B',   'Bono 10 prácticas B', 'pack', 27000, 10, 'B', true),
  ('a9000000-0000-0000-0000-000000000004', 'TASA_DGT',    'Tasa de examen',      'exam_fee', 9000, null, null, false);

insert into public.message_templates (code, channel, body, meta_template_name) values
  ('lesson_reminder',  'whatsapp', 'Hola {{student_first_name}}, te recordamos tu práctica el {{lesson_starts_at}}.', 'lesson_reminder_v1'),
  ('payment_reminder', 'whatsapp', 'Hola {{student_first_name}}, tienes un pago pendiente de {{amount}}.', 'payment_reminder_v1'),
  ('waitlist_offer',   'whatsapp', 'Se ha liberado un hueco: {{link}}', 'waitlist_offer_v1'),
  ('document_missing', 'email',    'Faltan documentos por entregar.', null);

insert into public.vehicles (id, plate, brand, model, vehicle_type, transmission, status, itv_expires_at, insurance_expires_at, odometer_km) values
  ('a4000000-0000-0000-0000-000000000001', '0000AAA', 'Seat', 'Ibiza', 'car', 'manual', 'available', current_date + 200, current_date + 150, 42000),
  ('a4000000-0000-0000-0000-000000000002', '0000BBB', 'Renault', 'Clio', 'car', 'automatic', 'in_maintenance', current_date + 20, current_date + 300, 88000);

insert into public.instructors (id, profile_id, first_name, last_name, phone, license_types, default_vehicle_id, color) values
  ('a2000000-0000-0000-0000-000000000001', 'a1000000-0000-0000-0000-000000000011', 'Pablo', 'Profesor', '600000011', array['B']::public.license_type[], 'a4000000-0000-0000-0000-000000000001', '#2563eb'),
  ('a2000000-0000-0000-0000-000000000002', 'a1000000-0000-0000-0000-000000000012', 'Paula', 'Profesora', '600000012', array['A2','B']::public.license_type[], null, '#16a34a');

-- Disponibilidad recurrente todos los días 08:00-20:00 (los tests no dependen del día de la semana)
insert into public.instructor_availability (instructor_id, kind, weekday, start_time, end_time)
select i.id, 'recurring', d, time '08:00', time '20:00'
from (values ('a2000000-0000-0000-0000-000000000001'::uuid), ('a2000000-0000-0000-0000-000000000002'::uuid)) i(id),
     generate_series(1, 7) d;

insert into public.leads (full_name, phone, source, status, license_type_interest, notes)
values ('Lucía Interesada', '600000099', 'instagram', 'new', 'B', 'Lead ficticio');

insert into public.students (id, profile_id, first_name, last_name, national_id, phone, email, license_type, enrolled_at, assigned_instructor_id, whatsapp_opt_in, notes) values
  ('a3000000-0000-0000-0000-000000000001', 'a1000000-0000-0000-0000-000000000021', 'Alberto', 'Alumno',  '00000001R', '600000021', 'alumno1@demo.example.invalid', 'B', current_date - 40, 'a2000000-0000-0000-0000-000000000001', true,  'NOTA INTERNA alumno 1'),
  ('a3000000-0000-0000-0000-000000000002', 'a1000000-0000-0000-0000-000000000022', 'Alicia',  'Alumna',  '00000002W', '600000022', 'alumno2@demo.example.invalid', 'B', current_date - 30, 'a2000000-0000-0000-0000-000000000001', true,  'NOTA INTERNA alumno 2'),
  ('a3000000-0000-0000-0000-000000000003', 'a1000000-0000-0000-0000-000000000023', 'Andrés',  'Alumno',  '00000003A', '600000023', 'alumno3@demo.example.invalid', 'B', current_date - 20, 'a2000000-0000-0000-0000-000000000002', false, 'NOTA INTERNA alumno 3'),
  ('a3000000-0000-0000-0000-000000000004', null,                                   'Alma',    'SinPortal','00000004G', '600000024', null,                            'B', current_date - 10, null,                                     false, 'NOTA INTERNA alumno 4');

update public.documents set status = 'approved'
where student_id = 'a3000000-0000-0000-0000-000000000001' and doc_type = 'id_document';

-- Cargos, bonos y pagos
insert into public.charges (id, student_id, price_item_id, concept, amount_cents, due_date) values
  ('a7000000-0000-0000-0000-000000000001', 'a3000000-0000-0000-0000-000000000001', 'a9000000-0000-0000-0000-000000000001', 'enrollment', 30000, current_date - 30),
  ('a7000000-0000-0000-0000-000000000002', 'a3000000-0000-0000-0000-000000000001', 'a9000000-0000-0000-0000-000000000003', 'pack',       20000, current_date - 5),
  ('a7000000-0000-0000-0000-000000000003', 'a3000000-0000-0000-0000-000000000002', 'a9000000-0000-0000-0000-000000000001', 'enrollment', 30000, current_date + 10),
  ('a7000000-0000-0000-0000-000000000004', 'a3000000-0000-0000-0000-000000000003', 'a9000000-0000-0000-0000-000000000001', 'enrollment', 30000, current_date + 5);

insert into public.lesson_packs (id, student_id, price_item_id, charge_id, name, lessons_total, purchased_at) values
  ('a6000000-0000-0000-0000-000000000001', 'a3000000-0000-0000-0000-000000000001', 'a9000000-0000-0000-0000-000000000003', 'a7000000-0000-0000-0000-000000000002', 'Bono 10 prácticas', 10, current_date - 20),
  ('a6000000-0000-0000-0000-000000000002', 'a3000000-0000-0000-0000-000000000002', null, null, 'Bono 5 prácticas', 5, current_date - 15);

insert into public.payments (id, student_id, charge_id, amount_cents, method, paid_at, registered_by_profile_id) values
  ('a8000000-0000-0000-0000-000000000001', 'a3000000-0000-0000-0000-000000000001', 'a7000000-0000-0000-0000-000000000001', 30000, 'card', now() - interval '29 days', 'a1000000-0000-0000-0000-000000000002'),
  ('a8000000-0000-0000-0000-000000000002', 'a3000000-0000-0000-0000-000000000001', 'a7000000-0000-0000-0000-000000000002', 10000, 'cash', now() - interval '10 days', 'a1000000-0000-0000-0000-000000000002'),
  ('a8000000-0000-0000-0000-000000000003', 'a3000000-0000-0000-0000-000000000003', 'a7000000-0000-0000-0000-000000000004', 10000, 'bizum', now() - interval '1 day', 'a1000000-0000-0000-0000-000000000002');

-- Prácticas
insert into public.lessons (id, student_id, instructor_id, vehicle_id, pack_id, starts_at, ends_at, status, pickup_location, booking_source, booked_by_profile_id, late_minutes, cancelled_at, cancellation_reason) values
  ('a5000000-0000-0000-0000-000000000001', 'a3000000-0000-0000-0000-000000000001', 'a2000000-0000-0000-0000-000000000001', 'a4000000-0000-0000-0000-000000000001', 'a6000000-0000-0000-0000-000000000001', pg_temp.at_local(-3, 10), pg_temp.at_local(-3, 10.75), 'completed', 'Plaza Mayor', 'secretaria', 'a1000000-0000-0000-0000-000000000002', 0, null, null),
  ('a5000000-0000-0000-0000-000000000002', 'a3000000-0000-0000-0000-000000000001', 'a2000000-0000-0000-0000-000000000001', 'a4000000-0000-0000-0000-000000000001', 'a6000000-0000-0000-0000-000000000001', pg_temp.at_local(3, 10),  pg_temp.at_local(3, 10.75),  'scheduled', 'Plaza Mayor', 'alumno_portal', 'a1000000-0000-0000-0000-000000000021', null, null, null),
  ('a5000000-0000-0000-0000-000000000003', 'a3000000-0000-0000-0000-000000000002', 'a2000000-0000-0000-0000-000000000001', 'a4000000-0000-0000-0000-000000000001', 'a6000000-0000-0000-0000-000000000002', pg_temp.at_local(-5, 11), pg_temp.at_local(-5, 11.75), 'no_show', null, 'secretaria', 'a1000000-0000-0000-0000-000000000002', null, null, null),
  ('a5000000-0000-0000-0000-000000000004', 'a3000000-0000-0000-0000-000000000002', 'a2000000-0000-0000-0000-000000000002', null, 'a6000000-0000-0000-0000-000000000002', pg_temp.at_local(2, 12),  pg_temp.at_local(2, 12.75),  'scheduled', null, 'secretaria', 'a1000000-0000-0000-0000-000000000002', null, null, null),
  ('a5000000-0000-0000-0000-000000000005', 'a3000000-0000-0000-0000-000000000003', 'a2000000-0000-0000-0000-000000000002', null, null, pg_temp.at_local(-2, 9), pg_temp.at_local(-2, 9.75), 'cancelled_by_student', null, 'alumno_portal', 'a1000000-0000-0000-0000-000000000023', null, pg_temp.at_local(-5, 9), 'Cambio de planes');

-- Evaluación de la práctica 01
insert into public.lesson_evaluations (id, lesson_id, instructor_id, student_id, overall_score, comment_for_student, internal_notes)
values ('aa000000-0000-0000-0000-000000000001', 'a5000000-0000-0000-0000-000000000001', 'a2000000-0000-0000-0000-000000000001',
        'a3000000-0000-0000-0000-000000000001', 4, 'Buen control del vehículo.', 'NOTA INTERNA evaluación');
insert into public.lesson_evaluation_items (evaluation_id, skill, score) values
  ('aa000000-0000-0000-0000-000000000001', 'vehicle_control', 4),
  ('aa000000-0000-0000-0000-000000000001', 'steering', 3);

-- Lista de espera y mensajes
insert into public.waitlist_entries (id, student_id, status, preferred_weekdays) values
  ('ab000000-0000-0000-0000-000000000002', 'a3000000-0000-0000-0000-000000000002', 'waiting', array[1,3]::smallint[]),
  ('ab000000-0000-0000-0000-000000000003', 'a3000000-0000-0000-0000-000000000003', 'waiting', null);

insert into public.messages (id, channel, direction, recipient_student_id, recipient_profile_id, trigger, body, status, sent_by_profile_id) values
  ('ac000000-0000-0000-0000-000000000001', 'whatsapp', 'outbound', 'a3000000-0000-0000-0000-000000000001', null, 'welcome', 'Bienvenido a la autoescuela demo.', 'sent', null),
  ('ac000000-0000-0000-0000-000000000002', 'whatsapp', 'outbound', 'a3000000-0000-0000-0000-000000000002', null, 'welcome', 'Bienvenida a la autoescuela demo.', 'sent', null),
  ('ac000000-0000-0000-0000-000000000003', 'internal', 'outbound', null, 'a1000000-0000-0000-0000-000000000011', 'manual', 'Mensaje interno de prueba', 'sent', 'a1000000-0000-0000-0000-000000000002');

insert into public.exams (student_id, exam_type, scheduled_at, location)
values ('a3000000-0000-0000-0000-000000000001', 'theory', now() + interval '20 days', 'Jefatura Ficticia');
