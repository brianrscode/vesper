pragma Singleton

import QtQuick
import Quickshell
import "../core"

// Estado del indicador flotante (OSD) que se usa cuando una aplicación en pantalla
// completa tapa la isla. Es independiente de `Mode`: mostrarlo no cambia la barra.
// Lo enciende `Mode.showIndicator()` a través de la señal floatingIndicatorRequested.
Singleton {
    id: root

    // "volume", "brightness" o "" (oculto).
    property string current: ""
    property var targetScreen: null

    // Mismo tiempo que los indicadores de la isla (ModeRegistry: autoClose 1800).
    readonly property int hideDelay: 1800

    property Timer hideTimer: Timer {
        interval: root.hideDelay
        repeat: false
        onTriggered: root.hide()
    }

    property Connections modeConnections: Connections {
        target: Mode

        function onFloatingIndicatorRequested(name: string, screen: var): void {
            root.show(name, screen)
        }

        // Si la isla pasa a mostrar algo (fuera de pantalla completa), el OSD sobra.
        function onCurrentChanged(): void {
            if (Mode.current !== Mode.idle) root.hide()
        }
    }

    function show(name: string, screen: var): void {
        root.current = name
        root.targetScreen = screen
        root.hideTimer.restart()
    }

    // Reinicia el cierre automático mientras el usuario arrastra la barra.
    function touch(): void {
        if (root.current !== "") root.hideTimer.restart()
    }

    function hide(): void {
        root.hideTimer.stop()
        root.current = ""
        root.targetScreen = null
    }
}
