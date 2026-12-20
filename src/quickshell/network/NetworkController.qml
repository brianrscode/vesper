import Quickshell
import Quickshell.Io
import "../core"

// Puerta de entrada externa del panel de red: IPC (`qs ipc call network toggle`).
// La barra sigue pudiendo abrirlo directamente en la pantalla donde se hizo clic.
Scope {
    IpcHandler {
        target: "network"

        function toggle(): void {
            Mode.toggle("network")
        }
    }
}
