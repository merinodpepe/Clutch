# Clutch · Especificación de diseño de las plantillas HTML

Documento de diseño para validar el aspecto antes de programar. Lo usan los cuatro HTML de prueba y la guía de estilo de `index.html`.
Los nombres de entidades, estados y funciones salen de `core/` y de las carpetas de rol, y aquí no se define ningún dato nuevo.

**Lectura del brief:** herramienta de trabajo diario para autoescuelas pequeñas en España. La secretaria la usa horas seguidas en escritorio. El profesor la mira de reojo en el coche entre clase y clase, y el alumno es joven y la abre desde un enlace de WhatsApp. Tiene que ser lo contrario del software del sector: claro, rápido y con criterio.

---

## 1. Idea visual

El mundo de una autoescuela es la carretera: asfalto, marcas viales, señales y la placa "L". De ahí sale la identidad, pero sin disfraz temático:

- **Neutros de asfalto.** Grises fríos con un toque verde, nunca crema ni beige.
- **Amarillo de marca vial como único acento.** Marca lo que importa ahora: la hora actual, el hueco elegido o una oferta de lista de espera. Siempre como relleno con texto oscuro encima, nunca como color de texto.
- **Tipografía con aire de señal de tráfico.** Barlow es de la familia DIN, la de las señales. Se usa la versión Semi Condensed para titulares, horas, importes y matrículas, y Barlow normal para el texto.
- **Elemento distintivo, uno solo: el carril.** En las vistas de agenda, los carriles de cada profesor se separan con una línea discontinua tipo marca vial y la hora actual es una línea amarilla continua. El resto de la interfaz es sobria.
- **Logo:** cuadrado azul de 24 px con radio de 5 px y una "L" blanca en Barlow Semi Condensed 700, como la placa de autoescuela, seguido de la palabra "Clutch" en Semi Condensed 700. El azul solo aparece en el logo.

Lo que NO se hace: gradientes, glassmorphism, texto en degradado, bordes laterales de color en tarjetas, tarjetas dentro de tarjetas, rejillas de tarjetas iguales, etiquetas en mayúsculas sobre cada sección, guiones largos en el texto, flechas "→" en botones, sombras en tarjetas normales ni números grandes de KPI con degradado.

---

## 2. Tokens

Se definen como variables CSS en `:root`, con modo oscuro vía `prefers-color-scheme`. El bloque de tokens es idéntico en los cinco archivos.

### Color · claro

| Token | Hex | Uso |
|---|---|---|
| `--bg` | `#F3F5F4` | Fondo de la app |
| `--surface` | `#FCFDFC` | Paneles, tablas, tarjetas |
| `--surface-2` | `#ECEFED` | Fondos secundarios, filas hover, celdas no disponibles |
| `--line` | `#DCE1DE` | Bordes y separadores |
| `--line-strong` | `#C3CAC6` | Bordes de inputs |
| `--ink` | `#17201C` | Texto principal y botón primario (contraste ≈16:1) |
| `--ink-2` | `#4A5550` | Texto secundario (≈7.4:1) |
| `--ink-3` | `#646E69` | Texto auxiliar, nunca para párrafos (≈5:1) |
| `--accent` | `#F5C400` | Amarillo vial: ahora, seleccionado, oferta |
| `--accent-ink` | `#17201C` | Texto sobre amarillo (≈11:1) |
| `--accent-soft` | `#FFF3BF` | Fondo suave de avisos de lista de espera |
| `--brand` | `#1F4FA0` | Solo el cuadrado del logo |
| `--ok` / `--ok-bg` | `#1A7A48` / `#E2F3E8` | Realizada, pagado, validado |
| `--warn` / `--warn-bg` | `#B0450C` / `#FCEADB` | Pendiente, por cerrar, por revisar |
| `--bad` / `--bad-bg` | `#BD2828` / `#FAE3E1` | Vencido, no presentado, rechazado, falta |
| `--info` / `--info-bg` | `#2357A6` / `#E3EBF7` | Programada, informativo |

### Color · oscuro

