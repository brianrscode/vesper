import Quickshell
import Quickshell.Io
import "../core"

Scope {
    IpcHandler {
        target: "caffeine"

        function toggle(): void {
            CaffeineService.toggle()
        }
    }
}
