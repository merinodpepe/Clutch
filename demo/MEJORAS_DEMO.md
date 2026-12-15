# Mejoras para la Demo

Cinco mejoras para que la demo convenza más a una autoescuela que está decidiendo si compra Clutch. Dos son de bajo esfuerzo, dos son importantes y la quinta es la grande.

Antes de tocar nada, lee `demo/DISENO.md` (diseño y componentes) y `CLAUDE.md` en la raíz (reglas del proyecto). Las tres reglas que más afectan aquí:

- Si una mejora necesita un dato nuevo, primero se añade a `core/` (entidades, enums, módulos) y después se usa. Las carpetas de rol y la interfaz no definen tablas ni estados.
- La interfaz no calcula reglas de negocio (créditos, permisos, deuda). Lo derivado sale de vistas o funciones de la base de datos.
- La IA nunca ejecuta una operación crítica (reservar, cancelar, cobrar) sin que el backend la valide con las mismas reglas que la interfaz.

| # | Mejora | Esfuerzo | Módulos |
|---|---|---|---|
| 1 | Su autoescuela en la demo | Bajo (≈ 1 día) | MOD-CFG |
| 2 | Recorrido guiado de 2 minutos | Bajo (≈ 1–2 días) | MOD-WAI, MOD-AGE |
| 3 | Panel de dirección: el dinero que se ve | Importante (≈ 1–2 semanas) | MOD-REP, MOD-PAY, MOD-WAI |
| 4 | Asistente de WhatsApp que habla con el alumno | Importante (≈ 2–3 semanas) | MOD-COM, MOD-AGE |
| 5 | Piloto con sus datos en 48 horas | Grande (≈ 1–2 meses) | MOD-CFG, MOD-CRM, MOD-PAY, MOD-COM |

Las estimaciones son orientativas, para una persona con Claude Code.

---

## 1. Su autoescuela en la demo (bajo esfuerzo)

**Qué es.** En la barra «Ver como» se añade un botón «Personalizar». Abre un panel pequeño donde se escribe el nombre de la autoescuela, se sube su logo y se elige su color. Toda la demo cambia en el acto: cabeceras, panel de Sara, mensajes de WhatsApp («Hola Carla, te escribimos de Autoescuela Ronda…»).

**Por qué vende.** Ver su propio nombre y su logo hace que el dueño deje de mirar «un programa» y empiece a ver «su programa». Además enseña la promesa del modelo de negocio: cada autoescuela se personaliza por configuración, no con desarrollo a medida.

**Cómo.**
- Guardar nombre, logo (como `data:` URL) y color en el estado de `App.tsx` y en `localStorage`, y pasarlos por el contexto `C` de `kit.tsx`.
- El color de marca ya es un token (`--color-brand`, `--color-brand-dark`, `--color-brand-deep`, `--color-brand-wash` en `src/index.css`): basta con sobrescribir esas variables en `document.documentElement.style`. Calcula la versión oscura y la clara del color elegido y **comprueba que el texto blanco sobre `brand-dark` mantiene 4,5:1**. Si no llega, oscurécelo más.
- Sustituir el texto fijo «Autoescuela Demo» (en `AppHeader`, la barra lateral de `Secretaria.tsx` y el mensaje de `offer()` en `Secretaria.tsx`) por el nombre configurado.
- Es solo de la demo: no toca la base de datos. En el producto real, esto vive en `ENT-SET` y `v_school_public` (que ya tiene `name` y `logo_path`).

**Hecho cuando** un comercial escribe el nombre y sube el logo de una autoescuela en menos de 30 segundos y las cuatro pantallas lo muestran, y «Reiniciar demo» no lo borra.

---

## 2. Recorrido guiado de 2 minutos (bajo esfuerzo)

**Qué es.** Un botón «Ver cómo funciona» en la barra de la demo que reproduce el flujo que más vende, la lista de espera, paso a paso y con una nota corta en cada paso:

1. Sara cancela una práctica en Agenda. *«Un alumno avisa de que no puede venir. Antes, ese hueco se perdía.»*
2. Sara ofrece el hueco al primero de la lista de espera.
3. La pantalla cambia a Carla: le llega el WhatsApp.
4. Carla acepta y la práctica aparece en su agenda y en la carretera del día de Sara.
5. Cierre: *«Hueco recuperado en menos de un minuto, sin llamadas.»*