| Token | Hex |
|---|---|
| `--bg` | `#0F1513` |
| `--surface` | `#161D1A` |
| `--surface-2` | `#1E2723` |
| `--line` | `#2B3631` |
| `--line-strong` | `#3B4742` |
| `--ink` | `#E7EDEA` |
| `--ink-2` | `#AAB5B0` |
| `--ink-3` | `#8C9792` |
| `--accent` | `#F5C400` (igual) |
| `--accent-ink` | `#17201C` (igual) |
| `--accent-soft` | `#3A3212`, con texto `#F6D75A` |
| `--ok` / `--ok-bg` | `#62CF92` / `#13301F` |
| `--warn` / `--warn-bg` | `#F29A5E` / `#3A2214` |
| `--bad` / `--bad-bg` | `#F07C74` / `#3B1817` |
| `--info` / `--info-bg` | `#7FA9EE` / `#16243B` |

En oscuro el botón primario se invierte: fondo `--ink` (claro) y texto `--bg`.

### Colores de profesor (`instructors.color`)

Solo se usan como punto de 8 px junto al nombre y como tinte de fondo de los bloques de práctica en la agenda (`color-mix(in oklch, <color> 14%, var(--surface))`). El texto de los bloques es siempre `--ink`.

| Profesor (ficticio) | Color |
|---|---|
| Javier Ortega | `#0E8577` |
| Marta Sanz | `#9A4A8E` |
| Raúl Medina | `#C2601A` |
| Elena Prieto | `#2F6DB5` |

### Tipografía

Google Fonts: `Barlow:wght@400;500;600` y `Barlow+Semi+Condensed:wght@500;600;700`. Si no cargan, se usa `system-ui`.

| Rol | Familia | Tamaño / alto de línea | Peso |
|---|---|---|---|
| Display (fecha de cabecera, hueco de oferta) | Semi Condensed | 39/1.1 | 700 |
| H1 | Semi Condensed | 31/1.15 | 700 |
| H2 | Semi Condensed | 25/1.2 | 600 |
| H3 | Semi Condensed | 20/1.25 | 600 |
| Cuerpo | Barlow | 16/1.5 (escritorio denso: 15/1.45) | 400 |
| Cuerpo fuerte | Barlow | igual | 500–600 |
| Pequeño | Barlow | 13/1.4 | 500 |
| Horas, importes, matrículas | Semi Condensed | según contexto | 600, `tabular-nums` |

Sin mayúsculas sostenidas en etiquetas. Todo en tipo frase. `text-wrap: balance` en h1–h3.

### Espaciado, radios y elevación

- Escala de 4 px: 4, 8, 12, 16, 24, 32, 48, 64.
- Radios: `--r-sm` 6 px (chips cuadrados, inputs pequeños), `--r-md` 10 px (botones, inputs, paneles), `--r-lg` 14 px (hojas y diálogos). Las etiquetas de estado son píldoras (999 px).
- Elevación: los paneles son planos, con borde de 1 px `--line` y sin sombra. Solo las capas flotantes (diálogo, hoja inferior, popover, barra fija inferior) llevan `0 12px 32px rgb(15 25 20 / .18)`.
- z-index semántico: `--z-sticky 10`, `--z-nav 20`, `--z-overlay 30`, `--z-toast 40`.

### Movimiento

- `--ease-out: cubic-bezier(0.23, 1, 0.32, 1)`. Hover 140 ms, apertura de hoja o diálogo 220 ms (translateY + opacidad), nunca escala desde 0.
- Botones: `:active { transform: scale(0.97) }`.
- La línea de "ahora" no se anima en bucle.
- `@media (prefers-reduced-motion: reduce)` deja todas las transiciones en 0 ms.

---

## 3. Componentes de la guía de estilo

Todos con sus estados: normal, hover, foco (`:focus-visible` con anillo de 2 px `--ink` y separación de 2 px), activo, deshabilitado, cargando, error y éxito.

- **Botón primario:** fondo `--ink`, texto `--surface`, alto 40 px en escritorio y 48 px en móvil, radio `--r-md`. Texto con verbo y objeto: "Registrar pago", "Enviar oferta".
- **Botón de acento:** fondo `--accent` y texto `--accent-ink`. Se reserva para la acción de lista de espera ("Ofrecer a lista de espera", "Lo quiero"). Como mucho uno por pantalla.
- **Botón secundario:** fondo `--surface`, borde `--line-strong` y texto `--ink`.
- **Botón fantasma:** sin borde, texto `--ink-2`, hover `--surface-2`.
- **Botón peligroso:** texto `--bad` y borde `--bad`. Solo en cancelar práctica o anular.
- **Cargando:** el botón conserva su ancho y muestra un spinner de 16 px. El texto pasa a "Guardando…".
- **Etiqueta de estado (píldora):** punto de 6 px y texto, sobre `--*-bg` con texto `--*`. El color nunca va solo, siempre con texto. Ejemplos con las etiquetas en español de `core/enums.md`:
  - `ENUM-LESSON_STATUS`: Programada (info), Realizada (ok), No presentado (bad), Cancelada por alumno y Cancelada por autoescuela (neutra, `--surface-2`).
  - `ENUM-CHARGE_STATUS`: Pendiente (warn), Pagado parcialmente (warn), Pagado (ok), Vencido (bad).
  - `ENUM-DOCUMENT_STATUS`: Falta (bad), Subido (warn, "Por revisar"), Validado (ok), Rechazado (bad), Caducado (bad).
  - `ENUM-WAITLIST_STATUS`: En espera (neutra), Oferta enviada (acento suave), Reservado (ok), Caducado (neutra).
