#!/usr/bin/env bash
# Pruebas de install.sh: cómo se traduce la selección de la TUI (JSON) a las
# variables del instalador, que cada acción equivalga a sus opciones CLI, que
# una salida inesperada de la TUI aborte sin instalar y de dónde se descarga
# tui.py cuando se ejecuta con curl | bash.
# No instalan nada: cargan las funciones con VESPER_INSTALL_SOURCE_ONLY=1 y
# python3/curl son stubs cuando hace falta.
# Uso: bash tests/install_tui_map_test.sh
set -u
R=$(cd "$(dirname "$0")/.." && pwd)
REAL_PY=$(command -v python3)
fail=0
TMPS=()
ok() { echo "ok - $1"; }
ko() { echo "FAIL - $1"; fail=1; }
check() { if eval "$2"; then ok "$1"; else ko "$1"; fi; }

T=$(mktemp -d)
TMPS+=("$T")
mkdir -p "$T/bin" "$T/home"
printf '#!/bin/sh\necho "$@" >>"%s/sudo.called"\nexit 1\n' "$T" >"$T/bin/sudo"
chmod +x "$T/bin/sudo"

# Ejecuta código con las funciones de install.sh cargadas (sin ejecutar main).
in_installer() {
    HOME="$T/home" XDG_CONFIG_HOME="$T/home/.config" XDG_DATA_HOME="$T/home/.local/share" \
    PATH="$T/bin:$PATH" VESPER_INSTALL_SOURCE_ONLY=1 T="$T" R="$R" bash -c '
        source "$R/install.sh"
        set +e
        dump() {
            if sddm_only; then only=1; else only=0; fi
            echo "MODE=$MODE TAG=$VERSION_TAG LOCAL=$LOCAL_DIR UPDATE=$UPDATE DEPS=$SKIP_DEPS CONFIG=$SKIP_CONFIG COMP=$COMPOSITOR SDDM=$SDDM_CHOICE KEYS=$INSTALL_KEYBINDINGS only=$only"
        }
        eval "$1"
    ' _ "$1"
}

# Estado tras aplicar un JSON de la TUI.
from_tui() { printf '%s' "$1" >"$T/result.json"; in_installer 'apply_tui_result "$T/result.json"; dump'; }
# Estado tras parse_args con esas opciones.
from_cli() { in_installer "parse_args $1; dump"; }
# La acción de la TUI deja exactamente el mismo estado que las opciones CLI.
same() { # $1 nombre, $2 JSON, $3 opciones
    local a b
    a=$(from_tui "$2" 2>&1)
    b=$(from_cli "$3" 2>&1)
    if [ "$a" = "$b" ]; then ok "$1"; else ko "$1"; echo "    tui: $a"; echo "    cli: $b"; fi
}

# --- Cada acción equivale a sus opciones CLI ---
same "Actualizar == --update" '{"action":"update","source":"release"}' "--update"
same "Actualizar versión == --update --version" '{"action":"update","source":"version","version":"v0.9.0"}' "--update --version v0.9.0"
same "Actualizar local == --update --local" '{"action":"update","source":"local"}' "--update --local"
same "Solo tema SDDM == --sddm" '{"action":"sddm","source":"release"}' "--sddm"
same "Solo tema SDDM versión == --sddm --version" '{"action":"sddm","source":"version","version":"0.9.0"}' "--sddm --version 0.9.0"
same "Solo tema SDDM local == --sddm --local" '{"action":"sddm","source":"local"}' "--sddm --local"
same "Instalar con opciones == --skip-deps --compositor niri --no-sddm" \
    '{"action":"install","source":"release","install_deps":"no","install_config":"yes","compositor":"niri","install_keybindings":"yes","install_sddm":"no"}' \
    "--skip-deps --compositor niri --no-sddm"
same "Instalar sin configuración == --skip-config --sddm --version" \
    '{"action":"install","source":"version","version":"v1.0.0","install_deps":"yes","install_config":"no","compositor":"none","install_sddm":"yes"}' \
    "--skip-config --sddm --version v1.0.0"
check "SDDM-only is theme only" '[ "$(from_tui "{\"action\":\"sddm\",\"source\":\"local\"}" | grep -o "only=.*")" = only=1 ]'

