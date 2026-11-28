-- seed.sql — DATOS 100 % FICTICIOS para local, tests y demo. NUNCA datos reales.
-- Ids fijos para poder referenciarlos en los tests:
--   usuarios  a000…02 secretaría 1 · …03 secretaría 2 · (…01 reservado al futuro director) · …11/…12 profesores · …21/…22/…23 alumnos
--   profesores b000…01/02 · alumnos c000…01…04 · vehículos d000…01/02/03
-- (En Supabase local, auth.users real exige más columnas para poder iniciar sesión; aquí solo nos
--  interesa que exista la fila para las claves foráneas.)

insert into auth.users (id, aud, role, email) values
 ('a0000000-0000-4000-8000-000000000003','authenticated','authenticated','secretaria2@demo.invalid'),
 ('a0000000-0000-4000-8000-000000000002','authenticated','authenticated','secretaria@demo.invalid'),
 ('a0000000-0000-4000-8000-000000000011','authenticated','authenticated','profe1@demo.invalid'),
 ('a0000000-0000-4000-8000-000000000012','authenticated','authenticated','profe2@demo.invalid'),
 ('a0000000-0000-4000-8000-000000000021','authenticated','authenticated','alumno1@demo.invalid'),
 ('a0000000-0000-4000-8000-000000000022','authenticated','authenticated','alumno2@demo.invalid'),
 ('a0000000-0000-4000-8000-000000000023','authenticated','authenticated','alumno3@demo.invalid');

insert into public.school_profile (name, legal_name, tax_id, address, city, postal_code, province, phone, email)
values ('Autoescuela Demo (ficticia)', 'Demo Formación Vial S.L.', 'B00000000', 'Calle Falsa 123', 'Madrid', '28000', 'Madrid', '910000000', 'info@demo.invalid');

update public.school_settings set
  business_hours = '{"1":{"open":"09:00","close":"20:00"},"2":{"open":"09:00","close":"20:00"},"3":{"open":"09:00","close":"20:00"},"4":{"open":"09:00","close":"20:00"},"5":{"open":"09:00","close":"20:00"},"6":{"open":"09:00","close":"14:00"}}',
  theory_platform_name = 'Plataforma de teoría (demo)', theory_platform_url = 'https://teoria.demo.invalid'
where id = 1;

insert into public.profiles (id, role, full_name, email, phone) values
 ('a0000000-0000-4000-8000-000000000003','secretaria','Sonia Secretaria','secretaria2@demo.invalid','600000003'),
 ('a0000000-0000-4000-8000-000000000002','secretaria','Sara Secretaria',  'secretaria@demo.invalid', '600000002'),
 ('a0000000-0000-4000-8000-000000000011','profesor',  'Pablo Profesor',   'profe1@demo.invalid',     '600000011'),
 ('a0000000-0000-4000-8000-000000000012','profesor',  'Paula Profesora',  'profe2@demo.invalid',     '600000012'),
 ('a0000000-0000-4000-8000-000000000021','alumno',    'Ana Alumna',       'alumno1@demo.invalid',    '600000021'),
 ('a0000000-0000-4000-8000-000000000022','alumno',    'Beto Alumno',      'alumno2@demo.invalid',    '600000022'),
 ('a0000000-0000-4000-8000-000000000023','alumno',    'Carla Alumna',     'alumno3@demo.invalid',    '600000023');

insert into public.secretaries (id, profile_id, first_name, last_name, phone) values
 ('a1000000-0000-4000-8000-000000000001','a0000000-0000-4000-8000-000000000002','Sara','Secretaria','600000002'),
 ('a1000000-0000-4000-8000-000000000002','a0000000-0000-4000-8000-000000000003','Sonia','Secretaria','600000003');

insert into public.price_items (code, name, kind, amount_cents, lessons_included, license_type) values
 ('MATRICULA_B', 'Matrícula permiso B',       'enrollment',    25000, null, 'B'),
 ('PRACTICA_B',  'Práctica suelta (45 min)',  'single_lesson',  3000, null, 'B'),
 ('BONO10_B',    'Bono 10 prácticas',         'pack',          28000, 10,   'B'),
 ('TASA_DGT',    'Tasa de examen (demo)',     'exam_fee',       9000, null, null);

insert into public.message_templates (code, channel, body, meta_template_name) values
 ('lesson_reminder',  'whatsapp', 'Hola {{student_first_name}}, mañana tienes práctica a las {{lesson_starts_at}}.', 'lesson_reminder_es'),
 ('payment_reminder', 'whatsapp', 'Hola {{student_first_name}}, tienes un pago pendiente de {{amount}}.', 'payment_reminder_es'),
 ('waitlist_offer',   'whatsapp', 'Se ha liberado un hueco: {{lesson_starts_at}}. Resérvalo aquí: {{link}}', 'waitlist_offer_es'),
 ('document_missing', 'whatsapp', 'Hola {{student_first_name}}, nos falta documentación por subir.', 'document_missing_es');

