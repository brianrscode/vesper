#!/usr/bin/env bash
# Pruebas de install.sh: instalación de la configuración base del compositor
# (respaldo, archivos base, user.lua/user.kdl) y --update (solo la shell).
# Usan un HOME desechable y --skip-deps: nunca tocan ~/.config ni ~/.local reales.
# Uso: bash tests/install_config_test.sh
set -u
R=$(cd "$(dirname "$0")/.." && pwd)
HB="$R/compositors/hyprland"
NB="$R/compositors/niri"
fail=0
TMPS=()
ok() { echo "ok - $1"; }
ko() { echo "FAIL - $1"; fail=1; }
check() { if eval "$2"; then ok "$1"; else ko "$1"; fi; }

new_home() {
    T=$(mktemp -d)
    TMPS+=("$T")
    export HOME=$T XDG_CONFIG_HOME=$T/c XDG_DATA_HOME=$T/d
    C=$T/c
    mkdir -p "$C"
}
# Sin terminal para preguntar (VESPER_PROMPT_TTY inexistente) salvo que se indique.
inst() { VESPER_PROMPT_TTY="${PROMPT:-/nonexistent}" bash "$R/install.sh" --local "$R" --skip-deps "$@" >"$T/log" 2>&1; }
# HOME nuevo con configuración previa de Hyprland (Lua) y de niri.
both_home() {
    new_home
    mkdir -p "$C/hypr/modules" "$C/niri/config"
    printf -- '-- mio\n' >"$C/hypr/hyprland.lua"
    printf 'prefer-no-csd\n' >"$C/niri/config.kdl"
}
# Huella de una carpeta: rutas, tipo (enlace o archivo) y contenido.
snap() { (cd "$1" && find . -printf '%y %p %l\n' | sort && find . -type f -exec sha256sum {} + | sort); }
# Todos los archivos base del repo ($1) están en $2 con el mismo contenido.
same_base() {
    local rel
    while IFS= read -r rel; do
        [ -f "$2/$rel" ] && [ ! -L "$2/$rel" ] && cmp -s "$1/$rel" "$2/$rel" || return 1
    done < <(cd "$1" && find . -type f | sed 's#^\./##')
}
backups() { ls -d "$C"/vesper/backups/* 2>/dev/null; }

# --- Instalación sobre una configuración existente (con un enlace simbólico) ---
new_home
mkdir -p "$C/hypr/modules" "$C/niri/config" "$T/dots"
printf 'require("modules.a")\n' >"$T/dots/hyprland.lua"
ln -s "$T/dots/hyprland.lua" "$C/hypr/hyprland.lua"
printf 'hl.bind("SUPER + Q", hl.dsp.exec_cmd("x"))\n' >"$C/hypr/modules/a.lua"
printf -- '-- mio\n' >"$C/hypr/modules/keybindings.lua"
printf 'general {}\n' >"$C/hypr/hyprlock.conf"
printf 'include "config/mine.kdl"\n' >"$C/niri/config.kdl"
printf 'binds {\n    Mod+Q { spawn "x"; }\n}\n' >"$C/niri/config/mine.kdl"
mkdir "$T/orig"
cp -RL "$C/hypr" "$C/niri" "$T/orig/"
cp -a "$T/dots" "$T/dots.orig"

inst; rc=$?
check "install rc 0" '[ $rc -eq 0 ]'
B=$(backups)
check "one backup folder" '[ "$(printf "%s\n" "$B" | wc -l)" = 1 ] && [ -n "$B" ]'
check "hypr backup identical to original" 'diff -r "$B/hypr" "$T/orig/hypr" >/dev/null'
check "niri backup identical to original" 'diff -r "$B/niri" "$T/orig/niri" >/dev/null'
check "symlinked file backed up as real file" '[ ! -L "$B/hypr/hyprland.lua" ] && cmp -s "$B/hypr/hyprland.lua" "$T/dots.orig/hyprland.lua"'
check "symlink target (dotfiles) not written through" 'diff -r "$T/dots" "$T/dots.orig" >/dev/null'
check "hyprland base files installed" 'same_base "$HB" "$C/hypr"'
check "niri base files installed" 'same_base "$NB" "$C/niri"'
check "unrelated user files left in place" 'cmp -s "$C/hypr/modules/a.lua" "$T/orig/hypr/modules/a.lua" && cmp -s "$C/hypr/hyprlock.conf" "$T/orig/hypr/hyprlock.conf" && cmp -s "$C/niri/config/mine.kdl" "$T/orig/niri/config/mine.kdl"'
check "unloaded files reported" 'grep -q "modules/a.lua" "$T/log" && grep -q "config/mine.kdl" "$T/log"'
check "user.lua created with backup path" 'grep -qF "$B/hypr" "$C/hypr/modules/user.lua"'
check "user.kdl created with backup path" 'grep -qF "$B/niri" "$C/niri/config/user.kdl"'
if command -v luac >/dev/null; then
    check "generated user.lua parses (luac)" 'luac -p "$C/hypr/modules/user.lua"'
fi
if command -v niri >/dev/null; then
    check "installed niri config validates" 'niri validate -c "$C/niri/config.kdl" >/dev/null 2>&1'
fi
check "shell installed" '[ -f "$XDG_DATA_HOME/vesper/shell.qml" ] && [ -x "$HOME/.local/bin/vesper" ]'

# --- Segunda instalación: user.lua / user.kdl nunca se sobrescriben ---
printf -- '-- mis ajustes\n' >>"$C/hypr/modules/user.lua"
printf '// mis ajustes\n' >>"$C/niri/config/user.kdl"
cp "$C/hypr/modules/user.lua" "$T/user.lua"
cp "$C/niri/config/user.kdl" "$T/user.kdl"
echo '-- cambio' >>"$C/hypr/modules/keybindings.lua"
sleep 1
inst; rc=$?
check "second install rc 0" '[ $rc -eq 0 ]'
check "user.lua preserved" 'cmp -s "$T/user.lua" "$C/hypr/modules/user.lua"'
check "user.kdl preserved" 'cmp -s "$T/user.kdl" "$C/niri/config/user.kdl"'
check "base files restored on reinstall" 'same_base "$HB" "$C/hypr" && same_base "$NB" "$C/niri"'
check "second install makes a new backup" '[ "$(backups | wc -l)" = 2 ]'

# --- --update: solo la shell, el compositor queda idéntico ---
rm -rf "$XDG_DATA_HOME/vesper" "$HOME/.local/bin/vesper"
s_hypr=$(snap "$C/hypr")
s_niri=$(snap "$C/niri")
nb=$(backups | wc -l)
inst --update; rc=$?
check "update rc 0" '[ $rc -eq 0 ]'
check "update leaves hypr byte-identical" '[ "$s_hypr" = "$(snap "$C/hypr")" ]'
check "update leaves niri byte-identical" '[ "$s_niri" = "$(snap "$C/niri")" ]'
check "update makes no backup" '[ "$(backups | wc -l)" = "$nb" ]'
check "update installs the shell" '[ -f "$XDG_DATA_HOME/vesper/shell.qml" ] && [ -x "$HOME/.local/bin/vesper" ]'
check "update skips dependencies" 'grep -q -- "--update" "$T/log" && ! grep -q "Respaldo de" "$T/log"'

# --- Hyprland solo con hyprland.conf: no se toca ---
new_home
mkdir -p "$C/hypr"
echo 'bind=SUPER,Q,exec,x' >"$C/hypr/hyprland.conf"
s1=$(snap "$C/hypr")
inst; rc=$?
check "conf-only install rc 0" '[ $rc -eq 0 ]'
check "conf-only Hyprland untouched" '[ "$s1" = "$(snap "$C/hypr")" ]'
check "conf-only Hyprland warned" 'grep -q "hyprland.lua" "$T/log"'

# --- niri rechaza la configuración: se restaura la anterior ---
if command -v niri >/dev/null; then
    new_home
    mkdir -p "$C/niri/config"
    printf 'prefer-no-csd\n' >"$C/niri/config.kdl"
    printf 'esto no es kdl {{{\n' >"$C/niri/config/user.kdl"
    s1=$(snap "$C/niri")
    inst
    check "invalid niri restored to original" '[ "$s1" = "$(snap "$C/niri")" ]'
    check "invalid niri warned" 'grep -q "niri rechazó" "$T/log"'
fi

# --- --compositor: solo se toca el compositor elegido ---
both_home
s_hypr=$(snap "$C/hypr")
inst --compositor niri; rc=$?
check "--compositor niri rc 0" '[ $rc -eq 0 ]'
check "--compositor niri leaves hypr byte-identical" '[ "$s_hypr" = "$(snap "$C/hypr")" ]'
check "--compositor niri backs up only niri" '[ -d "$(backups)/niri" ] && [ ! -e "$(backups)/hypr" ]'
check "--compositor niri installs niri base" 'same_base "$NB" "$C/niri"'

both_home
s_niri=$(snap "$C/niri")
inst --compositor hyprland; rc=$?
check "--compositor hyprland rc 0" '[ $rc -eq 0 ]'
check "--compositor hyprland leaves niri byte-identical" '[ "$s_niri" = "$(snap "$C/niri")" ]'
check "--compositor hyprland installs hyprland base" 'same_base "$HB" "$C/hypr"'

both_home
inst --compositor all; rc=$?
check "--compositor all configures both" '[ $rc -eq 0 ] && same_base "$HB" "$C/hypr" && same_base "$NB" "$C/niri"'

# Solo niri instalado (sin Hyprland): --compositor niri crea su configuración.
new_home
inst --compositor niri; rc=$?
check "--compositor niri on empty config creates niri" '[ $rc -eq 0 ] && same_base "$NB" "$C/niri" && [ ! -e "$C/hypr" ]'

# Valor inválido: error, sin instalar nada.
both_home
s_all=$(snap "$C")
inst --compositor sway; rc=$?
check "--compositor invalid fails" '[ $rc -ne 0 ] && grep -q -- "--compositor" "$T/log"'
check "--compositor invalid touches nothing" '[ "$s_all" = "$(snap "$C")" ] && [ ! -e "$XDG_DATA_HOME/vesper" ]'
inst --compositor; rc=$?
check "--compositor without value fails" '[ $rc -ne 0 ] && [ "$s_all" = "$(snap "$C")" ]'
inst --update --compositor niri; rc=$?
check "--compositor with --update fails" '[ $rc -ne 0 ] && [ "$s_all" = "$(snap "$C")" ] && [ ! -e "$XDG_DATA_HOME/vesper" ]'
inst --skip-config --compositor niri; rc=$?
check "--compositor with --skip-config fails" '[ $rc -ne 0 ] && [ "$s_all" = "$(snap "$C")" ]'

# Ambos detectados y hay terminal: se pregunta.
both_home
s_hypr=$(snap "$C/hypr")
printf 'niri\n' >"$T/answer"
PROMPT="$T/answer" inst; rc=$?
check "prompt answer niri rc 0" '[ $rc -eq 0 ] && grep -q "compositor" "$T/log"'
check "prompt answer niri leaves hypr byte-identical" '[ "$s_hypr" = "$(snap "$C/hypr")" ] && same_base "$NB" "$C/niri"'

both_home
s_niri=$(snap "$C/niri")
printf 'x\n1\n' >"$T/answer"
PROMPT="$T/answer" inst; rc=$?
check "prompt retries then 1 = Hyprland" '[ $rc -eq 0 ] && [ "$s_niri" = "$(snap "$C/niri")" ] && same_base "$HB" "$C/hypr"'

both_home
s_all=$(snap "$C")
: >"$T/answer"
PROMPT="$T/answer" inst; rc=$?
check "prompt without answer fails and installs nothing" '[ $rc -ne 0 ] && [ "$s_all" = "$(snap "$C")" ] && [ ! -e "$XDG_DATA_HOME/vesper" ] && grep -q -- "--compositor" "$T/log"'

both_home
printf ' Ambos \n' >"$T/answer"
PROMPT="$T/answer" inst; rc=$?
check "prompt answer ' Ambos ' configures both" '[ $rc -eq 0 ] && same_base "$HB" "$C/hypr" && same_base "$NB" "$C/niri"'

# Ambos detectados sin terminal: se configuran los dos (como antes), con aviso.
both_home
inst; rc=$?
check "no tty with both: configures both and warns" '[ $rc -eq 0 ] && same_base "$HB" "$C/hypr" && same_base "$NB" "$C/niri" && grep -q "no hay terminal" "$T/log"'

# Solo uno detectado: no se pregunta aunque haya terminal.
new_home
mkdir -p "$C/niri"
printf 'prefer-no-csd\n' >"$C/niri/config.kdl"
: >"$T/answer"
if ! command -v hyprctl >/dev/null && ! command -v Hyprland >/dev/null; then
    PROMPT="$T/answer" inst; rc=$?
    check "single compositor detected: no prompt" '[ $rc -eq 0 ] && same_base "$NB" "$C/niri"'
fi

# --- Revisión estática de la configuración base ---
check "no hl.dsp.global in base" '! grep -rq "hl.dsp.global" "$HB"'
check "no standalone vesper.lua/vesper.kdl installed by base" '[ ! -e "$HB/vesper.lua" ] && [ ! -e "$NB/vesper.kdl" ]'
if command -v luac >/dev/null; then
    bad=0
    while IFS= read -r f; do luac -p "$f" || bad=1; done < <(find "$HB" -name '*.lua')
    check "luac -p on every base Lua file" '[ $bad -eq 0 ]'
fi
if command -v niri >/dev/null; then
    V=$(mktemp -d)
    TMPS+=("$V")
    cp -R "$NB" "$V/niri"
    : >"$V/niri/config/user.kdl"
    check "niri base validates" 'niri validate -c "$V/niri/config.kdl" >/dev/null 2>&1'
fi
n=0
missing=0
while read -r t f; do
    n=$((n + 1))
    F=$(grep -rlE "target: \"$t\"" "$R/src/quickshell" --include=*.qml)
    { [ -n "$F" ] && grep -qE "function $f\(" $F; } || { ko "ipc $t $f has no IpcHandler"; missing=1; }
done < <({
    grep -ohE 'ipc call [a-z]+ [A-Za-z]+' "$HB" -r
    grep -ohE '"ipc" "call" "[a-z]+" "[A-Za-z]+"' "$NB" -r | tr -d '"'
} | awk '{ print $3, $4 }' | sort -u)
check "every ipc call ($n) has an IpcHandler" '[ $n -gt 0 ] && [ $missing -eq 0 ]'

rm -rf "${TMPS[@]}"
exit $fail