- **Placa de permiso:** "B" en Semi Condensed 700 dentro de un rectángulo de 22×22 px con borde de 1.5 px `--ink`, radio 4 px. Es el `license_type` del alumno.
- **Input:** etiqueta encima (13 px, 500, `--ink-2`), campo de 40 px (48 en móvil), borde `--line-strong` y foco con borde `--ink`. El error va debajo en `--bad` y se enlaza con `aria-describedby`.
- **Control segmentado:** para métodos de pago, día o semana y notas del 1 al 5. El segmento activo va en `--ink` con texto claro.
- **Tabla:** cabecera 13 px 500 `--ink-2` sin mayúsculas, filas de 44 px (secretaría) separadas por `--line`, hover `--surface-2`. Importes alineados a la derecha en tabular-nums.
- **Panel:** superficie con borde de 1 px y radio `--r-md`, cabecera con H3 y una acción a la derecha. Nunca anidado.
- **Aviso en línea:** fondo `--*-bg`, icono y texto `--ink`, sin borde lateral.
- **Estado vacío:** una frase que diga qué hacer y un botón. Ejemplo: "No hay nadie en lista de espera. Apunta a un alumno desde su ficha."
- **Toast:** abajo al centro, fondo `--ink` y texto claro, con "Deshacer" cuando la acción es reversible.
- **Barra de progreso del bono:** segmentos, uno por clase del bono (`lessons_total`), con las consumidas en `--ink`, las restantes en `--surface-2` y el texto "4 de 10 restantes" al lado.

Iconos: SVG inline de trazo (1.75 px, 20 px, `currentColor`), dibujados a mano en estilo lineal. Sin librerías de iconos.

---

## 4. Archivos

```
diseno/
  DISENO.md              este documento
  index.html             portada + guía de estilo + enlaces a las pantallas
  secretaria.html        5 pantallas: inicio, ficha de alumno, pagos, agenda, lista de espera
  profesor.html          2 pantallas: mi día, evaluar práctica (mobile-first)
  alumno.html            3 pantallas: inicio, reservar o elegir hueco, progreso (mobile-first)
  enlace-espera.html     página pública del enlace de lista de espera (mobile-first)
```

Cada HTML es autocontenido: CSS dentro de `<style>`, como mucho un `<script>` pequeño y sin dependencias salvo Google Fonts. Dentro de cada archivo, las pantallas se cambian con una barra de navegación de demo, se muestran por hash (`#inicio`, `#ficha`…) y en cada momento solo se ve una.

Solo datos ficticios: nombres inventados, nada de DNI y matrículas inventadas con formato `0000 XXX`. La autoescuela ficticia es **Autoescuela Las Acacias**, en Valladolid. La fecha de demo es el viernes 28 de noviembre y la hora actual son las 11:20.

Reparto de datos de demo, para que todos los archivos cuenten la misma historia:

- Alumna principal: **Lucía Ferrer Ríos**, permiso B, manual, profesor asignado Javier Ortega. Lleva 12 prácticas, tiene el bono "Bono 10 prácticas" con 4 restantes, 120 € pendientes (resto del bono, vencido el 20 nov) y la fotografía rechazada ("Fondo no blanco"). Está en lista de espera para tardes, cualquier día. Sus próximas prácticas: hoy 11:45 y mar 2 dic 17:15, las dos con Javier (2 de 3 reservas activas).
- Otros alumnos: Marcos Ibáñez Gil, Nerea Calvo Pardo, Iker Domínguez Sáez, Aitana Morales León, Hugo Serrano Vela, Carla Vidal Rubio, Daniel Pastor Mena, Sara Montes Lago y Óscar Rey Fuentes.
- Vehículos: Seat Ibiza `4821 LKT` (manual), Volkswagen Polo `7390 MBC` (manual), Toyota Yaris `2156 MFR` (automático) y Renault Clio `9034 LZD` (manual, ITV vence el 9 dic).
- Práctica de 45 min (`default_lesson_minutes`). Caducidad de oferta de lista de espera: 30 min. Modo `first_come`.
- El hueco liberado de hoy es a las 17:15 con Marta Sanz. Lo canceló Hugo Serrano.

