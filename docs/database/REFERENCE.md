# Referencia del esquema (generada)

> Generado automáticamente desde las migraciones por `scripts/db-test.sh --reference`. **No editar a mano.** Las decisiones y el porqué están en [README.md](README.md).

## ENT-SCH · `school_profile`

| Columna | Tipo | Null | Por defecto | Referencia / nota |
|---|---|---|---|---|
| `id` | smallint | no | `1` |  PK |
| `name` | text | no |  |  |
| `legal_name` | text | sí |  |  |
| `tax_id` | text | sí |  |  |
| `address` | text | sí |  |  |
| `city` | text | sí |  |  |
| `postal_code` | text | sí |  |  |
| `province` | text | sí |  |  |
| `phone` | text | sí |  |  |
| `email` | text | sí |  |  |
| `timezone` | text | no | `'Europe/Madrid'::text` |  |
| `logo_path` | text | sí |  |  |
| `created_at` | timestamp with time zone | no | `now()` |  |
| `updated_at` | timestamp with time zone | no | `now()` |  |
| `deleted_at` | timestamp with time zone | sí |  |  |

**Restricciones:** `school_profile_id_check`

## ENT-USR · `profiles`

| Columna | Tipo | Null | Por defecto | Referencia / nota |
|---|---|---|---|---|
| `id` | uuid | no |  | → `users` PK |
| `role` | user_role | no |  |  |
| `full_name` | text | no |  |  |
| `email` | text | no |  |  |
| `phone` | text | sí |  |  |
| `is_active` | boolean | no | `true` |  |
| `created_at` | timestamp with time zone | no | `now()` |  |
| `updated_at` | timestamp with time zone | no | `now()` |  |
| `deleted_at` | timestamp with time zone | sí |  |  |

**Índices únicos parciales:** `profiles_email_key`

## ENT-SET · `school_settings`

| Columna | Tipo | Null | Por defecto | Referencia / nota |
|---|---|---|---|---|
| `id` | smallint | no | `1` |  PK |
| `default_lesson_minutes` | integer | no | `45` |  |
| `cancellation_notice_hours` | integer | no | `24` |  |
| `no_show_consumes_credit` | boolean | no | `true` |  |
| `late_cancellation_consumes_credit` | boolean | no | `true` |  |
| `max_active_bookings_per_student` | integer | no | `3` |  |
| `booking_window_days` | integer | no | `14` |  |
| `student_self_booking_enabled` | boolean | no | `true` |  |
| `waitlist_offer_expiry_minutes` | integer | no | `30` |  |
| `waitlist_assignment_mode` | waitlist_assignment | no | `'first_come'::waitlist_assignment` |  |
| `reminders_enabled` | boolean | no | `true` |  |
| `lesson_reminder_hours_before` | integer | no | `24` |  |
| `payment_reminder_days_after_due` | integer | no | `3` |  |
| `document_expiry_alert_days` | integer | no | `30` |  |
| `vehicle_alert_days` | integer | no | `30` |  |
| `business_hours` | jsonb | sí |  |  |
| `theory_platform_name` | text | sí |  |  |
| `theory_platform_url` | text | sí |  |  |
| `created_at` | timestamp with time zone | no | `now()` |  |
| `updated_at` | timestamp with time zone | no | `now()` |  |
| `deleted_at` | timestamp with time zone | sí |  |  |

**Restricciones:** `school_settings_booking_window_days_check`, `school_settings_cancellation_notice_hours_check`, `school_settings_default_lesson_minutes_check`, `school_settings_document_expiry_alert_days_check`, `school_settings_id_check`, `school_settings_lesson_reminder_hours_before_check`, `school_settings_max_active_bookings_per_student_check`, `school_settings_payment_reminder_days_after_due_check`, `school_settings_vehicle_alert_days_check`, `school_settings_waitlist_offer_expiry_minutes_check`

## ENT-PRC · `price_items`

| Columna | Tipo | Null | Por defecto | Referencia / nota |
|---|---|---|---|---|
| `id` | uuid | no | `gen_random_uuid()` |  PK |
| `code` | text | no |  |  |
| `name` | text | no |  |  |
| `kind` | price_kind | no |  |  |
| `amount_cents` | integer | no |  |  |
| `lessons_included` | integer | sí |  |  |
| `license_type` | license_type | sí |  |  |
| `is_active` | boolean | no | `true` |  |
| `created_at` | timestamp with time zone | no | `now()` |  |
| `updated_at` | timestamp with time zone | no | `now()` |  |
| `deleted_at` | timestamp with time zone | sí |  |  |

**Restricciones:** `price_items_amount_cents_check`, `price_items_lessons_included_check`, `price_items_pack_lessons`

**Índices únicos parciales:** `price_items_code_key`

## ENT-TPL · `message_templates`

| Columna | Tipo | Null | Por defecto | Referencia / nota |
|---|---|---|---|---|
| `id` | uuid | no | `gen_random_uuid()` |  PK |
| `code` | text | no |  |  |
| `channel` | channel | no |  |  |
| `body` | text | no |  |  |
| `meta_template_name` | text | sí |  |  |
| `is_active` | boolean | no | `true` |  |
| `created_at` | timestamp with time zone | no | `now()` |  |
| `updated_at` | timestamp with time zone | no | `now()` |  |
| `deleted_at` | timestamp with time zone | sí |  |  |

**Índices únicos parciales:** `message_templates_code_key`

## ENT-STU · `students`

