# Lanzar la demo de Clutch, paso a paso

Probado en Ubuntu 24.04 con Node 24 y Rust 1.100. Todos los comandos se ejecutan en una terminal.

## 1. Requisitos

| Herramienta | Para qué | Versión probada |
|---|---|---|
| Node.js + npm | frontend y tests | 24 (vale 22 o superior) |
| Rust (rustup) | solo para la ventana de escritorio | 1.100 |
| Librerías GTK/WebKit | solo para la ventana de escritorio | `libwebkit2gtk-4.1-dev` |
| Docker | solo para `scripts/db-test.sh` (opcional) | cualquiera |

Si solo quieres verla en el navegador, necesitas únicamente Node.

### Instalación de requisitos (Ubuntu/Debian)

```bash
# Node (si no lo tienes): https://nodejs.org o con nvm
node -v && npm -v

# Rust (solo ventana de escritorio)
curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh
source "$HOME/.cargo/env"
rustc --version

# Librerías del sistema para Tauri (necesita sudo, solo ventana de escritorio)
sudo apt update
sudo apt install -y libwebkit2gtk-4.1-dev build-essential curl wget file \
  libxdo-dev libssl-dev libayatana-appindicator3-dev librsvg2-dev
```

## 2. Obtener el código

```bash
cd /home/pepe/Pepe_Flock/Clutch
git checkout demo/escritorio-tauri
cd demo
npm install
```

## 3. Opción A: verla en el navegador (la más rápida)

```bash
npm run dev
```

Abre http://localhost:1420. La primera carga tarda unos segundos mientras arranca la base de datos en el navegador.

## 4. Opción B: ventana de escritorio (Tauri)

```bash
npm run tauri dev
```

La primera vez compila Rust (varios minutos). Después abre la ventana «Clutch — demo».

### Versión de producción

```bash
npm run build                          # comprueba tipos y genera dist/
npm run tauri build -- --bundles deb   # genera el instalador .deb
```

Resultado: `src-tauri/target/release/bundle/deb/Clutch Demo_0.1.0_amd64.deb`.

```bash
# Ejecutar el binario sin instalar
./src-tauri/target/release/clutch-demo

# O instalar el .deb
sudo apt install "./src-tauri/target/release/bundle/deb/Clutch Demo_0.1.0_amd64.deb"
```

## 5. Qué ver (guion de 2 minutos)

Arriba hay una barra «Ver como»: Sara (secretaría), Pablo (profesor), Ana (alumna con bono) y Carla (en lista de espera). «Reiniciar demo» recarga los datos de partida.

1. **Ana** → Reservar → elige un hueco. «Clases restantes» no baja: el crédito se gasta al cerrar la práctica.
2. **Sara** → Agenda → Cancelar una práctica → Lista de espera → «Ofrecer al primero en espera». Genera un enlace de un solo uso (WhatsApp simulado).
3. **Carla** → «Aceptar el hueco»: queda reservada. Si pulsas otra vez, «Enlace no válido o ya usado».
4. **Sara** → Pagos → «Cobrar 50 € efectivo»: baja la deuda.
5. **Pablo** → cierra prácticas (completada / no presentado) y evalúa.

## 6. Comprobaciones

```bash
npm test                      # 9 tests contra la base de datos real
cd .. && scripts/db-test.sh   # necesita Postgres local
```

Sin Postgres instalado, con Docker:

```bash
cd /home/pepe/Pepe_Flock/Clutch
docker run --rm -v "$PWD":/repo -w /repo -e PGBIN=/usr/lib/postgresql/16/bin \
  postgres:16 bash scripts/db-test.sh
```

Resultado esperado: `Aserciones OK: 286 · Ficheros con fallo: 0`.

Capturas de referencia: `docs/demo-capturas/`.

## 7. Problemas frecuentes

| Síntoma | Causa y arreglo |
|---|---|
| `Package 'webkit2gtk-4.1' not found` | Falta `libwebkit2gtk-4.1-dev`; instálalo con el `apt` del paso 1 |
| `port 1420 is already in use` | Hay otro `npm run dev`; ciérralo o `fuser -k 1420/tcp` |
| La ventana no aparece en Hyprland/Wayland | Prueba `WEBKIT_DISABLE_COMPOSITING_MODE=1 npm run tauri dev` |
| Pantalla en blanco al abrir | Espera unos segundos: se está creando la base de datos |
| Los datos vuelven al inicio | Es normal: la base de datos vive en memoria |

## 8. Datos y límites

