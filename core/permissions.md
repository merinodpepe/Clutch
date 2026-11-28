# core/permissions.md — Roles y permisos

## Roles
| ID | `ENUM-ROLE` | Descripción |
|---|---|---|
| ROLE-DIR | director | Control total de su autoescuela. Único que gestiona usuarios/roles, configuración, precios y ve todos los informes y el audit log. |
| ROLE-SEC | secretaria | Operación diaria completa salvo configuración crítica, gestión de roles y analítica financiera avanzada. |
| ROLE-PRO | profesor | Solo sus prácticas, su disponibilidad, sus evaluaciones, y lectura de los alumnos con los que tiene/ha tenido prácticas. |
| ROLE-ALU | alumno | Solo sus propios datos. |

Cada autoescuela tiene su propia base de datos, así que todos los usuarios de una instancia pertenecen a la misma autoescuela; el acceso cruzado entre autoescuelas es imposible por diseño. Dentro de la instancia, RLS aplica rol y ámbito (`own`/`rel`).

> **Director diferido (2026-11-28):** la columna DIR no está implementada en la BD v1. Ahora SEC también: ajustes (ENT-SET/SCH), precios, plantillas completas, borrado lógico, corrección de pagos de cualquier fecha, reapertura de prácticas cerradas y lectura de ENT-AUD. El **backend** (service role) da de alta secretarías y cambia roles. Se reajustará al añadir el director.

## Notación
`C` crear · `R` leer · `U` actualizar · `D` borrado lógico · `-` sin acceso.
Ámbito: `all` = toda la autoescuela · `own` = solo lo propio · `rel` = relacionado (profesor: alumnos con prácticas suyas) · `pub` = solo campos públicos.

## Matriz entidad × rol
| Entidad | DIR | SEC | PRO | ALU |
|---|---|---|---|---|
| ENT-SCH | RU all | R all | R pub | R pub |
| ENT-SEC | CRUD all | R all; U own | - | - |
| ENT-USR | CRUD all | R all; U own; C solo rol `alumno`/`profesor` | R/U own | R/U own (nombre, teléfono) |
| ENT-SET | RU all | R all | R pub | R pub |
| ENT-PRC | CRUD all | R all | - | R activos |
| ENT-TPL | CRUD all | R all; U body | - | - |
| ENT-STU | CRUD all | CRUD all | R rel (sin `notes` de pago) | R/U own (contacto) |
| ENT-LEA | CRUD all | CRUD all | - | - |
| ENT-INS | CRUD all | CRU all | R/U own (teléfono, color) | R pub (nombre) |
| ENT-VEH | CRUD all | CRU all | R all | R pub (marca, modelo, transmisión) |
| ENT-VIN | CRUD all | CRU all | C/R own | - |
| ENT-AVA | CRUD all | CRUD all | CRUD own | - (consume huecos vía función) |
| ENT-LES | CRUD all | CRUD all | R own; U own (status de cierre, late_minutes) | R own; C/U own vía funciones de reserva/cancelación |
| ENT-WAI | CRUD all | CRUD all | - | C/R/U own (cancelar) |
| ENT-WOF | CRUD all | CRUD all | - | - (acceso solo vía token) |
| ENT-WOR | R all | R all | - | R own; U own vía token |
| ENT-EVA | CRUD all | R all | C/R/U own (hasta 48 h tras la práctica) | R own (sin `internal_notes`) |
| ENT-EVI | CRUD all | R all | C/R/U own | R own |
| ENT-PCK | CRUD all | CRUD all | R rel (créditos restantes) | R own |
| ENT-CHG | CRUD all | CRUD all | - | R own |
| ENT-PAY | CRUD all | CR all; U/D solo mismo día | - | R own |
| ENT-DOC | CRUD all | CRUD all | - | C/R own (subir), U own solo si `missing`/`rejected` |
| ENT-THA | CRUD all | CRU all | R rel (estado) | R own |
| ENT-THR | CRUD all | CRU all | R rel | R own |
| ENT-EXA | CRUD all | CRUD all | R rel | - |
| ENT-MSG | R all; C | R all; C | R/C own (`internal`) | R own |
| ENT-AUD | R all | - | - | - |
| Vistas MOD-REP | R all | R operativas (sin ingresos agregados) | - | - |

## Reglas adicionales
- El alumno nunca escribe directamente en `ENT-LES`: usa funciones de backend (`book_lesson`, `cancel_lesson`, `accept_waitlist_offer`) que validan `ENT-SET` (ventana de reserva, máximo de reservas activas, plazo de cancelación, solapamientos, créditos/deuda si se configura).
- El agente IA actúa con permisos del alumno al que atiende (ROLE-ALU, ámbito own) y usa las mismas funciones. `actor_kind = ai_agent` en `ENT-AUD`.
- Cambios de rol de usuario: solo ROLE-DIR.
- `profiles.role` no es editable por el propio usuario.
