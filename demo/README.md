# Clutch · demo local de escritorio

La demo ejecuta una autoescuela ficticia en Tauri, React y PGlite. La base local usa las migraciones de `supabase/` y las operaciones de reserva, cancelación, cierre y aceptación de oferta pasan por las RPC con validación. La oferta se presenta como aviso interno simulado. Los cobros son registros ficticios en la base local. Los datos no persisten al cerrar o reiniciar.

## Arranque

Sigue [LANZAR.md](LANZAR.md) para abrir la aplicación en navegador o en la ventana Tauri. La entrada vuelve siempre a Sara, en Hoy, con el escenario preparado. «Reiniciar demo» confirma antes de borrar los cambios de esta sesión.

## Recorrido comercial

Pulsa **Recorrido guiado**. El recorrido sigue una reserva de Ana, la cancelación en secretaría, la oferta simulada a Carla, la aceptación de Carla y la comprobación por Pablo. El panel indica el rol y la acción siguientes. Solo avanza tras confirmar las filas de la base local. Puedes salir en cualquier momento, cambiar de rol, retomar o reiniciar.

Ana reserva la franja futura del escenario con Pablo. Su bono conserva 6 créditos. Sara cancela la misma plaza desde Agenda y la ofrece a Carla desde Lista de espera. Carla acepta desde su portal. La plaza pasa a una práctica de Carla, desaparece de pendientes y la cancelación de Ana permanece en el historial. Pablo ve la nueva práctica en Mi día. Repetir la aceptación no crea una segunda práctica.

## Escenarios de prueba

Al reiniciar se preparan datos deterministas según el calendario local `Europe/Madrid`:

- **Plaza de las 16:00.** El recorrido reserva con Pablo el siguiente martes o jueves a partir de mañana. Dani está antes en la lista, pero Carla es la candidata compatible. La fecha queda fijada al arrancar la base en memoria.
- **Agenda con actividad y día vacío.** En Hoy, el día comercial muestra a Beto con Paula a las 10:30 y a Dani con Pablo a las 17:30. Pulsa cualquier día que indique cero prácticas para ver el estado vacío.
- **Sin candidato compatible.** En Agenda, cancela la práctica de Beto con Paula. En Lista de espera aparecerá la franja de las 10:30 sin candidato. Si quieres presentar solo el recorrido comercial, reinicia antes de empezar.
- **Práctica cerrable.** Al arrancar, la práctica anterior de Ana con Pablo terminó hace 45 minutos. Sigue pendiente de cierre.

Para probar la práctica anterior, entra como Pablo en Mi día. Cierra la práctica de Ana como completada y guarda una evaluación. Comprueba en el rol de Ana que el bono baja de 6 a 5 y que su progreso incorpora la nota. La reserva por sí sola mantiene el bono en 6. Reinicia para volver a la partida limpia.

## Decisiones de entrega

D01–D04 se implementan en esta demo, sin cambiar `core/`, las migraciones ni servicios de producto. El diseño principal prioriza el estado del día en Secretaría y la próxima cita en los portales móviles. El recorrido guiado muestra una asignación concreta, conserva el historial y distingue el mensaje simulado de una notificación enviada.

D05 queda aplazado. El cierre de Prompt A recomienda validar la propuesta mediante entrevistas y no recoge resultados de entrevistas que justifiquen personalización de marca. El nombre y el logo locales añaden configuración y estados para una hipótesis aún sin validar.

La marca local es «Autoescuela Demo».

## Producto final

La persistencia es en memoria. Al cerrar, se pierden los cambios. No se conectan Supabase, WhatsApp ni pagos reales. Antes de usar datos de un centro, implementar aprovisionamiento y acceso reales, restauración probada y los servicios correspondientes. La elección del proveedor del futuro agente de WhatsApp sigue en revisión.

## Comprobaciones de la entrega

