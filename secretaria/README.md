# secretaria/ — ROLE-SEC (`ENUM-ROLE = secretaria`)

Leer antes `CLAUDE.md` y `core/*`. Este archivo NO define datos: solo funcionalidades que referencian IDs de `core/`.

## Perfil del usuario
Personal administrativo de la autoescuela. Usa escritorio principalmente (también tablet/móvil). Centro de control de la operación diaria. Objetivo de UX: reducir trabajo manual (perseguir pagos, recordar clases, gestionar huecos, revisar papeles). Permisos: ver `core/permissions.md` columna SEC.

## Navegación (secciones)
1. Inicio (panel del día) — SEC-001
2. Alumnos — SEC-002, SEC-003
3. Agenda — SEC-006
4. Lista de espera — SEC-007
5. Pagos — SEC-005
6. Documentación — SEC-004
7. Teoría — SEC-010
8. Profesores y vehículos — SEC-009
9. Mensajes — SEC-008
10. Interesados (P2) — SEC-012
11. Exámenes (P2) — SEC-011
12. Informes (P2) — SEC-013

---

## SEC-001 · Panel del día
- priority: P1
- module: MOD-REP (vistas operativas), MOD-AGE, MOD-PAY, MOD-DOC, MOD-WAI
- entities: ENT-LES R, ENT-CHG R, ENT-PAY R, ENT-DOC R, ENT-WAI R, ENT-WOF R, ENT-VEH R, ENT-MSG R
- Contenido:
  - Prácticas de hoy por profesor (hora, alumno, vehículo, estado `ENUM-LESSON_STATUS`).
  - Prácticas de hoy aún `scheduled` con hora pasada (pendientes de cierre por el profesor).
  - No presentados de hoy/ayer (`no_show`).
  - Cargos `overdue` (vista `v_charge_status`) y total adeudado.
  - Documentos `uploaded` pendientes de revisar; `missing`/`expired` por alumno.
  - Huecos liberados hoy (cancelaciones) con botón "Ofrecer a lista de espera" → SEC-007.
  - Alertas de vehículo (ITV/seguro/mantenimiento dentro de `vehicle_alert_days`).
  - Propuestas "listo para examen" de profesores (`ENT-EVA.ready_for_exam_proposed`).
  - Mensajes fallidos (`ENUM-MESSAGE_STATUS = failed`).
- Cada tarjeta enlaza a la acción correspondiente.

## SEC-002 · Gestión de alumnos (listado y ficha)
- priority: P1
- module: MOD-CRM
- entities: ENT-STU CRUD, ENT-INS R, ENT-PCK R, ENT-DOC R, ENT-LES R, ENT-EVA R, ENT-THA R
- Listado con búsqueda (nombre, DNI, teléfono) y filtros: `status`, `license_type`, profesor asignado, con deuda, con documentos pendientes.
- Ficha del alumno con pestañas: Datos · Prácticas (historial + próximas) · Progreso (evaluaciones) · Pagos (cargos, pagos, bonos, saldo `v_student_balance`) · Documentos · Teoría · Mensajes.
- Editar datos y `status` (`ENUM-STUDENT_STATUS`). Cambio de estado → `ENT-AUD`.
- Asignar profesor por defecto (`assigned_instructor_id`).
- Notas internas (`notes`, nunca visibles al alumno).

## SEC-003 · Alta y matrícula de alumno
- priority: P1
- module: MOD-CRM, MOD-PAY, MOD-DOC, MOD-THE, MOD-COM
- entities: ENT-STU C, ENT-USR C (rol alumno), ENT-CHG C, ENT-PCK C, ENT-DOC C, ENT-THA C, ENT-MSG C
- Flujo:
  1. Datos personales + `license_type` + `transmission_preference` + `whatsapp_opt_in`.
  2. Seleccionar productos de `ENT-PRC` (matrícula, bono…) → genera `ENT-CHG` y, si es bono, `ENT-PCK`.
  3. Al guardar → evento `student.created` (ver `core/modules.md`): docs obligatorios `missing`, `ENT-THA pending`.
  4. Opcional: invitar al portal (crea `ENT-USR` rol `alumno`, envía `welcome`).
- Si viene de un interesado (`ENT-LEA`), precargar datos y marcar `converted`.
- Validación: no duplicar alumno con mismo `national_id` en la escuela.

## SEC-004 · Documentación
- priority: P1
- module: MOD-DOC
- entities: ENT-DOC CRUD, ENT-STU R, ENT-MSG C
- Vista global: tabla alumnos × `ENUM-DOCUMENT_TYPE` con estado `ENUM-DOCUMENT_STATUS`.
- Subir documento en nombre del alumno.
- Revisar documentos `uploaded`: aprobar (`approved`, opcional `expires_at`) o rechazar (`rejected` + `rejection_reason`, aviso al alumno).
- Alertas: `missing` y caducidad próxima (`document_expiry_alert_days`).
- Botón "Recordar documentos pendientes" → mensaje `document_missing`.

## SEC-005 · Pagos, cargos y bonos
- priority: P1
- module: MOD-PAY
- entities: ENT-CHG CRUD, ENT-PAY CR(UD mismo día), ENT-PCK CRUD, ENT-PRC R, ENT-MSG C
- Registrar pago (`ENUM-PAYMENT_METHOD`), asociado a un cargo o a cuenta. Genera `receipt_number`.
- Emitir/descargar recibo (PDF).
- Crear cargo manual o desde `ENT-PRC`; vender bono (crea `ENT-CHG` + `ENT-PCK`).
- Listado de deudores (`v_student_balance > 0`), filtro `overdue`.
- Recordatorio de pago individual o masivo → `payment_reminder`.
- Ver créditos restantes por bono (`v_pack_usage`).
- Correcciones posteriores al día de registro: solo director (`core/permissions.md`).

