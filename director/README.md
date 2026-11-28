# director/ — ROLE-DIR (`ENUM-ROLE = director`)

Leer antes `CLAUDE.md` y `core/*`. Este archivo NO define datos: solo funcionalidades que referencian IDs de `core/`.

## Perfil del usuario
Dueño o gerente de la autoescuela. Es quien paga Clutch. Quiere visión global y control, no operar el día a día (aunque puede). Usa escritorio y móvil. Ámbito: toda la autoescuela (`all`), todas las entidades. Permisos: `core/permissions.md` columna DIR.

Regla: el director tiene TODAS las funcionalidades de secretaría (`SEC-001`…`SEC-013`) con permisos completos, más las propias de este archivo. No duplicar implementación: mismas pantallas, con permisos ampliados.

## Navegación (secciones)
1. Resumen (dashboard) — DIR-001
2. Todas las secciones de secretaría — DIR-002
3. Finanzas — DIR-003
4. Equipo y rendimiento — DIR-004
5. Usuarios y roles — DIR-005
6. Configuración — DIR-006
7. Auditoría — DIR-007
8. Informes avanzados (P2) — DIR-008

---

## DIR-001 · Resumen global
- priority: P1
- module: MOD-REP
- entities: vistas sobre ENT-LES, ENT-CHG, ENT-PAY, ENT-STU, ENT-WAI, ENT-DOC
- KPIs del periodo (semana/mes, comparado con el anterior): ingresos cobrados, deuda total y vencida, prácticas realizadas, % no presentados, % ocupación de profesores (prácticas / disponibilidad), alumnos activos, nuevas matrículas, huecos recuperados por lista de espera.
- Alertas críticas: deuda vencida alta, vehículos con ITV/seguro vencidos, profesores con muchos no presentados, documentos caducados.

## DIR-002 · Operación completa
- priority: P1
- module: todos
- Acceso a todas las funcionalidades SEC-* con permisos DIR (incl. editar/anular pagos de días anteriores, borrar registros, ver `internal_notes`).

## DIR-003 · Finanzas
- priority: P1
- module: MOD-PAY, MOD-REP
- entities: ENT-CHG CRUD, ENT-PAY CRUD, ENT-PCK CRUD, ENT-PRC R
- Ingresos por periodo, por método de pago (`ENUM-PAYMENT_METHOD`), por concepto (`ENUM-CHARGE_CONCEPT`).
- Deuda total, antigüedad de la deuda (0–30, 31–60, >60 días), top deudores.
- Bonos vendidos y créditos pendientes de consumir (pasivo).
- Correcciones y anulaciones de pagos (siempre con motivo → `ENT-AUD`).
- Exportar CSV para la gestoría.

## DIR-004 · Equipo y rendimiento
- priority: P1
- module: MOD-STF, MOD-EVA, MOD-REP
- entities: ENT-INS CRUD, ENT-LES R, ENT-EVA R, ENT-AVA R
- Por profesor y periodo: prácticas realizadas, horas, no presentados de sus alumnos, ocupación, evaluaciones emitidas (y pendientes), alumnos propuestos para examen.
- Gestión de profesores: alta, baja, horario, permisos de carnet que imparte.

## DIR-005 · Usuarios y roles
- priority: P1
- module: MOD-CFG
- entities: ENT-USR CRUD
- Crear/invitar usuarios de cualquier rol (`ENUM-ROLE`), cambiar rol, desactivar (`is_active`).
- Único rol que puede asignar `director` o `secretaria`.
- Todo cambio → `ENT-AUD`.

## DIR-006 · Configuración de la autoescuela
- priority: P1
- module: MOD-CFG, MOD-COM
- entities: ENT-SCH RU, ENT-SET RU, ENT-PRC CRUD, ENT-TPL CRUD
- Datos de la autoescuela (nombre, CIF, dirección, logo).
- Reglas de negocio (`ENT-SET`): duración de práctica, plazo de cancelación, consumo de crédito en no presentado/cancelación tardía, ventana de reserva, máximo de reservas, autoreserva on/off, modo y caducidad de lista de espera, recordatorios, alertas, horario del centro.
- Plataforma de teoría externa: nombre y URL.
- Catálogo de precios (`ENT-PRC`): matrícula, prácticas sueltas, bonos, tasas.
- Plantillas de mensajes (`ENT-TPL`).
- Esta es la capa de personalización por autoescuela: NO requiere cambios de código ni de esquema.

## DIR-007 · Auditoría
- priority: P1
- module: MOD-CFG
- entities: ENT-AUD R
- Registro filtrable de quién hizo qué y cuándo (usuario, sistema o agente IA): pagos, cancelaciones, cambios de estado, cambios de rol y configuración. Muestra `before`/`after`.

## DIR-008 · Informes avanzados
- priority: P2
- module: MOD-REP
- Conversión de interesados (`ENT-LEA`), tasa de aprobados (`ENT-EXA`), tiempo medio hasta carnet, prácticas medias por alumno hasta examen, rentabilidad por profesor/vehículo, exportaciones programadas.
