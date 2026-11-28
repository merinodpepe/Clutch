-- 20261128001200_views.sql — datos derivados (nunca se guardan) y vistas de ámbito restringido.
-- security_invoker = true  -> la vista aplica el RLS del usuario que consulta.
-- (sin la opción)          -> la vista se ejecuta con los permisos del propietario y FILTRA ella misma
--                             por auth.uid(); se usa para exponer solo ciertas columnas a ciertos roles.

-- ---------- Derivados de core/conventions.md §10 ----------

create view public.v_charge_status with (security_invoker = true) as
select c.id as charge_id,
       c.student_id,
       c.amount_cents,
       coalesce(sum(p.amount_cents), 0)::integer                           as paid_cents,
       (c.amount_cents - coalesce(sum(p.amount_cents), 0))::integer        as pending_cents,
       c.due_date,
       case
         when coalesce(sum(p.amount_cents), 0) >= c.amount_cents then 'paid'
         when c.due_date < app.school_today()                     then 'overdue'
         when coalesce(sum(p.amount_cents), 0) > 0                then 'partially_paid'
         else 'pending' end::public.charge_status                          as status
from public.charges c
left join public.payments p on p.charge_id = c.id and p.deleted_at is null
where c.deleted_at is null
group by c.id;

-- Deuda = Σ cargos − Σ pagos (incluye pagos sin cargo asociado y devoluciones, que restan).
-- Los alumnos sin cargos ni pagos no aparecen (deuda 0).
create view public.v_student_balance with (security_invoker = true) as
with c as (select student_id, sum(amount_cents) as total from public.charges  where deleted_at is null group by student_id),
     p as (select student_id, sum(amount_cents) as total from public.payments where deleted_at is null group by student_id)
select coalesce(c.student_id, p.student_id)               as student_id,
       coalesce(c.total, 0)::bigint                       as charged_cents,
       coalesce(p.total, 0)::bigint                       as paid_cents,
       (coalesce(c.total, 0) - coalesce(p.total, 0))::bigint as debt_cents
from c full join p on p.student_id = c.student_id;

-- Créditos: total − prácticas que consumen crédito. `lessons_reserved` = programadas aún sin consumir.
create view public.v_pack_usage as
select pk.id as pack_id,
       pk.student_id,
       pk.name,
       pk.lessons_total,
       count(l.id) filter (where l.consumes_credit is true)::integer                     as lessons_used,
       (pk.lessons_total - count(l.id) filter (where l.consumes_credit is true))::integer as lessons_remaining,
       count(l.id) filter (where l.status = 'scheduled')::integer                        as lessons_reserved,
       pk.expires_at,
       (pk.expires_at is not null and pk.expires_at < app.school_today())                as is_expired
from public.lesson_packs pk
left join public.lessons l on l.pack_id = pk.id and l.deleted_at is null
where pk.deleted_at is null and app.can_read_student(pk.student_id)
group by pk.id;

create view public.v_student_progress as
select e.student_id,
       count(*)::integer                         as evaluations_count,
       round(avg(e.overall_score), 2)            as avg_overall_score,
       max(l.ends_at)                            as last_lesson_at,
       (array_agg(e.ready_for_exam_proposed order by l.ends_at desc))[1] as ready_for_exam_proposed
from public.lesson_evaluations e
join public.lessons l on l.id = e.lesson_id
where e.deleted_at is null and app.can_read_student(e.student_id)
group by e.student_id;

create view public.v_student_skill_progress as
select e.student_id,
       i.skill,
       round(avg(i.score), 2)                    as avg_score,
       (array_agg(i.score order by l.ends_at desc))[1]::smallint as last_score,
       count(*)::integer                         as samples
from public.lesson_evaluation_items i
join public.lesson_evaluations e on e.id = i.evaluation_id and e.deleted_at is null
join public.lessons l on l.id = e.lesson_id
where i.deleted_at is null and app.can_read_student(e.student_id)
group by e.student_id, i.skill;

-- ---------- Vistas de columnas restringidas (sustituyen al acceso directo a la tabla) ----------

-- Alumno: su ficha SIN notas internas.
create view public.v_my_student as
select s.id, s.profile_id, s.first_name, s.last_name, s.national_id, s.birth_date, s.phone, s.email,
       s.address, s.city, s.postal_code, s.license_type, s.transmission_preference, s.status,
       s.enrolled_at, s.assigned_instructor_id, s.whatsapp_opt_in
