#!/usr/bin/env bash
# Vesper - instalador.
#
# 1. Instala las dependencias del sistema (omitible con --skip-deps):
#      Arch y derivados : repos oficiales + AUR (yay/paru; instala yay-bin si falta)
#      Fedora           : dnf + COPR para quickshell y, si falta, cliphist
# 2. Instala la shell en ${XDG_DATA_HOME:-~/.local/share}/vesper desde un
#    release de GitHub (por defecto el último), un tag (--version) o una copia
#    local del repositorio (--local), y crea el lanzador ~/.local/bin/vesper.
# 3. Instala la configuración base del compositor (omitible con --skip-config;
#    --compositor hyprland|niri|all elige cuál; si detecta ambos, pregunta):
#      Hyprland : hypr/hyprland.lua + hypr/modules/*.lua (compositors/hyprland)
#      niri     : niri/config.kdl + niri/config/*.kdl    (compositors/niri)
#    Antes respalda la carpeta completa en
#    ${XDG_CONFIG_HOME:-~/.config}/vesper/backups/<fecha>/. Crea, solo si no
#    existe, el archivo personal hypr/modules/user.lua o niri/config/user.kdl
#    (se carga al final y nunca se sobrescribe).
# 4. Si SDDM es el gestor de inicio de sesión activo, pregunta si instalar el
#    tema de SDDM de Vesper (--sddm instala sin preguntar, --no-sddm no lo
#    instala). Usa sudo: copia sddm/vesper a /usr/share/sddm/themes/vesper,
#    lo activa en /etc/sddm.conf.d/zz-vesper.conf y copia tu avatar a
#    AccountsService. --sddm solo (o con --local/--version) instala únicamente
#    el tema.
#
# Con --update solo se hace el paso 2: actualiza la shell sin tocar
# dependencias ni la configuración del compositor (no usa sudo). Con
# --update --sddm también reaplica el tema de SDDM.
#
# Uso remoto:
#   curl -fsSL https://raw.githubusercontent.com/brianrscode/vesper/main/install.sh | bash
#   curl -fsSL .../install.sh | bash -s -- --version v0.9.0
#   curl -fsSL .../install.sh | bash -s -- --update --version v0.9.1
#
# No configura servicios.
#
# Fuera del alcance:
#   - El compositor (hyprland, niri, mangowm) lo instala el usuario.
#   - El watcher de cliphist y los servicios se documentan, no se configuran.
#
# Estructura inspirada en el instalador de Serpantinum (AGPL-3.0);
# implementación propia para Vesper.

set -euo pipefail

ARCH_PKGS=(
    quickshell pipewire wireplumber upower networkmanager
    bluez pam python
    brightnessctl cliphist wl-clipboard glib2 libnotify power-profiles-daemon pavucontrol libvips
    grim imagemagick xdg-utils zbar qt6-multimedia
    adwaita-fonts ttf-jetbrains-mono-nerd ttf-nerd-fonts-symbols
    base-devel git curl tar
)
# Opcionales: se instalan aparte para que un conflicto (p. ej. pipewire-pulse
# contra pulseaudio) no detenga toda la instalación.
ARCH_OPTIONAL_PKGS=(qt6-imageformats pipewire-pulse)
ARCH_AUR_PKGS=(wl-gammarelay-rs)

FEDORA_PKGS=(
    quickshell pipewire wireplumber upower NetworkManager
    bluez pam python3
    brightnessctl cliphist wl-clipboard glib2 libnotify pavucontrol vips-tools
    grim ImageMagick xdg-utils zbar qt6-qtmultimedia
    adwaita-mono-fonts curl tar unzip fontconfig
)
# Opcionales: wallpapers .webp/.avif y pavucontrol sobre PipeWire.
FEDORA_OPTIONAL_PKGS=(qt6-qtimageformats pipewire-pulseaudio)
FEDORA_COPR_QUICKSHELL="errornointernet/quickshell"
FEDORA_COPR_CLIPHIST="mecattaf/duoRPM"

REPO="brianrscode/vesper"
INSTALL_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/vesper"
BIN_DIR="$HOME/.local/bin"
CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
BACKUP_ROOT="$CONFIG_HOME/vesper/backups"

AUR_HELPER=""
MODE="release"      # release | version | local
LOCAL_DIR=""
VERSION_TAG=""
SKIP_DEPS=0
SKIP_CONFIG=0
COMPOSITOR=""       # hyprland | niri | all; vacío = detectar (y preguntar si hay ambos)
# Terminal de la que se lee la respuesta (/dev/tty sirve también con curl | bash).
PROMPT_TTY="${VESPER_PROMPT_TTY:-/dev/tty}"
UPDATE=0            # 1 = solo actualizar la shell
SDDM_CHOICE=""      # yes | no; vacío = preguntar si SDDM está activo
INSTALL_KEYBINDINGS=1
TUI_REQUESTED=1      # se desactiva cuando se pasan opciones CLI
FULL_INSTALL=0      # 1 = la TUI pidió instalación completa (aunque incluya el tema SDDM)
SRC_ROOT=""         # origen de la instalación (copia local o tarball extraído)
BACKUP_STAMP=""     # carpeta de respaldo compartida en esta ejecución
WORK_DIR=""         # descargas temporales
STAGING_DIR=""      # copia nueva antes del intercambio

# Tema de SDDM (rutas del sistema; solo se escriben con sudo).
SDDM_THEME="vesper"
SDDM_THEMES_DIR="/usr/share/sddm/themes"
SDDM_SYS_CONF_DIR="/usr/lib/sddm/sddm.conf.d"
SDDM_CONF_DIR="/etc/sddm.conf.d"
SDDM_MAIN_CONF="/etc/sddm.conf"
SDDM_CONF_NAME="zz-vesper.conf"
ACCOUNTS_DIR="/var/lib/AccountsService"

info() { printf '\033[36m[INFO]\033[0m %s\n' "$*"; }
warn() { printf '\033[33m[WARN]\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[31m[ERROR]\033[0m %s\n' "$*" >&2; exit 1; }

os_field() {
    awk -F= -v key="$1" '$1 == key { gsub(/"/, "", $2); print $2 }' /etc/os-release
}

require_sudo() {
    [ "$EUID" -ne 0 ] || die "No ejecutes como root: el script usa sudo."
    command -v sudo >/dev/null || die "Falta sudo."
    sudo -v || die "No se pudo obtener sudo."
}

ensure_aur_helper() {
    if command -v yay >/dev/null; then AUR_HELPER=yay; return; fi
    if command -v paru >/dev/null; then AUR_HELPER=paru; return; fi

    info "No hay yay ni paru; instalando yay-bin desde AUR"
    local dir
    dir="$(mktemp -d)"
    git clone --depth 1 https://aur.archlinux.org/yay-bin.git "$dir"
    ( cd "$dir" && makepkg -si --noconfirm )
    rm -rf "$dir"
    AUR_HELPER=yay
}

