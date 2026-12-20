pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import "../components"
import "../core"

// Selección de región sobre el freeze. Ocupa toda la pantalla objetivo en la capa
// Overlay y muestra el PNG congelado de fondo; aquí no se captura nada: solo se calcula
// la geometría y se entrega a ScreenshotService.capture() al pulsar "Capturar".
PanelWindow {
    id: root

    screen: {
        const screens = Quickshell.screens
        for (let index = 0; index < screens.length; index++) {
            if (screens[index].name === ScreenshotService.screenName) return screens[index]
        }
        return screens.length > 0 ? screens[0] : null
    }

    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "black"

    WlrLayershell.namespace: "vesper-screenshot"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    // Selección en coordenadas lógicas locales (siempre normalizada: w, h >= 0).
    property real selX: 0
    property real selY: 0
    property real selW: 0
    property real selH: 0
    readonly property bool hasSelection: selW >= 1 && selH >= 1

    // Escala lógico → dispositivo, a partir del tamaño real del PNG.
    readonly property real scaleX: frozen.implicitWidth > 0 && width > 0 ? frozen.implicitWidth / width : 1
    readonly property real scaleY: frozen.implicitHeight > 0 && height > 0 ? frozen.implicitHeight / height : 1

    readonly property int handleSize: 12

    // Arrastre en curso: "create", "move" o "resize". En resize, qué bordes se mueven.
    property string dragMode: ""
    property bool dragLeft: false
    property bool dragRight: false
    property bool dragTop: false
    property bool dragBottom: false
    property real pressX: 0
    property real pressY: 0
    property var startRect: ({ x: 0, y: 0, w: 0, h: 0 })

    function clamp(value, low, high) {
        return Math.max(low, Math.min(high, value))
    }

    // Fija la selección a partir de dos esquinas cualesquiera (normaliza tamaños negativos).
    function setFromEdges(left, top, right, bottom) {
        const l = clamp(Math.min(left, right), 0, width)
        const r = clamp(Math.max(left, right), 0, width)
        const t = clamp(Math.min(top, bottom), 0, height)
        const b = clamp(Math.max(top, bottom), 0, height)
        selX = l
        selY = t
        selW = r - l
        selH = b - t
    }

    function beginDrag(mode, mouseX, mouseY) {
        dragMode = mode
        pressX = mouseX
        pressY = mouseY
        startRect = { x: selX, y: selY, w: selW, h: selH }
    }

    function updateDrag(mouseX, mouseY) {
        const mx = clamp(mouseX, 0, width)
        const my = clamp(mouseY, 0, height)
        const dx = mx - pressX
        const dy = my - pressY
        const r = startRect

        if (dragMode === "create") {
            setFromEdges(pressX, pressY, mx, my)
        } else if (dragMode === "move") {
            selX = clamp(r.x + dx, 0, width - r.w)
            selY = clamp(r.y + dy, 0, height - r.h)
        } else if (dragMode === "resize") {
            setFromEdges(
                dragLeft ? r.x + dx : r.x,
                dragTop ? r.y + dy : r.y,
                dragRight ? r.x + r.w + dx : r.x + r.w,
                dragBottom ? r.y + r.h + dy : r.y + r.h)
        }
    }

    function captureSelection() {
        if (!hasSelection || frozen.status !== Image.Ready) return
        ScreenshotService.capture(selX, selY, selW, selH, width, height,
                                  frozen.implicitWidth, frozen.implicitHeight)
    }

    // Fondo: el monitor congelado, estirado al tamaño lógico de la ventana.
    Image {
        id: frozen
        anchors.fill: parent
        source: ScreenshotService.freezePath !== "" ? "file://" + ScreenshotService.freezePath : ""
        fillMode: Image.Stretch
        cache: false
        asynchronous: false
        smooth: true

        onStatusChanged: {
            if (status === Image.Error) ScreenshotService.fail("freeze: " + ScreenshotService.freezePath)
        }
    }

    // Oscurece todo menos la selección (cuatro bandas alrededor).
    Item {
        anchors.fill: parent

        Rectangle {
            visible: !root.hasSelection
            anchors.fill: parent
            color: Theme.overlay
        }
        Rectangle {
            visible: root.hasSelection
            x: 0; y: 0; width: parent.width; height: root.selY
            color: Theme.overlay
        }
        Rectangle {
            visible: root.hasSelection
            x: 0; y: root.selY + root.selH
            width: parent.width; height: parent.height - y
            color: Theme.overlay
        }
        Rectangle {
            visible: root.hasSelection
            x: 0; y: root.selY; width: root.selX; height: root.selH
            color: Theme.overlay
        }
        Rectangle {
            visible: root.hasSelection
            x: root.selX + root.selW; y: root.selY
            width: parent.width - x; height: root.selH
            color: Theme.overlay
        }
    }

    // Teclado y ratón sobre toda la pantalla: arrastrar fuera crea, dentro mueve.
    MouseArea {
        id: canvas
        anchors.fill: parent
        focus: true
        cursorShape: root.dragMode === "move" ? Qt.ClosedHandCursor : Qt.CrossCursor

        Keys.onPressed: event => {
            if (event.key === Qt.Key_Escape) {
                ScreenshotService.cancel()
                event.accepted = true
            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                root.captureSelection()
                event.accepted = true
            }
        }

        onPressed: mouse => {
            const inside = root.hasSelection
                && mouse.x >= root.selX && mouse.x <= root.selX + root.selW
                && mouse.y >= root.selY && mouse.y <= root.selY + root.selH
            root.beginDrag(inside ? "move" : "create", mouse.x, mouse.y)
            if (!inside) root.setFromEdges(mouse.x, mouse.y, mouse.x, mouse.y)
        }
        onPositionChanged: mouse => root.updateDrag(mouse.x, mouse.y)
        onReleased: root.dragMode = ""
    }

    // Borde de la selección.
    Rectangle {
        visible: root.hasSelection
        x: root.selX; y: root.selY; width: root.selW; height: root.selH
        color: "transparent"
        border.width: 2
        border.color: Theme.primary
    }

    // Ocho tiradores: esquinas y centros de los bordes. fx/fy: 0 = izquierda/arriba,
    // 0.5 = centro, 1 = derecha/abajo.
    Repeater {
        model: [
            { fx: 0, fy: 0, cursor: Qt.SizeFDiagCursor },
            { fx: 0.5, fy: 0, cursor: Qt.SizeVerCursor },
            { fx: 1, fy: 0, cursor: Qt.SizeBDiagCursor },
            { fx: 1, fy: 0.5, cursor: Qt.SizeHorCursor },
            { fx: 1, fy: 1, cursor: Qt.SizeFDiagCursor },
            { fx: 0.5, fy: 1, cursor: Qt.SizeVerCursor },
            { fx: 0, fy: 1, cursor: Qt.SizeBDiagCursor },
            { fx: 0, fy: 0.5, cursor: Qt.SizeHorCursor }
        ]

        delegate: Rectangle {
            id: handle
            required property var modelData

            visible: root.hasSelection
            width: root.handleSize
            height: root.handleSize
            radius: root.handleSize / 2
            x: root.selX + root.selW * modelData.fx - width / 2
            y: root.selY + root.selH * modelData.fy - height / 2
            color: Theme.primary
            border.width: 2
            border.color: Theme.base

            MouseArea {
                anchors.fill: parent
                anchors.margins: -4
                cursorShape: handle.modelData.cursor

                onPressed: mouse => {
                    const point = mapToItem(canvas, mouse.x, mouse.y)
                    root.dragLeft = handle.modelData.fx === 0
                    root.dragRight = handle.modelData.fx === 1
                    root.dragTop = handle.modelData.fy === 0
                    root.dragBottom = handle.modelData.fy === 1
                    root.beginDrag("resize", point.x, point.y)
                }
                onPositionChanged: mouse => {
                    const point = mapToItem(canvas, mouse.x, mouse.y)
                    root.updateDrag(point.x, point.y)
                }
                onReleased: root.dragMode = ""
            }
        }
    }

    // Tamaño de la selección en píxeles de dispositivo.
    Rectangle {
        id: sizeLabel
        visible: root.hasSelection
        width: sizeText.implicitWidth + 12
        height: sizeText.implicitHeight + 6
        radius: 6
        color: Theme.surface
        x: root.clamp(root.selX, 0, root.width - width)
        y: root.selY - height - 6 >= 0 ? root.selY - height - 6 : root.selY + 6

        Text {
            id: sizeText
            anchors.centerIn: parent
            text: Math.round(root.selW * root.scaleX) + " × " + Math.round(root.selH * root.scaleY)
            color: Theme.text
            font.family: Theme.fontMono
            font.pixelSize: Theme.fontSm
        }
    }

    // Barra de acciones: debajo de la selección si cabe, si no encima, si no dentro.
    Rectangle {
        id: toolbar
        visible: root.hasSelection && root.dragMode === ""
        width: buttons.implicitWidth + 16
        height: buttons.implicitHeight + 16
        radius: 30
        color: Theme.surface
        border.width: 1
        border.color: Theme.border

        readonly property real gap: 10

        x: root.clamp(root.selX + root.selW / 2 - width / 2, 0, root.width - width)
        y: {
            const below = root.selY + root.selH + gap
            if (below + height <= root.height) return below
            const above = root.selY - gap - height
            if (above >= 0) return above
            return root.clamp(root.selY + root.selH - height - gap, 0, root.height - height)
        }

        Row {
            id: buttons
            anchors.centerIn: parent
            spacing: 8

            PillAction {
                text: I18n.t("screenshot.cancel")
                onClicked: ScreenshotService.cancel()
            }

            PillAction {
                text: I18n.t("screenshot.capture")
                primary: true
                onClicked: root.captureSelection()
            }
        }
    }

    // Pista inicial mientras no hay selección.
    Rectangle {
        visible: !root.hasSelection
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: 40
        width: hintText.implicitWidth + 24
        height: hintText.implicitHeight + 12
        radius: height / 2
        color: Theme.surface

        Text {
            id: hintText
            anchors.centerIn: parent
            text: I18n.t("screenshot.hint")
            color: Theme.text
            font.family: Theme.fontMono
            font.pixelSize: Theme.fontSm
        }
    }

    Component.onCompleted: canvas.forceActiveFocus()
}