| Columna | Tipo | Null | Por defecto | Referencia / nota |
|---|---|---|---|---|
| `id` | uuid | no | `gen_random_uuid()` |  PK |
| `profile_id` | uuid | sí |  | → `profiles` |
| `lead_id` | uuid | sí |  | → `leads` |
| `first_name` | text | no |  |  |
| `last_name` | text | no |  |  |
| `national_id` | text | sí |  |  |
| `birth_date` | date | sí |  |  |
| `phone` | text | no |  |  |
| `email` | text | sí |  |  |
| `address` | text | sí |  |  |
| `city` | text | sí |  |  |
| `postal_code` | text | sí |  |  |
| `license_type` | license_type | no |  |  |
| `transmission_preference` | transmission | sí |  |  |
| `status` | student_status | no | `'active'::student_status` |  |
| `enrolled_at` | date | no | `CURRENT_DATE` |  |
| `assigned_instructor_id` | uuid | sí |  | → `instructors` |
| `whatsapp_opt_in` | boolean | no | `false` |  |
| `notes` | text | sí |  |  |
| `created_at` | timestamp with time zone | no | `now()` |  |
| `updated_at` | timestamp with time zone | no | `now()` |  |
| `deleted_at` | timestamp with time zone | sí |  |  |

**Índices únicos parciales:** `students_national_id_key`, `students_profile_key`

## ENT-LEA · `leads`

| Columna | Tipo | Null | Por defecto | Referencia / nota |
|---|---|---|---|---|
| `id` | uuid | no | `gen_random_uuid()` |  PK |
| `full_name` | text | no |  |  |
| `phone` | text | sí |  |  |
| `email` | text | sí |  |  |
| `source` | lead_source | no |  |  |
| `status` | lead_status | no | `'new'::lead_status` |  |
| `license_type_interest` | license_type | sí |  |  |
| `assigned_to_profile_id` | uuid | sí |  | → `profiles` |
| `next_follow_up_at` | timestamp with time zone | sí |  |  |
| `converted_student_id` | uuid | sí |  | → `students` |
| `notes` | text | sí |  |  |
| `created_at` | timestamp with time zone | no | `now()` |  |
| `updated_at` | timestamp with time zone | no | `now()` |  |
| `deleted_at` | timestamp with time zone | sí |  |  |

## ENT-INS · `instructors`

| Columna | Tipo | Null | Por defecto | Referencia / nota |
|---|---|---|---|---|
| `id` | uuid | no | `gen_random_uuid()` |  PK |
| `profile_id` | uuid | no |  | → `profiles` |
| `first_name` | text | no |  |  |
| `last_name` | text | no |  |  |
| `phone` | text | sí |  |  |
| `license_types` | license_type[] | no |  |  |
| `default_vehicle_id` | uuid | sí |  | → `vehicles` |
| `is_active` | boolean | no | `true` |  |
| `color` | text | sí |  |  |
| `created_at` | timestamp with time zone | no | `now()` |  |
| `updated_at` | timestamp with time zone | no | `now()` |  |
| `deleted_at` | timestamp with time zone | sí |  |  |

**Restricciones:** `instructors_license_types_check`

**Índices únicos parciales:** `instructors_profile_key`

## ENT-VEH · `vehicles`

| Columna | Tipo | Null | Por defecto | Referencia / nota |
|---|---|---|---|---|
| `id` | uuid | no | `gen_random_uuid()` |  PK |
| `plate` | text | no |  |  |
| `brand` | text | sí |  |  |
| `model` | text | sí |  |  |
| `vehicle_type` | vehicle_type | no |  |  |
| `transmission` | transmission | no |  |  |
| `status` | vehicle_status | no | `'available'::vehicle_status` |  |
| `itv_expires_at` | date | sí |  |  |
| `insurance_expires_at` | date | sí |  |  |
| `next_maintenance_at` | date | sí |  |  |
| `odometer_km` | integer | sí |  |  |
| `created_at` | timestamp with time zone | no | `now()` |  |
| `updated_at` | timestamp with time zone | no | `now()` |  |
| `deleted_at` | timestamp with time zone | sí |  |  |

**Restricciones:** `vehicles_odometer_km_check`

**Índices únicos parciales:** `vehicles_plate_key`

## ENT-VIN · `vehicle_incidents`

| Columna | Tipo | Null | Por defecto | Referencia / nota |
|---|---|---|---|---|
| `id` | uuid | no | `gen_random_uuid()` |  PK |
| `vehicle_id` | uuid | no |  | → `vehicles` |
| `reported_by_profile_id` | uuid | no |  | → `profiles` |
| `kind` | incident_kind | no |  |  |
| `description` | text | sí |  |  |
| `odometer_km` | integer | sí |  |  |
| `reported_at` | timestamp with time zone | no | `now()` |  |
| `resolved_at` | timestamp with time zone | sí |  |  |
| `created_at` | timestamp with time zone | no | `now()` |  |
| `updated_at` | timestamp with time zone | no | `now()` |  |
| `deleted_at` | timestamp with time zone | sí |  |  |

**Restricciones:** `vehicle_incidents_odometer_km_check`

## ENT-AVA · `instructor_availability`

| Columna | Tipo | Null | Por defecto | Referencia / nota |
|---|---|---|---|---|
| `id` | uuid | no | `gen_random_uuid()` |  PK |
| `instructor_id` | uuid | no |  | → `instructors` |
| `kind` | availability_kind | no |  |  |
| `weekday` | smallint | sí |  |  |
| `start_time` | time without time zone | sí |  |  |
| `end_time` | time without time zone | sí |  |  |
| `valid_from` | date | sí |  |  |
| `valid_until` | date | sí |  |  |
| `starts_at` | timestamp with time zone | sí |  |  |
| `ends_at` | timestamp with time zone | sí |  |  |
| `reason` | text | sí |  |  |
| `created_at` | timestamp with time zone | no | `now()` |  |
| `updated_at` | timestamp with time zone | no | `now()` |  |
| `deleted_at` | timestamp with time zone | sí |  |  |

