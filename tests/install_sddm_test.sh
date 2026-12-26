#!/usr/bin/env bash
# Pruebas de install.sh: tema de SDDM (--sddm / --no-sddm, pregunta, archivos que
# escribe) y que tras reiniciar quede una sola instancia de Vesper.
# Nunca usan sudo ni escriben en /usr, /etc o /var: las rutas del sistema se
# redirigen a carpetas temporales, y sudo, systemctl y qs son stubs.
# Uso: bash tests/install_sddm_test.sh
set -u
R=$(cd "$(dirname "$0")/.." && pwd)
fail=0
TMPS=()
ok() { echo "ok - $1"; }
ko() { echo "FAIL - $1"; fail=1; }
check() { if eval "$2"; then ok "$1"; else ko "$1"; fi; }

new_tmp() {
    T=$(mktemp -d)
    TMPS+=("$T")
    mkdir -p "$T/bin" "$T/home"
    # Red de seguridad: si algo llegara a llamar a sudo, falla y queda registrado.
    printf '#!/bin/sh\necho "$@" >>"%s/sudo.called"\nexit 1\n' "$T" >"$T/bin/sudo"
    chmod +x "$T/bin/sudo"
}

# systemctl falso: $1 = unidad del gestor de inicio de sesión.
stub_systemctl() {
    printf '#!/bin/sh\necho "%s"\n' "$1" >"$T/bin/systemctl"
    chmod +x "$T/bin/systemctl"
}

# Ejecuta código con las funciones de install.sh cargadas (sin ejecutar main).
# Las rutas del sistema apuntan a $T/sys y sudo ejecuta el comando sin privilegios.
in_installer() {
    HOME="$T/home" XDG_CONFIG_HOME="$T/home/.config" XDG_DATA_HOME="$T/home/.local/share" \
    PATH="$T/bin:$PATH" VESPER_INSTALL_SOURCE_ONLY=1 T="$T" R="$R" bash -c '
        source "$R/install.sh"
        set +e
        SDDM_THEMES_DIR="$T/sys/usr/share/sddm/themes"
        SDDM_SYS_CONF_DIR="$T/sys/usr/lib/sddm/sddm.conf.d"
        SDDM_CONF_DIR="$T/sys/etc/sddm.conf.d"
        SDDM_MAIN_CONF="$T/sys/etc/sddm.conf"
        ACCOUNTS_DIR="$T/sys/var/lib/AccountsService"
        sudo() { echo "$*" >>"$T/fake-sudo.log"; [ "$1" = -v ] && return 0; "$@"; }
        sleep() { :; }
        eval "$1"
    ' _ "$1"
}

# Instalador real, sin dependencias ni configuración del compositor.
inst() {
    HOME="$T/home" XDG_CONFIG_HOME="$T/home/.config" XDG_DATA_HOME="$T/home/.local/share" \
    PATH="$T/bin:$PATH" VESPER_PROMPT_TTY="${PROMPT:-/nonexistent}" \
        bash "$R/install.sh" --local "$R" --skip-deps --skip-config "$@" >"$T/log" 2>&1
}

# --- Opciones ---
new_tmp
stub_systemctl sddm.service
inst --sddm --no-sddm; rc=$?
check "--sddm with --no-sddm fails" '[ $rc -ne 0 ] && grep -q "no se combinan" "$T/log"'
check "--sddm with --no-sddm installs nothing" '[ ! -e "$T/home/.local/share/vesper" ] && [ ! -e "$T/sudo.called" ]'
inst --no-sddm --sddm; rc=$?
check "--no-sddm with --sddm fails" '[ $rc -ne 0 ] && grep -q "no se combinan" "$T/log"'
bash "$R/install.sh" --help >"$T/help" 2>&1
check "--help documents --sddm and --no-sddm" 'grep -q -- "--sddm " "$T/help" && grep -q -- "--no-sddm" "$T/help"'