| ID | Evidencia |
| --- | --- |
| D01 | Tauri Linux en 1024×700 y 1280×820. La barra mantiene roles, reinicio y aviso ficticio. Se comprobó el foco con Tab y el cambio de rol con Enter. Carla ve primero la hora confirmada. Ana distingue prácticas completadas y créditos consumidos. |
| D02 | Dos recorridos completos tras reiniciar en Tauri. Las pruebas PGlite confirmaron el primer hueco general y el hueco guiado, la cancelación en el historial, una única práctica activa a esa hora y el rechazo de la segunda aceptación del token. Los casos de día vacío y de hueco sin candidato se reprodujeron en la ventana nativa. |
| D03 | El binario de producción completó la secuencia Sara → Ana → Sara → Carla → Pablo → Sara a ambos tamaños, con IPv4 e IPv6 bloqueados para la aplicación y sus procesos. Ante el límite de reservas, el paso siguió en Ana. Se pudo salir, cancelar una cita, retomar y reservar. Los dos ensayos fueron asistidos mediante AT-SPI. Queda por hacer el ensayo de 90–120 s con un presentador nuevo. |
| D04 | En Tauri se cerró la práctica anterior, se guardó una evaluación y Ana vio 5 créditos, 4 prácticas completadas y 3 evaluaciones. El test PGlite confirma 6 → 6 al reservar, 6 → 5 al cerrar y la actualización de la evaluación y sus maniobras. |

`npm run build` y `npm run tauri build -- --bundles deb` terminaron en Ubuntu 24.04 con Node 24.23 y Rust 1.100.1. Vite emitió avisos de PGlite sobre `node:module`, `eval` y tamaño de descarga. `npm test` pasó 13 pruebas y `scripts/db-test.sh` pasó 286 aserciones en Docker con Postgres 16. En Chromium se comprobaron los cuatro actores a 320, 390, 1024 y 1280 px sin desbordamiento horizontal del documento. Windows queda pendiente.

La configuración local pide GPT‑6.2 Sol con esfuerzo medium para la sesión principal. El cliente no expone aquí el modelo ni esfuerzo efectivos de esa sesión. Se usaron perfiles nativos `architect`, `implementer`, `support`, `researcher` y `visual_qa` con las combinaciones declaradas por sus perfiles. No se activó modo rápido.

## Comparativa visual

En **Sara → Hoy → Vista glass** se puede alternar la superficie con la misma agenda. Enséñala al acabar el recorrido y deja visibles la cita de Carla y el panel de hueco cubierto. El botón conserva la fecha seleccionada al alternar y el diseño principal se recupera con el mismo control. Las referencias y decisiones están en [DISENO.md](DISENO.md#variante-glassfluid).

Capturas del binario Tauri Linux en un servidor X virtual, a 1280×820 y con las mismas prácticas iniciales. [Hoy principal](../docs/demo-capturas/prompt-b/01-hoy-principal.png) · [Hoy glass](../docs/demo-capturas/prompt-b/09-hoy-glass.png).

Más evidencia en Tauri Linux. [Aviso simulado](../docs/demo-capturas/prompt-b/02-aviso-carla.png) · [Cita de Carla](../docs/demo-capturas/prompt-b/03-cita-carla.png) · [Plaza cubierta](../docs/demo-capturas/prompt-b/04-plaza-cubierta.png) · [Progreso de Ana](../docs/demo-capturas/prompt-b/05-progreso-ana.png) · [Sin candidato compatible](../docs/demo-capturas/prompt-b/06-sin-candidato.png) · [Foco de teclado](../docs/demo-capturas/prompt-b/07-foco-1024.png) · [Error recuperable](../docs/demo-capturas/prompt-b/08-error-recuperable.png).

En Tauri, el cambio de vista mantuvo los datos con la red IP bloqueada. WebKitGTK confirmó que la animación se desactiva con movimiento reducido. Diez alternancias mediante AT-SPI tardaron 1,28 s en total, incluida la automatización. En Chromium se comprobaron el foco, el fondo opaco de contraste reforzado y muestras de contraste de texto de 5,06:1 o superiores. Quedan fuera de esta medición una auditoría completa de accesibilidad y una prueba de rendimiento prolongada.