**Restricciones:** `availability_shape`, `instructor_availability_weekday_check`

## ENT-LES · `lessons`

| Columna | Tipo | Null | Por defecto | Referencia / nota |
|---|---|---|---|---|
| `id` | uuid | no | `gen_random_uuid()` |  PK |
| `student_id` | uuid | no |  | → `students` |
| `instructor_id` | uuid | no |  | → `instructors` |
| `vehicle_id` | uuid | sí |  | → `vehicles` |
| `pack_id` | uuid | sí |  | → `lesson_packs` |
| `starts_at` | timestamp with time zone | no |  |  |
| `ends_at` | timestamp with time zone | no |  |  |
| `status` | lesson_status | no | `'scheduled'::lesson_status` |  |
| `pickup_location` | text | sí |  |  |
| `late_minutes` | integer | sí |  |  |
| `booking_source` | booking_source | no |  |  |
| `booked_by_profile_id` | uuid | sí |  | → `profiles` |
| `cancelled_at` | timestamp with time zone | sí |  |  |
| `cancelled_by_profile_id` | uuid | sí |  | → `profiles` |
| `cancellation_reason` | text | sí |  |  |
| `consumes_credit` | boolean | sí |  |  |
| `created_at` | timestamp with time zone | no | `now()` |  |
| `updated_at` | timestamp with time zone | no | `now()` |  |
| `deleted_at` | timestamp with time zone | sí |  |  |

**Restricciones:** `lessons_late_minutes_check`, `lessons_no_overlap_instructor`, `lessons_no_overlap_student`, `lessons_no_overlap_vehicle`, `lessons_time_order`

## ENT-WAI · `waitlist_entries`

| Columna | Tipo | Null | Por defecto | Referencia / nota |
|---|---|---|---|---|
| `id` | uuid | no | `gen_random_uuid()` |  PK |
| `student_id` | uuid | no |  | → `students` |
| `status` | waitlist_status | no | `'waiting'::waitlist_status` |  |
| `preferred_instructor_id` | uuid | sí |  | → `instructors` |
| `preferred_weekdays` | smallint[] | sí |  |  |
| `preferred_time_ranges` | jsonb | sí |  |  |
| `earliest_date` | date | sí |  |  |
| `latest_date` | date | sí |  |  |
| `resulting_lesson_id` | uuid | sí |  | → `lessons` |
| `created_at` | timestamp with time zone | no | `now()` |  |
| `updated_at` | timestamp with time zone | no | `now()` |  |
| `deleted_at` | timestamp with time zone | sí |  |  |

**Restricciones:** `waitlist_entries_dates`, `waitlist_entries_weekdays`

## ENT-WOF · `waitlist_offers`

| Columna | Tipo | Null | Por defecto | Referencia / nota |
|---|---|---|---|---|
| `id` | uuid | no | `gen_random_uuid()` |  PK |
| `instructor_id` | uuid | no |  | → `instructors` |
| `vehicle_id` | uuid | sí |  | → `vehicles` |
| `starts_at` | timestamp with time zone | no |  |  |
| `ends_at` | timestamp with time zone | no |  |  |
| `status` | waitlist_offer_status | no | `'open'::waitlist_offer_status` |  |
| `created_by_profile_id` | uuid | sí |  | → `profiles` |
| `expires_at` | timestamp with time zone | no |  |  |
| `filled_lesson_id` | uuid | sí |  | → `lessons` |
| `created_at` | timestamp with time zone | no | `now()` |  |
| `updated_at` | timestamp with time zone | no | `now()` |  |
| `deleted_at` | timestamp with time zone | sí |  |  |

**Restricciones:** `waitlist_offers_filled`, `waitlist_offers_time_order`

## ENT-WOR · `waitlist_offer_recipients`

| Columna | Tipo | Null | Por defecto | Referencia / nota |
|---|---|---|---|---|
| `id` | uuid | no | `gen_random_uuid()` |  PK |
| `offer_id` | uuid | no |  | → `waitlist_offers` |
| `entry_id` | uuid | no |  | → `waitlist_entries` |
| `token_hash` | text | no |  |  |
| `message_id` | uuid | sí |  | → `messages` |
| `status` | waitlist_recipient_status | no | `'notified'::waitlist_recipient_status` |  |
| `responded_at` | timestamp with time zone | sí |  |  |
| `created_at` | timestamp with time zone | no | `now()` |  |
| `updated_at` | timestamp with time zone | no | `now()` |  |
| `deleted_at` | timestamp with time zone | sí |  |  |

**Restricciones:** `waitlist_recipients_hash`

**Índices únicos parciales:** `waitlist_recipients_offer_entry_key`, `waitlist_recipients_token_key`

## ENT-EVA · `lesson_evaluations`

| Columna | Tipo | Null | Por defecto | Referencia / nota |
|---|---|---|---|---|
| `id` | uuid | no | `gen_random_uuid()` |  PK |
| `lesson_id` | uuid | no |  | → `lessons` |
| `instructor_id` | uuid | no |  | → `instructors` |
| `student_id` | uuid | no |  | → `students` |
| `overall_score` | smallint | no |  |  |
| `comment_for_student` | text | sí |  |  |
| `internal_notes` | text | sí |  |  |
| `ready_for_exam_proposed` | boolean | no | `false` |  |
| `created_at` | timestamp with time zone | no | `now()` |  |
| `updated_at` | timestamp with time zone | no | `now()` |  |
| `deleted_at` | timestamp with time zone | sí |  |  |

**Restricciones:** `lesson_evaluations_lesson_id_key`, `lesson_evaluations_overall_score_check`

**Índices únicos parciales:** `lesson_evaluations_lesson_id_key`

## ENT-EVI · `lesson_evaluation_items`

