import QtQuick
import Quickshell
import Quickshell.Io

// Puerta de entrada del buscador de actualizaciones: arranca las comprobaciones
// periódicas y expone IPC (`qs ipc call update check` / `open`).
Scope {
    Component.onCompleted: UpdateService.start()

    IpcHandler {
        target: "update"

        function check(): void {
            UpdateService.check()
        }

        // Abre la configuración en la página "Acerca de".
        function open(): void {
            UpdateService.requestOpen()
        }
    }
}