---

## 5. Pantallas

### 5.1 Secretaría (`secretaria.html`) · escritorio, densa

Estructura común:

```
┌──────────────┬──────────────────────────────────────────────────────┐
│ [L] Clutch   │  Barra superior: buscador global "Buscar alumno,     │
│ Las Acacias  │  teléfono…" (⌘K)          [+ Nuevo alumno] [avatar]  │
│              ├──────────────────────────────────────────────────────┤
│ Inicio       │                                                      │
│ Alumnos      │                 contenido de la pantalla             │
│ Agenda       │                                                      │
│ Lista espera │                                                      │
│ Pagos        │                                                      │
│ Documentación│                                                      │
│ Teoría       │                                                      │
│ Profesores y │                                                      │
│  vehículos   │                                                      │
│ Mensajes  3  │                                                      │
│              │                                                      │
│ ┄┄┄┄┄┄┄┄┄┄┄┄ │                                                      │
│ Asistente de │                                                      │
│ WhatsApp     │                                                      │
│ Próximamente │                                                      │
│ ┄┄┄┄┄┄┄┄┄┄┄┄ │                                                      │
│ Rosa Martín  │                                                      │
│ Secretaría   │                                                      │
└──────────────┴──────────────────────────────────────────────────────┘
```

- La barra lateral mide 232 px, va en `--surface` y tiene los ítems de la navegación de `secretaria/README.md`. El ítem activo lleva fondo `--surface-2` y texto `--ink` 600, sin barra lateral de color. Los contadores son píldoras pequeñas.
- **Hueco del agente de IA:** un bloque con borde discontinuo `--line-strong` en la barra lateral, con el texto "Asistente de WhatsApp" y "Próximamente". Es solo el sitio, sin diseño de chat.
- Por debajo de 1024 px la barra lateral se queda en iconos de 64 px, y por debajo de 720 px pasa a un menú desplegable.

**A. Inicio (SEC-001)**

```
Viernes 28 de noviembre                      (display 39)
14 prácticas hoy   2 por cerrar   3 cobros vencidos   1 hueco libre
                                               (fila de datos, no tarjetas)
┌────────────────────────────────────────┐ ┌──────────────────────────┐
│ Prácticas de hoy           [Ver agenda]│ │ Para hacer hoy           │
│      8   9   10   11 │ 12  13 … 20     │ │                          │
│ Javier ▓▓ ▓▓ ▓▓  ░░ │▓▓            │ │ ● Hueco liberado 17:15    │
│ ┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄  │ │   Marta Sanz, Polo        │
│ Marta  ▓▓    ▓▓     │      [libre]  │ │   [Ofrecer a lista espera]│
│ ┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄  │ │ ● 2 prácticas por cerrar  │
│ Raúl   ▓▓ ▓▓        │▓▓             │ │ ● 1 no presentado ayer    │
│ ┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄  │ │ ● 4 documentos por revisar│
│ Elena     ▓▓ ▓▓     │   ▓▓          │ │ ● 3 cobros vencidos 412 € │
│              ahora ─┘ (amarillo)     │ │ ● ITV Clio vence 9 dic    │
└────────────────────────────────────────┘ │ ● Listo para examen: Nerea│
┌──────────────────┐┌──────────────────┐   │ ● 1 mensaje no entregado  │
│ Cobros vencidos  ││ Documentos por   │   └──────────────────────────┘
│ tabla corta 3 f. ││ revisar 4 filas  │
└──────────────────┘└──────────────────┘
```

- La pieza principal es "Prácticas de hoy": un timeline horizontal de 8:00 a 21:00 con un carril por profesor. Los carriles van separados por línea discontinua (`border-top: 1px dashed var(--line-strong)`) y la línea vertical amarilla de "ahora" está a las 11:20. Cada bloque muestra la hora, el nombre corto del alumno y la matrícula, con el tinte del color del profesor. Las prácticas pasadas sin cerrar llevan el texto "Por cerrar" en warn. El hueco liberado es un bloque con borde discontinuo amarillo y el texto "Libre 17:15".
- La columna derecha, "Para hacer hoy", es una lista de tareas (no tarjetas). Cada fila tiene punto de estado, texto, detalle y acción. La primera, el hueco liberado, lleva el botón de acento.
- Debajo van dos paneles con tablas cortas: "Cobros vencidos" (alumno, concepto, importe, días vencido y "Recordar") y "Documentos por revisar" (alumno, tipo, subido hace, "Revisar").