| Columna | Tipo | Null | Por defecto | Referencia / nota |
|---|---|---|---|---|
| `id` | uuid | no | `gen_random_uuid()` |  PK |
| `evaluation_id` | uuid | no |  | → `lesson_evaluations` |
| `skill` | skill | no |  |  |
| `score` | smallint | no |  |  |
| `created_at` | timestamp with time zone | no | `now()` |  |
| `updated_at` | timestamp with time zone | no | `now()` |  |
| `deleted_at` | timestamp with time zone | sí |  |  |

**Restricciones:** `lesson_evaluation_items_evaluation_id_skill_key`, `lesson_evaluation_items_score_check`

**Índices únicos parciales:** `lesson_evaluation_items_evaluation_id_skill_key`

## ENT-PCK · `lesson_packs`

| Columna | Tipo | Null | Por defecto | Referencia / nota |
|---|---|---|---|---|
| `id` | uuid | no | `gen_random_uuid()` |  PK |
| `student_id` | uuid | no |  | → `students` |
| `price_item_id` | uuid | sí |  | → `price_items` |
| `charge_id` | uuid | sí |  | → `charges` |
| `name` | text | no |  |  |
| `lessons_total` | integer | no |  |  |
| `purchased_at` | date | no | `CURRENT_DATE` |  |
| `expires_at` | date | sí |  |  |
| `created_at` | timestamp with time zone | no | `now()` |  |
| `updated_at` | timestamp with time zone | no | `now()` |  |
| `deleted_at` | timestamp with time zone | sí |  |  |

**Restricciones:** `lesson_packs_expiry`, `lesson_packs_lessons_total_check`

## ENT-CHG · `charges`

| Columna | Tipo | Null | Por defecto | Referencia / nota |
|---|---|---|---|---|
| `id` | uuid | no | `gen_random_uuid()` |  PK |
| `student_id` | uuid | no |  | → `students` |
| `price_item_id` | uuid | sí |  | → `price_items` |
| `concept` | charge_concept | no |  |  |
| `description` | text | sí |  |  |
| `amount_cents` | integer | no |  |  |
| `due_date` | date | no |  |  |
| `created_at` | timestamp with time zone | no | `now()` |  |
| `updated_at` | timestamp with time zone | no | `now()` |  |
| `deleted_at` | timestamp with time zone | sí |  |  |

**Restricciones:** `charges_amount_cents_check`

## ENT-PAY · `payments`

| Columna | Tipo | Null | Por defecto | Referencia / nota |
|---|---|---|---|---|
| `id` | uuid | no | `gen_random_uuid()` |  PK |
| `student_id` | uuid | no |  | → `students` |
| `charge_id` | uuid | sí |  | → `charges` |
| `amount_cents` | integer | no |  |  |
| `method` | payment_method | no |  |  |
| `paid_at` | timestamp with time zone | no | `now()` |  |
| `receipt_number` | text | sí |  |  |
| `registered_by_profile_id` | uuid | no |  | → `profiles` |
| `external_ref` | text | sí |  |  |
| `created_at` | timestamp with time zone | no | `now()` |  |
| `updated_at` | timestamp with time zone | no | `now()` |  |
| `deleted_at` | timestamp with time zone | sí |  |  |

**Restricciones:** `payments_amount_sign`

**Índices únicos parciales:** `payments_external_ref_key`, `payments_receipt_key`

## ENT-DOC · `documents`

| Columna | Tipo | Null | Por defecto | Referencia / nota |
|---|---|---|---|---|
| `id` | uuid | no | `gen_random_uuid()` |  PK |
| `student_id` | uuid | no |  | → `students` |
| `doc_type` | document_type | no |  |  |
| `status` | document_status | no | `'missing'::document_status` |  |
| `file_path` | text | sí |  |  |
| `expires_at` | date | sí |  |  |
| `uploaded_by_profile_id` | uuid | sí |  | → `profiles` |
| `reviewed_by_profile_id` | uuid | sí |  | → `profiles` |
| `reviewed_at` | timestamp with time zone | sí |  |  |
| `rejection_reason` | text | sí |  |  |
| `created_at` | timestamp with time zone | no | `now()` |  |
| `updated_at` | timestamp with time zone | no | `now()` |  |
| `deleted_at` | timestamp with time zone | sí |  |  |

**Restricciones:** `documents_file_required`, `documents_path_shape`

**Índices únicos parciales:** `documents_student_type_key`

## ENT-THA · `theory_access`

| Columna | Tipo | Null | Por defecto | Referencia / nota |
|---|---|---|---|---|
| `id` | uuid | no | `gen_random_uuid()` |  PK |
| `student_id` | uuid | no |  | → `students` |
| `external_user_ref` | text | sí |  |  |
| `access_url` | text | sí |  |  |
| `status` | theory_access_status | no | `'pending'::theory_access_status` |  |
| `activated_at` | timestamp with time zone | sí |  |  |
| `created_at` | timestamp with time zone | no | `now()` |  |
| `updated_at` | timestamp with time zone | no | `now()` |  |
| `deleted_at` | timestamp with time zone | sí |  |  |

**Restricciones:** `theory_access_student_id_key`

**Índices únicos parciales:** `theory_access_student_id_key`

## ENT-THR · `theory_results`

| Columna | Tipo | Null | Por defecto | Referencia / nota |
|---|---|---|---|---|
| `id` | uuid | no | `gen_random_uuid()` |  PK |
| `student_id` | uuid | no |  | → `students` |
| `taken_at` | timestamp with time zone | no |  |  |
| `score` | integer | no |  |  |
| `total` | integer | no |  |  |
| `passed` | boolean | no |  |  |
| `source` | theory_source | no |  |  |
| `registered_by_profile_id` | uuid | sí |  | → `profiles` |
| `created_at` | timestamp with time zone | no | `now()` |  |
| `updated_at` | timestamp with time zone | no | `now()` |  |
| `deleted_at` | timestamp with time zone | sí |  |  |

