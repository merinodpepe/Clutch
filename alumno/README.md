# alumno/ — ROLE-ALU (`ENUM-ROLE = alumno`)

Leer antes `CLAUDE.md` y `core/*`. Este archivo NO define datos: solo funcionalidades que referencian IDs de `core/`.

## Perfil del usuario
Alumno de la autoescuela, mayoritariamente joven. Usa el MÓVIL y WhatsApp. Requisitos de UX: mobile-first, muy simple, lenguaje claro, acciones en 1–2 toques, nada de jerga administrativa. Muchas interacciones llegarán por WhatsApp (recordatorios, enlaces seguros, agente IA) sin entrar al portal. Ámbito de datos: solo lo propio (`own`). Permisos: `core/permissions.md` columna ALU.

Decisión de producto: el alumno NO tiene sección de exámenes oficiales (fecha, lugar, resultado). No implementar.

## Navegación (secciones)
1. Inicio — ALU-001
2. Reservar — ALU-002, ALU-003
3. Mis clases y progreso — ALU-004
4. Teoría — ALU-005
5. Pagos — ALU-006
6. Documentos — ALU-007
7. Perfil — ALU-009
(ALU-008 asistente IA vive en WhatsApp, no es una sección.)

---

## ALU-001 · Inicio
- priority: P1
- module: MOD-AGE, MOD-PAY, MOD-DOC, MOD-THE
- entities: ENT-LES R own, ENT-PCK R own, ENT-CHG R own, ENT-DOC R own, ENT-WAI R own, ENT-THA R own
- Próxima práctica (fecha, hora, profesor, punto de recogida) con botón cancelar (ALU-002).
- Clases restantes del bono activo (`v_pack_usage`).
- Importe pendiente (`v_student_balance`) si > 0, con enlace a Pagos.
- Avisos: documentos `missing`/`rejected`, oferta de lista de espera activa, nueva evaluación.
- Acceso directo a la plataforma de teoría.

## ALU-002 · Reservar y cancelar prácticas
- priority: P1
- module: MOD-AGE
- entities: ENT-LES C/U own (solo vía funciones `book_lesson` / `cancel_lesson`), ENT-AVA R (vía función de huecos), ENT-SET R pub
- Visible solo si `student_self_booking_enabled = true`.
- Muestra SOLO huecos reales calculados por backend: disponibilidad de profesores habilitados para su `license_type` (prioridad a `assigned_instructor_id`), vehículo libre, dentro de `booking_window_days`, sin solapamientos.
- Límite `max_active_bookings_per_student`.
- Reservar NO consume crédito (`core/conventions.md`). `booking_source = alumno_portal`.
- Cancelar: si quedan ≥ `cancellation_notice_hours` → `cancelled_by_student` sin coste; si menos → advertir claramente que puede consumir crédito según configuración antes de confirmar.
- Cada reserva/cancelación genera confirmación (in_app + WhatsApp si `whatsapp_opt_in`) y libera el hueco para la lista de espera.

## ALU-003 · Lista de espera
- priority: P1 (funcionalidad diferencial)
- module: MOD-WAI
- entities: ENT-WAI C/R/U own, ENT-WOR R/U own (vía token)
- Apuntarse cuando no hay huecos que le encajen: preferencias de días (`preferred_weekdays`), franjas (`preferred_time_ranges`), profesor preferido, rango de fechas.
- Ver su estado (`ENUM-WAITLIST_STATUS`) y salir de la lista.
- Recibe oferta por WhatsApp con enlace seguro de un solo uso → página que muestra el hueco concreto y botón "Lo quiero". Página accesible sin login completo, validada por token, con caducidad (`waitlist_offer_expiry_minutes`).
- Resultado inmediato: reservado (`accepted`) o "otro alumno lo cogió antes" (`too_late`) y sigue en lista.

## ALU-004 · Mis clases y progreso
- priority: P1
- module: MOD-AGE, MOD-EVA
- entities: ENT-LES R own, ENT-EVA R own (sin `internal_notes`), ENT-EVI R own
- Historial de prácticas con estado y próximas reservas.
- Por práctica realizada: nota global, habilidades evaluadas y `comment_for_student`.
- Resumen de progreso: habilidades dominadas (media ≥4) y a mejorar (media ≤2) a partir de `v_student_progress`. Indicador visual simple (barra por habilidad).

## ALU-005 · Teoría (plataforma externa)
- priority: P1
- module: MOD-THE
- entities: ENT-THA R own, ENT-THR R own
- Botón destacado de acceso a la plataforma de tests de la autoescuela (`access_url` o `theory_platform_url`), mostrando su usuario (`external_user_ref`) si existe. Nunca contraseñas.
- Historial de resultados registrados (`ENT-THR`): fecha, aciertos/total, aprobado.
- Si `status = pending` → mensaje "Tu acceso a teoría aún no está activo, la autoescuela lo activará".
- Clutch no aloja tests propios en esta versión.

## ALU-006 · Pagos
- priority: P1
- module: MOD-PAY
- entities: ENT-CHG R own, ENT-PAY R own, ENT-PCK R own
- Saldo pendiente total, cargos con estado (`v_charge_status`) y vencimiento.
- Historial de pagos y descarga de recibos.
- Bonos comprados y créditos restantes.
- Pago online: P2 (cuando se integre pasarela; `method = online`).

## ALU-007 · Documentos
- priority: P1
- module: MOD-DOC
- entities: ENT-DOC C/R/U own (solo si `missing` o `rejected`)
- Lista de documentos con estado (`ENUM-DOCUMENT_STATUS`) y motivo si `rejected`.
- Subir foto/PDF desde el móvil (cámara o archivo). Pasa a `uploaded` → revisión por secretaría.

## ALU-008 · Asistente IA por WhatsApp
- priority: P1 en la fase WhatsApp/IA (no bloquea el resto del MVP)
- module: MOD-COM (+ MOD-AGE, MOD-PAY, MOD-WAI vía funciones)
- entities: ENT-MSG C/R own; resto solo a través de funciones de backend con permisos ROLE-ALU own
- Intenciones soportadas: "¿cuándo es mi próxima clase?", "quiero cambiar/cancelar la práctica del X", "¿cuánto debo?", "¿cuántas clases me quedan?", "apúntame a la lista de espera", "¿qué documentos me faltan?".
- Reglas: identifica al alumno por teléfono verificado; toda acción con efecto (reservar, cancelar) pide confirmación explícita y se ejecuta vía `book_lesson`/`cancel_lesson` con las mismas validaciones; registra `actor_kind = ai_agent` en `ENT-AUD`.
- Escala a secretaría (bandeja SEC-008) si no entiende, si hay queja o si la petición no está soportada.

## ALU-009 · Perfil y notificaciones
- priority: P1
- module: MOD-CRM, MOD-COM
- entities: ENT-STU R/U own (teléfono, email, dirección), ENT-USR R/U own
- Editar datos de contacto; activar/desactivar WhatsApp (`whatsapp_opt_in`).
- Cambiar contraseña (flujo Supabase Auth).