install_arch() {
    if pacman -Q quickshell-git >/dev/null 2>&1; then
        warn "quickshell-git instalado: puede entrar en conflicto con quickshell."
    fi

    info "Arch: paquetes de repositorios"
    sudo pacman -S --needed --noconfirm "${ARCH_PKGS[@]}" \
        || die "Falló pacman. Actualiza con 'sudo pacman -Syu' y reintenta."

    info "Arch: paquetes opcionales"
    sudo pacman -S --needed --noconfirm "${ARCH_OPTIONAL_PKGS[@]}" \
        || warn "Algunos paquetes opcionales fallaron: ${ARCH_OPTIONAL_PKGS[*]}"

    ensure_aur_helper

    info "Arch: paquetes de AUR"
    "$AUR_HELPER" -S --needed --noconfirm "${ARCH_AUR_PKGS[@]}" \
        || warn "Algunos paquetes AUR fallaron: ${ARCH_AUR_PKGS[*]}"
}

enable_copr() {
    info "Habilitando COPR $1"
    if ! dnf copr --help >/dev/null 2>&1; then
        if command -v dnf5 >/dev/null; then
            sudo dnf install -y dnf5-plugins
        else
            sudo dnf install -y dnf-plugins-core
        fi
    fi
    sudo dnf copr enable -y "$1"
}

dnf_available() {
    dnf -q list --available "$1" >/dev/null 2>&1
}

install_nerd_fonts() {
    local dir="$HOME/.local/share/fonts"
    local fonts=(JetBrainsMono NerdFontsSymbolsOnly)
    local name tmp

    for name in "${fonts[@]}"; do
        if compgen -G "$dir/$name/*.ttf" >/dev/null; then continue; fi

        info "Fedora: descargando $name"
        tmp="$(mktemp -d)"
        if curl -fsSL --retry 3 --connect-timeout 15 \
            "https://github.com/ryanoasis/nerd-fonts/releases/latest/download/$name.zip" \
            -o "$tmp/font.zip"; then
            mkdir -p "$dir/$name"
            unzip -qo "$tmp/font.zip" '*.ttf' -d "$dir/$name"
            fc-cache -f "$dir/$name" >/dev/null 2>&1 || true
        else
            warn "No se pudo descargar $name"
        fi
        rm -rf "$tmp"
    done
}

install_fedora() {
    [ ! -e /run/ostree-booted ] || die "Fedora ostree/Atomic no está soportado."

    case "$(os_field ID)" in
        rhel|centos|rocky|almalinux|ol|scientific|amzn)
            die "Solo Fedora; $(os_field ID) no está soportado." ;;
    esac

    # El quickshell de los repos de Fedora es 0.2.x; Vesper necesita 0.3.x.
    enable_copr "$FEDORA_COPR_QUICKSHELL"
    dnf_available cliphist || enable_copr "$FEDORA_COPR_CLIPHIST"

    info "Fedora: paquetes de dnf"
    sudo dnf install -y "${FEDORA_PKGS[@]}" || die "Falló dnf."

    # En Fedora 41+ puede chocar con tuned-ppd: su fallo no aborta.
    sudo dnf install -y power-profiles-daemon \
        || warn "No se pudo instalar power-profiles-daemon (¿conflicto con tuned-ppd?)."

    sudo dnf install -y "${FEDORA_OPTIONAL_PKGS[@]}" \
        || warn "Algunos paquetes opcionales fallaron: ${FEDORA_OPTIONAL_PKGS[*]}"

    install_nerd_fonts
}

verify() {
    local bin missing=()

    for bin in qs curl tar brightnessctl cliphist wl-copy gdbus python3 nmcli grim magick xdg-open zbarimg; do
        command -v "$bin" >/dev/null || missing+=("$bin")
    done

    if [ ${#missing[@]} -gt 0 ]; then
        warn "Faltan binarios: ${missing[*]}"
    else
        info "Dependencias base verificadas."
    fi

    command -v wl-gammarelay-rs >/dev/null \
        || warn "wl-gammarelay-rs no está instalado: el modo nocturno no funcionará."

    command -v vipsthumbnail >/dev/null \
        || warn "vipsthumbnail no está instalado: el selector de wallpapers no tendrá miniaturas."

    command -v notify-send >/dev/null \
        || warn "notify-send no está instalado: no habrá avisos de capturas ni de hibernación."

    fc-list 2>/dev/null | grep -qi "Symbols Nerd Font" \
        || warn "No se encontró 'Symbols Nerd Font': los iconos pueden no verse."

    info "Pendiente (no lo hace este script): habilitar pipewire/wireplumber de usuario,"
    info "NetworkManager y bluetooth; y el watcher 'wl-paste --watch cliphist store'."
}

usage() {
    cat <<EOF
Uso: install.sh [opciones]

Instala las dependencias de Vesper, la shell en:
  $INSTALL_DIR
con el lanzador $BIN_DIR/vesper, y la configuración base del compositor
(respaldando antes la tuya en $BACKUP_ROOT/<fecha>/). Si detecta Hyprland y
niri a la vez, pregunta cuál configurar; sin terminal configura los dos.

Opciones:
  --local [DIR]       Instala desde una copia local del repositorio
                      (por defecto, el directorio que contiene install.sh).
  --version vX.Y.Z    Instala ese tag desde GitHub.
  --update            Solo actualiza la shell: no instala paquetes ni toca la
                      configuración del compositor. Se combina con --version
                      o --local.
  --skip-deps         No instala paquetes del sistema.
  --skip-config       No toca la configuración de Hyprland ni de niri.
  --compositor NOMBRE Configura solo ese compositor: hyprland, niri o all
                      (ambos). El otro queda intacto y no se pregunta.
  --sddm              Instala (o reaplica) el tema de SDDM sin preguntar.
                      Solo, o con --local/--version, instala únicamente el
                      tema; con --update también actualiza la shell. Usa sudo.
  --no-sddm           No instala el tema de SDDM ni pregunta.
  -h, --help          Muestra esta ayuda.

Sin opciones y con Python/curses disponible se abre una TUI; si no, se usa
el flujo no interactivo existente.

Si SDDM es tu gestor de inicio de sesión, al instalar se pregunta si quieres
el tema de Vesper (sin terminal para preguntar, no se instala).

Sin opciones instala el último release publicado en GitHub.

Remoto:
  curl -fsSL https://raw.githubusercontent.com/$REPO/main/install.sh | bash
  curl -fsSL https://raw.githubusercontent.com/$REPO/main/install.sh | bash -s -- --version v0.9.0
  curl -fsSL https://raw.githubusercontent.com/$REPO/main/install.sh | bash -s -- --update
EOF
}

parse_args() {
    [ $# -eq 0 ] || TUI_REQUESTED=0
    while [ $# -gt 0 ]; do
        case "$1" in
            --local)
                MODE="local"
                if [ $# -gt 1 ] && [ "${2#-}" = "$2" ]; then
                    LOCAL_DIR="$2"
                    shift
                fi
                ;;
            --version)
                [ $# -gt 1 ] && [ -n "$2" ] && [ "${2#-}" = "$2" ] \
                    || die "--version necesita un tag (p. ej. v0.9.0)."
                MODE="version"
                VERSION_TAG="$2"
                case "$VERSION_TAG" in [0-9]*) VERSION_TAG="v$VERSION_TAG" ;; esac
                shift
                ;;
            --update) UPDATE=1 ;;
            --sddm)
                [ "$SDDM_CHOICE" != no ] || die "--sddm y --no-sddm no se combinan."
                SDDM_CHOICE=yes
                ;;
            --no-sddm)
                [ "$SDDM_CHOICE" != yes ] || die "--sddm y --no-sddm no se combinan."
                SDDM_CHOICE=no
                ;;
            --skip-deps) SKIP_DEPS=1 ;;
            --skip-config) SKIP_CONFIG=1 ;;
            --compositor)
                [ $# -gt 1 ] || die "--compositor necesita un valor: hyprland, niri o all."
                case "$2" in
                    hyprland|niri|all) COMPOSITOR="$2" ;;
                    *) die "--compositor no admite '$2': usa hyprland, niri o all." ;;
                esac
                shift
                ;;
            -h|--help) usage; exit 0 ;;
            *) usage >&2; die "Opción desconocida: $1" ;;
        esac
        shift
    done

    if [ -n "$COMPOSITOR" ] && { [ "$UPDATE" -eq 1 ] || [ "$SKIP_CONFIG" -eq 1 ]; }; then
        die "--compositor no se combina con --update ni con --skip-config."
    fi
}

