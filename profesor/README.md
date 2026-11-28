# profesor/ — ROLE-PRO (`ENUM-ROLE = profesor`)

Leer antes `CLAUDE.md` y `core/*`. Este archivo NO define datos: solo funcionalidades que referencian IDs de `core/`.

## Perfil del usuario
Profesor de prácticas. Usa casi exclusivamente el MÓVIL, a menudo entre clases y con poco tiempo. Requisitos de UX: mobile-first, botones grandes, máximo 2 toques para cerrar y evaluar una práctica, funcionar con conexión irregular (reintentos). Ámbito de datos: solo sus prácticas y los alumnos relacionados (`rel`). Permisos: `core/permissions.md` columna PRO.

## Navegación (secciones)
1. Mi día — PRO-001
2. Agenda — PRO-002
3. Disponibilidad — PRO-003
4. Alumnos — PRO-006
5. Vehículo (P2) — PRO-008
6. Mis horas (P2) — PRO-009
7. Mensajes (P2) — PRO-010

---

## PRO-001 · Mi día
- priority: P1
- module: MOD-AGE
- entities: ENT-LES R own, ENT-STU R rel, ENT-VEH R, ENT-PCK R rel
- Lista cronológica de prácticas de hoy: hora, alumno (nombre + teléfono con botón llamar/WhatsApp), `pickup_location`, vehículo, nº de práctica del alumno, créditos restantes del bono (`v_pack_usage`).
- Indicador de la siguiente práctica y prácticas pendientes de cerrar.
- Acceso directo a PRO-004 (cerrar) y PRO-005 (evaluar) desde cada práctica.
- Resumen de lo último evaluado del alumno antes de empezar (puntos débiles: habilidades `ENUM-SKILL` con nota ≤2 en las últimas evaluaciones).

## PRO-002 · Agenda propia
- priority: P1
- module: MOD-AGE
- entities: ENT-LES R own, ENT-AVA R own
- Vista semana/día solo de sus prácticas y huecos libres.
- El profesor NO crea ni mueve prácticas de alumnos (lo hace secretaría o el alumno). Puede solicitar cambio → mensaje interno a secretaría (P2) o llamada.

## PRO-003 · Disponibilidad
- priority: P1
- module: MOD-AGE
- entities: ENT-AVA CRUD own
- Definir horario semanal recurrente (`kind = recurring`).
- Añadir huecos extra (`extra`) y bloqueos (`block`: vacaciones, médico, asuntos propios) con motivo.
- Validación: un `block` que choca con prácticas `scheduled` NO las cancela automáticamente; avisa y genera alerta a secretaría para reubicarlas.

## PRO-004 · Cerrar práctica (asistencia)
- priority: P1
- module: MOD-AGE
- entities: ENT-LES U own (`status`, `late_minutes`)
- Al terminar: marcar `completed` o `no_show`; opcional `late_minutes`.
- Disponible desde `starts_at` hasta 48 h después. Tras ese plazo solo secretaría/director.
- El backend calcula `consumes_credit` (regla en `core/conventions.md`) y emite `lesson.closed`.
- `no_show` → alerta en panel de secretaría (SEC-001).

## PRO-005 · Evaluar práctica
- priority: P1
- module: MOD-EVA
- entities: ENT-EVA C/U own, ENT-EVI C/U own
- Disponible tras cerrar como `completed`. Editable 48 h.
- Formulario rápido: checklist de habilidades `ENUM-SKILL` trabajadas (solo marcar las practicadas) con nota 1–5, `overall_score`, `comment_for_student` (visible al alumno), `internal_notes` (solo staff).
- Interruptor `ready_for_exam_proposed` → evento `evaluation.published` crea tarea para secretaría/director.
- Al publicar → aviso al alumno (`evaluation_published`).

## PRO-006 · Ficha del alumno (lectura)
- priority: P1
- module: MOD-CRM, MOD-EVA, MOD-THE
- entities: ENT-STU R rel, ENT-EVA R rel (incl. de otros profesores), ENT-EVI R rel, ENT-LES R rel, ENT-PCK R rel, ENT-THA R rel, ENT-THR R rel
- Solo alumnos con prácticas pasadas o futuras con este profesor.
- Datos de contacto, `license_type`, `transmission_preference`, nº de prácticas realizadas.
- Progreso: evolución por habilidad (`v_student_progress`), últimas evaluaciones y comentarios de todos los profesores.
- Estado de teoría (acceso y últimos resultados) para saber si el alumno avanza en el teórico.
- NO ve: pagos, deuda, documentos, notas internas de secretaría.

## PRO-007 · Propuesta "listo para examen"
- priority: P1 (forma parte de PRO-005)
- module: MOD-EVA
- entities: ENT-EVA U own
- Ver PRO-005. La decisión final (`students.status = ready_for_exam`) la toma secretaría/director.

## PRO-008 · Vehículo e incidencias
- priority: P2
- module: MOD-STF
- entities: ENT-VEH R, ENT-VIN C/R own
- Ver vehículo asignado hoy y sus vencimientos.
- Reportar incidencia (`ENUM-INCIDENT_KIND`), km, descripción, foto opcional.

## PRO-009 · Mis horas
- priority: P2
- module: MOD-REP
- entities: ENT-LES R own (vistas)
- Resumen por mes: prácticas `completed`, `no_show`, horas totales. Útil para nómina. Sin importes.

## PRO-010 · Mensajes internos
- priority: P2
- module: MOD-COM
- entities: ENT-MSG C/R own (`channel = internal`)
- Mensajes con secretaría/director (p. ej. solicitar cambio de práctica). No mensajería directa con alumnos desde la app en el MVP (usa su teléfono).