**Por qué vende.** Hoy la demo depende de que quien la enseña sepa el guion de `LANZAR.md`. El recorrido lo hace igual de bien cualquiera y deja ver el diferencial (MOD-WAI) sin perderse en menús. También sirve para un vídeo corto o para dejar la demo abierta en una feria.

**Cómo.**
- Un componente `Tour` en `src/ui/` con una lista de pasos. Cada paso indica el actor, la pestaña, el elemento que hay que resaltar y el texto.
- Para avanzar, que la persona pulse el botón real; no lo pulses tú por código. Así lo que se ve es la aplicación de verdad y no una animación.
- Resalta el elemento con un anillo de foco (`outline` con `--color-brand`) y coloca la nota en un globo junto a él. Usa la API `popover` o `position: fixed` para que no lo corte un contenedor con `overflow`. Nada de modales a pantalla completa.
- Botones «Siguiente», «Salir» y la tecla Esc. Respeta `prefers-reduced-motion`.
- Para elegir el actor y la pestaña, mueve el estado `tab` de cada pantalla al contexto `C` en lugar de duplicarlo.

**Hecho cuando** alguien que nunca ha visto Clutch puede recorrer el flujo completo solo con «Siguiente», y «Salir» deja la demo usable en cualquier paso.

---

## 3. Panel de dirección: el dinero que se ve (importante)

**Qué es.** Una pantalla «Dirección» para Sara (y para el futuro rol `director`) que responde a las preguntas del dueño con cifras y una gráfica por pregunta:

- **¿Cuánto he cobrado y cuánto me deben?** Cobrado este mes frente al mes anterior, y deuda pendiente por antigüedad (0–30, 31–60 y más de 60 días).
- **¿Están mis coches y profesores ocupados?** Porcentaje de ocupación por profesor y por vehículo esta semana, con las horas libres que se podrían vender.
- **¿Cuánto me cuestan los «no presentados»?** Número de prácticas no presentadas en el mes y su importe.
- **¿Cuánto me ha devuelto la lista de espera?** Huecos ofrecidos, aceptados e ingresos recuperados. Es la cifra que justifica el precio de Clutch.

**Por qué vende.** El dueño no compra una agenda: compra dinero recuperado y menos tiempo al teléfono. Si la demo enseña «este mes la lista de espera recuperó 9 prácticas (315 €)», la conversación pasa de las funciones al retorno de la inversión.

**Cómo.**
- **Todo el cálculo va en la base de datos.** Crea vistas en una migración nueva de `supabase/migrations/` (por ejemplo `v_kpi_revenue_month`, `v_kpi_debt_aging`, `v_kpi_occupancy_week`, `v_kpi_waitlist_recovered`) con permisos de secretaría (RLS). Antes, regístralas en `core/modules.md` (MOD-REP) y en lo que corresponda de `core/`.
- Añade las llamadas en `src/data/api.ts` y un test en `api.test.ts` por vista.
- La interfaz solo pinta. Sigue la guía de gráficas (una idea por gráfica, cifras tabulares, colores con significado y texto además del color) y reutiliza `Card`, `Stat` y la tipografía `font-road`.
- Amplía el `seed` con varias semanas de historial ficticio para que las gráficas tengan forma; con los datos actuales salen vacías.
- Ojo con la regla del bono: si una cifra depende de `no_show_consumes_credit` o de la cancelación tardía, la decide la vista, nunca el cliente.

**Hecho cuando** las cuatro preguntas se responden en una pantalla, cada cifra se puede rastrear hasta su vista SQL, y los tests de datos cubren las vistas nuevas.

---

## 4. Asistente de WhatsApp que habla con el alumno (importante)

**Qué es.** En el móvil de la alumna, una pestaña «Mensajes» con un chat que imita WhatsApp. La alumna escribe en lenguaje normal («¿me podéis cambiar la clase del jueves a por la tarde?», «¿cuántas clases me quedan?», «¿cuánto debo?») y el asistente responde con datos reales y propone acciones con botones: «Cambiar a jue 17:30 con Pablo».