from public.students s
where s.profile_id = auth.uid() and s.deleted_at is null and app.is_alumno();

-- Profesor: alumnos con los que tiene o ha tenido prácticas, SIN notas ni datos personales sensibles.
create view public.v_instructor_students as
select s.id, s.first_name, s.last_name, s.phone, s.license_type, s.transmission_preference,
       s.status, s.enrolled_at
from public.students s
where s.deleted_at is null and app.is_profesor() and app.instructor_has_student(s.id);

-- Profesores visibles para el alumno (y el resto de roles): solo nombre y color.
create view public.v_instructors_public as
select i.id, i.first_name, i.last_name, i.color, i.license_types
from public.instructors i
where i.is_active and i.deleted_at is null and app.my_role() is not null;

create view public.v_vehicles_public as
select v.id, v.brand, v.model, v.transmission, v.vehicle_type
from public.vehicles v
where v.status = 'available' and v.deleted_at is null and app.my_role() is not null;

create view public.v_school_public as
select sp.name, sp.address, sp.city, sp.province, sp.postal_code, sp.phone, sp.email, sp.timezone, sp.logo_path
from public.school_profile sp
where sp.id = 1 and app.my_role() is not null;

create view public.v_school_settings_public as
select st.default_lesson_minutes, st.cancellation_notice_hours, st.no_show_consumes_credit,
       st.late_cancellation_consumes_credit, st.max_active_bookings_per_student, st.booking_window_days,
       st.student_self_booking_enabled, st.business_hours, st.theory_platform_name, st.theory_platform_url
from public.school_settings st
where st.id = 1 and app.my_role() is not null;

-- Alumno: sus evaluaciones SIN internal_notes.
create view public.v_my_evaluations as
select e.id, e.lesson_id, e.instructor_id, e.overall_score, e.comment_for_student, e.created_at
from public.lesson_evaluations e
where e.student_id = app.my_student_id() and e.deleted_at is null;

-- Alumno: ofertas de lista de espera que ha recibido, SIN token_hash.
create view public.v_my_waitlist_offers as
select r.id as recipient_id, r.offer_id, r.entry_id, r.status as recipient_status, r.responded_at,
       o.instructor_id, o.starts_at, o.ends_at, o.expires_at, o.status as offer_status
from public.waitlist_offer_recipients r
join public.waitlist_entries e on e.id = r.entry_id
join public.waitlist_offers o  on o.id = r.offer_id
where e.student_id = app.my_student_id() and r.deleted_at is null and o.deleted_at is null;

comment on view public.v_charge_status         is 'Estado de cada cargo (ENUM-CHARGE_STATUS), calculado con los pagos. No se almacena.';
comment on view public.v_student_balance       is 'Deuda por alumno = Σ cargos − Σ pagos (céntimos). Alumnos sin movimientos no aparecen.';
comment on view public.v_pack_usage            is 'Créditos del bono: usados, restantes y reservados. Visible para staff, el alumno y su profesor (rel).';
comment on view public.v_student_progress      is 'Agregados de evaluaciones por alumno (nº, media, última práctica, propuesta de examen).';
comment on view public.v_student_skill_progress is 'Media y última nota por habilidad (ENUM-SKILL) y alumno.';
comment on view public.v_my_student            is 'Ficha del alumno autenticado SIN notas internas. El alumno no lee la tabla students.';
comment on view public.v_instructor_students   is 'Alumnos con los que el profesor tiene o ha tenido prácticas, solo columnas no sensibles.';
comment on view public.v_instructors_public    is 'Profesores activos: nombre, color y permisos. Visible para cualquier usuario autenticado.';
comment on view public.v_vehicles_public       is 'Vehículos disponibles: marca, modelo y transmisión.';
comment on view public.v_school_public         is 'Datos públicos de la autoescuela (sin CIF).';
comment on view public.v_school_settings_public is 'Ajustes que necesitan alumno y profesor (ventana de reserva, plazos, horario…).';
comment on view public.v_my_evaluations        is 'Evaluaciones del alumno autenticado SIN internal_notes.';
comment on view public.v_my_waitlist_offers    is 'Ofertas de lista de espera recibidas por el alumno autenticado, SIN token_hash.';