**B. Ficha de alumno (SEC-002)**

```
Alumnos / Lucía Ferrer Ríos
┌──────────────────────────────────────────────────────────────────┐
│ (LF) Lucía Ferrer Ríos  [B] Manual  ● Activo                     │
│      612 48 93 07   lucia.ferrer@correo.es   Profesor: Javier O. │
│      [WhatsApp] [Llamar] [Editar]          [Reservar práctica]   │
├──────────────────────────────────────────────────────────────────┤
│ Pendiente 120,00 €   │ Bono 10 prácticas ▮▮▮▮▮▮▯▯▯▯ 4 restantes │
│ Vencido 20 nov       │ Próxima: mar 2 dic, 17:15, Javier        │
└──────────────────────────────────────────────────────────────────┘
 Datos  Prácticas  Progreso  Pagos  Documentos  Teoría  Mensajes
 ──────────
┌───────────────────────────────────────┐ ┌───────────────────────┐
│ Próximas (2)                          │ │ Documentos            │
│ mar 2 dic 17:15  Javier  4821 LKT  ●P │ │ DNI/NIE       Validado│
│                                       │ │ Psicotécnico  Validado│
│ Historial (12)                        │ │ Tasa DGT      Validado│
│ 26 nov  Realizada  4/5  "Rotondas…"  │ │ Fotografía   Rechazado│
│ 24 nov  Realizada  3/5                │ │ Contrato      Validado│
│ 19 nov  No presentado                 │ ├───────────────────────┤
│ …                                     │ │ Notas internas        │
└───────────────────────────────────────┘ │ (textarea, "Solo lo   │
                                          │ ve el personal")      │
                                          └───────────────────────┘
```

- Pestañas como las de SEC-002. La activa es "Prácticas" y las demás se ven pero no hace falta construirlas.
- La cabecera es una franja, no una tarjeta flotante. El saldo y el bono van en una fila partida por un separador vertical.
- La columna lateral resume documentos y notas internas.

**C. Pagos (SEC-005)**

- Cabecera: H1 "Pagos". A la derecha, "Vender bono" (secundario) y "Registrar pago" (primario).
- Fila de filtros: control segmentado "Vencidos (3) · Pendientes (5) · Todos", buscador y profesor. Encima de la tabla, un resumen en texto: "Total vencido 412,00 €. Total pendiente 935,00 €."
- Tabla de cargos con casilla, alumno, concepto (`ENUM-CHARGE_CONCEPT` en español: Matrícula, Bono, Práctica suelta, Tasa de examen, Acceso a teoría, Cancelación tardía), importe, pagado, vencimiento, estado y acción ("Registrar pago" fantasma y "Recordar").
- Al marcar casillas aparece una barra fija con "3 seleccionados" y "Enviar recordatorio por WhatsApp".
- **Panel lateral abierto "Registrar pago"** (440 px, desde la derecha, con elevación): alumno Lucía Ferrer Ríos, cargo asociado "Bono 10 prácticas, quedan 120,00 €", importe 120,00, método en segmentado (Efectivo · Tarjeta · Transferencia · Bizum), fecha de hoy, aviso info "Se generará el recibo nº 2025-0418" y los botones "Registrar pago" y "Cancelar". Debajo, una nota en `--ink-3`: "Solo puedes corregir pagos registrados hoy. Para días anteriores, avisa a dirección."
- Al final, "Bonos activos": tabla de alumno, bono, barra de créditos y caducidad.

**D. Agenda (SEC-006)**

