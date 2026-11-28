\o /dev/null
begin;
select test.reset();

select test.eq((select count(*) from pg_tables where schemaname = 'public'), 27::bigint, '27 tablas = 26 entidades de core/entities.md + ENT-SEC (secretaries)');
select test.eq((select count(*) from pg_tables where schemaname = 'public' and not rowsecurity), 0::bigint, 'todas las tablas tienen RLS activado');
select test.eq((select count(*) from information_schema.columns where table_schema = 'public' and column_name = 'school_id'), 0::bigint, 'ninguna tabla tiene school_id');
select test.eq((select count(*) from information_schema.tables t where t.table_schema = 'public' and t.table_type = 'BASE TABLE'
                 and (select count(*) from information_schema.columns c where c.table_schema = 'public' and c.table_name = t.table_name
                      and c.column_name in ('created_at','updated_at','deleted_at')) <> 3), 0::bigint, 'columnas estándar created_at/updated_at/deleted_at en todas las tablas');
select test.eq((select count(*) from information_schema.table_privileges where grantee = 'anon' and table_schema = 'public'), 0::bigint, 'anon no tiene ningún permiso en public');
select test.eq((select count(*) from information_schema.table_privileges where grantee = 'authenticated' and table_schema = 'public' and privilege_type in ('DELETE','TRUNCATE')), 0::bigint, 'authenticated no puede borrar físicamente');
select test.eq((select count(*) from information_schema.routine_privileges where grantee = 'anon' and routine_schema in ('public','app')), 0::bigint, 'anon no ejecuta funciones');
select test.is_true(not has_column_privilege('authenticated', 'public.waitlist_offer_recipients', 'token_hash', 'select'), 'token_hash no es legible por authenticated');
select test.is_true(has_column_privilege('service_role', 'public.waitlist_offer_recipients', 'token_hash', 'select'), 'token_hash sí es legible por el backend');
select test.eq((select count(*) from pg_class c join pg_namespace n on n.oid = c.relnamespace
                where n.nspname = 'public' and c.relkind = 'r' and not exists (select 1 from pg_policies p where p.schemaname = 'public' and p.tablename = c.relname)), 0::bigint, 'toda tabla tiene al menos una política RLS');
-- Todas las FKs tienen índice de apoyo (rendimiento de joins y borrados)
select test.eq((select count(*) from pg_constraint c where c.contype = 'f' and c.connamespace = 'public'::regnamespace
                and not exists (select 1 from pg_index i where i.indrelid = c.conrelid and (i.indkey::int2[])[0:cardinality(c.conkey)-1] = c.conkey)), 0::bigint, 'todas las claves foráneas tienen índice');

select test.is_true(not has_function_privilege('authenticated', 'app.create_lesson(uuid,uuid,timestamptz,uuid,text,public.booking_source,text)', 'execute'), 'authenticated no ejecuta app.create_lesson (solo book_lesson)');
select test.is_true(not has_function_privilege('authenticated', 'app.instructor_free_ranges(uuid,timestamptz,timestamptz)', 'execute'), 'authenticated no ejecuta helpers internos de huecos');
select test.is_true(has_function_privilege('authenticated', 'public.book_lesson(uuid,uuid,timestamptz,uuid,text)', 'execute'), 'authenticated sí ejecuta book_lesson');

-- Enums: valores exactos de core/enums.md (muestra)
select test.eq(enum_range(null::public.user_role)::text, '{secretaria,profesor,alumno}', 'ENUM-ROLE (sin director: diferido)');
select test.eq(enum_range(null::public.lesson_status)::text, '{scheduled,completed,no_show,cancelled_by_student,cancelled_by_school}', 'ENUM-LESSON_STATUS');
select test.eq(enum_range(null::public.booking_source)::text, '{secretaria,profesor,alumno_portal,waitlist,ai_agent}', 'ENUM-BOOKING_SOURCE (sin director)');
select test.eq(enum_range(null::public.charge_status)::text, '{pending,partially_paid,paid,overdue}', 'ENUM-CHARGE_STATUS');
select test.eq(cardinality(enum_range(null::public.skill)), 20, 'ENUM-SKILL tiene 20 habilidades');
select test.eq(cardinality(enum_range(null::public.entity_ref)), 26, 'ENUM-ENTITY_REF cubre las 26 entidades con ID');

-- Singletons
select test.throws($q$insert into public.school_settings (id) values (2)$q$, '23514', 'school_settings admite una sola fila');
select test.throws($q$insert into public.school_settings (id) values (1)$q$, '23505', 'school_settings no admite duplicados');
select test.throws($q$insert into public.school_profile (id, name) values (2, 'otra')$q$, '23514', 'school_profile admite una sola fila');

-- Restricciones de datos
select test.throws($q$insert into public.payments (student_id, amount_cents, method, registered_by_profile_id) values (test.id('s_ana'), -500, 'cash', test.id('u_sec'))$q$, '23514', 'pago en efectivo no puede ser negativo');
select test.throws($q$insert into public.payments (student_id, amount_cents, method, registered_by_profile_id) values (test.id('s_ana'), 500, 'refund', test.id('u_sec'))$q$, '23514', 'devolución debe ser negativa');
select test.throws($q$insert into public.instructor_availability (instructor_id, kind, starts_at, ends_at) values (test.id('ins1'), 'recurring', now(), now() + interval '1 hour')$q$, '23514', 'disponibilidad recurrente exige weekday/horas');
select test.throws($q$insert into public.vehicles (plate, vehicle_type, transmission) values ('0000aaa', 'car', 'manual')$q$, '23505', 'matrícula única (sin distinguir mayúsculas)');
select test.throws($q$insert into public.students (first_name, last_name, national_id, phone, license_type) values ('X','Y','00000001a','600', 'B')$q$, '23505', 'DNI único entre alumnos activos');
select test.throws($q$insert into public.lessons (student_id, instructor_id, starts_at, ends_at, booking_source) values (test.id('s_carla'), test.id('ins1'), now() + interval '2 days', now() + interval '2 days' - interval '1 minute', 'secretaria')$q$, '23514', 'una práctica no puede terminar antes de empezar');
rollback;