# Ruta de tui.py junto a install.sh (ejecución desde el repositorio).
tui_path() {
    local script="${BASH_SOURCE[0]:-}" dir
    if [ -n "$script" ] && [ -f "$script" ]; then
        dir="$(cd "$(dirname "$script")" && pwd -P)"
        [ -f "$dir/tui.py" ] && { printf '%s\n' "$dir/tui.py"; return 0; }
    fi
    return 1
}

# Descarga tui.py en WORK_DIR desde la misma referencia que se instalará (el
# tag de --version o del último release); si esa versión no la trae, desde main.
# Imprime la ruta; código 1 si no se pudo descargar.
fetch_tui() {
    local dest="$WORK_DIR/tui.py" ref="" refs=()
    command -v curl >/dev/null || return 1
    case "$MODE" in
        version) refs+=("$VERSION_TAG") ;;
        release) ref="$(latest_tag 2>/dev/null)" && [ -n "$ref" ] && refs+=("$ref") ;;
    esac
    refs+=(main)
    for ref in "${refs[@]}"; do
        if curl -fsSL --retry 3 --connect-timeout 15 \
            "https://raw.githubusercontent.com/$REPO/$ref/tui.py" -o "$dest" 2>/dev/null; then
            printf '%s\n' "$dest"
            return 0
        fi
    done
    rm -f "$dest"
    return 1
}

# 0 si hay una terminal real para la TUI (curses no funciona con archivos).
tui_tty_ok() {
    { exec 3<"$PROMPT_TTY"; } 2>/dev/null || return 1
    if [ -t 3 ]; then exec 3<&-; return 0; fi
    exec 3<&-
    return 1
}

# 0 si "Repositorio local" tiene sentido: install.sh está dentro del repositorio.
tui_local_available() {
    local script="${BASH_SOURCE[0]:-}"
    [ "$MODE" = local ] && return 0
    [ -n "$script" ] && [ -f "$script" ] \
        && [ -f "$(dirname "$script")/src/quickshell/shell.qml" ]
}

# Traduce la selección de la TUI (JSON) a las mismas variables que dejan las
# opciones de línea de comandos:
#   update  = --update [--local | --version TAG]
#   sddm    = --sddm   [--local | --version TAG]
#   install = instalación normal con --skip-deps, --skip-config,
#             --compositor, keybindings y --sddm/--no-sddm (detect = preguntar)
apply_tui_result() {
    local file="$1" lines key value
    local action="" source="" version="" deps=yes config=yes compositor=auto
    local keybindings=yes sddm=detect

    lines="$(python3 - "$file" <<'PY'
import json, sys
data = json.load(open(sys.argv[1], encoding="utf-8"))
if not isinstance(data, dict):
    sys.exit(1)
for key, value in data.items():
    value = str(value)
    if "\n" in value or "\n" in key or "=" in key:
        sys.exit(1)
    print(f"{key}={value}")
PY
)" || die "La TUI devolvió una selección ilegible; no se instaló nada."

    while IFS='=' read -r key value; do
        case "$key" in
            action) action="$value" ;;
            source) source="$value" ;;
            version) version="$value" ;;
            install_deps) deps="$value" ;;
            install_config) config="$value" ;;
            compositor) compositor="$value" ;;
            install_keybindings) keybindings="$value" ;;
            install_sddm) sddm="$value" ;;
        esac
    done <<< "$lines"

    case "$source" in
        release|local) VERSION_TAG="" ;;
        version)
            case "$version" in [0-9]*) version="v$version" ;; esac
            [[ "$version" =~ ^v[0-9A-Za-z._-]+$ ]] || die "La TUI devolvió una versión no válida: '$version'."
            VERSION_TAG="$version"
            ;;
        *) die "La TUI devolvió un origen desconocido: '$source'." ;;
    esac
    MODE="$source"

    # Punto de partida: lo mismo que sin opciones.
    UPDATE=0; SKIP_DEPS=0; SKIP_CONFIG=0; COMPOSITOR=""; SDDM_CHOICE=""
    INSTALL_KEYBINDINGS=1; FULL_INSTALL=0
    case "$action" in
        update) UPDATE=1 ;;
        sddm) SDDM_CHOICE=yes ;;
        install)
            FULL_INSTALL=1
            [ "$deps" = yes ] || SKIP_DEPS=1
            case "$compositor" in
                auto) ;;
                hyprland|niri|all) COMPOSITOR="$compositor" ;;
                none) config=no ;;
                *) die "La TUI devolvió un compositor desconocido: '$compositor'." ;;
            esac
            if [ "$config" != yes ]; then
                SKIP_CONFIG=1
                COMPOSITOR=""
            fi
            [ "$keybindings" = yes ] || INSTALL_KEYBINDINGS=0
            case "$sddm" in
                yes|no) SDDM_CHOICE="$sddm" ;;
                detect) ;;
                *) die "La TUI devolvió una opción de SDDM desconocida: '$sddm'." ;;
            esac
            ;;
        *) die "La TUI devolvió una acción desconocida: '$action'." ;;
    esac
}