```
‹ Hoy ›  Viernes 28 nov        [Día|Semana]   Profesor ▾  Vehículo ▾   [+ Nueva práctica]
┌──────┬─────────────┬─────────────┬─────────────┬─────────────┐
│      │ ● Javier O. │ ● Marta S.  │ ● Raúl M.   │ ● Elena P.  │
│      │ Ibiza 4821  │ Polo 7390   │ Clio 9034   │ Yaris 2156  │
├──────┼┄┄┄┄┄┄┄┄┄┄┄┄┄┼┄┄┄┄┄┄┄┄┄┄┄┄┄┼┄┄┄┄┄┄┄┄┄┄┄┄┄┼┄┄┄┄┄┄┄┄┄┄┄┄┄┤
│ 9:00 │ Lucía F.    │ ///////////│ Iker D.     │             │
│ 9:45 │ Marcos I.   │ (no disp.) │ ┌ Libre ┐   │ Aitana M.   │
│ …    │             │            │ └───────┘   │             │
│11:20 ━━━━━━━━━━━━━━━━━━ ahora (amarillo) ━━━━━━━━━━━━━━━━━━━ │
│17:15 │             │ ┌ Hueco liberado ───┐  │             │
│      │             │ │ Cancelada por alumno (Hugo S.)       │
│      │             │ │ [Ofrecer a lista de espera]          │
└──────┴─────────────┴─────────────┴─────────────┴─────────────┘
```

- Rejilla con columnas por profesor y filas de 15 min (alto de 18 px por cuarto de hora). Las prácticas de 45 min ocupan 3 filas. Las columnas se separan con la línea discontinua de carril.
- Fuera de disponibilidad (`ENT-AVA`): rayado diagonal sutil en `--surface-2`. Los huecos libres reservables van con borde discontinuo `--line-strong` y el texto "Libre", y al pasar el ratón aparece "+ Reservar".
- Una práctica seleccionada abre un popover: alumno, hora, vehículo, recogida, bono (4 restantes) y las acciones "Mover", "Cerrar práctica" y "Cancelar" (peligroso).
- El hueco liberado de 17:15 se marca con borde discontinuo amarillo y el botón de acento.

**E. Lista de espera (SEC-007)**

```
Lista de espera                                   [+ Apuntar alumno]
┌─ Ofrecer un hueco ──────────────────────┐ ┌─ Oferta en curso ──────┐
│ Viernes 28 nov, 17:15–18:00             │ │ Hoy 12:15, Elena      │
│ Marta Sanz · Polo 7390 MBC (manual)     │ │ Caduca en 12:40        │
│                                         │ │ ● Daniel P.   Leído    │
│ Candidatos compatibles (4)              │ │ ● Sara M.     Enviado  │
│ [x] Lucía Ferrer   B  tardes L–J  ✓día ✓franja       │ │ ● Óscar R.    Entregado│
│ [x] Carla Vidal    B  cualquier tarde   │ │ [Cancelar oferta]      │
│ [x] Iker Domínguez B  prefiere Marta ✓  │ ├────────────────────────┤
│ [ ] Hugo Serrano   B  canceló este hueco│ │ Última oferta cerrada  │
│                                         │ │ Reservado: Nerea C.    │
│ Modo: el primero que acepta. Caduca en 30 min.  │ │ 3 avisados "tarde"     │
│ [Enviar oferta por WhatsApp a 3 alumnos]│ └────────────────────────┘
└─────────────────────────────────────────┘
En espera (7)   tabla: alumno, desde, días, franjas, profesor preferido, estado, acciones
```

- El panel principal convierte un hueco en oferta (`ENT-WOF`). Cada candidato muestra por qué encaja en chips pequeños de texto ("Día", "Franja", "Profesor"), en lugar de iconos sueltos. Hugo aparece deshabilitado con el motivo "Canceló este hueco".
- El CTA es el botón de acento con el número de destinatarios. Debajo va una vista previa del mensaje de WhatsApp (plantilla `waitlist_offer`) en un bloque `--surface-2` con el texto: "Hola Lucía, se ha liberado una práctica el viernes 28 a las 17:15 con Marta. Si la quieres, resérvala aquí: {{link}}. El enlace caduca en 30 minutos."
- "Oferta en curso" lleva el seguimiento de `ENUM-WAITLIST_RECIPIENT_STATUS` y de `ENUM-MESSAGE_STATUS` con una cuenta atrás.
- La tabla "En espera" va debajo, a todo el ancho.

### 5.2 Profesor (`profesor.html`) · móvil primero

Contenedor máximo de 440 px centrado. En escritorio se ve como columna con el fondo `--bg` alrededor, sin maqueta falsa de teléfono. Barra de pestañas inferior fija: Mi día · Agenda · Disponibilidad · Alumnos (icono + texto, 56 px más el área segura).

**A. Mi día (PRO-001)**