## SEC-006 · Agenda general
- priority: P1
- module: MOD-AGE
- entities: ENT-LES CRUD, ENT-AVA CRUD, ENT-INS R, ENT-VEH R, ENT-STU R, ENT-PCK R
- Calendario día/semana; columnas por profesor; color `instructors.color`.
- Mostrar disponibilidad (`ENT-AVA`) y huecos libres.
- Crear práctica (alumno, profesor, vehículo, hora, `pickup_location`, bono). `booking_source = secretaria`.
- Mover / cancelar (`cancelled_by_school` o `cancelled_by_student` + motivo). Cancelación → aviso al alumno y propuesta de oferta a lista de espera.
- Cerrar práctica en nombre del profesor si no lo hizo (`completed` / `no_show`).
- Validaciones de backend: solapamientos, profesor habilitado para `license_type`, vehículo `available`, dentro de `business_hours`.
- Filtros por profesor, vehículo, alumno.

## SEC-007 · Lista de espera
- priority: P1 (funcionalidad diferencial del MVP)
- module: MOD-WAI, MOD-COM
- entities: ENT-WAI CRUD, ENT-WOF CRUD, ENT-WOR R, ENT-LES R, ENT-MSG C
- Ver alumnos en espera (`waiting`) con sus preferencias; añadir/quitar alumnos.
- Crear oferta desde un hueco libre (`ENT-WOF`): el sistema filtra entradas compatibles (profesor preferido, día, franja, fechas, `license_type`, sin solapamientos) y muestra la lista de candidatos.
- Secretaría confirma → evento `waitlist.offer_created`: se envía `waitlist_offer` con enlace seguro (token) según `waitlist_assignment_mode`.
- Seguimiento en tiempo real: notificados, aceptado, `too_late`, caducada (`waitlist_offer_expiry_minutes`).
- Al aceptar un alumno → se crea la práctica (`booking_source = waitlist`), el resto recibe aviso `too_late`.
- Cancelar oferta manualmente.

## SEC-008 · Comunicación y recordatorios
- priority: P1
- module: MOD-COM
- entities: ENT-MSG CR, ENT-TPL R/U(body), ENT-STU R
- Recordatorios automáticos (si `reminders_enabled`): práctica (`lesson_reminder_hours_before`), pago vencido (`payment_reminder_days_after_due`), documentos.
- Envío manual a un alumno o a un grupo filtrado, usando plantilla o texto libre (WhatsApp solo si `whatsapp_opt_in`).
- Historial de mensajes por alumno con estado de entrega.
- Bandeja de entrada de mensajes `inbound` y respuestas del agente IA (fase WhatsApp/IA) con posibilidad de intervenir.

## SEC-009 · Profesores y vehículos
- priority: P1
- module: MOD-STF, MOD-AGE
- entities: ENT-INS CRU, ENT-VEH CRU, ENT-VIN CRU (P2), ENT-AVA CRUD
- Ficha de profesor: datos, `license_types`, vehículo por defecto, horario semanal (`ENT-AVA recurring`), bloqueos.
- Ficha de vehículo: matrícula, tipo, transmisión, `status`, vencimientos ITV/seguro/mantenimiento, km.
- Alertas de vencimiento (`vehicle_alert_days`).
- Incidencias reportadas por profesores (P2): ver y marcar resueltas.
- Crear usuarios de profesor (`ENT-USR` rol `profesor`). Desactivar → solo director puede borrar.

## SEC-010 · Teoría (plataforma externa)
- priority: P1
- module: MOD-THE
- entities: ENT-THA CRU, ENT-THR CRU, ENT-STU R
- Supuesto: la autoescuela ya tiene plataforma de tests (nombre/URL en `ENT-SET`).
- Por alumno: estado de acceso (`ENUM-THEORY_ACCESS_STATUS`), `external_user_ref`, enlace de acceso. Nunca contraseñas.
- Registrar resultados de tests manualmente o importar CSV (`ENUM-THEORY_SOURCE`).
- Vista global: alumnos sin acceso activo, alumnos con mejores/peores resultados recientes.
- Si en el futuro la plataforma ofrece API → `source = api` (no asumir que existe).

## SEC-011 · Exámenes oficiales
- priority: P2
- module: MOD-EXA
- entities: ENT-EXA CRUD, ENT-STU R/U(status)
- Registrar convocatorias (teórico/práctico), asignar alumnos, registrar resultado `ENUM-EXAM_RESULT`.
- `passed` práctico → proponer `students.status = licensed`.
- Solo interno: el alumno NO ve esta sección (decisión de producto).

## SEC-012 · Interesados (CRM comercial)
- priority: P2
- module: MOD-CRM
- entities: ENT-LEA CRUD, ENT-MSG C
- Registrar consultas (`ENUM-LEAD_SOURCE`), estado `ENUM-LEAD_STATUS`, próximo seguimiento.
- Convertir en alumno → SEC-003 precargado.

## SEC-013 · Informes operativos
- priority: P2
- module: MOD-REP
- entities: vistas (lectura)
- Prácticas por profesor y periodo, no presentados, documentos pendientes, deudores. Sin ingresos agregados (eso es del director).
