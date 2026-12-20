import QtQuick
import Quickshell
import Quickshell.Io
import "../core"
import "../update" as UpdateSlice

Scope {
    SettingsPanel {}

    // Clic en el aviso de actualización o `qs ipc call update open`.
    Connections {
        target: UpdateSlice.UpdateService
        function onOpenRequested(): void {
            SettingsService.openPage("about", Mode.screenFor())
        }
    }

    IpcHandler {
        target: "settings"

        function toggle(): void {
            SettingsService.toggle(Mode.screenFor())
        }
    }
}
