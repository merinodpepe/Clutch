-- 20261128000100_foundation.sql
-- Extensiones, esquema privado `app`, funciones base y todos los enums (core/enums.md).
-- Requiere los roles de Supabase: anon, authenticated, service_role.

create schema if not exists extensions;
create extension if not exists btree_gist with schema extensions;

-- Esquema privado para helpers, triggers y lógica interna. No se expone por la API.
create schema if not exists app;
grant usage on schema app to authenticated, service_role;

-- updated_at automático (se engancha a todas las tablas con ese campo)
create function app.set_updated_at() returns trigger
language plpgsql as $$
begin
  new.updated_at := now();
  return new;
end $$;

-- Atajo: engancha el trigger updated_at a una tabla (nombre del trigger = <tabla>_updated_at)
create function app.attach_updated_at(p_table regclass) returns void
language plpgsql as $$
begin
  execute format('create trigger %I before update on %s for each row execute function app.set_updated_at()',
                 split_part(p_table::text, '.', 2) || '_updated_at', p_table);
end $$;

-- =========================================================
-- ENUMS. Nombre del tipo = ENUM-ID en minúsculas (excepto ENUM-ROLE -> user_role).
-- Valores EXACTOS de core/enums.md.
-- =========================================================
-- Director: DIFERIDO (decisión de Pepe, 2026-11-28). No existe en la BD v1; se añadirá después con `alter type user_role add value 'director'`.
create type public.user_role                as enum ('secretaria','profesor','alumno');
create type public.license_type             as enum ('AM','A1','A2','A','B','BE','C1','C','CE','D1','D','DE');
create type public.transmission             as enum ('manual','automatic');
create type public.student_status           as enum ('active','paused','ready_for_exam','licensed','dropped');
create type public.lead_source              as enum ('walk_in','phone','whatsapp','web_form','instagram','referral','other');
create type public.lead_status              as enum ('new','contacted','interested','converted','lost');
create type public.vehicle_type             as enum ('car','motorcycle','truck','bus','other');
create type public.vehicle_status           as enum ('available','in_maintenance','inactive');
create type public.incident_kind            as enum ('breakdown','damage','fuel','cleaning','other');
create type public.availability_kind        as enum ('recurring','extra','block');
create type public.lesson_status            as enum ('scheduled','completed','no_show','cancelled_by_student','cancelled_by_school');
create type public.booking_source           as enum ('secretaria','profesor','alumno_portal','waitlist','ai_agent');   -- sin 'director' (diferido)
create type public.waitlist_status          as enum ('waiting','offered','booked','cancelled','expired');
create type public.waitlist_assignment      as enum ('first_come','priority_order');
create type public.waitlist_offer_status    as enum ('open','filled','expired','cancelled');
create type public.waitlist_recipient_status as enum ('notified','accepted','too_late','declined','expired');
create type public.skill                    as enum (
  'vehicle_control','starting_stopping','gear_changes','steering','mirrors_signals','roundabouts',
  'intersections_priority','lane_changes_overtaking','merging','urban_driving','highway_driving',
  'parking_parallel','parking_battery','reversing','hill_start','pedestrians_crossings',
  'speed_adaptation','traffic_signs','safe_distance','anticipation');
create type public.price_kind               as enum ('enrollment','single_lesson','pack','exam_fee','theory_access','other');
create type public.charge_concept           as enum ('enrollment','pack','single_lesson','exam_fee','theory_access','late_cancellation_fee','other');
create type public.charge_status            as enum ('pending','partially_paid','paid','overdue'); -- solo calculado (v_charge_status)
create type public.payment_method           as enum ('cash','card','bank_transfer','bizum','online','refund');
create type public.document_type            as enum ('id_document','medical_certificate','dgt_fee_receipt','photo','enrollment_contract','previous_license','other');
create type public.document_status          as enum ('missing','uploaded','approved','rejected','expired');
create type public.theory_access_status     as enum ('pending','active','suspended');
create type public.theory_source            as enum ('manual','import','api');
create type public.exam_type                as enum ('theory','practical');
create type public.exam_result              as enum ('pending','passed','failed','not_presented');
create type public.channel                  as enum ('whatsapp','email','sms','in_app','internal');
create type public.message_direction        as enum ('outbound','inbound');
create type public.message_trigger          as enum ('manual','lesson_reminder','lesson_changed','lesson_cancelled','payment_reminder','document_missing','document_expiring','waitlist_offer','evaluation_published','ai_reply','welcome');
create type public.message_status           as enum ('queued','sent','delivered','read','failed');
create type public.actor_kind               as enum ('user','system','ai_agent');
create type public.entity_ref               as enum ('sch','usr','set','prc','tpl','stu','lea','ins','veh','vin','ava','les','wai','wof','wor','eva','evi','pck','chg','pay','doc','tha','thr','exa','msg','sec');
