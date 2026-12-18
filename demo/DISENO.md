# Diseño de la demo de Clutch

Esta guía describe la entrega principal de escritorio. Las notas históricas permanecen en [CONTEXTO_DISENO.md](CONTEXTO_DISENO.md). La interfaz de Secretaría está pensada para responder primero qué pasa hoy, en qué horario y qué tarea puede resolverse a continuación. Alumno y Profesor usan pantallas móviles dentro de la ventana de escritorio.

## Identidad y superficie

Clutch conserva el gris hormigón de fondo, el asfalto en las cabeceras, las marcas de carril y el naranja de señal. El azul identifica información de agenda. La hora y la fecha anclan la carretera del día. El carril comunica ocupación, y cada práctica conserva su etiqueta y acciones legibles cuando el tramo es estrecho.

La cabecera de demo mantiene a la vista «Datos ficticios», los cuatro actores y reinicio. Secretaría organiza Hoy alrededor de la agenda y sus acciones; las vistas de lista de espera e historial distinguen huecos libres, oferta pendiente y práctica asignada. La barra se adapta a ventanas de 1024 px. Las pantallas de Ana, Carla y Pablo conservan un área móvil de lectura y acciones táctiles amplias.

## Color, texto y movimiento

Los tokens están definidos en `src/index.css`. Texto normal mantiene contraste AA sobre sus fondos. Los estados se muestran con texto e indicadores además del color. Las horas y los importes usan cifras tabulares. Las familias locales Inter y Overpass no requieren conexión a Internet.

El foco de teclado debe permanecer visible. Los botones pequeños conservan un objetivo táctil mínimo de 44 px cuando se usan en móvil. El reinicio usa un diálogo modal con el foco inicial en la opción de mantener los datos. Cancelación y ausencia piden confirmación en la propia práctica. Las transiciones respetan `prefers-reduced-motion` definido en `index.css`. No añadir movimiento decorativo a la agenda.

## Componentes y responsabilidades

`src/ui/kit.tsx` reúne controles compartidos, estados, tarjetas, iconografía y helpers de fecha. `Road.tsx` dibuja por profesor y según la duración de las filas de agenda. La lista bajo los carriles conserva las etiquetas de las prácticas cuyos tramos son estrechos. `Slots.tsx` presenta las franjas y confirma mediante la operación de reserva existente. `Secretaria.tsx`, `Alumno.tsx` y `Profesor.tsx` muestran la información permitida a cada actor. `App.tsx` organiza el selector de actor, reinicio y recorrido.

La interfaz traduce los resultados. La base local y sus RPC validan las escrituras. No se calcula el consumo del bono en el cliente. Reservar no consume crédito; cerrar una práctica completada hace que la base aplique la regla y actualice los datos derivados.

## Controles de diseño

- Conserva las franjas de agenda como representación de ocupación y estado.
- Mantén la cita próxima al inicio del portal de alumno. Distingue créditos consumidos de prácticas completadas.
- Expón el historial de la cancelación aunque la plaza se haya asignado.
- Presenta el canal de oferta como simulación y actualiza la lista desde las filas locales.
- Usa etiquetas visibles en controles. Añade `aria-label` a iconos interactivos sin texto y usa regiones de estado para los resultados.
- Mantén las fuentes locales y la aplicación utilizable sin conexión.

## Límites

No alterar migraciones, `core/` ni servicios reales como parte del diseño de demo. Los datos se reinician al comenzar una sesión. El formulario de evaluación se comprobó en Tauri Linux. El tramo del guion que pasa por Pablo muestra primero la práctica de Carla, y el recorrido manual permite cerrar y evaluar primero la práctica anterior.

## Variante glass/fluid

En Secretaría, **Hoy → Vista glass** alterna la superficie de la agenda. Conserva la fecha seleccionada, los carriles, la lista de prácticas, navegación y estado de los avisos. El diseño principal se aplica al arrancar, al reiniciar y al volver desde otro rol. La variante solo se aplica dentro de Hoy.

La variante toma el vidrio laminado de un parabrisas como referencia material. El carril permanece oscuro, los bloques naranjas mantienen su ancho horario y el panel de huecos queda por delante del plano de ocupación. El desenfoque se limita al panel de avisos. El brillo al cubrir una plaza dura 240 ms y se omite con movimiento reducido. La preferencia de contraste reforzado o de reducir transparencias aplica fondos opacos.

Las referencias públicas se consultaron con Obscura:

- La profundidad entre contenido y controles orienta la relación entre ocupación y avisos. [Presentación de Liquid Glass, Apple Newsroom](https://www.apple.com/newsroom/2025/06/apple-introduces-a-delightful-and-elegant-new-software-design/)
- La adaptación del material a lo que sucede en pantalla orienta el brillo breve de la plaza cubierta. [Meet Liquid Glass, WWDC25](https://developer.apple.com/videos/play/wwdc2025/219/)
- El uso acotado de profundidad en controles orienta el selector de día y el borde del panel de avisos. [Build a SwiftUI app with the new design, WWDC25](https://developer.apple.com/videos/play/wwdc2025/323/)
