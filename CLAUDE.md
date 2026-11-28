# CLAUDE.md — Clutch

Este repositorio contiene ÚNICAMENTE el proyecto **Clutch**. No mezclar código, docs ni decisiones de otros proyectos (p. ej. Tablio).

## Qué es Clutch
SaaS para autoescuelas en España. Plataforma web responsive tipo "campus virtual" con 4 roles sobre una única base de datos:
- `director` — dueño/gerente. Control total de la autoescuela. **Diferido: no está en la BD v1** (decisión de Pepe, 2026-11-28); sus permisos los ejerce `secretaria` hasta que se añada.
- `secretaria` — operación diaria: alumnos, pagos, agenda, documentación, avisos.
- `profesor` — sus prácticas, disponibilidad, evaluaciones.
- `alumno` — sus reservas, progreso, pagos, documentos, acceso a teoría.

Modelo de negocio: producto base reutilizable, personalizado por autoescuela mediante configuración (`ENT-SET`, `ENT-PRC`, `ENT-TPL`), NUNCA mediante cambios de esquema por cliente.

Aislamiento: una base de datos independiente por autoescuela, con el mismo esquema (migraciones del repo). No existe `school_id`.

## Plan maestro (4 fases)
1. Qué tiene cada tipo de usuario → carpetas `director/`, `secretaria/`, `profesor/`, `alumno/`.
2. Qué tiene cada módulo → `core/modules.md` (se ampliará).
3. Backend.
4. Frontend.

Fase actual: 1 (definición). No implementar código hasta que se apruebe la fase correspondiente.

## Lista de tareas OBLIGATORIA: `docs/plan/tareas.csv`
Es el plan completo del proyecto, de lo hecho hasta el lanzamiento (fases F0 a F10). Todo Claude que trabaje en el repo la mantiene al día:
- **Al empezar un lote:** leer el CSV y localizar los IDs de tarea que cubre el lote. Si el trabajo no encaja en ninguna tarea, añadir una fila nueva.
- **Al terminar un lote, en el MISMO commit o PR:** poner `hecho` a `TRUE` en cada tarea terminada, `fecha_hecho` (AAAA-MM-DD) y `hecho_en` (hash corto del commit o `PR #n`). Solo se marca si se cumple `criterio_hecho`.
- **Tarea a medias:** no se marca. Se puede añadir una tarea nueva con lo que falta.
- **Tareas nuevas:** siguiente número libre dentro de su fase (p. ej. `F4-16`), con todas las columnas. Los IDs no se reutilizan ni se renumeran.
- **Nunca borrar filas** ni cambiar el alcance de una tarea ajena sin preguntar a August. Si una tarea deja de tener sentido, se indica en `criterio_hecho` con "DESCARTADA: motivo" y se pregunta.
- **Formato:** CSV con comas, todos los campos entre comillas dobles, UTF-8, una fila por tarea. `hecho` solo admite `TRUE` o `FALSE`.
- La nota de entrega de cada lote menciona los IDs que se han marcado.

## Orden de lectura OBLIGATORIO
1. `core/conventions.md`
2. `core/entities.md`
3. `core/enums.md`
4. `core/modules.md`
5. `core/permissions.md`
6. La carpeta del rol sobre el que se trabaje.
7. `docs/plan/tareas.csv` (solo las filas de la fase en curso).

## Regla de oro: fuente única de verdad
- `core/` es la ÚNICA fuente de verdad para entidades, tablas, campos, enums, módulos y permisos.
- Las carpetas de rol NO definen tablas, campos ni estados. Solo referencian IDs (`ENT-*`, `MOD-*`, `ENUM-*`) y describen funcionalidades (`DIR-*`, `SEC-*`, `PRO-*`, `ALU-*`).
- Si una funcionalidad necesita un dato que no existe en `core/`, PRIMERO se añade a `core/` y después se referencia.
- Cambios de nombre/estructura: se modifican en `core/` y en el MISMO cambio se actualizan todas las referencias (buscar el ID en todo el repo). Los IDs son estables; nunca se reutiliza un ID eliminado.

## Stack
En revisión: ninguna herramienta está cerrada. Lovable queda fuera. Propuesta actual: Next.js + React + TypeScript + Tailwind · Supabase (Postgres, Auth, Storage, RLS) · Vercel · Claude Code (desarrollo principal) · WhatsApp Business Platform · Claude API (agente IA) · n8n (automatizaciones programadas) · GitHub · Stripe (suscripciones, más adelante).

## Reglas de negocio no negociables
- La IA (agente WhatsApp u otra) NUNCA ejecuta operaciones críticas (reservas, cancelaciones, pagos, cambios de datos) sin validación del backend con las mismas reglas que la UI.
- Reservar una práctica NO descuenta crédito del bono. El crédito se consume solo según `ENT-SET.no_show_consumes_credit` y estado final de la práctica (ver `core/conventions.md`).
- No asumir API pública de la DGT.
- Tests teóricos: la autoescuela ya dispone de una plataforma externa; Clutch se integra con ella (`MOD-THE`). No crear ni copiar contenido de tests sin fuente licenciada.
- Nunca almacenar contraseñas de plataformas externas.
- Datos derivados (deuda, clases restantes, % progreso) se calculan, no se guardan.
