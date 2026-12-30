pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Wayland
import "FullscreenLogic.js" as Logic

// ¿Hay una aplicación en pantalla completa en esta pantalla? Lo lee de las ventanas que
// publica el compositor (protocolo foreign-toplevel), igual en Hyprland y en niri.
// Las llamadas a `on()` dentro de un binding se reevalúan solas cuando cambian las ventanas.
Singleton {
    id: root

    // true si la pantalla `screen` (un ShellScreen) tiene una ventana en pantalla completa.
    function on(screen: var): bool {
        if (!screen) return false
        return Logic.isFullscreen(ToplevelManager.toplevels.values, screen.name)
    }
}