# Sin opciones y con terminal, abre la TUI. Si no se puede abrir (sin Python,
# curses o terminal), sigue con el flujo de siempre. Si el usuario cancela,
# termina sin cambios; si la TUI falla, aborta sin instalar nada.
run_tui() {
    local tui result tui_rc=0 tui_args
    [ "$TUI_REQUESTED" -eq 1 ] || return 0
    tui_tty_ok || return 0
    command -v python3 >/dev/null || return 0
    python3 -c 'import curses' >/dev/null 2>&1 || return 0
    [ -n "$WORK_DIR" ] || WORK_DIR="$(mktemp -d)"
    tui="$(tui_path || fetch_tui || true)"
    if [ -z "$tui" ]; then
        warn "No se pudo obtener la TUI; se sigue con el instalador sin interfaz."
        return 0
    fi

    result="$WORK_DIR/tui-result.json"
    tui_args=(--result "$result")
    if tui_local_available; then tui_args+=(--local-available); fi
    python3 "$tui" "${tui_args[@]}" <"$PROMPT_TTY" >"$PROMPT_TTY" || tui_rc=$?
    case "$tui_rc" in
        0) ;;
        2) info "Instalación cancelada: no se cambió nada."; exit 0 ;;
        *) die "La TUI terminó con un error (código $tui_rc); no se instaló nada. Vuelve a intentarlo o usa las opciones (install.sh --help)." ;;
    esac
    [ -s "$result" ] || die "La TUI no devolvió ninguna selección; no se instaló nada."
    apply_tui_result "$result"
}

# 0 si se pidió solo el tema de SDDM: --sddm sin --update, --skip-deps,
# --skip-config ni --compositor (--local y --version solo eligen el origen).
# La acción "Instalar" de la TUI con el tema SDDM nunca es solo el tema.
sddm_only() {
    [ "$FULL_INSTALL" -eq 0 ] && [ "$SDDM_CHOICE" = yes ] && [ "$UPDATE" -eq 0 ] && [ "$SKIP_DEPS" -eq 0 ] \
        && [ "$SKIP_CONFIG" -eq 0 ] && [ -z "$COMPOSITOR" ]
}

install_deps() {
    require_sudo

    if command -v pacman >/dev/null; then
        install_arch
    elif command -v dnf >/dev/null; then
        local id like
        id="$(os_field ID)"
        like="$(os_field ID_LIKE)"
        case " $id $like " in
            *" fedora "*) install_fedora ;;
            *) die "dnf detectado, pero $id no es Fedora." ;;
        esac
    else
        die "Distribución no soportada: se esperaba pacman o dnf."
    fi

    verify
}

cleanup() {
    # Si se interrumpió entre los dos renombrados, devolver la instalación anterior.
    if [ -n "${INSTALL_DIR:-}" ] && [ ! -e "$INSTALL_DIR" ] && [ -e "$INSTALL_DIR.old.$$" ]; then
        mv "$INSTALL_DIR.old.$$" "$INSTALL_DIR" || true
    fi
    [ -z "$STAGING_DIR" ] || rm -rf "$STAGING_DIR"
    [ -z "$WORK_DIR" ] || rm -rf "$WORK_DIR"
}

# Directorio del repositorio local; imprime la ruta absoluta.
resolve_local_source() {
    local dir="$LOCAL_DIR" script

    if [ -z "$dir" ]; then
        script="${BASH_SOURCE[0]:-}"
        [ -n "$script" ] && [ -f "$script" ] \
            || die "--local sin DIR requiere ejecutar install.sh desde el repositorio."
        dir="$(dirname "$script")"
    fi

    [ -d "$dir" ] || die "No existe el directorio: $dir"
    dir="$(cd "$dir" && pwd -P)"
    [ -f "$dir/src/quickshell/shell.qml" ] \
        || die "$dir no es un repositorio de Vesper (falta src/quickshell/shell.qml)."
    printf '%s\n' "$dir"
}

latest_tag() {
    local json="$WORK_DIR/latest.json" code
    code="$(curl -sSL --retry 3 --connect-timeout 15 -o "$json" -w '%{http_code}' \
        -H 'Accept: application/vnd.github+json' \
        "https://api.github.com/repos/$REPO/releases/latest")" \
        || die "No se pudo consultar GitHub (¿sin conexión?)."

    case "$code" in
        200) ;;
        404) die "Todavía no hay releases publicados; usa --local" ;;
        *) die "GitHub respondió HTTP $code al consultar el último release." ;;
    esac

    sed -n 's/.*"tag_name"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "$json" | head -n 1
}

# Descarga y extrae el tarball del tag; imprime la raíz extraída.
fetch_tag() {
    local tag="$1" tarball="$WORK_DIR/vesper.tar.gz" code root
    info "Descargando Vesper $tag" >&2
    code="$(curl -sSL --retry 3 --connect-timeout 15 -o "$tarball" -w '%{http_code}' \
        "https://github.com/$REPO/archive/refs/tags/$tag.tar.gz")" \
        || die "No se pudo descargar $tag (¿sin conexión?)."

    case "$code" in
        200) ;;
        404) die "No existe el tag $tag en github.com/$REPO." ;;
        *) die "GitHub respondió HTTP $code al descargar $tag." ;;
    esac

    mkdir -p "$WORK_DIR/src"
    tar -xzf "$tarball" -C "$WORK_DIR/src" || die "El archivo descargado de $tag está dañado."
    root="$(find "$WORK_DIR/src" -mindepth 1 -maxdepth 1 -type d | head -n 1)"
    [ -n "$root" ] && [ -f "$root/src/quickshell/shell.qml" ] \
        || die "El tag $tag no contiene src/quickshell/shell.qml."
    printf '%s\n' "$root"
}

# Copia a STAGING_DIR solo lo que necesita el usuario final.
stage_files() {
    local src="$1"
    tar -C "$src/src/quickshell" \
        --exclude='__pycache__' --exclude='*.pyc' --exclude='ARCHITECTURE.md' \
        -cf - . | tar -C "$STAGING_DIR" -xf - \
        || die "No se pudieron copiar los archivos de la shell."

    if [ -f "$src/LICENSE.md" ]; then
        cp "$src/LICENSE.md" "$STAGING_DIR/"
    else
        warn "El origen no tiene LICENSE.md."
    fi
    if [ -f "$src/version.txt" ]; then
        cp "$src/version.txt" "$STAGING_DIR/"
    else
        warn "El origen no tiene version.txt."
    fi
    [ -f "$STAGING_DIR/shell.qml" ] || die "La copia preparada no contiene shell.qml."
}

# Sustituye INSTALL_DIR por STAGING_DIR con renombrados en el mismo sistema de archivos.
swap_install() {
    local old="$INSTALL_DIR.old.$$"

    if [ -e "$INSTALL_DIR" ] || [ -L "$INSTALL_DIR" ]; then
        mv "$INSTALL_DIR" "$old" || die "No se pudo mover la instalación anterior."
    fi
    if ! mv "$STAGING_DIR" "$INSTALL_DIR"; then
        if [ -e "$old" ] || [ -L "$old" ]; then mv "$old" "$INSTALL_DIR"; fi
        die "No se pudo colocar la nueva instalación; se restauró la anterior."
    fi
    STAGING_DIR=""
    rm -rf "$old"
}

# Deja en SRC_ROOT el origen: la copia local o el tarball descargado.
fetch_source() {
    local src tag

    [ -n "$WORK_DIR" ] || WORK_DIR="$(mktemp -d)"
    case "$MODE" in
        local)
            src="$(resolve_local_source)"
            info "Instalando desde la copia local $src"
            ;;
        version|release)
            command -v curl >/dev/null || die "Falta curl."
            command -v tar >/dev/null || die "Falta tar."
            if [ "$MODE" = release ]; then
                tag="$(latest_tag)"
                [ -n "$tag" ] || die "No se pudo leer el tag del último release."
            else
                tag="$VERSION_TAG"
            fi
            src="$(fetch_tag "$tag")"
            ;;
    esac

    SRC_ROOT="$src"
}

