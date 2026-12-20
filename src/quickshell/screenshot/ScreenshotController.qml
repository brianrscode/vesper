import QtQuick
import Quickshell
import Quickshell.Io

// Puerta de entrada externa de la captura por región:
//   qs ipc call screenshot region   → congela el monitor con foco y abre la selección
//   qs ipc call screenshot cancel   → cierra la selección sin capturar
// El overlay solo existe mientras hay una selección activa (no cuesta nada en reposo).
Scope {
    LazyLoader {
        active: ScreenshotService.active

        ScreenshotOverlay {}
    }

    IpcHandler {
        target: "screenshot"

        function region(): void {
            ScreenshotService.startRegion()
        }

        function cancel(): void {
            ScreenshotService.cancel()
        }
    }
}
