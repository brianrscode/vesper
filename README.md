# Vesper

> Shell de escritorio para Wayland con estilo alternativo, construida con [Quickshell](https://quickshell.org).

<!-- TODO — captura principal: un screenshot de la barra con la isla abierta (o un GIF corto de la barra en uso). Es lo primero que debe ver quien entra al repo. -->

## Resumen

Vesper reemplaza la barra, el launcher, las notificaciones y la pantalla de bloqueo de tu
escritorio con una sola pieza de software. Corre sobre **Quickshell 0.3.2** y **Qt 6.12**,
y está pensada para Wayland.

Su interfaz gira alrededor de una **isla central**: un panel que cambia de forma y contenido
según lo que pidas (volumen, brillo, red, bluetooth, portapapeles, launcher, media…), en vez
de abrir ventanas sueltas por todas partes.

## Funcionalidades

### Implementadas

| Área                | Qué hace                                                                                    |
| ------------------- | ------------------------------------------------------------------------------------------- |
| Barra               | Workspaces, reloj, batería, red, bluetooth, media y system tray                             |
| Isla                | Panel central que reemplaza popups sueltos; cada vista se cierra sola o al hacer clic fuera |
| Volumen             | Control de PipeWire con OSD y soporte para dispositivos de salida                           |
| Brillo              | Por monitor, vía `brightnessctl`                                                            |
| Red                 | Wi-Fi con NetworkManager: escaneo, conexión y estado                                        |
| Bluetooth           | Emparejamiento y conexión vía BlueZ                                                         |
| Launcher            | Apps recientes, fijadas y búsqueda, con ranking propio en Python                            |
| Media               | Reproductor MPRIS con carátula y controles                                                  |
| Portapapeles        | Historial con `cliphist` y restauración con `wl-clipboard`                                  |
| Notificaciones      | Servidor de notificaciones, toasts, centro de historial y modo No Molestar                  |
| Bloqueo de pantalla | Lockscreen con PAM e integración con idle                                                   |
| Power menu          | Apagar, reiniciar, cerrar sesión, hibernar y bloquear                                       |
| Perfiles de energía | `power-profiles-daemon`, recordando el perfil elegido                                       |
| Caffeine            | Inhibe el idle mientras está activo                                                         |
| Modo nocturno       | Temperatura de color con `wl-gammarelay-rs`                                                 |

## Vista previa

<img width="800" height="500" alt="preview" src="./imgs/preview.gif" />

## Instalación

### Requisitos

- Arch Linux o Fedora.
- Wayland con niri o Hyprland (configuración Lua).

### Instalar

Un solo comando instala todo: las dependencias del sistema (incluido Quickshell), la shell y
la configuración base del compositor, usando la última versión publicada:

```bash
curl -fsSL https://raw.githubusercontent.com/brianrscode/vesper/main/install.sh | bash
```

Sin opciones y desde una terminal, el instalador abre una TUI si Python y `curses` están
disponibles. En una sola pantalla eliges la acción (Instalar, Actualizar o Solo tema SDDM), el
origen (último release, una versión o la copia local) y, al instalar, dependencias,
configuración base, compositor, keybindings y tema SDDM (Detectar pregunta solo si SDDM es tu
gestor de sesión activo). Antes de aplicar nada muestra un resumen para confirmar; Esc sale sin
cambios. Cada acción equivale a sus opciones: Actualizar es `--update` y Solo tema SDDM es
`--sddm` (más `--local`/`--version` según el origen). Si la TUI no está disponible, se usa el
flujo CLI; si falla, el instalador se detiene sin instalar nada.

Opciones (con `curl … | bash -s -- <opciones>` o `./install.sh <opciones>` desde el repo):

| Opción                | Efecto                                                                      |
| --------------------- | --------------------------------------------------------------------------- |
| `--version vX.Y.Z`    | Instala esa versión en vez de la última                                     |
| `--local [DIR]`       | Instala desde una copia local del repo (para probar cambios propios)        |
| `--update`            | Solo actualiza la shell: sin paquetes, sin `sudo` y sin tocar el compositor |
| `--skip-deps`         | No instala paquetes del sistema                                             |
| `--skip-config`       | No toca la configuración del compositor                                     |
| `--compositor NOMBRE` | Configura solo `hyprland`, `niri` o `all` (ambos); el otro queda intacto    |
| `--sddm`              | Instala o reaplica el tema de SDDM sin preguntar (solo, instala solo eso)   |
| `--no-sddm`           | No instala el tema de SDDM ni pregunta                                      |

Qué hace:

- Instala los paquetes necesarios en Arch (incluido AUR) o Fedora, incluido Quickshell, y
  verifica binarios y fuentes. Usa `sudo` en este paso.
- Copia solo la shell (`src/quickshell`), `LICENSE.md` y `version.txt` a
  `~/.local/share/vesper`. La reemplaza de una sola vez, así una actualización nunca deja
  archivos a medias.
- Crea `~/.local/bin/vesper` (ejecuta `qs -p ~/.local/share/vesper`). Ese directorio debe
  estar en tu `PATH`. Con él, `vesper` inicia la shell y `vesper ipc call …` la controla.
- Si SDDM es tu gestor de inicio de sesión, pregunta si quieres el tema de Vesper para él
  (ver [Tema de SDDM](#tema-de-sddm)).
- Si Vesper ya estaba corriendo desde esa carpeta, lo reinicia (y se asegura de que quede
  una sola instancia).

Tus ajustes, estado y caché viven fuera de la instalación (`~/.config/vesper`,
`~/.local/state/vesper`, `~/.cache/vesper`) y no se pierden al actualizar.

El instalador no activa servicios. Asegúrate de tener corriendo:

- `pipewire` + `wireplumber` (audio)
- `NetworkManager` (red)
- `bluetooth` (si usas el panel de bluetooth)
- el watcher del portapapeles: `wl-paste --watch cliphist store` (la configuración base del
  compositor ya lo inicia)

### Configuración del compositor

Al instalar, Vesper deja una configuración base completa de Hyprland (solo Lua) y de niri,
con los atajos de Vesper (por IPC: `vesper ipc call …`) y su arranque automático. Detecta
cada compositor por su configuración (`~/.config/hypr/hyprland.lua`,
`~/.config/niri/config.kdl`) o porque está instalado. Si detecta los dos, pregunta antes de
instalar nada cuál configurar (Hyprland, niri o ambos); sin terminal para preguntar configura
ambos. Con `--compositor hyprland|niri|all` no pregunta y solo toca el elegido. Por cada
compositor configurado:

1. Respalda la carpeta completa en `~/.config/vesper/backups/<fecha>/`.
2. Reemplaza los archivos base por los de Vesper:
   - Hyprland: `hyprland.lua` y `modules/` (monitores, autoarranque, variables, apariencia,
     ventanas, entrada, atajos…). Ver [`compositors/hyprland`](compositors/hyprland).
   - niri: `config.kdl` y `config/` (entrada, salidas, layout, autoarranque, atajos,
     reglas de ventana). Ver [`compositors/niri`](compositors/niri).
3. Crea, solo si no existe, tu archivo personal: `~/.config/hypr/modules/user.lua` o
   `~/.config/niri/config/user.kdl`.

La base es genérica: todos los monitores en su resolución preferida, teclado `us` y `kitty`
como terminal. Lo tuyo —monitores, distribución de teclado, programas, atajos propios— va
en `user.lua` / `user.kdl`: se carga al final (así sus valores ganan sobre la base) y el
instalador nunca lo modifica. Para recuperar algo de tu configuración anterior, cópialo
desde el respaldo a ese archivo.

Los demás archivos que tenías en esas carpetas se quedan donde estaban, pero la base ya no
los carga; el instalador los lista al terminar.

Si usas `hyprland.conf` (configuración clásica), el instalador solo avisa y no toca
`~/.config/hypr`; toma como referencia [`compositors/hyprland`](compositors/hyprland).

Para volver a tu configuración anterior, copia el respaldo encima:

```bash
cp -a ~/.config/vesper/backups/<fecha>/hypr/. ~/.config/hypr/
cp -a ~/.config/vesper/backups/<fecha>/niri/. ~/.config/niri/
```

### Tema de SDDM

Vesper incluye un tema para [SDDM](https://github.com/sddm/sddm), la pantalla de inicio de
sesión: el mismo fondo oscuro, reloj, fecha, tu foto de perfil, campo de contraseña, selector
de escritorio (Hyprland, niri…), cambio de usuario y botones de suspender, reiniciar y apagar.
El formulario aparece en el monitor principal; los demás muestran solo el fondo. Necesita
SDDM 0.21 o posterior con Qt 6 (`sddm-greeter-qt6`).

Al instalar, si SDDM es tu gestor de inicio de sesión activo, el instalador pregunta si
quieres el tema (por defecto no; sin terminal para preguntar, no lo instala). Con `--sddm`
lo instala sin preguntar y con `--no-sddm` no pregunta. Usa `sudo` para:

- Copiar el tema a `/usr/share/sddm/themes/vesper`.
- Activarlo con su propio archivo, `/etc/sddm.conf.d/zz-vesper.conf`. No modifica ningún otro
  archivo de SDDM; conserva tu tema de cursor y las variables del greeter que ya tuvieras.
- Copiar tu foto de perfil a `/var/lib/AccountsService/icons/$USER`, de donde la lee SDDM
  (no puede entrar a tu carpeta personal). Usa la imagen elegida en los ajustes de Vesper; si
  no hay, `~/.face.icon` o `~/.face`. Sin foto, se muestra la inicial de tu usuario.

El idioma sigue al del sistema (español o inglés). Para fijarlo, crea
`/usr/share/sddm/themes/vesper/theme.conf.user` con `[General]` y `language=es` (o `en`).

`--update` no toca el tema (no usa `sudo`). Para reaplicarlo tras actualizar, o para cambiar
la foto de perfil:

```bash
./install.sh --sddm                  # solo el tema (desde el último release)
./install.sh --local --sddm          # solo el tema, desde tu copia del repo
./install.sh --update --sddm         # actualiza la shell y el tema
```

Para verlo sin cerrar sesión (abre una ventana de prueba; ciérrala al terminar):

```bash
sddm-greeter-qt6 --test-mode --theme /usr/share/sddm/themes/vesper
```

Para volver al tema anterior:

```bash
sudo rm /etc/sddm.conf.d/zz-vesper.conf
```

### Actualizar

Vesper revisa los releases de GitHub cada 6 horas y avisa una vez por versión nueva. En
**Ajustes → Acerca de** ves la versión instalada y la disponible; el botón **Actualizar**
abre una terminal que ejecuta el instalador de esa versión con `--update`.

Actualizar no es instalar: `--update` solo reemplaza la shell en `~/.local/share/vesper`.
No instala paquetes, no pide `sudo` y no toca la configuración de Hyprland ni de niri, ni el
tema de SDDM (para eso, `--update --sddm`). Para actualizar a mano:

```bash
curl -fsSL https://raw.githubusercontent.com/brianrscode/vesper/main/install.sh | bash -s -- --update
```

Volver a ejecutar el comando de instalación (sin `--update`) reinstala todo, incluida la
configuración base del compositor (con un respaldo nuevo; tu `user.lua` / `user.kdl` se
conserva).

### Desarrollo sin instalar

Desde el repositorio, con recarga en caliente:

```bash
qs -p src/quickshell
```

No la ejecutes a la vez que la versión instalada. Para probar la instalación con tus
cambios: `./install.sh --local --skip-deps`.

## Stack

- **Quickshell 0.3.2** sobre **Qt 6.12** — shell, IPC, servicios y layer-shell.
- **QML** para toda la interfaz; **Python** solo para el ranking del launcher.
- D-Bus donde alcanza (`UPower`, `NetworkManager`, `BlueZ`, `MPRIS`, `power-profiles-daemon`);
  binarios externos solo cuando no hay API.

## Estructura

Cada funcionalidad es un _slice_ autocontenido (servicio + vista + estado de barra +
controller IPC), siguiendo el mismo criterio que las apps de Django:

```
src/quickshell/
├── shell.qml        # ensambla los controllers (equivalente a INSTALLED_APPS)
├── shell/           # ventana, isla y registro de modos
├── core/            # Theme, I18n, Mode, Compositor, Time
├── components/      # widgets genéricos reutilizables
└── <slice>/         # un directorio por funcionalidad (audio, network, launcher…)
```

Las reglas de convivencia entre slices y cómo añadir uno nuevo están en
[`src/quickshell/ARCHITECTURE.md`](src/quickshell/ARCHITECTURE.md).

## Desarrollo

Valida el QML con el `qmllint` de Qt 6 (el `/usr/bin/qmllint` es de Qt 5 y no sirve):

```bash
/usr/lib/qt6/bin/qmllint -I /usr/lib/qt6/qml -I src src/quickshell/shell.qml
```

El launcher tiene pruebas propias:

```bash
python -m unittest discover -s tests
```

## Documentación

- [`src/quickshell/ARCHITECTURE.md`](src/quickshell/ARCHITECTURE.md) — reglas de arquitectura.

## Licencia

Vesper se distribuye bajo la licencia [MIT](LICENSE.md).