out=$(in_installer '
    for args in "--sddm" "--sddm --local" "--sddm --version v1.0.0" "--sddm --update" "--sddm --skip-deps" \
                "--sddm --skip-config" "--sddm --compositor niri" "--no-sddm" ""; do
        SDDM_CHOICE=""; UPDATE=0; SKIP_DEPS=0; SKIP_CONFIG=0; COMPOSITOR=""; MODE=release
        parse_args $args
        if sddm_only; then only=1; else only=0; fi
        echo "[$args] choice=$SDDM_CHOICE only=$only"
    done')
check "--sddm alone: theme only" 'grep -qxF "[--sddm] choice=yes only=1" <<<"$out"'
check "--sddm --local: theme only" 'grep -qxF "[--sddm --local] choice=yes only=1" <<<"$out"'
check "--sddm --version: theme only" 'grep -qxF "[--sddm --version v1.0.0] choice=yes only=1" <<<"$out"'
check "--sddm --update: shell + theme" 'grep -qxF "[--sddm --update] choice=yes only=0" <<<"$out"'
check "--sddm --skip-deps: install + theme" 'grep -qxF "[--sddm --skip-deps] choice=yes only=0" <<<"$out"'
check "--sddm --skip-config: install + theme" 'grep -qxF "[--sddm --skip-config] choice=yes only=0" <<<"$out"'
check "--sddm --compositor: install + theme" 'grep -qxF "[--sddm --compositor niri] choice=yes only=0" <<<"$out"'
check "--no-sddm: no theme" 'grep -qxF "[--no-sddm] choice=no only=0" <<<"$out"'
check "no flag: undecided" 'grep -qxF "[] choice= only=0" <<<"$out"'

# --- Pregunta (resolve_sddm) ---
ask() { # $1 = unidad activa, $2 = respuesta (o "-" sin terminal), $3 = UPDATE
    stub_systemctl "$1"
    if [ "$2" = - ]; then rm -f "$T/answer"; else printf '%s' "$2" >"$T/answer"; fi
    in_installer "PROMPT_TTY='$T/answer'; UPDATE=${3:-0}; resolve_sddm; echo \"choice=\$SDDM_CHOICE\""
}
new_tmp
out=$(ask sddm.service -)
check "no tty: default no" 'grep -q "choice=no" <<<"$out" && grep -q "no hay terminal" <<<"$out" && ! grep -q "\[s/N\]" <<<"$out"'
out=$(ask sddm.service $'s\n')
check "answer s: yes" 'grep -q "choice=yes" <<<"$out" && grep -q "\[s/N\]" <<<"$out"'
out=$(ask sddm.service $' Sí \n')
check "answer ' Sí ': yes" 'grep -q "choice=yes" <<<"$out"'
out=$(ask sddm.service $'yes\n')
check "answer yes: yes" 'grep -q "choice=yes" <<<"$out"'
out=$(ask sddm.service $'n\n')
check "answer n: no" 'grep -q "choice=no" <<<"$out"'
out=$(ask sddm.service $'\n')
check "empty answer: default no" 'grep -q "choice=no" <<<"$out"'
out=$(ask sddm.service '')
check "no answer (EOF): default no" 'grep -q "choice=no" <<<"$out"'
out=$(ask gdm.service $'s\n')
check "other display manager: no prompt, no theme" 'grep -q "choice=no" <<<"$out" && ! grep -q "\[s/N\]" <<<"$out"'
out=$(ask sddm.service $'s\n' 1)
check "--update never asks" 'grep -q "choice=no" <<<"$out" && ! grep -q "\[s/N\]" <<<"$out"'

# --- Instalador completo sin sudo: SDDM activo pero sin terminal / --no-sddm ---
new_tmp
stub_systemctl sddm.service
inst; rc=$?
check "install with SDDM and no tty: rc 0" '[ $rc -eq 0 ] && [ -f "$T/home/.local/share/vesper/shell.qml" ]'
check "install with SDDM and no tty: theme skipped, hint shown" 'grep -q "install.sh --sddm" "$T/log" && ! grep -q "Instalando el tema" "$T/log" && [ ! -e "$T/sudo.called" ]'
printf 'n\n' >"$T/answer"
PROMPT="$T/answer" inst; rc=$?
check "install answering n: rc 0, no sudo" '[ $rc -eq 0 ] && grep -q "\[s/N\]" "$T/log" && [ ! -e "$T/sudo.called" ]'
printf 's\n' >"$T/answer"
PROMPT="$T/answer" inst --no-sddm; rc=$?
check "--no-sddm: no prompt, no sudo" '[ $rc -eq 0 ] && ! grep -q "\[s/N\]" "$T/log" && ! grep -qi "sddm" "$T/log" && [ ! -e "$T/sudo.called" ]'
PROMPT="$T/answer" inst --update; rc=$?
check "--update with SDDM: no prompt, no sudo" '[ $rc -eq 0 ] && ! grep -q "\[s/N\]" "$T/log" && [ ! -e "$T/sudo.called" ]'

# --- Configuración efectiva de SDDM y zz-vesper.conf ---
new_tmp
mkdir -p "$T/sys/usr/lib/sddm/sddm.conf.d" "$T/sys/etc/sddm.conf.d"
printf '[General]\nGreeterEnvironment=\n\n[Theme]\n# Current=nada\nCurrent=\nCursorTheme=\n' >"$T/sys/usr/lib/sddm/sddm.conf.d/default.conf"
printf '[Theme]\nCurrent=breeze\nCursorTheme=capitaine-cursors\n' >"$T/sys/usr/lib/sddm/sddm.conf.d/general.conf"
printf '[General]\nDisplayServer=wayland\nGreeterEnvironment=QT_WAYLAND_SHELL_INTEGRATION=layer-shell\n' >"$T/sys/usr/lib/sddm/sddm.conf.d/zz-wayland.conf"
printf '[General]\nGreeterEnvironment=VIEJO=1\n[Theme]\nCurrent=vesper\nCursorTheme=viejo\n' >"$T/sys/etc/sddm.conf.d/zz-vesper.conf"
out=$(in_installer '
    echo "env=$(sddm_effective General GreeterEnvironment)"
    echo "cursor=$(sddm_effective Theme CursorTheme)"
    echo "current=$(sddm_effective Theme Current)"
    sddm_effective Theme CursorSize >/dev/null; echo "missing_rc=$?"')
check "effective GreeterEnvironment: later file wins, own file ignored" 'grep -qxF "env=QT_WAYLAND_SHELL_INTEGRATION=layer-shell" <<<"$out"'
check "effective CursorTheme ignores zz-vesper.conf" 'grep -qxF "cursor=capitaine-cursors" <<<"$out"'
check "effective Current ignores comments" 'grep -qxF "current=breeze" <<<"$out"'
check "missing key returns 1" 'grep -qxF "missing_rc=1" <<<"$out"'
printf '[Theme]\nCurrent = maya \n' >"$T/sys/etc/sddm.conf"
out=$(in_installer 'echo "current=$(sddm_effective Theme Current)"')
check "/etc/sddm.conf has the highest priority (spaces trimmed)" 'grep -qxF "current=maya" <<<"$out"'
out=$(in_installer '
    greeter_env_merge ""
    greeter_env_merge "A=1"
    greeter_env_merge "A=1,QML_XHR_ALLOW_FILE_READ=1"
    greeter_env_merge "QML_XHR_ALLOW_FILE_READ=1"')
check "greeter_env_merge" '[ "$out" = "$(printf "QML_XHR_ALLOW_FILE_READ=1\nA=1,QML_XHR_ALLOW_FILE_READ=1\nA=1,QML_XHR_ALLOW_FILE_READ=1\nQML_XHR_ALLOW_FILE_READ=1")" ]'
out=$(in_installer 'sddm_vesper_conf "A=1,QML_XHR_ALLOW_FILE_READ=1" capitaine-cursors')
check "zz-vesper.conf content" 'grep -qxF "Current=vesper" <<<"$out" && grep -qxF "CursorTheme=capitaine-cursors" <<<"$out" && grep -qxF "GreeterEnvironment=A=1,QML_XHR_ALLOW_FILE_READ=1" <<<"$out" && grep -qF "sudo rm $T/sys/etc/sddm.conf.d/zz-vesper.conf" <<<"$out"'
out=$(in_installer 'sddm_vesper_conf "X=1" ""')
check "zz-vesper.conf without cursor theme" '! grep -q "CursorTheme" <<<"$out"'

# --- Archivo de AccountsService ---
new_tmp
set_icon() { in_installer "accounts_set_icon /icons/br"; }
check "users file: missing file creates [User]" '[ "$(printf "" | set_icon)" = "$(printf "[User]\nIcon=/icons/br")" ]'
check "users file: replaces Icon and keeps other keys and sections" \
    '[ "$(printf "[User]\nLanguage=es\nIcon=/old\nSystemAccount=false\n\n[InputSource0]\nxkb=es\n" | set_icon)" = "$(printf "[User]\nLanguage=es\nIcon=/icons/br\nSystemAccount=false\n\n[InputSource0]\nxkb=es")" ]'
check "users file: adds Icon to [User] before the next section" \
    '[ "$(printf "[User]\nLanguage=es\n[InputSource0]\nxkb=es\n" | set_icon)" = "$(printf "[User]\nLanguage=es\nIcon=/icons/br\n[InputSource0]\nxkb=es")" ]'
check "users file: adds [User] when missing" \
    '[ "$(printf "[InputSource0]\nxkb=es\n" | set_icon)" = "$(printf "[InputSource0]\nxkb=es\n\n[User]\nIcon=/icons/br")" ]'
check "users file: duplicate Icon lines collapse to one" \
    '[ "$(printf "[User]\nIcon=/a\nIcon=/b\n" | set_icon | grep -c "^Icon=")" = 1 ]'
check "users file: Icon in another section untouched" \
    '[ "$(printf "[Other]\nIcon=/x\n[User]\nLanguage=es\n" | set_icon)" = "$(printf "[Other]\nIcon=/x\n[User]\nLanguage=es\nIcon=/icons/br")" ]'

# --- Avatar del usuario ---
new_tmp
mkdir -p "$T/home/.config/vesper" "$T/home/my pics"
printf 'img' >"$T/home/my pics/a.png"
printf '{"avatarPath": "file://%s/home/my%%20pics/a.png"}' "$T" >"$T/home/.config/vesper/settings.json"
check "avatar from Vesper settings (file:// URL)" '[ "$(in_installer user_avatar)" = "$T/home/my pics/a.png" ]'
printf '{"avatarPath": "~/my pics/a.png"}' >"$T/home/.config/vesper/settings.json"
check "avatar from Vesper settings (~/)" '[ "$(in_installer user_avatar)" = "$T/home/my pics/a.png" ]'
printf '{"avatarPath": "/no/existe.png"}' >"$T/home/.config/vesper/settings.json"
printf 'face' >"$T/home/.face"
check "avatar falls back to ~/.face" '[ "$(in_installer user_avatar)" = "$T/home/.face" ]'
printf 'icon' >"$T/home/.face.icon"
check "~/.face.icon before ~/.face" '[ "$(in_installer user_avatar)" = "$T/home/.face.icon" ]'
rm -f "$T/home/.face.icon" "$T/home/.face"
printf 'no es json' >"$T/home/.config/vesper/settings.json"
in_installer user_avatar >/dev/null; rc=$?
check "no avatar: rc 1" '[ $rc -eq 1 ]'

# --- Instalación del tema en rutas temporales (sudo falso) ---
new_tmp
mkdir -p "$T/sys/usr/lib/sddm/sddm.conf.d" "$T/home/.config/vesper"
printf '[Theme]\nCurrent=breeze\nCursorTheme=capitaine-cursors\n[General]\nGreeterEnvironment=QT_WAYLAND_SHELL_INTEGRATION=layer-shell\n' \
    >"$T/sys/usr/lib/sddm/sddm.conf.d/general.conf"
printf 'png' >"$T/home/avatar.png"
printf '{"avatarPath": "%s/home/avatar.png"}' "$T" >"$T/home/.config/vesper/settings.json"
mkdir -p "$T/sys/var/lib/AccountsService/users"
printf '[User]\nLanguage=es\nIcon=/old\n' >"$T/sys/var/lib/AccountsService/users/tester"
stub_systemctl sddm.service
THEME_RUN='USER=tester; SRC_ROOT="$R"; sddm-greeter-qt6() { :; }; install_sddm_theme'
in_installer "$THEME_RUN" >"$T/log" 2>&1
S="$T/sys"
check "theme copied to themes dir" 'diff -r "$R/sddm/vesper" "$S/usr/share/sddm/themes/vesper" >/dev/null'
check "zz-vesper.conf written" 'grep -qxF "Current=vesper" "$S/etc/sddm.conf.d/zz-vesper.conf" && grep -qxF "CursorTheme=capitaine-cursors" "$S/etc/sddm.conf.d/zz-vesper.conf" && grep -qxF "GreeterEnvironment=QT_WAYLAND_SHELL_INTEGRATION=layer-shell,QML_XHR_ALLOW_FILE_READ=1" "$S/etc/sddm.conf.d/zz-vesper.conf"'
check "zz-vesper.conf is 644" '[ "$(stat -c %a "$S/etc/sddm.conf.d/zz-vesper.conf")" = 644 ]'
check "other SDDM config untouched" '[ "$(ls "$S/etc/sddm.conf.d")" = zz-vesper.conf ] && [ ! -e "$S/etc/sddm.conf" ] && grep -qxF "Current=breeze" "$S/usr/lib/sddm/sddm.conf.d/general.conf"'
check "avatar copied to AccountsService (644)" 'cmp -s "$T/home/avatar.png" "$S/var/lib/AccountsService/icons/tester" && [ "$(stat -c %a "$S/var/lib/AccountsService/icons/tester")" = 644 ]'
check "AccountsService users file points to icon, keeps keys" '[ "$(cat "$S/var/lib/AccountsService/users/tester")" = "$(printf "[User]\nLanguage=es\nIcon=$S/var/lib/AccountsService/icons/tester")" ]'
check "revert and preview hints printed" 'grep -qF "sudo rm $S/etc/sddm.conf.d/zz-vesper.conf" "$T/log" && grep -qF "sddm-greeter-qt6 --test-mode --theme $S/usr/share/sddm/themes/vesper" "$T/log"'
check "every system write went through sudo" 'grep -q "^cp -R" "$T/fake-sudo.log" && grep -q "^install -m 644" "$T/fake-sudo.log"'
printf 'x' >"$S/usr/share/sddm/themes/vesper/stale.qml"
in_installer "$THEME_RUN" >"$T/log" 2>&1
check "reapply replaces the theme (no stale files, no temp dirs)" 'diff -r "$R/sddm/vesper" "$S/usr/share/sddm/themes/vesper" >/dev/null && [ -z "$(ls -A "$S/usr/share/sddm/themes" | grep -v "^vesper$")" ]'
check "reapply keeps a single Icon line" '[ "$(grep -c "^Icon=" "$S/var/lib/AccountsService/users/tester")" = 1 ]'
check "fake sudo never fell back to the real one" '[ ! -e "$T/sudo.called" ]'

# Sin avatar: aviso y el resto se instala igual.
new_tmp
stub_systemctl sddm.service
in_installer "$THEME_RUN" >"$T/log" 2>&1
check "no avatar: warns, theme still installed" 'grep -q "foto de perfil" "$T/log" && [ -f "$T/sys/usr/share/sddm/themes/vesper/Main.qml" ] && [ ! -e "$T/sys/var/lib/AccountsService/icons/tester" ]'

# Origen sin tema o tema inválido: no se toca nada.
new_tmp
mkdir -p "$T/src/sddm"
in_installer 'SRC_ROOT="$T/src"; sddm-greeter-qt6() { :; }; install_sddm_theme' >"$T/log" 2>&1
check "release without theme: skipped without sudo" 'grep -q "no trae el tema" "$T/log" && [ ! -e "$T/fake-sudo.log" ]'
cp -R "$R/sddm/vesper" "$T/src/sddm/vesper"
sed -i 's/^QtVersion=6/QtVersion=5/' "$T/src/sddm/vesper/metadata.desktop"
in_installer 'SRC_ROOT="$T/src"; sddm-greeter-qt6() { :; }; install_sddm_theme' >"$T/log" 2>&1
check "invalid metadata: skipped without sudo" 'grep -q "metadata.desktop" "$T/log" && [ ! -e "$T/fake-sudo.log" ] && [ ! -e "$T/sys" ]'
check "repo theme validates" 'in_installer "validate_sddm_theme \"\$R/sddm/vesper\""'

# --- Una sola instancia tras reiniciar (qs falso) ---
# Estado: líneas "pid launch_time config_path". `qs -p DIR -d` simula que, además
# de la instancia nueva, el compositor arrancó otra (la de las dos barras).
new_tmp
cat >"$T/bin/qs" <<EOF
#!/usr/bin/env bash
state="$T/qs.state"
echo "\$*" >>"$T/qs.log"
case "\$1" in
    list)
        printf '['
        sep=""
        while read -r pid t path; do
            printf '%s{"pid": %s, "launch_time": "%s", "config_path": "%s", "id": "x%s"}' "\$sep" "\$pid" "\$t" "\$path" "\$pid"
            sep=","
        done <"\$state"
        printf ']\n'
        ;;
    kill) grep -v "^\$3 " "\$state" >"\$state.tmp"; mv "\$state.tmp" "\$state" ;;
    -p)
        echo "200 2026-01-01T10:00:05 \$2/shell.qml" >>"\$state"
        echo "300 2026-01-01T10:00:06 \$2/shell.qml" >>"\$state"
        ;;
