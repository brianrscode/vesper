# Vesper

> Shell de escritorio para Wayland con estética alternativa, construida con [Quickshell](https://quickshell.org). Funciona en **niri** y **Hyprland**.

## Vista previa
<img width="60%" alt="▶ Vista previa" src="https://github.com/user-attachments/assets/e822fcde-6967-4da9-8100-222790573d73" />

Vesper reemplaza la barra, el launcher, las notificaciones, el bloqueo de pantalla y la pantalla
de inicio de sesión con una sola pieza de software. Su interfaz gira alrededor de una **isla
central**: la barra con alas de murciélago se transforma en el panel que pidas (volumen, red,
portapapeles, launcher…) en vez de abrir ventanas sueltas.

## Funcionalidades

| Área                 | Qué hace                                                                                             |
| -------------------- | ---------------------------------------------------------------------------------------------------- |
| Barra                | Workspaces, reloj, reproductor, batería, red, bluetooth y system tray                                |
| Temas                | Estilos intercambiables para workspaces (velas, murciélagos) y reloj, desde **Ajustes → Themes**     |
| Launcher             | Búsqueda de apps, ranking por uso y búsqueda web con `?`                                             |
| Volumen y brillo     | Popups en la isla; en pantalla completa aparecen flotando sobre la app                              |
| Brillo por monitor   | Laptop con `brightnessctl` y monitores externos por DDC/CI; cada monitor recuerda su brillo          |
| Red                  | Wi-Fi y ethernet con NetworkManager; conexión escaneando un **código QR** con la cámara              |
| Bluetooth            | Búsqueda, emparejamiento y conexión vía BlueZ                                                        |
| Reproductor          | MPRIS con portada giratoria, progreso y cambio entre reproductores                                   |
| Portapapeles         | Historial de texto e imágenes, **fijados** con clic derecho y límite configurable                    |
| Notificaciones       | Servidor propio, avisos flotantes, historial (últimas 100) y No Molestar                             |
| Capturas             | Selección de región sobre la pantalla congelada, redimensionable; se guarda y se copia               |
| Bloqueo de pantalla  | Lockscreen con PAM, bloqueo por inactividad y animación opcional de murciélagos al desbloquear       |
| Power menu           | Apagar, reiniciar, cerrar sesión e hibernar manteniendo presionado; bloquear con un clic             |
| Panel central        | Calendario, perfiles de energía, cafeína, luz nocturna y No Molestar                                 |
| Tema de SDDM         | Pantalla de inicio de sesión a juego, con foto de perfil y selector de escritorio (opcional)         |
| Actualizaciones      | Aviso de versiones nuevas y botón **Actualizar** en **Ajustes → Acerca de**                          |

Idiomas: español e inglés (**Ajustes → General**).

## Instalación

**Requisitos:** Arch Linux o Fedora, y niri o Hyprland (configuración Lua).

```bash
curl -fsSL https://raw.githubusercontent.com/brianrscode/vesper/main/install.sh | bash
```

Desde una terminal, el instalador abre un menú para elegir qué hacer (instalar, actualizar o
solo el tema de SDDM), qué compositor configurar y qué partes instalar, y muestra un resumen
antes de aplicar. También acepta opciones (`curl … | bash -s -- <opciones>` o
`./install.sh <opciones>` desde el repo):

| Opción                | Efecto                                                               |
| --------------------- | -------------------------------------------------------------------- |
| `--version vX.Y.Z`    | Instala esa versión en vez de la última                              |
| `--local [DIR]`       | Instala desde una copia local del repo                               |
| `--update`            | Solo actualiza la shell: sin paquetes, sin `sudo`, sin tocar nada más |
| `--skip-deps`         | No instala paquetes del sistema                                      |
| `--skip-config`       | No toca la configuración del compositor                              |
| `--compositor NOMBRE` | Configura solo `hyprland`, `niri` o `all`                            |
| `--sddm` / `--no-sddm` | Instala (o reaplica) el tema de SDDM / no lo instala ni pregunta    |

### Qué hace

1. Instala las dependencias (incluido Quickshell) con `pacman`/AUR o `dnf`. Usa `sudo`.
2. Copia la shell a `~/.local/share/vesper` y crea el lanzador `~/.local/bin/vesper`
   (debe estar en tu `PATH`). `vesper` inicia la shell y `vesper ipc call …` la controla.
3. Respalda tu configuración del compositor en `~/.config/vesper/backups/<fecha>/` y la
   reemplaza por la base de Vesper (ver abajo).
4. Si SDDM es tu gestor de inicio de sesión, pregunta si quieres su tema.

Tus ajustes, estado y caché (`~/.config/vesper`, `~/.local/state/vesper`, `~/.cache/vesper`)
no se pierden al actualizar. El instalador no activa servicios: necesitas `pipewire` +
`wireplumber`, `NetworkManager` y, si lo usas, `bluetooth`.

### Configuración del compositor

La base de Vesper ([`compositors/`](compositors)) trae los atajos de la shell y su arranque
automático, con la misma estructura de archivos para Hyprland (`hyprland.lua` + `modules/`) y
niri (`config.kdl` + `config/`). Es genérica: monitores en su resolución preferida, teclado
`us` y `kitty` como terminal.

**Lo tuyo va en un archivo personal** que se carga al final y el instalador nunca toca:

- Hyprland: `~/.config/hypr/modules/user.lua`
- niri: `~/.config/niri/config/user.kdl`

Ahí van tus monitores, distribución de teclado, programas y atajos propios; copia lo que
quieras conservar desde el respaldo. Si usas `hyprland.conf` (configuración clásica), el
instalador no toca `~/.config/hypr`.

Para volver a tu configuración anterior:

```bash
cp -a ~/.config/vesper/backups/<fecha>/hypr/. ~/.config/hypr/
cp -a ~/.config/vesper/backups/<fecha>/niri/. ~/.config/niri/
```

### Tema de SDDM

Tema para la pantalla de inicio de sesión (SDDM 0.21+ con Qt 6). Se instala en
`/usr/share/sddm/themes/vesper` y se activa con su propio archivo,
`/etc/sddm.conf.d/zz-vesper.conf`, sin modificar otra configuración de SDDM. Tu foto de perfil
se copia a AccountsService para que SDDM pueda mostrarla.

```bash
./install.sh --sddm                                                  # instalar o reaplicar
sddm-greeter-qt6 --test-mode --theme /usr/share/sddm/themes/vesper   # vista previa
sudo rm /etc/sddm.conf.d/zz-vesper.conf                              # volver al tema anterior
```

El idioma sigue al del sistema; para fijarlo, crea
`/usr/share/sddm/themes/vesper/theme.conf.user` con `[General]` y `language=es`.

### Actualizar

Vesper revisa los releases de GitHub cada 6 horas y avisa cuando hay una versión nueva. En
**Ajustes → Acerca de**, el botón **Actualizar** abre una terminal con el instalador en modo
`--update`: reemplaza solo la shell, sin paquetes, sin `sudo` y sin tocar tu compositor ni el
tema de SDDM. A mano:

```bash
curl -fsSL https://raw.githubusercontent.com/brianrscode/vesper/main/install.sh | bash -s -- --update
```

Si una versión agrega dependencias, vuelve a ejecutar el instalador sin `--update`.

## Uso

Todo se controla con atajos que llaman a `vesper ipc call <objetivo> <acción>`; la base del
compositor ya trae los principales. Algunos ejemplos:

| Acción                  | Comando                                     |
| ----------------------- | ------------------------------------------- |
| Launcher                | `vesper ipc call launcher toggle`           |
| Portapapeles            | `vesper ipc call clipboard toggle`          |
| Captura de región       | `vesper ipc call screenshot region`         |
| Brillo de cada monitor  | `vesper ipc call brightness panel`          |
| Bloquear                | `vesper ipc call lockscreen lock`           |
| Ajustes                 | `vesper ipc call settings toggle`           |

`vesper ipc show` lista todos los objetivos y acciones disponibles.


## Licencia

Vesper se distribuye bajo la licencia [MIT](LICENSE.md).