**Por qué vende.** Es lo que más impresiona y ataca el mayor coste oculto de una autoescuela: la secretaría contestando WhatsApp todo el día. Además demuestra la regla más importante del proyecto: la IA propone, el backend valida y decide.

**Cómo.**
- **Primera versión sin IA real (≈ 1 semana).** Las intenciones se reconocen por palabras clave y las respuestas se arman con las mismas llamadas `api.*` que ya usa la app (`myPack`, `myBalance`, `slots`, `book`, `cancel`). Funciona sin conexión y no cuesta nada por mensaje.
- **Segunda versión con Claude API.** El modelo recibe herramientas que son exactamente las funciones del backend (consultar huecos, reservar, cancelar, ver saldo). Toda operación crítica pide la confirmación de la alumna con un botón y la ejecuta la función de base de datos, que aplica las reglas de reserva, plazos de cancelación y crédito. Si la regla la rechaza, el asistente traduce el error con `errText`.
- La clave de la API nunca va en el código del cliente. En la demo de escritorio puede vivir en Tauri (comando de Rust); en el producto, en una función del servidor.
- Registra cada mensaje en `ENT-MSG` (MOD-COM) cuando el módulo exista en la base de datos.
- Nunca pidas ni guardes contraseñas de plataformas externas, y no inventes respuestas de teoría ni de la DGT.

**Hecho cuando** la alumna puede preguntar su saldo, ver huecos y cambiar una práctica solo desde el chat, toda acción pasa por la misma validación que los botones, y un intento prohibido (por ejemplo, cancelar fuera de plazo sin aviso) muestra el mismo mensaje de error que la app.

---

## 5. La grande: piloto con sus datos en 48 horas

**Qué es.** Convertir la demo en el arranque real del cliente: la autoescuela nos da su Excel o la exportación de su programa actual (alumnos, profesores, coches, bonos, pagos pendientes) y en dos días tiene su propia Clutch funcionando con sus datos. Incluye:

1. **Importador** con vista previa, que avisa de duplicados, DNI mal escritos, teléfonos sin prefijo y bonos sin precio, y no escribe nada hasta que la secretaria lo confirma.
2. **Base de datos propia por autoescuela**: el aislamiento ya está decidido (una base de datos por autoescuela, mismo esquema, sin `school_id`). Hay que automatizar crearla con las migraciones del repo.
3. **App instalable (PWA)** para alumnos y profesores, con avisos *push* de recordatorio de práctica y de hueco liberado.
4. **WhatsApp Business real** para los avisos de la lista de espera, con plantillas aprobadas (`ENT-TPL`).
5. **Configuración guiada** de horarios, precios y reglas de cancelación (`ENT-SET`, `ENT-PRC`) en un asistente de cinco pasos.

**Por qué vende.** El mayor miedo de una autoescuela al cambiar de programa es la migración: perder datos, volver a teclearlo todo y tener semanas de caos. Si la oferta es «en 48 horas trabaja con sus propios alumnos y, si no le convence, no paga», la objeción principal desaparece. Además, cada piloto deja una plantilla de importación reutilizable para el siguiente cliente.

**Por qué es grande.**
- Pasa de demo en memoria (PGlite) a infraestructura real: Supabase por cliente, Auth, Storage para documentos y copias de seguridad.
- Trata datos personales reales (RGPD): contrato de encargado del tratamiento, registro de auditoría (`ENT-AUD`) y política de borrado.
- WhatsApp Business exige verificación de la empresa y plantillas aprobadas por Meta.
- Cada programa de origen exporta los datos de una forma; el importador debe ser tolerante y explicar cada error.

**Cómo empezar sin ahogarse.**
1. El importador CSV para alumnos y pagos pendientes, con vista previa, contra la base de datos de la demo.
2. El script que crea una base de datos de cliente desde las migraciones.
3. La PWA.
4. WhatsApp real, al final: depende de trámites externos.

Antes de escribir código, definir en `core/` lo que falte (`ENT-LEA` para interesados, campos de importación) y aprobar la fase correspondiente del plan maestro (`CLAUDE.md`: fases 3 y 4).

**Hecho cuando** una autoescuela real, con su exportación real, tiene en 48 horas a sus alumnos reservando desde el móvil, sus pagos pendientes cuadran con su programa anterior y su secretaria no ha tenido que teclear nada a mano.
