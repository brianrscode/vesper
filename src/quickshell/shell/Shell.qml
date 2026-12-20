import Quickshell
import Quickshell.Wayland
import QtQuick
import "../core"
import "../bar" as BarSlice
import "../caffeine"

// La "isla": una ventana por pantalla que muestra la barra y, cuando hay un modo activo,
// una píldora con la vista de ese modo. No conoce ningún modo concreto: todo lo suyo
// (vista, forma, posición, foco, si es modal) está en ModeRegistry.qml.
Scope {
    id: root

    ModeRegistry { id: registry }

    Component.onCompleted: Mode.register(registry.modes)

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: shellWindow
            required property var modelData
            screen: modelData

            // La ventana mide toda la pantalla (transparente) para poder capturar clics
            // fuera de la píldora en los modos modales. Va anclada arriba/izquierda/derecha
            // (no a los cuatro lados) porque el protocolo ignora exclusiveZone con cuatro anclas.
            anchors { top: true; left: true; right: true }
            implicitHeight: modelData.height
            exclusiveZone: barVisualHeight
            color: "transparent"
            focusable: isEmbeddedMode

            readonly property real barVisualHeight: 65
            readonly property real stageWidth: 1000
            readonly property real stageHeight: 520

            // Configuración del modo actual (null en reposo). `cfg` conserva la última para
            // que la píldora no cambie de forma mientras se desvanece.
            readonly property var modeConfig: registry.modes[Mode.current] ?? null
            property var lastConfig: null
            onModeConfigChanged: if (modeConfig) lastConfig = modeConfig
            readonly property var cfg: modeConfig ?? lastConfig
            readonly property string shape: cfg ? (cfg.shape ?? "card") : "card"

            readonly property bool isEmbeddedMode: modeConfig !== null
            readonly property bool isModeTarget:
                isEmbeddedMode
                && Mode.targetScreen
                && Mode.targetScreen.name === modelData.name
            readonly property bool isModal: isModeTarget && modeConfig.modal === true

            WlrLayershell.layer: isModeTarget && Mode.current === "launcher"
                ? WlrLayer.Overlay
                : WlrLayer.Top

            WlrLayershell.keyboardFocus: isModeTarget
                ? (modeConfig.focus === "exclusive"
                    ? WlrKeyboardFocus.Exclusive
                    : WlrKeyboardFocus.OnDemand)
                : WlrKeyboardFocus.None

            onIsModeTargetChanged: {
                if (isModeTarget) modePill.forceActiveFocus()
            }

            // Caffeine: mantiene la sesión despierta mientras el servicio lo pida.
            // IdleInhibitor exige una ventana no nula para activarse.
            IdleInhibitor {
                window: shellWindow
                enabled: CaffeineService.enabled
            }

            // Zona que recibe clics: toda la pantalla en modos modales (para cerrar al
            // hacer clic fuera), solo la píldora en los demás modos y solo la barra en reposo.
            mask: Region {
                item: shellWindow.isModal ? outsideClickCatcher
                    : (shellWindow.isModeTarget ? modePill : barContent.inputRegion)
            }

            MouseArea {
                id: outsideClickCatcher
                anchors.fill: parent
                enabled: shellWindow.isModal
                onClicked: Mode.close()
            }

            // Escenario de 1000 px centrado, donde viven la barra y la píldora.
            Item {
                id: stage
                width: shellWindow.stageWidth
                height: shellWindow.stageHeight
                anchors.horizontalCenter: parent.horizontalCenter

                BarSlice.BarContent {
                    id: barContent
                    anchors.fill: parent
                    screen: shellWindow.screen
                    isModeTarget: shellWindow.isModeTarget
                }

                Rectangle {
                    id: modePill
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: shellWindow.cfg && shellWindow.cfg.top !== "center"
                        ? shellWindow.cfg.top
                        : (shellWindow.barVisualHeight - height) / 2
                    width: Math.max(380, modeLoader.item
                        ? modeLoader.item.implicitWidth + Theme.padding * 2 : 380)
                    height: Math.max(44, modeLoader.item
                        ? modeLoader.item.implicitHeight + Theme.padding * 2
                        : 44)
                    radius: shellWindow.shape === "pill" ? height / 2 : Theme.radius * 2
                    color: shellWindow.shape === "bare" ? "transparent" : Theme.base
                    border.color: Theme.border
                    border.width: shellWindow.shape === "bare" ? 0 : 2
                    clip: true
                    enabled: shellWindow.isModeTarget
                    opacity: shellWindow.isModeTarget ? 1 : 0
                    scale: shellWindow.isModeTarget ? 1 : 0.96
                    focus: shellWindow.isModeTarget
                    property real contentOpacity: 0

                    Behavior on opacity {
                        NumberAnimation { duration: 250; easing.type: Easing.OutBack }
                    }
                    Behavior on scale {
                        NumberAnimation { duration: 250; easing.type: Easing.OutBack }
                    }
                    Behavior on width {
                        NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
                    }
                    Behavior on height {
                        NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
                    }
                    Behavior on radius {
                        NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
                    }

                    Keys.onEscapePressed: event => {
                        event.accepted = true
                        Mode.close()
                    }

                    // Absorbe los clics dentro de la píldora para que no lleguen al capturador de fondo.
                    MouseArea {
                        anchors.fill: parent
                        enabled: shellWindow.isModeTarget
                    }

                    Loader {
                        id: modeLoader
                        anchors.fill: parent
                        anchors.margins: Theme.padding
                        active: shellWindow.isModeTarget
                        opacity: shellWindow.isModeTarget ? modePill.contentOpacity : 0
                        z: 1
                        sourceComponent: shellWindow.cfg ? shellWindow.cfg.view : null

                        Behavior on opacity {
                            NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
                        }

                        onActiveChanged: {
                            if (active) {
                                modePill.contentOpacity = 0
                                Qt.callLater(() => modePill.contentOpacity = 1)
                            }
                        }

                        onSourceComponentChanged: {
                            if (active) {
                                modePill.contentOpacity = 0
                                Qt.callLater(() => modePill.contentOpacity = 1)
                            }
                        }

                    onLoaded: {
                        if (item && Mode.current === "launcher" && item.focusSearch) {
                            item.focusSearch()
                            Qt.callLater(() => item.focusSearch())
                        }
                    }
                    }
                }
            }
        }
    }
}
