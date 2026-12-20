pragma Singleton

import QtQuick
import Quickshell

Singleton {
    id: root

    property bool open: false
    property var targetScreen: null
    // Página visible del panel: "general", "themes" o "about".
    property string page: "general"

    function toggle(screen: var): void {
        if (open) {
            close()
            return
        }

        targetScreen = screen || Quickshell.cursorScreen
        open = true
    }

    // Abre el panel directamente en una página (p. ej. "about" desde el aviso de actualización).
    function openPage(name: string, screen: var): void {
        page = name
        targetScreen = screen || Quickshell.cursorScreen
        open = true
    }

    function close(): void {
        open = false
        targetScreen = null
    }
}
