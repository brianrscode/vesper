import Quickshell
import Quickshell.Io
import "../core"

Scope {
    IpcHandler {
        target: "nightlight"

        function toggle(): void {
            NightLightService.toggle()
        }
    }
}