```
Hola, Javier                     [avatar]
Viernes 28 nov · 6 prácticas
┌──────────────────────────────────────┐
│ Siguiente · en 25 min                │  (fondo --ink, texto claro;
│ 11:45 – 12:30                        │   única superficie oscura)
│ Lucía Ferrer        Práctica nº 13   │
│ Recogida: Plaza Zorrilla, 4          │
│ Seat Ibiza 4821 LKT · Bono: 4 quedan │
│ A reforzar: Rotondas · Aparcar línea │
│ [Llamar]  [WhatsApp]                 │
└──────────────────────────────────────┘
Por cerrar (1)
┌──────────────────────────────────────┐
│ 10:00  Marcos Ibáñez                 │
│ [ Realizada ]   [ No vino ]          │  (botones de 48 px)
└──────────────────────────────────────┘
Resto del día
│ 13:15  Daniel Pastor   Práctica nº 4 │  (timeline vertical con
┆ 16:30  Sara Montes     Práctica nº 9 │   línea de carril discontinua
┆ 17:15  Libre (cancelada)             │   a la izquierda)
┆ 18:00  Óscar Rey       Práctica nº 21│
```

- La tarjeta "Siguiente" es el elemento fuerte: superficie `--ink` en claro (en oscuro, `--surface-2` con borde amarillo de 2 px) y un chip amarillo "en 25 min".
- "A reforzar" muestra las habilidades `ENUM-SKILL` con nota ≤2 de las últimas evaluaciones, en español.
- "Realizada" lleva directamente a Evaluar (son dos toques en total). "No vino" abre una hoja inferior de confirmación: "Marcar como no presentado. Se avisará a secretaría." con "Confirmar" y "Volver".

**B. Evaluar práctica (PRO-005)**

```
‹ Mi día        Evaluar práctica
Marcos Ibáñez · hoy 10:00 · Realizada ✓
¿Qué habéis trabajado?
[Rotondas] [Incorporaciones] [Cambio de carril]
[Aparcar en línea] [Cambios de marcha] [Prioridad] [+ Más]
── Rotondas ───────────────  [1][2][3][4][5]
── Incorporaciones ────────  [1][2][3][4][5]
Nota global      [1][2][3][4][5]
Comentario para Marcos
[ textarea ]  "Lo verá en su app"
Notas internas
[ textarea ]  "Solo personal de la autoescuela"
[ ] Proponer para examen   (switch)
┌──────────────────────────────────────┐
│ [        Publicar evaluación       ] │ (fija abajo)
└──────────────────────────────────────┘
```

- Se eligen las habilidades con chips seleccionables (el activo va en `--ink`). Cada habilidad elegida añade una fila con su segmentado de nota de 1 a 5, con objetivos de 44 px.
- Etiquetas en español de `ENUM-SKILL`: control del vehículo, arranque y parada, cambios de marcha, dirección, espejos e intermitentes, rotondas, intersecciones y prioridad, cambio de carril y adelantamiento, incorporaciones, conducción urbana, vía rápida, aparcar en línea, aparcar en batería, marcha atrás, arranque en pendiente, peatones y pasos, adaptar velocidad, señales, distancia de seguridad, anticipación.
- Al publicar: toast "Evaluación publicada. Marcos ya puede verla." y la vuelta a Mi día.
- Nota de plazo en `--ink-3`: "Puedes editarla hasta el domingo 30 a las 10:45."

### 5.3 Alumno (`alumno.html`) · móvil primero, también en escritorio

Contenedor de 440 px en móvil. A partir de 900 px se ve en dos columnas con navegación superior en lugar de pestañas inferiores. Pestañas inferiores: Inicio · Reservar · Progreso · Más. Lenguaje cercano y sin jerga.

**A. Inicio (ALU-001)**

```
Hola, Lucía
┌ aviso acento-suave ──────────────────┐
│ Hay un hueco libre para ti           │
│ Hoy, 17:15 con Marta. Caduca 23 min. │
│ [Ver hueco]                          │
└──────────────────────────────────────┘
Tu próxima práctica
  Hoy, vie 28 nov               (display)
  11:45 – 12:30 · Javier Ortega
  Recogida: Plaza Zorrilla, 4
  [Cancelar]
Te quedan 4 de 10 clases   ▮▮▮▮▮▮▯▯▯▯
Tienes 120,00 € pendientes     [Ver pagos]
Tu fotografía no es válida: fondo no blanco   [Subir otra]
Tu evaluación del 26 nov ya está lista   [Ver]
[ Ir a los tests de teoría ]  (botón secundario a todo el ancho, "Usuario: lferrer")
```