**Restricciones:** `theory_results_score`, `theory_results_score_check`, `theory_results_total_check`

## ENT-EXA · `exams`

| Columna | Tipo | Null | Por defecto | Referencia / nota |
|---|---|---|---|---|
| `id` | uuid | no | `gen_random_uuid()` |  PK |
| `student_id` | uuid | no |  | → `students` |
| `exam_type` | exam_type | no |  |  |
| `scheduled_at` | timestamp with time zone | sí |  |  |
| `location` | text | sí |  |  |
| `result` | exam_result | no | `'pending'::exam_result` |  |
| `notes` | text | sí |  |  |
| `created_at` | timestamp with time zone | no | `now()` |  |
| `updated_at` | timestamp with time zone | no | `now()` |  |
| `deleted_at` | timestamp with time zone | sí |  |  |

## ENT-MSG · `messages`

| Columna | Tipo | Null | Por defecto | Referencia / nota |
|---|---|---|---|---|
| `id` | uuid | no | `gen_random_uuid()` |  PK |
| `channel` | channel | no |  |  |
| `direction` | message_direction | no |  |  |
| `recipient_student_id` | uuid | sí |  | → `students` |
| `recipient_instructor_id` | uuid | sí |  | → `instructors` |
| `recipient_lead_id` | uuid | sí |  | → `leads` |
| `recipient_profile_id` | uuid | sí |  | → `profiles` |
| `template_id` | uuid | sí |  | → `message_templates` |
| `trigger` | message_trigger | no |  |  |
| `body` | text | no |  |  |
| `status` | message_status | no | `'queued'::message_status` |  |
| `related_entity` | entity_ref | sí |  |  |
| `related_id` | uuid | sí |  |  |
| `sent_by_profile_id` | uuid | sí |  | → `profiles` |
| `provider_message_id` | text | sí |  |  |
| `sent_at` | timestamp with time zone | sí |  |  |
| `created_at` | timestamp with time zone | no | `now()` |  |
| `updated_at` | timestamp with time zone | no | `now()` |  |
| `deleted_at` | timestamp with time zone | sí |  |  |

**Restricciones:** `messages_one_counterpart`, `messages_related_pair`

**Índices únicos parciales:** `messages_provider_key`

## ENT-AUD · `audit_log`

| Columna | Tipo | Null | Por defecto | Referencia / nota |
|---|---|---|---|---|
| `id` | uuid | no | `gen_random_uuid()` |  PK |
| `actor_profile_id` | uuid | sí |  | → `profiles` |
| `actor_kind` | actor_kind | no |  |  |
| `action` | text | no |  |  |
| `entity` | entity_ref | no |  |  |
| `entity_id` | uuid | no |  |  |
| `before` | jsonb | sí |  |  |
| `after` | jsonb | sí |  |  |
| `created_at` | timestamp with time zone | no | `now()` |  |
| `updated_at` | timestamp with time zone | no | `now()` |  |
| `deleted_at` | timestamp with time zone | sí |  |  |

## ENT-SEC · `secretaries`

| Columna | Tipo | Null | Por defecto | Referencia / nota |
|---|---|---|---|---|
| `id` | uuid | no | `gen_random_uuid()` |  PK |
| `profile_id` | uuid | no |  | → `profiles` |
| `first_name` | text | no |  |  |
| `last_name` | text | no |  |  |
| `phone` | text | sí |  |  |
| `is_active` | boolean | no | `true` |  |
| `created_at` | timestamp with time zone | no | `now()` |  |
| `updated_at` | timestamp with time zone | no | `now()` |  |
| `deleted_at` | timestamp with time zone | sí |  |  |

**Índices únicos parciales:** `secretaries_profile_key`

## Enums (tipos Postgres)

