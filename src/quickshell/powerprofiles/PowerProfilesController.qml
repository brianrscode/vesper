import Quickshell
import Quickshell.Io

// Puerta de entrada externa de los perfiles de energía:
//   qs ipc call powerprofiles get | cycle | set <power-saver|balanced|performance>
Scope {
    // Crea el servicio al arrancar: PowerProfiles lee el perfil por D-Bus de forma
    // asíncrona, y si se creara en la primera llamada IPC devolvería el valor por defecto.
    readonly property string profile: PowerProfilesService.current

    IpcHandler {
        target: "powerprofiles"

        function get(): string {
            return PowerProfilesService.current
        }

        function set(name: string): string {
            return PowerProfilesService.set(name) ? PowerProfilesService.current : "unavailable: " + name
        }

        function cycle(): string {
            PowerProfilesService.cycle()
            return PowerProfilesService.current
        }
    }
}
