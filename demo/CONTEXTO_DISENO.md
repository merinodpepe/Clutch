# Contexto de la demo de Clutch, para un repaso de diseño

Lee esto primero. Está pensado para que una IA pueda revisar y mejorar el diseño visual sin explorar todo el repo.

## 1. Qué es

Clutch es un SaaS para autoescuelas españolas. Esta demo (`demo/`) es una app de escritorio (Tauri) con React, TypeScript, Tailwind v4 y Vite. Todo el texto de la interfaz está en español. Todos los datos son ficticios (`*@demo.invalid`).

La base de datos es un Postgres real dentro del navegador (PGlite) que carga las migraciones y el seed de `../supabase/`. Las reglas de negocio las aplican la base de datos y sus funciones, no la interfaz.

Tres roles, cambiables con la barra superior «Ver como»:

| Actor | Rol | Pantalla |
|---|---|---|
| Sara Secretaría | secretaría y dirección | escritorio completo, barra lateral |
| Pablo Profesor | profesor | móvil (marco de teléfono 390 px) |
| Ana Alumna / Carla Alumna | alumnas | móvil (marco de teléfono 390 px) |

## 2. Alcance del repaso: qué se toca y qué no

**Se puede cambiar:** clases de Tailwind, textos, jerarquía visual, espaciado, color, tipografía, estados vacíos, animaciones, accesibilidad, estructura JSX de presentación, `src/index.css`.

**No se debe cambiar:**
- `../supabase/`, `../core/` y `src/data/` (motor, API, errores). Ahí viven las reglas; el diseño no las toca.
- Los nombres de las llamadas a `api.*` ni sus argumentos.
- Que los datos sigan siendo ficticios.
- No añadir lógica de negocio a la interfaz (por ejemplo, calcular créditos o permisos en el cliente). Si algo no se puede mostrar sin una regla nueva, anótalo y no lo inventes.

## 3. Mapa de ficheros (≈ 640 líneas en total)

| Fichero | Contenido |
|---|---|
| `src/index.css` | Tailwind v4 y tokens de tema: fuente Inter, `ink #1c1917`, `paper #faf9f7`, `brand #ea580c`, `brand-dark #c2410c` |
| `src/App.tsx` | Barra «Ver como», «Reiniciar demo», aviso (toast), contexto, elección de pantalla por rol |
| `src/ui/kit.tsx` | Piezas compartidas: `Badge`, `Card`, `Btn` (variantes), `Stat`, `Empty`, `Phone`, formateadores de euro, fecha y hora, mapa `CONCEPT` |
| `src/ui/Slots.tsx` | Selector de huecos para reservar |
| `src/ui/Alumno.tsx` | Inicio (progreso, lista de espera), Reservar, Clases, Pagos |
| `src/ui/Profesor.tsx` | «Mi día» (cerrar práctica, evaluar) y Disponibilidad |
| `src/ui/Secretaria.tsx` | Panel del día, Agenda, Lista de espera, Pagos, Alumnos (ficha) |

Cambia primero `kit.tsx` y `index.css`: casi todo el aspecto sale de ahí.

## 4. Estado visual actual

- Estilo sobrio: fondo `paper`, tarjetas blancas con borde fino y sombra suave, acento naranja `brand`, barra lateral oscura (`ink`) en secretaría.
- Marco de teléfono para profesor y alumno; secretaría ocupa toda la ventana.
- Insignias de estado de color (programada, vencido, pendiente, oferta enviada…).
- Sin iconos, sin ilustraciones, sin animaciones salvo lo que da el navegador.
- Barra «Ver como» con botones en forma de píldora, arriba.

Puntos que ya se ven mejorables (sin verificar a fondo):
- Sin iconografía en la navegación inferior del móvil ni en la barra lateral.
- Estados vacíos solo con texto gris.
- Jerarquía plana en tarjetas: todos los títulos van en mayúsculas pequeñas.
- Contraste del texto gris claro sobre `paper` (revisar WCAG AA).
- Los botones táctiles del móvil conviene que midan al menos 44 px.
- Sin estados de carga: al cambiar de actor la pantalla puede parpadear.
- Sin modo oscuro.