install_shell() {
    [ -n "$SRC_ROOT" ] || fetch_source
    mkdir -p "$(dirname "$INSTALL_DIR")"
    STAGING_DIR="$INSTALL_DIR.new.$$"
    mkdir "$STAGING_DIR" || die "No se pudo crear $STAGING_DIR."
    stage_files "$SRC_ROOT"
    swap_install

    info "Vesper $(cat "$INSTALL_DIR/version.txt" 2>/dev/null || echo '?') instalado en $INSTALL_DIR"
}

shell_quote() {
    printf "'%s'" "$(printf '%s' "$1" | sed "s/'/'\\\\''/g")"
}

install_wrapper() {
    local wrapper="$BIN_DIR/vesper" tmp
    mkdir -p "$BIN_DIR"
    tmp="$BIN_DIR/.vesper.new.$$"
    {
        printf '#!/bin/sh\n'
        printf '# Lanzador de Vesper (generado por install.sh).\n'
        printf 'exec qs -p %s "$@"\n' "$(shell_quote "$INSTALL_DIR")"
    } > "$tmp"
    chmod 755 "$tmp"
    mv "$tmp" "$wrapper"
    info "Lanzador creado: $wrapper"

    case ":$PATH:" in
        *":$BIN_DIR:"*) ;;
        *) warn "$BIN_DIR no está en tu PATH; agrégalo para ejecutar 'vesper'." ;;
    esac
}

# PIDs de las instancias de quickshell que usan INSTALL_DIR (y solo esa ruta),
# de la más antigua a la más reciente.
running_pids() {
    command -v qs >/dev/null || return 0
    command -v python3 >/dev/null || return 0
    qs list --all --json 2>/dev/null | python3 -c '
import json, os, sys
target = os.path.realpath(os.path.join(sys.argv[1], "shell.qml"))
try:
    data = json.load(sys.stdin)
except ValueError:
    sys.exit(0)
found = []
for inst in data if isinstance(data, list) else []:
    path = inst.get("config_path", "")
    if path and os.path.realpath(path) == target and inst.get("pid"):
        found.append((str(inst.get("launch_time", "")), int(inst["pid"])))
for _, pid in sorted(found):
    print(pid)
' "$INSTALL_DIR" || true
}

# Deja una sola instancia de Vesper: si hay varias (p. ej. la que inició el
# compositor y la que inició el instalador), cierra todas menos la más reciente.
ensure_single_instance() {
    local pids="" count pid i

    for i in 1 2 3 4 5 6 7 8 9 10; do
        pids="$(running_pids)"
        [ -z "$pids" ] || break
        sleep 0.5
    done
    count="$(printf '%s\n' "$pids" | grep -c .)" || true
    [ "$count" -gt 1 ] || return 0

    warn "Había $count instancias de Vesper; se deja solo la más reciente."
    for pid in $(printf '%s\n' "$pids" | sed '$d'); do
        qs kill --pid "$pid" >/dev/null 2>&1 || kill "$pid" 2>/dev/null || true
    done
}

restart_shell() {
    local pids pid i
    pids="$(running_pids)"

    if [ -z "$pids" ]; then
        info "Para iniciar Vesper ejecuta: vesper  (o: qs -p '$INSTALL_DIR' -d)"
        return
    fi

    info "Reiniciando Vesper"
    for pid in $pids; do
        qs kill --pid "$pid" >/dev/null 2>&1 || kill "$pid" 2>/dev/null || true
        for i in 1 2 3 4 5 6 7 8 9 10; do
            kill -0 "$pid" 2>/dev/null || break
            sleep 0.5
        done
    done
    if ! qs -p "$INSTALL_DIR" -d >/dev/null 2>&1; then
        warn "No se pudo reiniciar Vesper; ejecuta: vesper"
        return
    fi
    ensure_single_instance
}

# ---------------------------------------------------------------------------
# Configuración del compositor (solo al instalar, nunca con --update)
# ---------------------------------------------------------------------------

# Respalda la carpeta completa del compositor ($1) antes de cambiarla.
backup_config_dir() {
    local dir="$1" dest

    if [ -z "$BACKUP_STAMP" ]; then
        BACKUP_STAMP="$(date +%Y%m%d-%H%M%S)"
        [ ! -e "$BACKUP_ROOT/$BACKUP_STAMP" ] || BACKUP_STAMP="$BACKUP_STAMP-$$"
    fi
    dest="$BACKUP_ROOT/$BACKUP_STAMP/$(basename "$dir")"
    mkdir -p "$dest" || die "No se pudo crear la carpeta de respaldo $dest."
    # -L copia el contenido real aunque la configuración use enlaces simbólicos (dotfiles).
    cp -RL --preserve=mode,timestamps "$dir/." "$dest/" \
        || die "No se pudo respaldar $dir; no se cambió nada."
    info "Respaldo de $dir en $dest"
}

# Encabezado de user.lua / user.kdl. $1: prefijo de comentario, $2: respaldo o "".
user_file_header() {
    local c="$1" backup="$2"
    printf '%s Ajustes personales. Se carga al final, así que lo que pongas aquí gana\n' "$c"
    printf '%s sobre la configuración base de Vesper. El instalador nunca modifica\n' "$c"
    printf '%s este archivo; los archivos base de Vesper sí se reemplazan al reinstalar.\n' "$c"
    printf '%s\n' "$c"
    printf '%s Aquí van tus monitores, distribución de teclado, programas y atajos propios.\n' "$c"
    if [ -n "$backup" ]; then
        printf '%s\n%s Tu configuración anterior quedó respaldada en:\n' "$c" "$c"
        printf '%s   %s\n' "$c" "$backup"
        printf '%s Copia aquí lo que quieras conservar.\n' "$c"
    fi
}

user_file_example() {
    case "$1" in
        hyprland) cat <<'EOF'
--
-- Ejemplos:
-- hl.monitor({ output = "HDMI-A-1", mode = "2560x1080@60", position = "0x0", scale = 1 })
-- hl.config({ input = { kb_layout = "latam" } })
-- hl.bind("SUPER + E", hl.dsp.exec_cmd("nautilus"))
EOF
            ;;
        niri) cat <<'EOF'
//
// Ejemplos:
// output "HDMI-A-1" {
//     mode "2560x1080@60"
//     position x=0 y=0
// }
// input {
//     keyboard {
//         xkb {
//             layout "latam"
//         }
//     }
// }
// binds {
//     Mod+E { spawn "nautilus"; }
// }
EOF
            ;;
    esac
}