Todos los datos son ficticios (`*@demo.invalid`). No se conecta a ningún Supabase ni envía WhatsApp reales.

## 9. Windows, paso a paso

Pensado para Windows 10 u 11 y para quien nunca ha usado una terminal de desarrollo. Todos los comandos se escriben en **PowerShell** (menú Inicio, escribe `PowerShell` y ábrelo). No hace falta ser administrador salvo donde se indique.

### 9.1 Opción A: verla en el navegador (la más rápida)

1. Instala **Git for Windows** desde su web oficial (git-scm.com). Acepta las opciones por defecto.
2. Instala **Node.js LTS** (versión 22 o superior) desde su web oficial (nodejs.org). Acepta las opciones por defecto.
3. Cierra PowerShell y ábrelo de nuevo. Comprueba que las dos herramientas están instaladas:

```powershell
node -v
npm -v
```

Deben aparecer números de versión (`v22...` o superior para Node). Si sale "no se reconoce el término", cierra y vuelve a abrir PowerShell.

4. Descarga el código y cambia a la rama de la demo. Si es la primera vez:

```powershell
git clone https://github.com/merinodpepe/Clutch.git
cd Clutch
git checkout demo/escritorio-tauri
```

Si ya tienes el repositorio, entra en su carpeta y actualiza:

```powershell
git fetch
git checkout demo/escritorio-tauri
```

5. Entra en la carpeta de la demo, instala las dependencias y arranca:

```powershell
cd demo
npm install
npm run dev
```

6. Abre en el navegador **http://localhost:1420**. La primera carga tarda unos segundos mientras se prepara la base de datos de prueba.

Para parar la demo, pulsa `Ctrl + C` en la terminal.

### 9.2 Opción B: ventana de escritorio (Tauri)

Requiere la opción A ya hecha (Git y Node instalados). Son cuatro instalaciones más, una sola vez.

1. **Microsoft C++ Build Tools**: descárgalos desde la web oficial de Visual Studio (visualstudio.microsoft.com/visual-cpp-build-tools). En el instalador, marca la carga de trabajo **"Desarrollo para el escritorio con C++"** e instálala. Pesa varios gigas; déjalo terminar.
2. **WebView2**: ya viene en Windows 10 y 11 actualizados. Si no está, instala el **"Evergreen Bootstrapper"** oficial de Microsoft (busca "WebView2 Evergreen Bootstrapper" en la web de Microsoft Edge para desarrolladores).
3. **Rust**: descarga `rustup-init.exe` desde rustup.rs y ejecútalo. Pulsa `1` (instalación por defecto, toolchain MSVC).
4. Cierra PowerShell y ábrelo de nuevo (para que se actualice el PATH). Comprueba Rust:

```powershell
rustc --version
```

Debe aparecer una versión de Rust. Si no, reinicia el equipo y vuelve a probar.

5. En la carpeta `demo`, arranca la ventana de escritorio (el mismo comando que en la sección 4 de Linux):

```powershell
cd demo
npm install
npm run tauri dev
```

La primera vez tarda varios minutos mientras Rust compila. Después se abre la ventana de la demo.

### 9.3 Comprobaciones

Dentro de `demo`:

```powershell
npm run build
npm test
```

`npm run build` debe terminar sin errores. `npm test` ejecuta 9 tests.

### 9.4 Problemas típicos en Windows

| Síntoma | Solución |
|---|---|
| `npm` falla con "la ejecución de scripts está deshabilitada en este sistema" | Ejecuta `Set-ExecutionPolicy -Scope CurrentUser RemoteSigned` en PowerShell (no requiere administrador) y acepta con `S` |
| Errores de rutas demasiado largas durante `npm install` o al clonar | Abre PowerShell **como administrador** y ejecuta `git config --system core.longpaths true` |
| `port 1420 is already in use` | Hay otro `npm run dev` abierto. Ciérralo, o cierra la terminal donde estaba. Si no lo encuentras, reinicia el equipo |
| `npm install` muy lento | El antivirus analiza cada fichero. Espera, o excluye temporalmente la carpeta del proyecto del análisis en tu antivirus |
| `node` o `rustc` "no se reconoce" después de instalar | Cierra **todas** las terminales y abre una nueva. El PATH solo se actualiza en terminales nuevas |
| La ventana de Tauri no abre | Confirma que el paso de WebView2 está hecho y que `rustc --version` funciona en una terminal nueva |

### 9.5 Datos

Igual que en Linux: todos los datos son ficticios y viven en memoria. Al cerrar la demo se pierden y al abrirla de nuevo vuelven al inicio.
