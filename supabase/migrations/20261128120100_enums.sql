-- 20261128120100_enums.sql
-- Capa 2: un tipo Postgres enum por cada ENUM-* de core/enums.md (valores EXACTOS).
-- Nombre del tipo = id en snake_case minúsculas sin prefijo (ENUM-ROLE => app_role para no chocar).

create type public.app_role as enum ('director', 'secretaria', 'profesor', 'alumno');
comment on type public.app_role is 'ENUM-ROLE (core/enums.md)';

create type public.license_type as enum ('AM', 'A1', 'A2', 'A', 'B', 'BE', 'C1', 'C', 'CE', 'D1', 'D', 'DE');
comment on type public.license_type is 'ENUM-LICENSE_TYPE (core/enums.md)';

create type public.transmission as enum ('manual', 'automatic');
comment on type public.transmission is 'ENUM-TRANSMISSION (core/enums.md)';

create type public.student_status as enum ('active', 'paused', 'ready_for_exam', 'licensed', 'dropped');
comment on type public.student_status is 'ENUM-STUDENT_STATUS (core/enums.md)';

create type public.lead_source as enum ('walk_in', 'phone', 'whatsapp', 'web_form', 'instagram', 'referral', 'other');
comment on type public.lead_source is 'ENUM-LEAD_SOURCE (core/enums.md)';

create type public.lead_status as enum ('new', 'contacted', 'interested', 'converted', 'lost');
comment on type public.lead_status is 'ENUM-LEAD_STATUS (core/enums.md)';

create type public.vehicle_type as enum ('car', 'motorcycle', 'truck', 'bus', 'other');
comment on type public.vehicle_type is 'ENUM-VEHICLE_TYPE (core/enums.md)';

create type public.vehicle_status as enum ('available', 'in_maintenance', 'inactive');
comment on type public.vehicle_status is 'ENUM-VEHICLE_STATUS (core/enums.md)';

create type public.incident_kind as enum ('breakdown', 'damage', 'fuel', 'cleaning', 'other');
comment on type public.incident_kind is 'ENUM-INCIDENT_KIND (core/enums.md)';

create type public.availability_kind as enum ('recurring', 'extra', 'block');
comment on type public.availability_kind is 'ENUM-AVAILABILITY_KIND (core/enums.md)';

create type public.lesson_status as enum ('scheduled', 'completed', 'no_show', 'cancelled_by_student', 'cancelled_by_school');
comment on type public.lesson_status is 'ENUM-LESSON_STATUS (core/enums.md)';

create type public.booking_source as enum ('secretaria', 'director', 'profesor', 'alumno_portal', 'waitlist', 'ai_agent');
comment on type public.booking_source is 'ENUM-BOOKING_SOURCE (core/enums.md)';

create type public.waitlist_status as enum ('waiting', 'offered', 'booked', 'cancelled', 'expired');
comment on type public.waitlist_status is 'ENUM-WAITLIST_STATUS (core/enums.md)';

create type public.waitlist_assignment as enum ('first_come', 'priority_order');
comment on type public.waitlist_assignment is 'ENUM-WAITLIST_ASSIGNMENT (core/enums.md)';

create type public.waitlist_offer_status as enum ('open', 'filled', 'expired', 'cancelled');
comment on type public.waitlist_offer_status is 'ENUM-WAITLIST_OFFER_STATUS (core/enums.md)';

create type public.waitlist_recipient_status as enum ('notified', 'accepted', 'too_late', 'declined', 'expired');
comment on type public.waitlist_recipient_status is 'ENUM-WAITLIST_RECIPIENT_STATUS (core/enums.md)';

create type public.skill as enum ('vehicle_control', 'starting_stopping', 'gear_changes', 'steering', 'mirrors_signals', 'roundabouts', 'intersections_priority', 'lane_changes_overtaking', 'merging', 'urban_driving', 'highway_driving', 'parking_parallel', 'parking_battery', 'reversing', 'hill_start', 'pedestrians_crossings', 'speed_adaptation', 'traffic_signs', 'safe_distance', 'anticipation');
comment on type public.skill is 'ENUM-SKILL (core/enums.md)';

create type public.price_kind as enum ('enrollment', 'single_lesson', 'pack', 'exam_fee', 'theory_access', 'other');
comment on type public.price_kind is 'ENUM-PRICE_KIND (core/enums.md)';

create type public.charge_concept as enum ('enrollment', 'pack', 'single_lesson', 'exam_fee', 'theory_access', 'late_cancellation_fee', 'other');
comment on type public.charge_concept is 'ENUM-CHARGE_CONCEPT (core/enums.md)';

create type public.charge_status as enum ('pending', 'partially_paid', 'paid', 'overdue');
comment on type public.charge_status is 'ENUM-CHARGE_STATUS (core/enums.md)';

create type public.payment_method as enum ('cash', 'card', 'bank_transfer', 'bizum', 'online', 'refund');
comment on type public.payment_method is 'ENUM-PAYMENT_METHOD (core/enums.md)';

create type public.document_type as enum ('id_document', 'medical_certificate', 'dgt_fee_receipt', 'photo', 'enrollment_contract', 'previous_license', 'other');
comment on type public.document_type is 'ENUM-DOCUMENT_TYPE (core/enums.md)';

create type public.document_status as enum ('missing', 'uploaded', 'approved', 'rejected', 'expired');
comment on type public.document_status is 'ENUM-DOCUMENT_STATUS (core/enums.md)';

create type public.theory_access_status as enum ('pending', 'active', 'suspended');
comment on type public.theory_access_status is 'ENUM-THEORY_ACCESS_STATUS (core/enums.md)';

create type public.theory_source as enum ('manual', 'import', 'api');
comment on type public.theory_source is 'ENUM-THEORY_SOURCE (core/enums.md)';

create type public.exam_type as enum ('theory', 'practical');
comment on type public.exam_type is 'ENUM-EXAM_TYPE (core/enums.md)';

create type public.exam_result as enum ('pending', 'passed', 'failed', 'not_presented');
comment on type public.exam_result is 'ENUM-EXAM_RESULT (core/enums.md)';

create type public.channel as enum ('whatsapp', 'email', 'sms', 'in_app', 'internal');
comment on type public.channel is 'ENUM-CHANNEL (core/enums.md)';

create type public.message_direction as enum ('outbound', 'inbound');
comment on type public.message_direction is 'ENUM-MESSAGE_DIRECTION (core/enums.md)';

create type public.message_trigger as enum ('manual', 'lesson_reminder', 'lesson_changed', 'lesson_cancelled', 'payment_reminder', 'document_missing', 'document_expiring', 'waitlist_offer', 'evaluation_published', 'ai_reply', 'welcome');
comment on type public.message_trigger is 'ENUM-MESSAGE_TRIGGER (core/enums.md)';

create type public.message_status as enum ('queued', 'sent', 'delivered', 'read', 'failed');
comment on type public.message_status is 'ENUM-MESSAGE_STATUS (core/enums.md)';

create type public.actor_kind as enum ('user', 'system', 'ai_agent');
comment on type public.actor_kind is 'ENUM-ACTOR_KIND (core/enums.md)';

create type public.entity_ref as enum ('sch', 'usr', 'set', 'prc', 'tpl', 'stu', 'lea', 'ins', 'veh', 'vin', 'ava', 'les', 'wai', 'wof', 'wor', 'eva', 'evi', 'pck', 'chg', 'pay', 'doc', 'tha', 'thr', 'exa', 'msg');
comment on type public.entity_ref is 'ENUM-ENTITY_REF (core/enums.md)';
