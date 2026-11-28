# core/modules.md — Registro de módulos

Fase 1: lista y propiedad de entidades. Fase 2 ampliará cada módulo con su detalle.

| ID | Módulo | Entidades propias | Lee además | Roles que lo usan | Prioridad |
|---|---|---|---|---|---|
| MOD-CFG | Configuración y usuarios | ENT-SCH, ENT-USR, ENT-SEC, ENT-SET, ENT-PRC, ENT-AUD | — | DIR, SEC (parcial) | P1 |
| MOD-CRM | Alumnos e interesados | ENT-STU, ENT-LEA | ENT-INS, ENT-PCK, ENT-DOC | DIR, SEC, PRO (lectura), ALU (propio) | P1 (leads P2) |
| MOD-STF | Profesores y vehículos | ENT-INS, ENT-VEH, ENT-VIN | ENT-LES | DIR, SEC, PRO (propio) | P1 (incidencias P2) |
| MOD-AGE | Agenda, prácticas y reservas | ENT-AVA, ENT-LES | ENT-STU, ENT-INS, ENT-VEH, ENT-PCK, ENT-SET | DIR, SEC, PRO, ALU | P1 |
| MOD-WAI | Lista de espera | ENT-WAI, ENT-WOF, ENT-WOR | ENT-LES, ENT-AVA, ENT-SET | DIR, SEC, ALU | P1 (diferencial) |
| MOD-EVA | Evaluaciones y progreso | ENT-EVA, ENT-EVI | ENT-LES, ENT-STU | DIR, SEC (lectura), PRO, ALU (propio) | P1 |
| MOD-PAY | Pagos, cargos y bonos | ENT-PCK, ENT-CHG, ENT-PAY | ENT-PRC, ENT-STU, ENT-LES | DIR, SEC, ALU (propio) | P1 |
| MOD-DOC | Documentación | ENT-DOC | ENT-STU, ENT-SET | DIR, SEC, ALU (propio) | P1 |
| MOD-THE | Teoría (integración plataforma externa) | ENT-THA, ENT-THR | ENT-STU, ENT-SET | DIR, SEC, PRO (lectura), ALU (propio) | P1 |
| MOD-COM | Comunicación (WhatsApp, avisos, agente IA) | ENT-MSG, ENT-TPL | todas (contexto) | DIR, SEC, PRO (interno P2), ALU | P1 (agente IA en fase WhatsApp/IA) |
| MOD-EXA | Exámenes oficiales | ENT-EXA | ENT-STU | DIR, SEC | P2 |
| MOD-REP | Informes y analítica | — (solo vistas) | todas | DIR, SEC (limitado) | P1 básico / P2 avanzado |

## Dependencias entre módulos
```
MOD-CFG ← base de todos
MOD-CRM ← MOD-CFG
MOD-STF ← MOD-CFG
MOD-AGE ← MOD-CRM, MOD-STF, MOD-PAY(ENT-PCK)
MOD-WAI ← MOD-AGE
MOD-EVA ← MOD-AGE
MOD-PAY ← MOD-CRM, MOD-CFG(ENT-PRC)
MOD-DOC ← MOD-CRM
MOD-THE ← MOD-CRM, MOD-CFG(ENT-SET)
MOD-COM ← todos (dispara mensajes por eventos)
MOD-EXA ← MOD-CRM
MOD-REP ← todos (solo lectura)
```

## Eventos que cruzan módulos (para MOD-COM y automatizaciones)
| Evento | Origen | Efectos |
|---|---|---|
| `lesson.created` | MOD-AGE | aviso al alumno (`lesson_changed`), aparece en día del profesor |
| `lesson.cancelled` | MOD-AGE | aviso; si queda hueco reservable → propuesta de `waitlist_offer` a secretaría |
| `lesson.closed` (completed/no_show/cancelled) | MOD-AGE | calcula `consumes_credit`; habilita evaluación (PRO) |
| `evaluation.published` | MOD-EVA | aviso al alumno; si `ready_for_exam_proposed` → tarea para SEC/DIR |
| `charge.overdue` | MOD-PAY | recordatorio `payment_reminder` |
| `document.uploaded` | MOD-DOC | tarea de revisión para SEC |
| `document.expiring` | MOD-DOC | aviso alumno + alerta SEC |
| `vehicle.expiring` (ITV/seguro/mantenimiento) | MOD-STF | alerta SEC/DIR |
| `waitlist.offer_created` | MOD-WAI | envía `waitlist_offer` a destinatarios |
| `waitlist.offer_accepted` | MOD-WAI | crea `ENT-LES` (booking_source=waitlist), cierra oferta, avisa a los demás `too_late` |
| `student.created` | MOD-CRM | crea `ENT-DOC` obligatorios `missing`, `ENT-THA` `pending`, mensaje `welcome` |