| Tipo | Valores |
|---|---|
| `actor_kind` | `user`, `system`, `ai_agent` |
| `availability_kind` | `recurring`, `extra`, `block` |
| `booking_source` | `secretaria`, `profesor`, `alumno_portal`, `waitlist`, `ai_agent` |
| `channel` | `whatsapp`, `email`, `sms`, `in_app`, `internal` |
| `charge_concept` | `enrollment`, `pack`, `single_lesson`, `exam_fee`, `theory_access`, `late_cancellation_fee`, `other` |
| `charge_status` | `pending`, `partially_paid`, `paid`, `overdue` |
| `document_status` | `missing`, `uploaded`, `approved`, `rejected`, `expired` |
| `document_type` | `id_document`, `medical_certificate`, `dgt_fee_receipt`, `photo`, `enrollment_contract`, `previous_license`, `other` |
| `entity_ref` | `sch`, `usr`, `set`, `prc`, `tpl`, `stu`, `lea`, `ins`, `veh`, `vin`, `ava`, `les`, `wai`, `wof`, `wor`, `eva`, `evi`, `pck`, `chg`, `pay`, `doc`, `tha`, `thr`, `exa`, `msg`, `sec` |
| `exam_result` | `pending`, `passed`, `failed`, `not_presented` |
| `exam_type` | `theory`, `practical` |
| `incident_kind` | `breakdown`, `damage`, `fuel`, `cleaning`, `other` |
| `lead_source` | `walk_in`, `phone`, `whatsapp`, `web_form`, `instagram`, `referral`, `other` |
| `lead_status` | `new`, `contacted`, `interested`, `converted`, `lost` |
| `lesson_status` | `scheduled`, `completed`, `no_show`, `cancelled_by_student`, `cancelled_by_school` |
| `license_type` | `AM`, `A1`, `A2`, `A`, `B`, `BE`, `C1`, `C`, `CE`, `D1`, `D`, `DE` |
| `message_direction` | `outbound`, `inbound` |
| `message_status` | `queued`, `sent`, `delivered`, `read`, `failed` |
| `message_trigger` | `manual`, `lesson_reminder`, `lesson_changed`, `lesson_cancelled`, `payment_reminder`, `document_missing`, `document_expiring`, `waitlist_offer`, `evaluation_published`, `ai_reply`, `welcome` |
| `payment_method` | `cash`, `card`, `bank_transfer`, `bizum`, `online`, `refund` |
| `price_kind` | `enrollment`, `single_lesson`, `pack`, `exam_fee`, `theory_access`, `other` |
| `skill` | `vehicle_control`, `starting_stopping`, `gear_changes`, `steering`, `mirrors_signals`, `roundabouts`, `intersections_priority`, `lane_changes_overtaking`, `merging`, `urban_driving`, `highway_driving`, `parking_parallel`, `parking_battery`, `reversing`, `hill_start`, `pedestrians_crossings`, `speed_adaptation`, `traffic_signs`, `safe_distance`, `anticipation` |
| `student_status` | `active`, `paused`, `ready_for_exam`, `licensed`, `dropped` |
| `theory_access_status` | `pending`, `active`, `suspended` |
| `theory_source` | `manual`, `import`, `api` |
| `transmission` | `manual`, `automatic` |
| `user_role` | `secretaria`, `profesor`, `alumno` |
| `vehicle_status` | `available`, `in_maintenance`, `inactive` |
| `vehicle_type` | `car`, `motorcycle`, `truck`, `bus`, `other` |
| `waitlist_assignment` | `first_come`, `priority_order` |
| `waitlist_offer_status` | `open`, `filled`, `expired`, `cancelled` |
| `waitlist_recipient_status` | `notified`, `accepted`, `too_late`, `declined`, `expired` |
| `waitlist_status` | `waiting`, `offered`, `booked`, `cancelled`, `expired` |

## Vistas

| Vista | Acceso | Para qué |
|---|---|---|
| `v_charge_status` | RLS del usuario (security_invoker) | Estado de cada cargo (ENUM-CHARGE_STATUS), calculado con los pagos. No se almacena. |
| `v_instructor_students` | filtra por `auth.uid()` dentro de la vista | Alumnos con los que el profesor tiene o ha tenido prácticas, solo columnas no sensibles. |
| `v_instructors_public` | filtra por `auth.uid()` dentro de la vista | Profesores activos: nombre, color y permisos. Visible para cualquier usuario autenticado. |
| `v_my_evaluations` | filtra por `auth.uid()` dentro de la vista | Evaluaciones del alumno autenticado SIN internal_notes. |
| `v_my_student` | filtra por `auth.uid()` dentro de la vista | Ficha del alumno autenticado SIN notas internas. El alumno no lee la tabla students. |
| `v_my_waitlist_offers` | filtra por `auth.uid()` dentro de la vista | Ofertas de lista de espera recibidas por el alumno autenticado, SIN token_hash. |
| `v_pack_usage` | filtra por `auth.uid()` dentro de la vista | Créditos del bono: usados, restantes y reservados. Visible para staff, el alumno y su profesor (rel). |
| `v_school_public` | filtra por `auth.uid()` dentro de la vista | Datos públicos de la autoescuela (sin CIF). |
| `v_school_settings_public` | filtra por `auth.uid()` dentro de la vista | Ajustes que necesitan alumno y profesor (ventana de reserva, plazos, horario…). |
| `v_student_balance` | RLS del usuario (security_invoker) | Deuda por alumno = Σ cargos − Σ pagos (céntimos). Alumnos sin movimientos no aparecen. |
| `v_student_progress` | filtra por `auth.uid()` dentro de la vista | Agregados de evaluaciones por alumno (nº, media, última práctica, propuesta de examen). |
| `v_student_skill_progress` | filtra por `auth.uid()` dentro de la vista | Media y última nota por habilidad (ENUM-SKILL) y alumno. |
| `v_vehicles_public` | filtra por `auth.uid()` dentro de la vista | Vehículos disponibles: marca, modelo y transmisión. |

## Funciones RPC (esquema `public`)

| Función | Devuelve | Qué hace |
|---|---|---|
| `accept_waitlist_offer(p_token text)` | `TABLE(result text, lesson_id uuid)` | Alumno (o backend) acepta una oferta con el token del enlace. Devuelve (result, lesson_id); result: booked \| too_late \| expired \| unavailable \| invalid. |
| `book_lesson(p_student_id uuid, p_instructor_id uuid, p_starts_at timestamp with time zone, p_vehicle_id uuid DEFAULT NULL::uuid, p_pickup_location text DEFAULT NULL::text)` | `uuid` | Reserva una práctica validando todas las reglas. Alumno/IA: solo para sí mismo, con todas las reglas. Staff: sin ventana ni límite ni disponibilidad. No consume crédito. Devuelve el id de la práctica. |
| `cancel_lesson(p_lesson_id uuid, p_reason text DEFAULT NULL::text)` | `boolean` | Cancela una práctica programada y futura (alumno: la suya; staff: cualquiera). Devuelve si consume crédito. |
| `close_lesson(p_lesson_id uuid, p_status lesson_status, p_late_minutes integer DEFAULT NULL::integer)` | `boolean` | Cierra una práctica ya empezada como completed o no_show (profesor: las suyas hasta 48 h tras starts_at, PRO-004; secretaría: todas, sin plazo). Devuelve si consume crédito. |
| `create_waitlist_offer_recipient(p_offer_id uuid, p_entry_id uuid)` | `text` | Staff/backend: avisa a una entrada de lista de espera de una oferta abierta. Devuelve el token EN CLARO una sola vez; en BD solo su hash. |
| `expire_waitlist_offers()` | `integer` | Para el cron (service_role): caduca ofertas vencidas y devuelve a la cola a quienes no respondieron. Devuelve cuántas ofertas caducó. |
| `get_available_slots(p_from timestamp with time zone, p_to timestamp with time zone, p_student_id uuid DEFAULT NULL::uuid, p_instructor_id uuid DEFAULT NULL::uuid)` | `TABLE(instructor_id uuid, starts_at timestamp with time zone, ends_at timestamp with time zone)` | Huecos reservables en [from,to] (máx. 31 días). Alumno: solo los suyos (permiso, ventana de reserva). Staff: todos; p_student_id opcional filtra por permiso. Profesor: no permitido. |
| `update_my_contact(p_phone text DEFAULT NULL::text, p_email text DEFAULT NULL::text, p_address text DEFAULT NULL::text, p_city text DEFAULT NULL::text, p_postal_code text DEFAULT NULL::text)` | `void` | El alumno actualiza su teléfono, email y dirección (solo los parámetros no nulos). |
| `update_my_instructor_profile(p_phone text DEFAULT NULL::text, p_color text DEFAULT NULL::text)` | `void` | El profesor actualiza su teléfono y color de calendario. |

