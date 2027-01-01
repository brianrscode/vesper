import QtQuick
import Quickshell
import Quickshell.Io
import "../core"

Scope {
    // Crea el servicio al arrancar: carga los fijados y aplica el límite de cliphist
    // elegido en Ajustes sin esperar a que se abra el portapapeles.
    Component.onCompleted: ClipboardService.applyLimit()

    IpcHandler {
        target: "clipboard"

        function toggle(): void {
            Mode.toggle("clipboard")
        }

        function clear(): void {
            ClipboardService.clear()
        }
    }
}