- Es una lista de bloques separados por espacio y líneas, no un mosaico de tarjetas. El único bloque con fondo propio es el aviso de lista de espera.

**B. Reservar (ALU-002 y ALU-003)**

```
Reservar práctica
Puedes reservar 1 práctica más (máximo 3 a la vez)
[vie 28][sáb 29][lun 1][mar 2][mié 3]…   (tira horizontal de 14 días)
Mañana
  [ 9:00 Javier ] [ 9:45 Javier ] [ 12:30 Elena ]
Tarde
  [ 16:30 Javier ] [■ 17:15 Javier ■] [ 18:45 Marta ]
Reservar no gasta clases de tu bono.
Puedes cancelar gratis hasta 24 h antes.
┌──────────────────────────────────────┐
│ [ Reservar mié 3 dic, 16:30 ]        │ (fija, primario)
└──────────────────────────────────────┘
¿No te encaja ninguna hora?
[Apuntarme a la lista de espera]  → hoja con días, franjas, profesor
```

- El hueco seleccionado se pinta en amarillo de acento y los demás son botones secundarios de 48 px. Los días sin huecos se ven tachados en `--ink-3` y su estado vacío dice "Este día no quedan horas libres. Apúntate a la lista de espera y te avisamos por WhatsApp."
- Hay que mostrar abierta la hoja inferior "Lista de espera": chips de días (L M X J V S), franjas (Mañana, Mediodía, Tarde), profesor preferido (Javier, Cualquiera), "Desde" y "Hasta", y el botón "Apuntarme".

**C. Progreso (ALU-004)**

- Cabecera con "12 prácticas hechas" y "Nota media 3,6".
- "Lo llevas bien" (media ≥4) y "Para mejorar" (media ≤2): barras horizontales por habilidad, con el valor numérico al lado, nunca solo color.
- Historial: lista de prácticas con fecha, profesor, estado y nota. La última viene desplegada con las habilidades y el comentario del profesor entre comillas, sin las notas internas.

### 5.4 Enlace público de lista de espera (`enlace-espera.html`, ALU-003)

Página a la que se llega desde WhatsApp, sin iniciar sesión. Columna de 440 px y nada de navegación de la app.

```
[L] Autoescuela Las Acacias
Hola, Lucía. Se ha liberado una práctica:
┌──────────────────────────────────────┐
│ Hoy, viernes 28                      │
│ 17:15                         (display 64, Semi Condensed 700)
│ hasta las 18:00 · 45 min             │
│ Marta Sanz · Volkswagen Polo, manual │
│ Recogida en la autoescuela           │
└──────────────────────────────────────┘
Caduca en 23:41  (barra fina amarilla que se vacía)
Otros alumnos también han recibido este aviso. Se la queda quien la reserve primero.
[        Lo quiero        ]   (acento, 56 px)
[  No me viene bien  ]        (fantasma)
Reservar no gasta clases de tu bono.
```

Estados (selector de demo discreto, fuera del diseño, arriba a la derecha):

1. **Oferta abierta:** la pantalla de arriba.
2. **Reservando:** el botón con spinner y "Reservando…".
3. **Reservado (`accepted`):** check grande en `--ok`, "Es tuya. Viernes 28 a las 17:15 con Marta." y "Te hemos enviado la confirmación por WhatsApp.".
4. **Llegaste tarde (`too_late`):** "Otro alumno la ha reservado antes. Sigues en la lista de espera y te avisaremos del próximo hueco."
5. **Caducado (`expired`):** "Este enlace ha caducado. Sigues en la lista de espera."
6. **No me viene bien (`declined`):** "Hecho. Sigues en la lista para próximos huecos." y "Deshacer".
7. **Enlace no válido:** "Este enlace no es válido. Si crees que es un error, escribe a la autoescuela." con el botón "Escribir por WhatsApp".

---

## 6. Requisitos de calidad

- Responsive desde 320 px sin scroll horizontal de la página. Las tablas anchas hacen scroll dentro de su panel.
- Objetivos táctiles de 44 px o más en móvil y 48 px en las acciones principales del profesor y del alumno.
- `:focus-visible` en todo lo interactivo. Las etiquetas de estado nunca van solo por color.
- Modo claro y oscuro con los tokens anteriores.
- `prefers-reduced-motion` respetado.
- HTML semántico: `nav`, `main`, `header`, `table`, `button`, `label`, `dialog` o `aside` para paneles.
- Español de España, en tipo frase y sin guiones largos.