esac
EOF
chmod +x "$T/bin/qs"
D="$T/home/.local/share/vesper"
mkdir -p "$D"
printf '100 2026-01-01T09:00:00 %s/shell.qml\n555 2026-01-01T09:30:00 /otra/shell.qml\n' "$D" >"$T/qs.state"
in_installer 'kill() { return 1; }; restart_shell' >"$T/log" 2>&1
check "restart: old instance killed" 'grep -qxF "kill --pid 100" "$T/qs.log"'
check "restart: duplicate killed, newest kept" 'grep -qxF "kill --pid 200" "$T/qs.log" && ! grep -qxF "kill --pid 300" "$T/qs.log" && grep -q "^300 " "$T/qs.state" && ! grep -q "^200 " "$T/qs.state"'
check "restart: other shells untouched" 'grep -q "^555 " "$T/qs.state" && ! grep -qxF "kill --pid 555" "$T/qs.log"'
check "restart: duplicate warned" 'grep -q "instancias de Vesper" "$T/log"'

# Orden por fecha de arranque (no por orden de la lista); una sola: no se mata nada.
: >"$T/qs.log"
printf '300 2026-01-01T10:00:06 %s/shell.qml\n100 2026-01-01T09:00:00 %s/shell.qml\n' "$D" "$D" >"$T/qs.state"
out=$(in_installer 'running_pids | tr "\n" " "')
check "running_pids sorted oldest first" '[ "$out" = "100 300 " ]'
in_installer 'kill() { return 1; }; ensure_single_instance' >"$T/log" 2>&1
check "ensure_single_instance keeps the newest" 'grep -qxF "kill --pid 100" "$T/qs.log" && [ "$(cut -d" " -f1 "$T/qs.state")" = 300 ]'
: >"$T/qs.log"
in_installer 'kill() { return 1; }; ensure_single_instance' >"$T/log" 2>&1
check "single instance: nothing killed" '! grep -q "^kill" "$T/qs.log" && ! grep -q "instancias" "$T/log"'

rm -rf "${TMPS[@]}"
exit $fail