## 5. Cómo arrancarla y verla

```bash
cd /home/pepe/Pepe_Flock/Clutch/demo
npm install          # solo la primera vez
npm run dev          # http://localhost:1420
```

La primera carga tarda unos segundos (arranca la base de datos). Pasos completos, incluida la ventana de escritorio: `LANZAR.md`.

Comprobar que no se rompe nada tras tus cambios:

```bash
npm run build        # tsc + vite build: debe terminar sin errores
npm test             # 9 tests de datos; deben seguir pasando
```

## 6. Cómo verla con capturas (ciclo de iteración)

Hay capturas de referencia en `../docs/demo-capturas/` (la numeración sigue el flujo: 01–05 pantallas base, 10–14 alumna, 20–24 secretaría y otros, 30–35 lista de espera). Míralas antes de tocar nada.

Para sacar capturas nuevas con Playwright (el Chromium en caché es el 1228, hay que indicar la ruta):

```js
import { chromium } from '/home/pepe/Pepe_Flock/Clutch/demo/node_modules/playwright/index.mjs'
const b = await chromium.launch({ executablePath: '/home/pepe/.cache/ms-playwright/chromium-1228/chrome-linux64/chrome' })
const p = await b.newPage({ viewport: { width: 1280, height: 820 } })
await p.goto('http://localhost:4173')               // tras `npm run build && npx vite preview --port 4173`
await p.waitForSelector('text=Ver como', { timeout: 60000 })
await p.getByRole('button', { name: /Ana Alumna/ }).click()
await p.screenshot({ path: '/ruta/captura.png' })
await b.close()
```

Botones útiles por nombre: `Agenda`, `Lista de espera`, `Pagos`, `Alumnos`, `Reservar`, `Inicio`, `Clases`, `Cancelar`, `Ofrecer…`, `Aceptar el hueco`.

Ojo en el shell del usuario (zsh): `pkill -f "vite preview"` puede matar tu propio shell; usa el PID. Para opciones de glob de ficheros ocultos es `setopt dotglob`, no `shopt`.

## 7. Guion para ver todos los estados

1. **Ana** → Inicio (progreso, lista de espera), Reservar, Clases, Pagos.
2. **Sara** → Panel, Agenda, Lista de espera, Pagos, Alumnos.
3. Flujo de hueco liberado: Sara cancela una práctica → Lista de espera → «Ofrecer al primero en espera» → **Carla** ve el mensaje (WhatsApp simulado) → «Aceptar el hueco». Un segundo intento muestra «Enlace no válido o ya usado».
4. **Pablo** → Mi día (cerrar práctica, evaluar) y Disponibilidad.
5. «Reiniciar demo» devuelve todo al estado inicial.

## 8. Reglas de trabajo para esta sesión

- Mantén el español en todos los textos, con tono claro y cercano; sin jerga técnica (no «RPC», no «token»).
- Cambios pequeños y comprobables: tras cada bloque, `npm run build` y una captura.
- Una sola fuente de verdad de estilos: si repites la misma combinación de clases tres veces, llévala a `kit.tsx`.
- No añadas dependencias sin necesidad (por ejemplo, una librería de iconos solo si aporta claramente; si no, SVG en línea).
- Respeta accesibilidad: foco visible, contraste AA, etiquetas en botones solo con icono, objetivos táctiles de 44 px.
- Trabaja en la rama `demo/escritorio-tauri` (PR #5). No hagas push a `main` ni fuerces nada. Confirma con el usuario antes de hacer commit o push.
- Al terminar, resume: qué cambiaste, qué capturas comparan antes y después, y qué dejaste sin hacer.

## 9. Limitaciones conocidas (no son fallos de diseño)

- La base de datos vive en memoria; al cerrar se pierde.
- No hay WhatsApp ni pagos reales: el mensaje de la lista de espera es una simulación en pantalla.
- Fechas relativas a «hoy»: los huecos disponibles cambian según el día en que se abre.
