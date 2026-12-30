import Quickshell
import Quickshell.Io
import "../core"

// Puerta de entrada externa del slice de brillo: atajos del compositor vía IPC.
//   qs ipc call brightness brightnessUp | brightnessDown
// Ver AudioController para el porqué de separarlo del servicio.
Scope {
    IpcHandler {
        target: "brightness"

        function brightnessUp(): void {
            BrightnessService.changeBrightness(BrightnessService.brightnessStep)
            Mode.showIndicator("brightness")
        }

        function brightnessDown(): void {
            BrightnessService.changeBrightness(-BrightnessService.brightnessStep)
            Mode.showIndicator("brightness")
        }
    }
}
