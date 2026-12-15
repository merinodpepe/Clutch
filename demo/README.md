# Clutch · demo de escritorio (Tauri)

Demo ejecutable de Clutch. **Postgres real en el webview** (PGlite) con las migraciones y el seed reales de `supabase/`: las reglas de negocio las aplican las RPC, los triggers y la RLS, no la interfaz. Todos los datos son ficticios (`*@demo.invalid`). No toca ningún Supabase.

## Probar
```bash
cd demo && npm install
npm run dev            # navegador en http://localhost:1420
npm run tauri dev      # ventana de escritorio (necesita Rust + libwebkit2gtk-4.1-dev)
npm run tauri build -- --bundles deb
npm test               # 9 tests contra la BD real (rol, RLS, RPC)
```
Barra superior «Ver como»: Sara (secretaría), Pablo (profesor), Ana (alumna con bono), Carla (en lista de espera). «Reiniciar demo» recarga el seed.

## Guion de 2 minutos
1. **Ana** → Reservar: reserva un hueco; «Clases restantes» no baja (el crédito se consume al cerrar la práctica).
2. **Sara** → Agenda → Cancelar una práctica → Lista de espera → «Ofrecer al primero en espera». Se genera un enlace de un solo uso (WhatsApp simulado).
3. **Carla** → «Aceptar el hueco»: reserva. Un segundo intento da «Enlace no válido o ya usado».
4. **Sara** → Pagos → «Cobrar 50 €» baja la deuda. **Pablo** → cierra y evalúa prácticas.

## Decisiones
- PGlite en vez de mocks: ejecuta `supabase/migrations/*.sql` tal cual (una sola fuente de verdad). Cambiar de actor = `set local role` + claims JWT en cada transacción.
- Errores de negocio `CL001` → texto en `src/data/errors.ts` (solo traducción).
- No se modifica `core/` ni `supabase/`.

## Comprobado
- `npm test`: 9/9. `scripts/db-test.sh` en `postgres:16`: 286 aserciones, 0 fallos.
- `tauri build` genera el `.deb` y la ventana arranca con el CSP configurado.
- Capturas en `docs/demo-capturas/`.

## Pendiente / límites
- La BD vive en memoria: se pierde al cerrar. No hay WhatsApp ni pagos reales.
- Vista profesor y caducidad real del enlace (2 h) sin test automático.
- Build de Tauri solo probado en Linux.
