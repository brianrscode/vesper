pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.UPower

// Perfil de energía del sistema (power-profiles-daemon vía Quickshell.Services.UPower).
// No guarda estado propio: el daemon es la única fuente de verdad y además persiste el
// perfil elegido entre reinicios. Los nombres son los mismos que usa powerprofilesctl.
Singleton {
    id: root

    readonly property var names: ["power-saver", "balanced", "performance"]

    readonly property string current: nameFor(PowerProfiles.profile)
    readonly property bool hasPerformance: PowerProfiles.hasPerformanceProfile

    function nameFor(profile: int): string {
        if (profile === PowerProfile.PowerSaver) return "power-saver"
        if (profile === PowerProfile.Performance) return "performance"
        return "balanced"
    }

    function profileFor(name: string): int {
        if (name === "power-saver") return PowerProfile.PowerSaver
        if (name === "balanced") return PowerProfile.Balanced
        if (name === "performance") return PowerProfile.Performance
        return -1
    }

    function isAvailable(name: string): bool {
        return profileFor(name) >= 0 && (name !== "performance" || root.hasPerformance)
    }

    // Devuelve false si el perfil no existe o el equipo no lo soporta.
    function set(name: string): bool {
        if (!isAvailable(name)) {
            console.warn("PowerProfiles: perfil no disponible '" + name + "'")
            return false
        }
        PowerProfiles.profile = profileFor(name)
        return true
    }

    // Pasa al siguiente perfil disponible (power-saver → balanced → performance → …).
    function cycle(): void {
        const available = root.names.filter(name => isAvailable(name))
        const index = available.indexOf(root.current)
        set(available[(index + 1) % available.length])
    }
}