# Instala la configuración base de un compositor.
#   $1 nombre (hyprland | niri)   $2 carpeta destino
#   $3 user file relativo         $4 extensión de los archivos que carga el compositor
# Deja en BASE_LIST los archivos base (relativos) y en WRITTEN los creados desde
# cero, para poder deshacer.
BASE_LIST=""
WRITTEN=()
install_base_config() {
    local name="$1" dir="$2" user_rel="$3" ext="$4" comment
    local src="$SRC_ROOT/compositors/$name" backup="" rel f base_list
    WRITTEN=()

    [ "$name" = niri ] && comment="//" || comment="--"

    if [ -d "$dir" ] && [ -n "$(ls -A "$dir" 2>/dev/null)" ]; then
        backup_config_dir "$dir"
        backup="$BACKUP_ROOT/$BACKUP_STAMP/$(basename "$dir")"
    fi

    if [ "$INSTALL_KEYBINDINGS" -eq 1 ]; then
        base_list="$(cd "$src" && find . -type f | sed 's#^\./##' | sort)"
    else
        base_list="$(cd "$src" && find . -type f \
            ! -path './modules/keybindings.lua' ! -path './config/keybinds.kdl' \
            | sed 's#^\./##' | sort)"
    fi
    while IFS= read -r rel; do
        f="$dir/$rel"
        [ -e "$f" ] || [ -L "$f" ] || WRITTEN+=("$f")
        mkdir -p "$(dirname "$f")"
        # --remove-destination: si era un enlace (dotfiles) se reemplaza el enlace,
        # sin escribir a través de él en el archivo original.
        cp --remove-destination "$src/$rel" "$f" || die "No se pudo escribir $f."
    done <<< "$base_list"
    BASE_LIST="$base_list"
    if [ "$INSTALL_KEYBINDINGS" -eq 0 ]; then
        case "$name" in
            hyprland) sed -i '/require("modules\.keybindings")/d' "$dir/hyprland.lua" ;;
            niri) sed -i '/include "config\/keybinds\.kdl"/d' "$dir/config.kdl" ;;
        esac
    fi
    info "$name: configuración base de Vesper instalada en $dir"

    f="$dir/$user_rel"
    if [ -e "$f" ] || [ -L "$f" ]; then
        info "$name: se conserva tu $f"
    else
        { user_file_header "$comment" "$backup"; user_file_example "$name"; } > "$f" \
            || die "No se pudo crear $f."
        WRITTEN+=("$f")
        info "$name: creado $f para tus ajustes personales"
    fi

    # Archivos del usuario que la base ya no carga: se dejan, pero se avisa.
    local others
    others="$(cd "$dir" && find . \( -type f -o -type l \) -name "*.$ext" | sed 's#^\./##' | sort \
        | grep -vxF -e "$user_rel" -f <(printf '%s\n' "$base_list") || true)"
    if [ -n "$others" ]; then
        warn "$name: estos archivos siguen en $dir pero la configuración base ya no los carga;"
        warn "copia lo que necesites a $f:"
        printf '%s\n' "$others" | while IFS= read -r rel; do warn "    $rel"; done
    fi
}

configure_hyprland() {
    local dir="$CONFIG_HOME/hypr"

    if [ ! -f "$dir/hyprland.lua" ] && [ -f "$dir/hyprland.conf" ]; then
        warn "Hyprland: solo se admite la configuración en Lua (hyprland.lua);"
        warn "no se tocó $dir. La configuración base de referencia está en"
        warn "https://github.com/$REPO/tree/main/compositors/hyprland"
        return
    fi
    if [ ! -f "$SRC_ROOT/compositors/hyprland/hyprland.lua" ]; then
        warn "Esta versión no trae configuración base de Hyprland; se omite."
        return
    fi
    install_base_config hyprland "$dir" modules/user.lua lua
}

configure_niri() {
    local dir="$CONFIG_HOME/niri" backup f rel

    if [ ! -f "$SRC_ROOT/compositors/niri/config.kdl" ]; then
        warn "Esta versión no trae configuración base de niri; se omite."
        return
    fi
    install_base_config niri "$dir" config/user.kdl kdl

    if ! command -v niri >/dev/null; then
        warn "niri no está en el PATH: no se pudo validar $dir/config.kdl."
        return
    fi
    if niri validate -c "$dir/config.kdl" >/dev/null 2>&1; then
        info "niri: configuración válida (niri validate)."
        return
    fi

    # Deshacer: quitar lo creado desde cero y devolver los archivos base que existían.
    warn "niri rechazó la configuración nueva: $(niri validate -c "$dir/config.kdl" 2>&1 | tail -n 1)"
    backup="$BACKUP_ROOT/$BACKUP_STAMP/niri"
    for f in "${WRITTEN[@]}"; do rm -f "$f"; done
    if [ -n "$BACKUP_STAMP" ] && [ -d "$backup" ]; then
        while IFS= read -r rel; do
            [ -e "$backup/$rel" ] || continue
            cp --preserve=mode,timestamps --remove-destination "$backup/$rel" "$dir/$rel" \
                || die "No se pudo restaurar $dir/$rel desde $backup."
        done <<< "$BASE_LIST"
        warn "Se restauró tu configuración de niri desde $backup"
    else
        warn "Se quitó la configuración base de niri."
    fi
}

has_hyprland() {
    [ -f "$CONFIG_HOME/hypr/hyprland.lua" ] || [ -f "$CONFIG_HOME/hypr/hyprland.conf" ] \
        || command -v hyprctl >/dev/null || command -v Hyprland >/dev/null
}

has_niri() {
    [ -f "$CONFIG_HOME/niri/config.kdl" ] || command -v niri >/dev/null
}

# Pregunta por la terminal qué compositor configurar; deja la respuesta en COMPOSITOR.
# Sin terminal no pregunta y configura ambos (comportamiento anterior).
ask_compositor() {
    local answer

    if ! { exec 3<"$PROMPT_TTY"; } 2>/dev/null; then
        warn "Se detectaron Hyprland y niri y no hay terminal para preguntar: se configuran ambos."
        warn "Usa --compositor hyprland|niri para tocar solo uno."
        COMPOSITOR=all
        return
    fi
    info "Se detectaron Hyprland y niri. ¿Qué compositor quieres configurar?"
    info "  1) hyprland   2) niri   3) all (ambos)"
    while :; do
        printf 'Compositor [1-3]: '
        if ! IFS= read -r answer <&3; then
            exec 3<&-
            echo
            die "No se eligió compositor; vuelve a ejecutar con --compositor hyprland|niri|all."
        fi
        answer="$(printf '%s' "$answer" | tr -d '[:space:]' | tr '[:upper:]' '[:lower:]')"
        case "$answer" in
            1|hyprland) COMPOSITOR=hyprland ;;
            2|niri) COMPOSITOR=niri ;;
            3|all|ambos) COMPOSITOR=all ;;
            *) warn "Respuesta no válida: '$answer'."; continue ;;
        esac
        break
    done
    exec 3<&-
}

# Decide qué compositor configurar antes de instalar nada (puede preguntar).
# COMPOSITOR queda vacío si no se detecta ninguno.
resolve_compositor() {
    [ -z "$COMPOSITOR" ] || return 0
    if has_hyprland && has_niri; then
        ask_compositor
    elif has_hyprland; then
        COMPOSITOR=hyprland
    elif has_niri; then
        COMPOSITOR=niri
    fi
}

