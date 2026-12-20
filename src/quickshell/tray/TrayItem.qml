import QtQuick
import Quickshell
import Quickshell.Services.SystemTray

// One tray icon. Left click activates the app, middle click runs its
// secondary action, right click opens the app's own menu (native Qt menu).
Item {
    id: root

    // Repeater-injected tray item.
    required property SystemTrayItem modelData
    readonly property SystemTrayItem item: modelData

    implicitWidth: 16
    implicitHeight: 16

    Image {
        anchors.fill: parent
        source: root.item.icon
        sourceSize: Qt.size(root.width, root.height)
        fillMode: Image.PreserveAspectFit
        smooth: true
        opacity: mouse.containsMouse ? 1 : 0.8

        Behavior on opacity {
            NumberAnimation {
                duration: 150
            }
        }
    }

    QsMenuAnchor {
        id: menuAnchor
        menu: root.item.menu
        anchor.item: root
        anchor.edges: Edges.Bottom
        anchor.gravity: Edges.Bottom
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        anchors.margins: -4
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton

        onClicked: event => {
            if (event.button === Qt.MiddleButton) {
                root.item.secondaryActivate();
            } else if (event.button === Qt.RightButton || root.item.onlyMenu) {
                if (root.item.hasMenu)
                    menuAnchor.open();
            } else {
                root.item.activate();
            }
        }
    }
}
