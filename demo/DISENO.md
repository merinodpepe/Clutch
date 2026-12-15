# Guía de diseño de la demo de Clutch

Esta guía es para quien modifique la demo de escritorio (`demo/`) con otra IA o a mano. Está pensada para poder trabajar sin explorar todo el repositorio.

> Nota: `demo/CONTEXTO_DISENO.md` es contexto previo y **está desactualizado** (habla de un fondo `#faf9f7`, de "sin iconos" y de otro tamaño de documento). Lo que manda es este fichero y el código real de `demo/src/`. Úsalo solo como historia.

## 1. Para qué sirve y orden de lectura

La demo muestra cómo se usaría Clutch en una autoescuela con datos ficticios: secretaría, alumna y profesor. Se puede ver en el navegador (`npm run dev`) o en la ventana de escritorio Tauri (ver `demo/LANZAR.md`).

Orden de lectura recomendado:
1. Esta guía.
2. `demo/src/index.css` (tokens y clases de mundo).
3. `demo/src/ui/kit.tsx` (componentes compartidos).
4. `demo/src/ui/Road.tsx` (la carretera del día).
5. La pantalla que vayas a tocar: `demo/src/ui/Secretaria.tsx`, `demo/src/ui/Alumno.tsx`, `demo/src/ui/Profesor.tsx`. Para reservar, `demo/src/ui/Slots.tsx`.
6. `demo/src/App.tsx` (selector "Ver como", aviso en vivo, carga inicial).

No hace falta leer `demo/src/data/` para tocar diseño. Es la capa de datos y no se modifica desde el diseño.

## 2. Dirección de diseño

Tono tranquilo y preciso, como un buen profesor de autoescuela: sin prisas, sin adornos, diciendo siempre qué toca. La referencia visual es la señalización vial española: asfalto, marcas de carril, naranja de señal, azul de panel informativo y la placa L de aprendizaje.

Lo que hay que recordar: **"Clutch me dice qué pasa hoy y qué hago ahora"**. La hora es el ancla de cada pantalla: la carretera del día, la próxima práctica, la parada en curso.

## 3. Tokens de color, forma y movimiento

Definidos en el bloque `@theme` de `demo/src/index.css`. Úsalos siempre por nombre de utilidad Tailwind (`bg-paper`, `text-muted`...), nunca con valores hexadecimales sueltos.

| Token | Valor | Uso |
|---|---|---|
| `ink` | `#1c1917` | texto principal |
| `paper` | `#f2f3f1` | fondo: gris hormigón de pista, frío. **No volver a crema.** |
| `line` | `#e3e5e2` | bordes y separadores |
| `muted` | `#646864` | texto secundario (cumple AA sobre blanco y sobre paper) |
| `brand` | `#ea580c` | naranja de señal: **solo rellenos y cifras grandes** (no sirve para texto pequeño) |
| `brand-dark` | `#c2410c` | texto pequeño naranja y fondo de botones primarios (5,2:1 con blanco) |
| `brand-deep` | `#9a3412` | tonos oscuros de énfasis naranja |
| `brand-wash` | `#fff4ec` | fondo suave naranja (p. ej. la práctica "de ahora") |
| `sign` | `#1d4f91` | azul de panel informativo: estado "programado / informativo" |
| `sign-wash` | `#eaf1fb` | fondo suave azul |
| `ease-out` | `cubic-bezier(0.23, 1, 0.32, 1)` | curva única de transiciones |

Utilidades y clases de mundo (también en `index.css`):
- `tnum`: cifras tabulares, para horas, importes y contadores que no deben "bailar".
- `.asphalt`: fondo de asfalto con grano. Lo usa la cabecera `AppHeader`.
- `.lane-dash` y `.lane-dash-y`: marcas de carril blancas y amarillas, separadores en carretera.
- `.drive` y `.drive-w`: la animación del coche del bono (`BonoRoad` en `Alumno.tsx`). **Es la única animación de autor de la demo.**
- `.reveal`: entrada suave de confirmaciones en línea (p. ej. "¿Cancelar?").
- `.toast`: aviso flotante con `aria-live`.

Movimiento reducido: el bloque `prefers-reduced-motion` de `index.css` desactiva transiciones y animaciones globalmente. No añadas movimiento que no respete esa regla.