insert into public.vehicles (id, plate, brand, model, vehicle_type, transmission, itv_expires_at, insurance_expires_at, odometer_km) values
 ('d0000000-0000-4000-8000-000000000001','0000AAA','Seat','Ibiza','car','manual',    current_date + 200, current_date + 150, 42000),
 ('d0000000-0000-4000-8000-000000000002','0000BBB','Renault','Clio','car','automatic', current_date + 20,  current_date + 300, 31000),
 ('d0000000-0000-4000-8000-000000000003','0000CCC','Yamaha','MT-03','motorcycle','manual', current_date + 100, current_date + 100, 9000);

insert into public.instructors (id, profile_id, first_name, last_name, phone, license_types, default_vehicle_id, color) values
 ('b0000000-0000-4000-8000-000000000001','a0000000-0000-4000-8000-000000000011','Pablo','Profesor','600000011','{B}','d0000000-0000-4000-8000-000000000001','#2563eb'),
 ('b0000000-0000-4000-8000-000000000002','a0000000-0000-4000-8000-000000000012','Paula','Profesora','600000012','{B,A2}','d0000000-0000-4000-8000-000000000002','#16a34a');

-- Disponibilidad: Pablo L–V 9–14 y 16–20; Paula L–S 9–14. Desde el 1 de enero de 2026.
insert into public.instructor_availability (instructor_id, kind, weekday, start_time, end_time, valid_from)
select 'b0000000-0000-4000-8000-000000000001', 'recurring', d, t.s, t.e, date '2026-01-01'
from generate_series(1,5) d cross join (values (time '09:00', time '14:00'), (time '16:00', time '20:00')) t(s,e);
insert into public.instructor_availability (instructor_id, kind, weekday, start_time, end_time, valid_from)
select 'b0000000-0000-4000-8000-000000000002', 'recurring', d, time '09:00', time '14:00', date '2026-01-01'
from generate_series(1,6) d;

insert into public.leads (id, full_name, phone, source, status, license_type_interest) values
 ('e0000000-0000-4000-8000-000000000001','Luis Interesado','600000099','instagram','interested','B');

-- Alumnos (el trigger crea sus documentos obligatorios en 'missing' y su acceso a teoría 'pending')
insert into public.students (id, profile_id, lead_id, first_name, last_name, national_id, phone, email, license_type, transmission_preference, enrolled_at, assigned_instructor_id, whatsapp_opt_in, notes) values
 ('c0000000-0000-4000-8000-000000000001','a0000000-0000-4000-8000-000000000021', null, 'Ana','Alumna','00000001A','600000021','alumno1@demo.invalid','B','manual',   current_date - 60,'b0000000-0000-4000-8000-000000000001', true,  'Nota INTERNA: pide pagar a plazos'),
 ('c0000000-0000-4000-8000-000000000002','a0000000-0000-4000-8000-000000000022', null, 'Beto','Alumno','00000002B','600000022','alumno2@demo.invalid','B','automatic',current_date - 30,'b0000000-0000-4000-8000-000000000002', true,  null),
 ('c0000000-0000-4000-8000-000000000003','a0000000-0000-4000-8000-000000000023', null, 'Carla','Alumna','00000003C','600000023','alumno3@demo.invalid','B', null,       current_date - 10, null,                                  false, null),
 ('c0000000-0000-4000-8000-000000000004', null, 'e0000000-0000-4000-8000-000000000001','Dani','SinAcceso','00000004D','600000024', null,'B', null,                       current_date - 2,  null,                                  false, null);
update public.leads set status = 'converted', converted_student_id = 'c0000000-0000-4000-8000-000000000004' where id = 'e0000000-0000-4000-8000-000000000001';

-- Cargos, pagos y bono de Ana
insert into public.charges (id, student_id, price_item_id, concept, amount_cents, due_date)
select 'f0000000-0000-4000-8000-000000000001','c0000000-0000-4000-8000-000000000001', id, 'enrollment', 25000, current_date - 55 from public.price_items where code = 'MATRICULA_B';
insert into public.charges (id, student_id, price_item_id, concept, amount_cents, due_date)
select 'f0000000-0000-4000-8000-000000000002','c0000000-0000-4000-8000-000000000001', id, 'pack', 28000, current_date - 20 from public.price_items where code = 'BONO10_B';
insert into public.charges (id, student_id, concept, amount_cents, due_date) values
 ('f0000000-0000-4000-8000-000000000003','c0000000-0000-4000-8000-000000000002','enrollment', 25000, current_date + 10);