configure_compositor() {
    case "$COMPOSITOR" in
        "") info "No se encontró Hyprland ni niri; no se instaló configuración del compositor." ;;
        hyprland) configure_hyprland ;;
        niri) configure_niri ;;
        all) configure_hyprland; configure_niri ;;
    esac
}

# ---------------------------------------------------------------------------
# Tema de SDDM (pregunta al instalar; --sddm / --no-sddm; nunca con --update solo)
# ---------------------------------------------------------------------------

sddm_active() {
    command -v systemctl >/dev/null || return 1
    [ "$(systemctl show -p Id --value display-manager.service 2>/dev/null)" = "sddm.service" ]
}

# Pregunta por la terminal si instalar el tema; deja yes/no en SDDM_CHOICE.
# Sin terminal, o sin respuesta, no se instala.
ask_sddm() {
    local answer=""

    if ! { exec 3<"$PROMPT_TTY"; } 2>/dev/null; then
        info "SDDM detectado y no hay terminal para preguntar: no se instala su tema."
        info "Para instalarlo más tarde: install.sh --sddm"
        SDDM_CHOICE=no
        return
    fi
    info "Tu gestor de inicio de sesión es SDDM. Vesper incluye un tema para él"
    info "(se instala con sudo en $SDDM_THEMES_DIR/$SDDM_THEME)."
    printf '¿Instalar el tema de SDDM de Vesper? [s/N]: '
    IFS= read -r answer <&3 || answer=""
    exec 3<&-
    answer="$(printf '%s' "$answer" | tr -d '[:space:]' | tr '[:upper:]' '[:lower:]')"
    case "$answer" in
        s|si|sí|y|yes) SDDM_CHOICE=yes ;;
        *) SDDM_CHOICE=no; info "No se instala el tema de SDDM (puedes hacerlo luego con --sddm)." ;;
    esac
}

# Decide si instalar el tema antes de instalar nada (puede preguntar).
resolve_sddm() {
    [ -z "$SDDM_CHOICE" ] || return 0
    if [ "$UPDATE" -eq 1 ]; then
        SDDM_CHOICE=no
    elif sddm_active; then
        ask_sddm
    else
        SDDM_CHOICE=no
    fi
}

