pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

// Qué compositor corre y qué monitor tiene el foco. Es la única pieza que sabe de
// diferencias entre compositores para esto, así `Mode` y los slices no importan
// ningún otro slice para averiguarlo.
QtObject {
    id: root

    readonly property bool isNiri: Boolean(Quickshell.env("NIRI_SOCKET"))
    readonly property bool isHyprland: Boolean(Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE"))

    // Hyprland 0.55+ con config Lua (hyprland.lua) ya no acepta la sintaxis vieja
    // de dispatch ("workspace 3"): espera una expresión Lua (hl.dsp.focus({...})).
    property bool hyprlandLua: false

    readonly property Process hyprlandLuaProbe: Process {
        running: root.isHyprland
        command: ["sh", "-c", "test -f \"${XDG_CONFIG_HOME:-$HOME/.config}/hypr/hyprland.lua\""]
        onExited: code => root.hyprlandLua = code === 0
    }

    // Ejecuta un dispatcher de Hyprland en la sintaxis que entiende la config activa.
    // lua: expresión hl.dsp.*, por ejemplo `hl.dsp.focus({ workspace = 3 })`.
    // legacy: dispatcher clásico, por ejemplo `workspace 3`.
    function hyprlandDispatch(lua, legacy) {
        Hyprland.dispatch(root.hyprlandLua ? lua : legacy);
    }

    readonly property string name: {
        if (isNiri) return "niri";
        if (isHyprland) return "hyprland";
        return "unknown";
    }

    // Comando para cerrar la sesión del compositor ([] si no se sabe cómo).
    readonly property var exitCommand: {
        if (isHyprland) return ["hyprctl", "dispatch", hyprlandLua ? "hl.dsp.exit()" : "exit"];
        if (isNiri) return ["niri", "msg", "action", "quit", "--skip-confirmation"];
        return [];
    }

    // Niri no ofrece un módulo de Quickshell: el slice `workspaces` lo lee con
    // `niri msg` y publica aquí el resultado.
    property string niriFocusedOutput: ""

    // Nombre del monitor con foco ("" si no se puede saber).
    readonly property string focusedOutput: {
        if (isHyprland) return Hyprland.focusedMonitor ? (Hyprland.focusedMonitor.name || "") : "";
        if (isNiri) return niriFocusedOutput;
        return "";
    }
}
