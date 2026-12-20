pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "../core"

// Acciones de sesión del power menu. Bloquear no vive aquí: la lock screen es otro slice
// y la conecta shell/ModeRegistry.qml.
Singleton {
    id: root

    // Hibernar puede fallar (sin swap suficiente, sin permisos): se ejecuta con Process
    // para leer el error y avisar con una notificación.
    function hibernate(): void {
        if (!hibernateProcess.running) hibernateProcess.running = true
    }

    // Cerrar sesión depende del compositor; core/Compositor sabe cómo.
    function logout(): void {
        const command = Compositor.exitCommand
        if (command.length === 0) {
            console.warn("PowerMenu: cerrar sesión no está soportado en el compositor '" + Compositor.name + "'")
            return
        }
        Quickshell.execDetached(command)
    }

    function suspend(): void {
        Quickshell.execDetached(["systemctl", "suspend"])
    }

    function reboot(): void {
        Quickshell.execDetached(["systemctl", "reboot"])
    }

    function poweroff(): void {
        Quickshell.execDetached(["systemctl", "poweroff"])
    }

    Process {
        id: hibernateProcess
        command: ["systemctl", "hibernate"]

        stderr: StdioCollector { id: hibernateError }

        onExited: exitCode => {
            if (exitCode === 0) return
            const detail = hibernateError.text.trim()
            Quickshell.execDetached([
                "notify-send", "--app-name=Vesper",
                I18n.t("powermenu.hibernateFailed"),
                detail !== "" ? detail : "systemctl hibernate: exit " + exitCode
            ])
        }
    }
}
