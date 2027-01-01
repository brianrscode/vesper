pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Wayland
import QtQuick
import "../core"
import "../components"

// Indicador flotante (volumen, brillo) para cuando hay una aplicación en pantalla completa:
// una ventana pequeña en la capa Overlay, abajo al centro de la pantalla, con la misma
// silueta de murciélago que la barra pero a escala. No pide foco de teclado y solo recibe
// el puntero dentro de su propia superficie, así que no estorba a la aplicación.
//
// No importa ningún slice: las vistas llegan desde shell.qml en `views` (nombre -> Component).
// Cada vista puede exponer `interacted` (función) para avisar de que el usuario la usa, y
// `expandable` (bool), que aquí se apaga: abrir un panel de la isla no serviría porque la
// aplicación en pantalla completa la tapa.
Scope {
    id: root

    property var views: ({})

    // Medidas del OSD: la silueta de la barra (70 px de alto, alas de 110 px) al 80 %.
    readonly property real shapeHeight: 56
    readonly property real wingWidth: 88
    readonly property real bodyPadding: 20
    readonly property real bottomMargin: 150

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: osdWindow
            required property var modelData
            screen: modelData

            // Si la aplicación sale de pantalla completa, el OSD se oculta (la isla vuelve a
            // verse). Fullscreen.on() va primero a propósito: así se evalúa desde el arranque
            // y la lista de ventanas del compositor (que llega de forma asíncrona la primera
            // vez que se lee) ya está cargada cuando llega la primera tecla.
            readonly property bool isTarget: Fullscreen.on(modelData)
                && OsdService.current !== ""
                && OsdService.targetScreen !== null
                && OsdService.targetScreen.name === modelData.name

            // Última vista mostrada: se conserva mientras se desvanece.
            property string shownName: ""
            readonly property Component view: root.views[shownName] ?? null

            onIsTargetChanged: if (isTarget) shownName = OsdService.current
            Connections {
                target: OsdService
                function onCurrentChanged(): void {
                    if (osdWindow.isTarget) osdWindow.shownName = OsdService.current
                }
            }

            // Visible mientras es el destino o mientras termina de desvanecerse.
            visible: isTarget || frame.opacity > 0
            color: "transparent"

            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "vesper-osd"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            exclusionMode: ExclusionMode.Ignore

            anchors.bottom: true
            margins.bottom: root.bottomMargin

            implicitWidth: frame.width
            implicitHeight: frame.height

            Item {
                id: frame
                width: (viewLoader.viewItem ? viewLoader.viewItem.implicitWidth : 320)
                    + root.bodyPadding * 2 + root.wingWidth * 2
                height: root.shapeHeight
                opacity: osdWindow.isTarget ? 1 : 0
                scale: osdWindow.isTarget ? 1 : 0.96
                transformOrigin: Item.Bottom

                Behavior on opacity {
                    NumberAnimation { duration: 250; easing.type: Easing.OutCubic }
                }
                Behavior on scale {
                    NumberAnimation { duration: 250; easing.type: Easing.OutBack }
                }

                BatWingShape {
                    id: wings
                    anchors.fill: parent
                    wingWidth: root.wingWidth
                }

                Loader {
                    id: viewLoader
                    readonly property Item viewItem: item as Item
                    // Centrado en el cuerpo de la silueta (entre sus bordes superior e inferior).
                    x: root.wingWidth + root.bodyPadding
                    width: frame.width - x * 2
                    height: viewItem ? viewItem.implicitHeight : 0
                    y: (wings.barTop + wings.barBottom - height) / 2
                    active: osdWindow.view !== null
                    sourceComponent: osdWindow.view

                    // Las vistas avisan de la interacción al OSD (no a la isla).
                    onLoaded: {
                        if (viewItem && typeof viewItem["interacted"] === "function")
                            viewItem["interacted"] = function () { OsdService.touch() }
                        if (viewItem && typeof viewItem["expandable"] === "boolean")
                            viewItem["expandable"] = false
                    }
                }
            }
        }
    }
}
