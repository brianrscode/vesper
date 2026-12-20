import Quickshell
import Quickshell.Wayland
import QtQuick
import "../core"

// Bloqueo automático por inactividad y apagado de pantalla mientras está bloqueada.
//
//   sin actividad `lockAfter` s              → se bloquea
//   bloqueada y sin actividad `screenOffAfter` s → se apaga la pantalla (DPMS)
//   cualquier actividad                      → la pantalla se enciende
//
// Los tiempos son segundos y se cambian aquí.
Scope {
    id: root

    property int lockAfter: 300
    property int screenOffAfter: 60

    property bool screenIsOff: false

    // 1) Bloquear tras `lockAfter` segundos sin actividad.
    // respectInhibitors: true => si hay un inhibidor activo (por ejemplo el botón de
    // Cafeína o un reproductor de video), no se bloquea.
    IdleMonitor {
        enabled: !Lockscreen.locked
        timeout: root.lockAfter
        respectInhibitors: true

        onIsIdleChanged: {
            if (isIdle) Lockscreen.lock()
        }
    }

    // 2) Mientras está bloqueada, detectar actividad (timeout corto: "idle" a partir de 1 s).
    IdleMonitor {
        id: activity
        enabled: Lockscreen.locked
        timeout: 1
        respectInhibitors: false

        onIsIdleChanged: {
            if (!isIdle) root.screenOn()
        }
    }

    // 3) Si sigue bloqueada y sin actividad durante `screenOffAfter` s, apagar la pantalla.
    // Cualquier actividad detiene este Timer (running pasa a false) y al volver a quedar
    // inactiva empieza de cero.
    Timer {
        interval: root.screenOffAfter * 1000
        repeat: false
        running: Lockscreen.locked && activity.isIdle && !root.screenIsOff
        onTriggered: root.screenOff()
    }

    // Al desbloquear, asegurar que la pantalla esté encendida.
    Connections {
        target: Lockscreen

        function onLockedChanged() {
            if (!Lockscreen.locked) root.screenOn()
        }
    }

    function screenOff() {
        if (Compositor.isHyprland) {
            Compositor.hyprlandDispatch('hl.dsp.dpms({ action = "off" })', "dpms off")
        } else if (Compositor.isNiri) {
            Quickshell.execDetached(["niri", "msg", "action", "power-off-monitors"])
        } else {
            return
        }
        root.screenIsOff = true
    }

    function screenOn() {
        if (!root.screenIsOff) return

        // Niri enciende los monitores solo con la entrada; Hyprland necesita la orden
        // (o `misc { key_press_enables_dpms = true; mouse_move_enables_dpms = true }`).
        if (Compositor.isHyprland)
            Compositor.hyprlandDispatch('hl.dsp.dpms({ action = "on" })', "dpms on")

        root.screenIsOff = false
    }
}