insert into public.payments (student_id, charge_id, amount_cents, method, paid_at, registered_by_profile_id) values
 ('c0000000-0000-4000-8000-000000000001','f0000000-0000-4000-8000-000000000001', 25000,'bank_transfer', now() - interval '55 days','a0000000-0000-4000-8000-000000000002'),
 ('c0000000-0000-4000-8000-000000000001','f0000000-0000-4000-8000-000000000002', 10000,'cash',          now() - interval '20 days','a0000000-0000-4000-8000-000000000002');
insert into public.lesson_packs (id, student_id, price_item_id, charge_id, name, lessons_total, purchased_at, expires_at)
select 'f1000000-0000-4000-8000-000000000001','c0000000-0000-4000-8000-000000000001', id, 'f0000000-0000-4000-8000-000000000002',
       'Bono 10 prácticas', 10, current_date - 20, current_date + 160 from public.price_items where code = 'BONO10_B';

-- Historial de Ana: 3 prácticas realizadas, 1 no presentada (vinculadas al bono) y evaluaciones de las 2 últimas
insert into public.lessons (id, student_id, instructor_id, vehicle_id, pack_id, starts_at, ends_at, status, booking_source, booked_by_profile_id)
select ('f2000000-0000-4000-8000-00000000000' || n)::uuid, 'c0000000-0000-4000-8000-000000000001',
       'b0000000-0000-4000-8000-000000000001', 'd0000000-0000-4000-8000-000000000001', 'f1000000-0000-4000-8000-000000000001',
       now() - make_interval(days => 20 - n * 4), now() - make_interval(days => 20 - n * 4) + interval '45 minutes',
       case when n = 4 then 'no_show' else 'completed' end::public.lesson_status, 'secretaria', 'a0000000-0000-4000-8000-000000000002'
from generate_series(1,4) n;
insert into public.lesson_evaluations (id, lesson_id, instructor_id, student_id, overall_score, comment_for_student, internal_notes, ready_for_exam_proposed) values
 ('f3000000-0000-4000-8000-000000000001','f2000000-0000-4000-8000-000000000002','b0000000-0000-4000-8000-000000000001','c0000000-0000-4000-8000-000000000001', 3, 'Vas mejorando con los cambios de marcha.', 'INTERNA: se pone nerviosa en rotondas', false),
 ('f3000000-0000-4000-8000-000000000002','f2000000-0000-4000-8000-000000000003','b0000000-0000-4000-8000-000000000001','c0000000-0000-4000-8000-000000000001', 4, 'Muy buena práctica.', null, false);
insert into public.lesson_evaluation_items (evaluation_id, skill, score) values
 ('f3000000-0000-4000-8000-000000000001','gear_changes',2), ('f3000000-0000-4000-8000-000000000001','roundabouts',2),
 ('f3000000-0000-4000-8000-000000000002','gear_changes',4), ('f3000000-0000-4000-8000-000000000002','roundabouts',3);

-- Una práctica futura de Beto (con profesora 2)
insert into public.lessons (id, student_id, instructor_id, vehicle_id, starts_at, ends_at, booking_source, booked_by_profile_id)
values ('f2000000-0000-4000-8000-000000000010','c0000000-0000-4000-8000-000000000002','b0000000-0000-4000-8000-000000000002','d0000000-0000-4000-8000-000000000002',
        date_trunc('day', now()) + interval '5 days 18 hours', date_trunc('day', now()) + interval '5 days 18 hours 45 minutes', 'secretaria','a0000000-0000-4000-8000-000000000002');

-- Documentación de Ana: DNI validado (la ruta sigue {student_id}/{document_id}; no hay fichero real)
update public.documents set status = 'approved', file_path = student_id::text || '/' || id::text,
       reviewed_by_profile_id = 'a0000000-0000-4000-8000-000000000002', reviewed_at = now()
where student_id = 'c0000000-0000-4000-8000-000000000001' and doc_type = 'id_document';

update public.theory_access set status = 'active', external_user_ref = 'ana.demo', activated_at = now()
where student_id = 'c0000000-0000-4000-8000-000000000001';
insert into public.theory_results (student_id, taken_at, score, total, passed, source, registered_by_profile_id) values
 ('c0000000-0000-4000-8000-000000000001', now() - interval '10 days', 27, 30, true, 'manual', 'a0000000-0000-4000-8000-000000000002');

insert into public.waitlist_entries (id, student_id, preferred_weekdays, preferred_time_ranges)
values ('f4000000-0000-4000-8000-000000000001','c0000000-0000-4000-8000-000000000003','{2,4}','[{"start":"16:00","end":"20:00"}]');

insert into public.messages (channel, direction, recipient_student_id, trigger, body, status, sent_at) values
 ('whatsapp','outbound','c0000000-0000-4000-8000-000000000001','welcome','Bienvenida a la autoescuela demo.','delivered', now() - interval '60 days');
