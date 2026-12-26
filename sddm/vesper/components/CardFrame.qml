import QtQuick

// Tarjeta con título, lista navegable con teclado y pie de ayuda.
// ↑/↓ mueve la selección, Enter elige, Esc cierra.
FocusScope {
    id: root

    property real s: 1
    property string title
    property string hint          // "para elegir · Enter · Esc para volver"
    property alias model: view.model
    property alias delegate: view.delegate
    property alias currentIndex: view.currentIndex
    property real rowHeight: 58
    property real rowSpacing: 10
    property int maxRows: 6
    signal activated(int index)
    signal closed()

    width: 400 * s
    height: frame.height

    function open(index) {
        view.currentIndex = Math.max(0, index);
        view.positionViewAtIndex(view.currentIndex, ListView.Contain);
        view.forceActiveFocus();
    }

    Rectangle {
        id: frame
        width: parent.width
        height: column.height + 2 * 24 * root.s
        radius: 24 * root.s
        color: Theme.card
        border.color: Theme.border
        border.width: Math.max(1, 1.5 * root.s)

        // Absorbe los clics para que no cierren la tarjeta.
        MouseArea { anchors.fill: parent }

        Column {
            id: column
            x: 18 * root.s
            y: 26 * root.s
            width: parent.width - 2 * x
            spacing: 14 * root.s

            Text {
                x: 4 * root.s
                text: root.title
                color: Theme.text
                font.family: Theme.fontMono
                font.pixelSize: 16 * root.s
                font.bold: true
            }

            ListView {
                id: view
                width: parent.width
                height: Math.min(contentHeight, root.maxRows * (root.rowHeight + root.rowSpacing) * root.s - root.rowSpacing * root.s)
                spacing: root.rowSpacing * root.s
                clip: true
                focus: true
                boundsBehavior: Flickable.StopAtBounds
                keyNavigationWraps: true
                highlightFollowsCurrentItem: true
                highlightMoveDuration: 0

                Keys.onReturnPressed: root.activated(currentIndex)
                Keys.onEnterPressed: root.activated(currentIndex)
                Keys.onEscapePressed: root.closed()
            }

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 2 * root.s

                Icon { name: "arrow-up"; size: 12 * root.s; color: Theme.subtext; anchors.verticalCenter: parent.verticalCenter }
                Icon { name: "arrow-down"; size: 12 * root.s; color: Theme.subtext; anchors.verticalCenter: parent.verticalCenter }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    leftPadding: 4 * root.s
                    text: root.hint
                    color: Theme.subtext
                    font.family: Theme.fontMono
                    font.pixelSize: 11 * root.s
                }
            }
        }
    }

    Keys.onEscapePressed: root.closed()
}