# Valor de KEY en [SECTION] de un archivo de configuración de SDDM.
# Imprime el último valor; código 1 si la clave no aparece.
ini_get() {
    awk -v sec="[$2]" -v key="$3" '
        /^[[:space:]]*[#;]/ { next }
        /^[[:space:]]*\[/ { cur = $0; gsub(/[[:space:]]/, "", cur); next }
        cur == sec {
            line = $0
            sub(/^[[:space:]]+/, "", line)
            if (line ~ ("^" key "[[:space:]]*=")) {
                val = line
                sub(/^[^=]*=[[:space:]]*/, "", val)
                sub(/[[:space:]\r]+$/, "", val)
                found = 1
            }
        }
        END { if (found) print val; exit !found }' "$1" 2>/dev/null
}

# Archivos de configuración de SDDM de menor a mayor prioridad, sin el de Vesper.
sddm_config_files() {
    local f
    for f in "$SDDM_SYS_CONF_DIR"/* "$SDDM_CONF_DIR"/*; do
        [ -f "$f" ] && [ "$f" != "$SDDM_CONF_DIR/$SDDM_CONF_NAME" ] && printf '%s\n' "$f"
    done
    [ ! -f "$SDDM_MAIN_CONF" ] || printf '%s\n' "$SDDM_MAIN_CONF"
}

# Valor efectivo de SECTION/KEY sin contar el archivo de Vesper; código 1 si no está.
sddm_effective() {
    local f value="" found=1 v
    while IFS= read -r f; do
        if v="$(ini_get "$f" "$1" "$2")"; then
            value="$v"
            found=0
        fi
    done < <(sddm_config_files)
    printf '%s\n' "$value"
    return "$found"
}

# Añade QML_XHR_ALLOW_FILE_READ=1 (lectura de la batería) a la lista de
# variables del greeter ($1, separada por comas) sin perder las que ya hay.
greeter_env_merge() {
    local env="$1" var="QML_XHR_ALLOW_FILE_READ=1"
    case ",$env," in
        *",$var,"*) printf '%s\n' "$env" ;;
        ",,") printf '%s\n' "$var" ;;
        *) printf '%s,%s\n' "${env%,}" "$var" ;;
    esac
}

# Contenido de zz-vesper.conf. $1: GreeterEnvironment, $2: CursorTheme (o vacío).
sddm_vesper_conf() {
    printf '# Generado por el instalador de Vesper. Para volver al tema anterior:\n'
    printf '#   sudo rm %s\n\n' "$SDDM_CONF_DIR/$SDDM_CONF_NAME"
    printf '[General]\nGreeterEnvironment=%s\n\n' "$1"
    printf '[Theme]\nCurrent=%s\n' "$SDDM_THEME"
    [ -z "$2" ] || printf 'CursorTheme=%s\n' "$2"
}

# Pone Icon=$1 en la sección [User] de un archivo de AccountsService (entrada
# por stdin, resultado por stdout). Conserva las demás claves y secciones; si
# no hay sección [User], la crea.
accounts_set_icon() {
    awk -v icon="$1" '
        function add() { if (in_user && !done) { print "Icon=" icon; done = 1 } }
        /^[[:space:]]*\[.*\][[:space:]]*$/ {
            add()
            in_user = ($0 ~ /^[[:space:]]*\[User\][[:space:]]*$/)
            if (in_user) seen = 1
            print
            next
        }
        in_user && /^[[:space:]]*Icon[[:space:]]*=/ {
            if (!done) { print "Icon=" icon; done = 1 }
            next
        }
        { print }
        END {
            add()
            if (!seen) {
                if (NR > 0) print ""
                print "[User]"
                print "Icon=" icon
            }
        }'
}

# Imagen de perfil del usuario: avatarPath de los ajustes de Vesper, si no
# ~/.face.icon y si no ~/.face. Código 1 si no hay ninguna legible.
user_avatar() {
    local settings="$CONFIG_HOME/vesper/settings.json" path="" f

    if [ -f "$settings" ] && command -v python3 >/dev/null; then
        path="$(python3 -c '
import json, os, sys
from urllib.parse import unquote, urlparse
try:
    with open(sys.argv[1]) as fh:
        p = json.load(fh).get("avatarPath") or ""
except (OSError, ValueError, AttributeError):
    sys.exit(0)
if not isinstance(p, str):
    sys.exit(0)
if p.startswith("file://"):
    p = unquote(urlparse(p).path)
print(os.path.expanduser(p))
' "$settings" 2>/dev/null)" || path=""
    fi
    for f in "$path" "$HOME/.face.icon" "$HOME/.face"; do
        if [ -n "$f" ] && [ -f "$f" ] && [ -r "$f" ]; then
            printf '%s\n' "$f"
            return 0
        fi
    done
    return 1
}

# Comprueba que el tema del origen esté completo antes de tocar el sistema.
validate_sddm_theme() {
    local dir="$1" f
    for f in metadata.desktop theme.conf Main.qml components/qmldir fonts/PirataOne-Regular.ttf; do
        [ -f "$dir/$f" ] || { warn "Al tema de SDDM le falta $f."; return 1; }
    done
    [ "$(ini_get "$dir/metadata.desktop" SddmGreeterTheme MainScript)" = "Main.qml" ] \
        && [ "$(ini_get "$dir/metadata.desktop" SddmGreeterTheme QtVersion)" = "6" ] \
        && [ "$(ini_get "$dir/metadata.desktop" SddmGreeterTheme Theme-Id)" = "$SDDM_THEME" ] \
        || { warn "metadata.desktop del tema de SDDM no es válido."; return 1; }
}

# Copia tu avatar a AccountsService, de donde lo lee SDDM (el greeter no puede
# entrar a tu carpeta personal).
install_sddm_avatar() {
    local user="${USER:-$(id -un)}" avatar users_file tmp

    if ! avatar="$(user_avatar)"; then
        warn "No se encontró tu foto de perfil (ajuste de Vesper, ~/.face.icon o ~/.face):"
        warn "SDDM mostrará la inicial de tu usuario."
        return 0
    fi
    sudo install -D -m 644 "$avatar" "$ACCOUNTS_DIR/icons/$user" \
        || { warn "No se pudo copiar tu avatar a $ACCOUNTS_DIR/icons/$user."; return 0; }

    users_file="$ACCOUNTS_DIR/users/$user"
    tmp="$WORK_DIR/accounts-user"
    { sudo cat "$users_file" 2>/dev/null || true; } | accounts_set_icon "$ACCOUNTS_DIR/icons/$user" >"$tmp" \
        && sudo install -d -m 700 "$ACCOUNTS_DIR/users" \
        && sudo install -m 600 "$tmp" "$users_file" \
        || { warn "No se pudo actualizar $users_file."; return 0; }
    info "SDDM: avatar copiado desde $avatar"
}

install_sddm_theme() {
    local src="$SRC_ROOT/sddm/$SDDM_THEME" dest="$SDDM_THEMES_DIR/$SDDM_THEME"
    local stage="$SDDM_THEMES_DIR/.$SDDM_THEME.new.$$" old="$SDDM_THEMES_DIR/.$SDDM_THEME.old.$$"
    local conf="$SDDM_CONF_DIR/$SDDM_CONF_NAME" genv cursor tmp current

    if [ ! -d "$src" ]; then
        warn "Esta versión no trae el tema de SDDM; se omite."
        return 0
    fi
    validate_sddm_theme "$src" || { warn "No se instaló el tema de SDDM."; return 0; }
    if ! command -v sddm-greeter-qt6 >/dev/null && [ ! -x /usr/bin/sddm-greeter-qt6 ]; then
        warn "No se encontró sddm-greeter-qt6: el tema necesita SDDM 0.21 o posterior con Qt 6."
        warn "No se instaló el tema de SDDM."
        return 0
    fi

    info "Instalando el tema de SDDM (usa sudo)"
    sddm_active || warn "SDDM no es tu gestor de inicio de sesión activo: el tema no se verá hasta que lo uses."
    sudo -v || { warn "Sin sudo no se puede instalar el tema de SDDM."; return 0; }
    [ -n "$WORK_DIR" ] || WORK_DIR="$(mktemp -d)"

    # Copia preparada y luego intercambio, para no dejar un tema a medias.
    sudo mkdir -p "$SDDM_THEMES_DIR" \
        && sudo cp -R "$src" "$stage" \
        && sudo chmod -R u=rwX,go=rX "$stage" \
        || { sudo rm -rf "$stage"; warn "No se pudo copiar el tema a $SDDM_THEMES_DIR."; return 0; }
    if [ -e "$dest" ]; then
        sudo mv "$dest" "$old" || { sudo rm -rf "$stage"; warn "No se pudo reemplazar $dest."; return 0; }
    fi
    if ! sudo mv "$stage" "$dest"; then
        [ ! -e "$old" ] || sudo mv "$old" "$dest"
        sudo rm -rf "$stage"
        warn "No se pudo colocar el tema en $dest; se dejó el anterior."
        return 0
    fi
    [ ! -e "$old" ] || sudo rm -rf "$old"
    info "SDDM: tema instalado en $dest"

    # Activarlo sin tocar otros archivos de SDDM: un archivo propio en sddm.conf.d.
    genv="$(greeter_env_merge "$(sddm_effective General GreeterEnvironment || true)")"
    cursor="$(sddm_effective Theme CursorTheme || true)"
    tmp="$WORK_DIR/$SDDM_CONF_NAME"
    sddm_vesper_conf "$genv" "$cursor" >"$tmp"
    sudo install -d -m 755 "$SDDM_CONF_DIR" && sudo install -m 644 "$tmp" "$conf" \
        || { warn "No se pudo escribir $conf: el tema quedó instalado pero no activo."; return 0; }
    info "SDDM: tema activado en $conf"

    current="$(ini_get "$SDDM_MAIN_CONF" Theme Current || true)"
    if [ -n "$current" ] && [ "$current" != "$SDDM_THEME" ]; then
        warn "$SDDM_MAIN_CONF elige el tema '$current' y puede tener prioridad;"
        warn "si SDDM no muestra el tema de Vesper, cambia ahí Current=$SDDM_THEME."
    fi

    install_sddm_avatar

    info "Vista previa (sin cerrar sesión): sddm-greeter-qt6 --test-mode --theme $dest"
    info "Para volver al tema anterior: sudo rm $conf"
}

main() {
    parse_args "$@"
    [ "$EUID" -ne 0 ] || die "No ejecutes como root: el script usa sudo."

    trap cleanup EXIT
    run_tui

    if sddm_only; then
        info "Instalando solo el tema de SDDM (--sddm)."
        fetch_source
        install_sddm_theme
        return
    fi

    if [ "$UPDATE" -eq 0 ] && [ "$SKIP_CONFIG" -eq 0 ]; then
        resolve_compositor
    fi
    resolve_sddm

    if [ "$UPDATE" -eq 1 ]; then
        info "Actualizando solo la shell (--update): sin dependencias ni configuración del compositor."
    elif [ "$SKIP_DEPS" -eq 1 ]; then
        info "Omitiendo la instalación de dependencias (--skip-deps)."
    else
        install_deps
    fi

    install_shell
    install_wrapper

    if [ "$UPDATE" -eq 1 ]; then
        :
    elif [ "$SKIP_CONFIG" -eq 1 ]; then
        info "Omitiendo la configuración del compositor (--skip-config)."
    else
        configure_compositor
    fi

    [ "$SDDM_CHOICE" != yes ] || install_sddm_theme

    restart_shell
}

# VESPER_INSTALL_SOURCE_ONLY=1 carga las funciones sin ejecutar nada (pruebas).
[ "${VESPER_INSTALL_SOURCE_ONLY:-0}" = 1 ] || main "$@"