## Políticas RLS

| Tabla | Política | Operación | Quién |
|---|---|---|---|
| `audit_log` | `audit_log_select` | SELECT | `app.is_staff()` |
| `charges` | `charges_insert` | INSERT | `app.is_staff()` |
| `charges` | `charges_select` | SELECT | `(app.is_staff() OR ((student_id = app.my_student_id()) AND (deleted_at IS NULL)))` |
| `charges` | `charges_update` | UPDATE | `app.is_staff()` |
| `documents` | `documents_insert` | INSERT | `(app.is_staff() OR ((student_id = app.my_student_id()) AND (status = 'uploaded'::document_status)))` |
| `documents` | `documents_select` | SELECT | `(app.is_staff() OR ((student_id = app.my_student_id()) AND (deleted_at IS NULL)))` |
| `documents` | `documents_update` | UPDATE | `(app.is_staff() OR ((student_id = app.my_student_id()) AND (status = ANY (ARRAY['missing'::document_status, 'rejected'::document_status]))))` |
| `exams` | `exams_insert` | INSERT | `app.is_staff()` |
| `exams` | `exams_select` | SELECT | `(app.is_staff() OR (app.is_profesor() AND (deleted_at IS NULL) AND app.instructor_has_student(student_id)))` |
| `exams` | `exams_update` | UPDATE | `app.is_staff()` |
| `instructor_availability` | `availability_insert` | INSERT | `(app.is_staff() OR (instructor_id = app.my_instructor_id()))` |
| `instructor_availability` | `availability_select` | SELECT | `(app.is_staff() OR (instructor_id = app.my_instructor_id()))` |
| `instructor_availability` | `availability_update` | UPDATE | `(app.is_staff() OR (instructor_id = app.my_instructor_id()))` |
| `instructors` | `instructors_insert` | INSERT | `app.is_staff()` |
| `instructors` | `instructors_select` | SELECT | `(app.is_staff() OR ((profile_id = auth.uid()) AND (deleted_at IS NULL) AND app.is_profesor()))` |
| `instructors` | `instructors_update` | UPDATE | `app.is_staff()` |
| `leads` | `leads_insert` | INSERT | `app.is_staff()` |
| `leads` | `leads_select` | SELECT | `app.is_staff()` |
| `leads` | `leads_update` | UPDATE | `app.is_staff()` |
| `lesson_evaluation_items` | `evaluation_items_insert` | INSERT | `app.evaluation_is_by_me(evaluation_id)` |
| `lesson_evaluation_items` | `evaluation_items_select` | SELECT | `(app.is_staff() OR app.evaluation_is_mine(evaluation_id))` |
| `lesson_evaluation_items` | `evaluation_items_update` | UPDATE | `app.evaluation_is_editable_by_me(evaluation_id)` |
| `lesson_evaluations` | `evaluations_insert` | INSERT | `((instructor_id = app.my_instructor_id()) AND (EXISTS ( SELECT 1
   FROM lessons l
  WHERE ((l.id = lesson_evaluations.lesson_id) AND ((l.ends_at + '48:00:00'::interval) > now())))))` |
| `lesson_evaluations` | `evaluations_select` | SELECT | `(app.is_staff() OR ((instructor_id = app.my_instructor_id()) AND (deleted_at IS NULL)))` |
| `lesson_evaluations` | `evaluations_update` | UPDATE | `((instructor_id = app.my_instructor_id()) AND (EXISTS ( SELECT 1
   FROM lessons l
  WHERE ((l.id = lesson_evaluations.lesson_id) AND ((l.ends_at + '48:00:00'::interval) > now())))))` |