## 4. Tipografía

- **Inter** para texto general (`font-sans`).
- **Overpass** para horas, cifras y títulos (`font-road`, con `font-road` en unas 28 apariciones). Deriva de la Highway Gothic de carretera.
- Las fuentes están en local, en `demo/src/assets/fonts/`: `inter-latin.woff2`, `inter-latin-ext.woff2`, `overpass-latin.woff2`, `overpass-latin-ext.woff2`. Declaradas con `@font-face` al principio de `index.css`.
- **No usar** fuentes del sistema ni CDNs: la app debe funcionar sin conexión dentro de Tauri.

## 5. Catálogo de componentes (`demo/src/ui/kit.tsx`)

Antes de crear un componente nuevo, mira si existe aquí. **Regla: si una combinación de clases se repite 3 veces, va a `kit.tsx`.**

- **`Icon`**: iconos SVG en línea, trazo 1,75. Nombres disponibles: `home`, `calendar`, `clock`, `queue`, `wallet`, `users`, `check`, `x`, `plus`, `chat`, `inbox`, `sun`, `reset`, `arrow`, `star`, `wheel` (definido, sin uso actual). Para añadir un icono, edita el mapa interno de `kit.tsx`.
- **`STATUS` + `Badge`**: estados con tono. Tonos: `sign`, `ok`, `warn`, `bad`, `brand`, `mute`. Todo estado nuevo se añade a `STATUS`, con su etiqueta en español.
- **`Card`**: contenedor con `title`, `hint` y `action` opcionales.
- **`Row`**: fila de lista con alineación estándar.
- **`Btn`**: `kind` = `primary` | `ghost` | `danger` | `quiet`; `size` = `sm` (36 px) | `md` (40 px, por defecto) | `lg` (48 px). En móvil, los objetivos táctiles deben ser de al menos 44 px.
- **`Stat`**: cifra con etiqueta.
- **`Time`**: hora formateada, con `tnum`.
- **`Empty`**: estado vacío que orienta y ofrece una acción opcional (`children`). Icono por defecto `inbox`.
- **`Loading`**: esqueleto de carga (`rows`, por defecto 3).
- **`TabBar`**: barra inferior de móvil. `nav` con `aria-label="Secciones"` y `aria-current` en la pestaña activa.
- **`AppHeader`**: cabecera de asfalto con `title`, `sub`, `badge` y hueco para contenido (`children`).
- **`Phone`**: marco de móvil de 390 px, para la vista de alumna y profesor.
- **`Car`**: coche SVG 48×24, usado en el bono.
- **`PlateL`**: placa L en azul de aprendizaje.
- **`Sign`**: panel azul informativo (`label` opcional). Úsalo para la próxima acción importante.
- **`Logo`**: tres pedales, con el embrague en naranja. **No volver al volante.**
- **Helpers**: `eur` (importes), `iso`, `dayLbl`, `dayLong`, `hour`, `dayKey`, `relDay` (p. ej. "hoy", "mañana").
- **`C` / `useC`, `useData` / `useAct`**: contexto y acceso a datos. Son plomería: no cambies su forma sin mirar `src/data/`.
- **`CONCEPT`**: mapa de textos conceptuales de la demo.

## 6. Pantalla por pantalla

### Secretaría (`Secretaria.tsx`, componente `SecretariaApp`)
Pestañas: **Hoy** (`panel`), **Agenda** (`agenda`), **Lista de espera** (`espera`), **Pagos** (`pagos`), **Alumnos** (`alumnos`). Iconos de la barra: `sun`, `calendar`, `queue`, `wallet`, `users`.
- **Acción principal de Hoy**: fecha grande y `DayRoad` ("La carretera del día", en `Road.tsx`). Carriles por profesor, línea "Ahora", selector de 7 días que abre en el primer día con actividad.
- **Próximas prácticas**: lista agrupada por día (componente `Lessons`).
- **Pendiente** (componente `Todo`): tareas que llevan a su sección.
- **Agenda**: cancelación con confirmación en línea (`Lesson` usa `reveal` y `Btn danger sm`: "Cancelar", luego "Sí, cancelar" / "Mantener"). Reservar huecos usa `SlotPicker`.
- **Lista de espera**: huecos liberados y tarjetas de alumnos en espera. El envío de oferta simula un WhatsApp (función `offer()`).
- **Pagos**: cobros en efectivo ("Cobrar 50 € efectivo").
- **Alumnos**: lista con `Progress` y `Pagos`.