# --- Instalar: valores concretos ---
out=$(from_tui '{"action":"install","source":"release","install_deps":"yes","install_config":"yes","compositor":"auto","install_keybindings":"yes","install_sddm":"detect"}')
check "install defaults: same state as no options" '[ "$out" = "$(from_cli "")" ]'
check "SDDM detect leaves SDDM_CHOICE empty (resolve_sddm asks)" 'grep -q "SDDM= " <<<"$out"'
out=$(from_tui '{"action":"install","source":"release","install_deps":"yes","install_config":"yes","compositor":"auto","install_keybindings":"yes","install_sddm":"yes"}')
check "install + SDDM yes is a full install, not theme only" 'grep -q "SDDM=yes" <<<"$out" && grep -q "only=0" <<<"$out" && grep -q "DEPS=0 CONFIG=0" <<<"$out"'
out=$(from_tui '{"action":"install","source":"release","install_deps":"yes","install_config":"yes","compositor":"none","install_sddm":"no"}')
check "compositor none skips the config" 'grep -q "CONFIG=1 COMP= " <<<"$out"'
out=$(from_tui '{"action":"install","source":"release","install_deps":"yes","install_config":"no","compositor":"hyprland","install_sddm":"no"}')
check "config off ignores the compositor" 'grep -q "CONFIG=1 COMP= " <<<"$out"'
out=$(from_tui '{"action":"install","source":"local","install_deps":"no","install_config":"yes","compositor":"all","install_keybindings":"no","install_sddm":"no"}')
check "keybindings off and compositor all" 'grep -q "KEYS=0" <<<"$out" && grep -q "COMP=all" <<<"$out" && grep -q "MODE=local" <<<"$out"'
out=$(in_installer 'FULL_INSTALL=1; SDDM_CHOICE=yes; sddm_only && echo only || echo full')
check "FULL_INSTALL disables theme-only" '[ "$out" = full ]'

# --- Selecciones inválidas: abortan ---
bad() { printf '%s' "$2" >"$T/result.json"; out=$(in_installer 'apply_tui_result "$T/result.json"; echo continued' 2>&1); rc=$?
    check "$1" '[ $rc -ne 0 ] && ! grep -q continued <<<"$out" && grep -q "ERROR" <<<"$out"'; }
bad "unknown action aborts" '{"action":"borrar","source":"release"}'
bad "unknown source aborts" '{"action":"update","source":"ftp"}'
bad "invalid version aborts" '{"action":"update","source":"version","version":"v1 2"}'
bad "unknown compositor aborts" '{"action":"install","source":"release","compositor":"sway"}'
bad "unknown sddm value aborts" '{"action":"install","source":"release","install_sddm":"quizas"}'
bad "unreadable JSON aborts" 'no es json'