| `lesson_packs` | `packs_insert` | INSERT | `app.is_staff()` |
| `lesson_packs` | `packs_select` | SELECT | `(app.is_staff() OR ((deleted_at IS NULL) AND ((student_id = app.my_student_id()) OR (app.is_profesor() AND app.instructor_has_student(student_id)))))` |
| `lesson_packs` | `packs_update` | UPDATE | `app.is_staff()` |
| `lessons` | `lessons_insert` | INSERT | `app.is_staff()` |
| `lessons` | `lessons_select` | SELECT | `(app.is_staff() OR ((deleted_at IS NULL) AND ((instructor_id = app.my_instructor_id()) OR (student_id = app.my_student_id()))))` |
| `lessons` | `lessons_update` | UPDATE | `app.is_staff()` |
| `message_templates` | `message_templates_insert` | INSERT | `app.is_staff()` |
| `message_templates` | `message_templates_select` | SELECT | `app.is_staff()` |
| `message_templates` | `message_templates_update` | UPDATE | `app.is_staff()` |
| `messages` | `messages_insert` | INSERT | `(app.is_staff() OR (app.is_profesor() AND (channel = 'internal'::channel) AND (direction = 'outbound'::message_direction) AND (sent_by_profile_id = auth.uid()) AND (recipient_profile_id IS NOT NULL) AND (status = 'queued'::message_status) AND (provider_message_id IS NULL) AND (sent_at IS NULL) AND (related_entity IS NULL) AND (template_id IS NULL) AND (trigger = 'manual'::message_trigger)))` |
| `messages` | `messages_select` | SELECT | `(app.is_staff() OR ((deleted_at IS NULL) AND ((recipient_student_id = app.my_student_id()) OR (app.is_profesor() AND (channel = 'internal'::channel) AND ((recipient_profile_id = auth.uid()) OR (sent_by_profile_id = auth.uid()))))))` |
| `messages` | `messages_update` | UPDATE | `app.is_staff()` |
| `payments` | `payments_insert` | INSERT | `app.is_staff()` |
| `payments` | `payments_select` | SELECT | `(app.is_staff() OR ((student_id = app.my_student_id()) AND (deleted_at IS NULL)))` |
| `payments` | `payments_update` | UPDATE | `app.is_staff()` |
| `price_items` | `price_items_insert` | INSERT | `app.is_staff()` |
| `price_items` | `price_items_select` | SELECT | `(app.is_staff() OR (app.is_alumno() AND is_active AND (deleted_at IS NULL)))` |
| `price_items` | `price_items_update` | UPDATE | `app.is_staff()` |
| `profiles` | `profiles_insert` | INSERT | `(app.is_staff() AND (role = ANY (ARRAY['alumno'::user_role, 'profesor'::user_role])))` |
| `profiles` | `profiles_select` | SELECT | `(app.is_staff() OR (id = auth.uid()))` |
| `profiles` | `profiles_update` | UPDATE | `((id = auth.uid()) OR (app.is_staff() AND (role <> 'secretaria'::user_role)))` |
| `school_profile` | `school_profile_insert` | INSERT | `app.is_staff()` |
| `school_profile` | `school_profile_select` | SELECT | `app.is_staff()` |
| `school_profile` | `school_profile_update` | UPDATE | `app.is_staff()` |
| `school_settings` | `school_settings_select` | SELECT | `app.is_staff()` |
| `school_settings` | `school_settings_update` | UPDATE | `app.is_staff()` |
| `secretaries` | `secretaries_select` | SELECT | `app.is_staff()` |
| `secretaries` | `secretaries_update` | UPDATE | `((profile_id = auth.uid()) AND app.is_staff())` |
| `students` | `students_all_insert` | INSERT | `app.is_staff()` |
| `students` | `students_all_select` | SELECT | `app.is_staff()` |
| `students` | `students_all_update` | UPDATE | `app.is_staff()` |
| `theory_access` | `theory_access_insert` | INSERT | `app.is_staff()` |
| `theory_access` | `theory_access_select` | SELECT | `(app.is_staff() OR ((deleted_at IS NULL) AND ((student_id = app.my_student_id()) OR (app.is_profesor() AND app.instructor_has_student(student_id)))))` |
| `theory_access` | `theory_access_update` | UPDATE | `app.is_staff()` |
| `theory_results` | `theory_results_insert` | INSERT | `app.is_staff()` |
| `theory_results` | `theory_results_select` | SELECT | `(app.is_staff() OR ((deleted_at IS NULL) AND ((student_id = app.my_student_id()) OR (app.is_profesor() AND app.instructor_has_student(student_id)))))` |
| `theory_results` | `theory_results_update` | UPDATE | `app.is_staff()` |
| `vehicle_incidents` | `vehicle_incidents_insert` | INSERT | `(app.is_staff() OR (app.is_profesor() AND (reported_by_profile_id = auth.uid())))` |
| `vehicle_incidents` | `vehicle_incidents_select` | SELECT | `(app.is_staff() OR (app.is_profesor() AND (reported_by_profile_id = auth.uid()) AND (deleted_at IS NULL)))` |
| `vehicle_incidents` | `vehicle_incidents_update` | UPDATE | `app.is_staff()` |
| `vehicles` | `vehicles_insert` | INSERT | `app.is_staff()` |
| `vehicles` | `vehicles_select` | SELECT | `(app.is_staff() OR (app.is_profesor() AND (deleted_at IS NULL)))` |
| `vehicles` | `vehicles_update` | UPDATE | `app.is_staff()` |
| `waitlist_entries` | `waitlist_entries_insert` | INSERT | `(app.is_staff() OR ((student_id = app.my_student_id()) AND (status = 'waiting'::waitlist_status) AND (resulting_lesson_id IS NULL)))` |
| `waitlist_entries` | `waitlist_entries_select` | SELECT | `(app.is_staff() OR ((student_id = app.my_student_id()) AND (deleted_at IS NULL)))` |
| `waitlist_entries` | `waitlist_entries_update` | UPDATE | `(app.is_staff() OR (student_id = app.my_student_id()))` |
| `waitlist_offer_recipients` | `waitlist_recipients_select` | SELECT | `app.is_staff()` |
| `waitlist_offers` | `waitlist_offers_insert` | INSERT | `app.is_staff()` |
| `waitlist_offers` | `waitlist_offers_select` | SELECT | `app.is_staff()` |
| `waitlist_offers` | `waitlist_offers_update` | UPDATE | `app.is_staff()` |
