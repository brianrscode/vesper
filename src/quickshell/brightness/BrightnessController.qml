import Quickshell
import Quickshell.Io
import "../core"

// Puerta de entrada externa del slice de brillo: atajos del compositor vía IPC.
//   qs ipc call brightness brightnessUp | brightnessDown | panel
// Ver AudioController para el porqué de separarlo del servicio.
Scope {
    id: controller

    // Las teclas ajustan el monitor enfocado (el mismo donde aparece la píldora); si ese
    // monitor no tiene control de brillo, el servicio usa el primero que sí lo tenga.
    function focusedName(): string {
        const screen = Mode.screenFor(null)
        return screen ? screen.name : ""
    }

    IpcHandler {
        target: "brightness"

        function brightnessUp(): void {
            BrightnessService.changeBrightnessOn(controller.focusedName(), BrightnessService.brightnessStep)
            Mode.showIndicator("brightness")
        }

        function brightnessDown(): void {
            BrightnessService.changeBrightnessOn(controller.focusedName(), -BrightnessService.brightnessStep)
            Mode.showIndicator("brightness")
        }

        // Abre/cierra el panel con un slider por monitor.
        function panel(): void {
            Mode.toggle("displays")
        }
    }
}