# --- Salida de la TUI (python3 falso) ---
cat >"$T/bin/python3" <<EOF
#!/bin/sh
case "\$1" in
    */tui.py)
        echo "tui \$*" >>"$T/tui.calls"
        while [ \$# -gt 0 ]; do
            if [ "\$1" = --result ] && [ -n "\${FAKE_JSON:-}" ]; then printf '%s' "\$FAKE_JSON" >"\$2"; fi
            shift
        done
        exit "\${FAKE_RC:-0}"
        ;;
esac
exec "$REAL_PY" "\$@"
EOF
chmod +x "$T/bin/python3"
: >"$T/tty"
TUI_RUN='PROMPT_TTY="$T/tty"; tui_tty_ok() { return 0; }; trap cleanup EXIT; run_tui; echo "continued"; dump'

rm -f "$T/tui.calls"
out=$(FAKE_RC=1 in_installer "$TUI_RUN" 2>&1); rc=$?
check "TUI exit 1: aborts with a clear error" '[ $rc -ne 0 ] && grep -q "La TUI terminó con un error (código 1)" <<<"$out" && ! grep -q continued <<<"$out"'
out=$(FAKE_RC=139 in_installer "$TUI_RUN" 2>&1); rc=$?
check "TUI crash (139): aborts" '[ $rc -ne 0 ] && grep -q "código 139" <<<"$out" && ! grep -q continued <<<"$out"'
out=$(FAKE_RC=2 in_installer "$TUI_RUN" 2>&1); rc=$?
check "TUI exit 2: clean cancel (rc 0, nothing else runs)" '[ $rc -eq 0 ] && grep -q "cancelada" <<<"$out" && ! grep -q continued <<<"$out"'
out=$(FAKE_RC=0 in_installer "$TUI_RUN" 2>&1); rc=$?
check "TUI exit 0 without a selection: aborts" '[ $rc -ne 0 ] && grep -q "ninguna selección" <<<"$out" && ! grep -q continued <<<"$out"'
out=$(FAKE_RC=0 FAKE_JSON='{"action":"sddm","source":"local"}' in_installer "$TUI_RUN" 2>&1); rc=$?
check "TUI exit 0: selection applied" '[ $rc -eq 0 ] && grep -q continued <<<"$out" && grep -q "SDDM=yes" <<<"$out" && grep -q "only=1" <<<"$out"'
check "TUI gets --local-available inside the repo" 'grep -q -- "--local-available" "$T/tui.calls"'
check "TUI never called sudo" '[ ! -e "$T/sudo.called" ]'

rm -f "$T/tui.calls"
out=$(FAKE_RC=1 in_installer 'parse_args --skip-deps; '"$TUI_RUN" 2>&1); rc=$?
check "CLI options: no TUI" '[ $rc -eq 0 ] && grep -q continued <<<"$out" && [ ! -e "$T/tui.calls" ]'
out=$(FAKE_RC=1 in_installer 'PROMPT_TTY="$T/tty"; run_tui; echo continued' 2>&1); rc=$?
check "no terminal: no TUI, classic flow" '[ $rc -eq 0 ] && grep -q continued <<<"$out" && [ ! -e "$T/tui.calls" ]'

# --- Descarga de tui.py con curl | bash (curl falso) ---
cat >"$T/bin/curl" <<EOF
#!/bin/sh
out=""; url=""
while [ \$# -gt 0 ]; do
    case "\$1" in
        -o) out="\$2"; shift ;;
        http*) url="\$1" ;;
    esac
    shift
done
echo "\$url" >>"$T/curl.log"
case "\$url" in
    *api.github.com*)
        [ -z "\${API_FAIL:-}" ] || exit 6
        printf '{"tag_name": "v9.9.9"}' >"\$out"; printf 200 ;;
    */\${MISSING_REF:-none}/tui.py) exit 22 ;;
    *) printf '# tui\n' >"\$out" ;;
esac
EOF
chmod +x "$T/bin/curl"
FETCH='WORK_DIR="$T/work"; mkdir -p "$WORK_DIR"; fetch_tui'
RAW="https://raw.githubusercontent.com/brianrscode/vesper"

rm -f "$T/curl.log"
out=$(in_installer "$FETCH" 2>&1)
check "release: tui.py from the latest tag" '[ "$out" = "$T/work/tui.py" ] && grep -qxF "$RAW/v9.9.9/tui.py" "$T/curl.log" && ! grep -q "/main/" "$T/curl.log"'
rm -f "$T/curl.log"
out=$(MISSING_REF=v9.9.9 in_installer "$FETCH" 2>&1)
check "tag without tui.py: falls back to main" '[ "$out" = "$T/work/tui.py" ] && [ "$(grep raw "$T/curl.log")" = "$(printf "%s\n%s" "$RAW/v9.9.9/tui.py" "$RAW/main/tui.py")" ]'
rm -f "$T/curl.log"
out=$(API_FAIL=1 in_installer "$FETCH" 2>&1)
check "latest tag unknown: main" '[ "$out" = "$T/work/tui.py" ] && [ "$(grep raw "$T/curl.log")" = "$RAW/main/tui.py" ]'
rm -f "$T/curl.log"
out=$(in_installer 'MODE=version; VERSION_TAG=v0.9.0; '"$FETCH" 2>&1)
check "--version: tui.py from that tag" 'grep -qxF "$RAW/v0.9.0/tui.py" "$T/curl.log" && ! grep -q api.github "$T/curl.log"'
rm -f "$T/curl.log"
out=$(MISSING_REF=main in_installer 'MODE=local; '"$FETCH"' || echo none' 2>&1)
check "local/unknown: only main; failure reported" '[ "$out" = none ] && [ "$(cat "$T/curl.log")" = "$RAW/main/tui.py" ] && [ ! -e "$T/work/tui.py" ]'

rm -rf "${TMPS[@]}"
exit $fail