### Alumna (`Alumno.tsx`, componente `AlumnoApp`)
Pestañas (`TabBar`): inicio (`home`), reservar (`calendar`), clases (`clock`), pagos (`wallet`).
- **Cabecera**: el bono se muestra como tramo de carretera (`BonoRoad`, con el coche `.drive` y la cifra de clases restantes).
- **Próxima práctica**: panel azul `Sign` con "Próxima práctica", o "Sin prácticas reservadas" con botón Reservar (`Next`).
- **Si hay oferta de hueco** en el buzón, la tarjeta de lista de espera va **primero** (orden en `AlumnoApp`). Aceptar: "Aceptar el hueco".
- **Reservar en dos pasos**: elegir hora (`SlotPicker`) y confirmar en la barra fija inferior ("Reservar" / "Cambiar"). La nota dice que reservar no gasta clases del bono.
- **Clases**: cancelar con aviso de cancelación tardía.

### Profesor (`Profesor.tsx`, componente `ProfesorApp`)
Pestañas: **Mi día** (`dia`) y **Disponibilidad** (`disp`).
- **Resumen** (`Summary`): Hoy / Por cerrar / Siguiente.
- **Prácticas como paradas de una ruta**: línea con `lane-dash-y`. La práctica en curso se resalta con `bg-brand-wash`. Botones "Completada" y "No se presentó". Botón "Evaluar práctica" (mínimo 44 px).
- **Evaluación** (`Evaluar`, componente `Score`): botones 1–5 de 40 px (`size-10`), con `aria-label` "n de 5". Este formulario no se ha probado en la ventana Tauri.

## 7. Reglas que NO se rompen

- El diseño **no añade lógica de negocio**: no calcular créditos del bono, permisos ni estados en el cliente. Lo que muestra la UI viene de la capa de datos.
- No tocar `supabase/`, `core/`, `demo/src/data/` ni los nombres ni argumentos de `api.*`.
- Datos ficticios. No meter datos reales de personas.
- Español en toda la UI, sin jerga técnica.
- Contraste AA. Foco visible (`:focus-visible` global en `index.css`).
- Botones solo con icono: `aria-label` obligatorio.
- El aviso (`toast`) va en una región `aria-live`.
- Las acciones destructivas (cancelar, dar de baja) piden confirmación.
- El color solo significa algo si además hay texto o icono.
- Una sola animación de autor: el coche del bono.

## 8. Decisiones descartadas (no volver a introducirlas)

- **Volante como logo**: es genérico. El logo son tres pedales con el embrague en naranja.
- **Fondo crema**: es un cliché. El fondo es gris hormigón (`paper`).
- **Ficha de bono clase a clase**: exigiría deducir en el cliente qué clase gastó crédito, y eso es lógica de negocio.
- **Matrículas en los coches**: la vista `v_vehicles_public` no expone la matrícula y `src/data` no se toca.
- **Plantilla de cuatro tarjetas de cifras en el panel**: no lleva a ninguna acción.

## 9. Problemas conocidos (vienen de los datos, no del diseño)

- El primer hueco de "hoy" empieza justo ahora; al reservarlo sale "No se puede reservar en el pasado".
- Un hueco cancelado sigue contando como "liberado" aunque alguien ya lo haya aceptado.
- No hay modo oscuro.
- No está probado en la ventana Tauri ni el formulario de evaluación del profesor.

## 10. Cómo comprobar un cambio

```bash
cd demo
npm run build   # tsc --noEmit + vite build: debe terminar sin errores
npm test        # vitest: 9 tests (2 ficheros: api.test.ts y engine.test.ts)
```

Capturas de pantalla con Playwright, según la sección 6 de `demo/CONTEXTO_DISENO.md` (ojo: esa sección puede estar desactualizada):
```bash
cd demo
npx vite preview --port 4173 &
# Chromium de Playwright: /home/pepe/.cache/ms-playwright/chromium-1228/chrome-linux64/chrome
# ...hacer capturas...
kill <PID>   # para el servidor por su PID cuando termines
```
Si arrancas un servidor, páralo por PID al terminar.
