# core/enums.md — Valores enumerados (fuente única de verdad)

Usar EXACTAMENTE estos valores en BD, backend, frontend y agente IA. Etiqueta ES = texto en UI.

## ENUM-ROLE
> **Director: DIFERIDO** (decisión de Pepe, 2026-11-28). En la BD v1 el tipo solo tiene `secretaria`, `profesor`, `alumno`; se añadirá `director` más adelante (`ROLE-DIR` y `DIR-*` se conservan en los docs, sin implementar). Mientras tanto la secretaría ejerce la gestión.

| valor | ES |
|---|---|
| director | Director |
| secretaria | Secretaría |
| profesor | Profesor |
| alumno | Alumno |

## ENUM-LICENSE_TYPE
`AM`, `A1`, `A2`, `A`, `B`, `BE`, `C1`, `C`, `CE`, `D1`, `D`, `DE` (MVP centrado en `B`).

## ENUM-TRANSMISSION
`manual` (Manual), `automatic` (Automático).

## ENUM-STUDENT_STATUS
| valor | ES |
|---|---|
| active | Activo |
| paused | En pausa |
| ready_for_exam | Listo para examen |
| licensed | Aprobado / con carnet |
| dropped | Baja |

## ENUM-LEAD_SOURCE
`walk_in`, `phone`, `whatsapp`, `web_form`, `instagram`, `referral`, `other`.

## ENUM-LEAD_STATUS
`new` (Nuevo), `contacted` (Contactado), `interested` (Interesado), `converted` (Matriculado), `lost` (Perdido).

## ENUM-VEHICLE_TYPE
`car`, `motorcycle`, `truck`, `bus`, `other`.

## ENUM-VEHICLE_STATUS
`available` (Disponible), `in_maintenance` (En taller), `inactive` (Inactivo).

## ENUM-INCIDENT_KIND
`breakdown`, `damage`, `fuel`, `cleaning`, `other`.

## ENUM-AVAILABILITY_KIND
`recurring` (horario semanal), `extra` (hueco puntual adicional), `block` (no disponible: vacaciones, médico…).

## ENUM-LESSON_STATUS
| valor | ES | ¿consume crédito? |
|---|---|---|
| scheduled | Programada | no |
| completed | Realizada | sí |
| no_show | No presentado | según `no_show_consumes_credit` |
| cancelled_by_student | Cancelada por alumno | según plazo y `late_cancellation_consumes_credit` |
| cancelled_by_school | Cancelada por autoescuela | no |

## ENUM-BOOKING_SOURCE
`secretaria`, `director` (diferido, no existe en la BD v1), `profesor`, `alumno_portal`, `waitlist`, `ai_agent`.

## ENUM-WAITLIST_STATUS
`waiting` (En espera), `offered` (Oferta enviada), `booked` (Reservado), `cancelled` (Cancelado), `expired` (Caducado).

## ENUM-WAITLIST_ASSIGNMENT
`first_come` (el primero que acepta), `priority_order` (se ofrece en orden de antigüedad, uno a uno).

## ENUM-WAITLIST_OFFER_STATUS
`open`, `filled`, `expired`, `cancelled`.

## ENUM-WAITLIST_RECIPIENT_STATUS
`notified`, `accepted`, `too_late` (otro lo cogió antes), `declined`, `expired`.

## ENUM-SKILL
Habilidades evaluables en práctica:
`vehicle_control`, `starting_stopping`, `gear_changes`, `steering`, `mirrors_signals`, `roundabouts`, `intersections_priority`, `lane_changes_overtaking`, `merging`, `urban_driving`, `highway_driving`, `parking_parallel`, `parking_battery`, `reversing`, `hill_start`, `pedestrians_crossings`, `speed_adaptation`, `traffic_signs`, `safe_distance`, `anticipation`.

## ENUM-PRICE_KIND
`enrollment` (matrícula), `single_lesson` (práctica suelta), `pack` (bono), `exam_fee` (tasa/presentación), `theory_access` (acceso teoría), `other`.

## ENUM-CHARGE_CONCEPT
`enrollment`, `pack`, `single_lesson`, `exam_fee`, `theory_access`, `late_cancellation_fee`, `other`.

## ENUM-CHARGE_STATUS (solo calculado, vista `v_charge_status`)
`pending` (pendiente, no vencido), `partially_paid`, `paid`, `overdue` (vencido con importe pendiente).

## ENUM-PAYMENT_METHOD
`cash`, `card`, `bank_transfer`, `bizum`, `online`, `refund`.

## ENUM-DOCUMENT_TYPE
| valor | ES | obligatorio por defecto |
|---|---|---|
| id_document | DNI/NIE | sí |
| medical_certificate | Certificado médico (psicotécnico) | sí |
| dgt_fee_receipt | Justificante tasa DGT | sí |
| photo | Fotografía | sí |
| enrollment_contract | Contrato de matrícula firmado | sí |
| previous_license | Permiso previo | no |
| other | Otro | no |

## ENUM-DOCUMENT_STATUS
`missing` (Falta), `uploaded` (Subido, pendiente de revisar), `approved` (Validado), `rejected` (Rechazado), `expired` (Caducado).

## ENUM-THEORY_ACCESS_STATUS
`pending` (sin dar de alta), `active`, `suspended`.

## ENUM-THEORY_SOURCE
`manual` (introducido por staff), `import` (CSV/exportación de la plataforma externa), `api` (integración directa, si existe).

## ENUM-EXAM_TYPE (P2)
`theory`, `practical`.

## ENUM-EXAM_RESULT (P2)
`pending`, `passed`, `failed`, `not_presented`.

## ENUM-CHANNEL
`whatsapp`, `email`, `sms`, `in_app`, `internal` (mensaje interno entre staff).

## ENUM-MESSAGE_DIRECTION
`outbound`, `inbound`.

## ENUM-MESSAGE_TRIGGER
`manual`, `lesson_reminder`, `lesson_changed`, `lesson_cancelled`, `payment_reminder`, `document_missing`, `document_expiring`, `waitlist_offer`, `evaluation_published`, `ai_reply`, `welcome`.

## ENUM-MESSAGE_STATUS
`queued`, `sent`, `delivered`, `read`, `failed`.

## ENUM-ACTOR_KIND
`user`, `system`, `ai_agent`.

## ENUM-ENTITY_REF
Referencia genérica a entidad = el ID de `core/entities.md` sin prefijo `ENT-` en minúsculas: `sch`, `usr`, `set`, `prc`, `tpl`, `stu`, `lea`, `ins`, `veh`, `vin`, `ava`, `les`, `wai`, `wof`, `wor`, `eva`, `evi`, `pck`, `chg`, `pay`, `doc`, `tha`, `thr`, `exa`, `msg`, `sec`.
