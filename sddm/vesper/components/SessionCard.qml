import QtQuick

// Tarjeta "Entorno de escritorio": sesiones de SDDM con su descripción y si son
// Wayland o X11 (la etiqueta se oculta si no se puede saber).
CardFrame {
    id: root

    property var sessions: []     // [{ name, comment, kind }]
    property int selectedIndex: -1
    signal chosen(int index)

    model: sessions.length
    onActivated: index => root.chosen(index)

    delegate: Item {
        id: row
        required property int index
        readonly property var session: root.sessions[index]
        readonly property bool selected: index === root.selectedIndex
        readonly property bool current: ListView.isCurrentItem

        width: ListView.view.width
        height: root.rowHeight * root.s

        Rectangle {
            anchors.fill: parent
            radius: 10 * root.s
            color: row.selected || row.current || area.containsMouse ? Theme.surfaceHigh : "transparent"
            border.width: Math.max(1, root.s)
            border.color: row.selected ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.35)
                : row.current ? Theme.border : "transparent"
        }

        Rectangle {
            id: tile
            anchors.left: parent.left
            anchors.leftMargin: 10 * root.s
            anchors.verticalCenter: parent.verticalCenter
            width: 36 * root.s
            height: width
            radius: 9 * root.s
            color: row.selected ? Theme.primary : Theme.tile

            Icon {
                anchors.centerIn: parent
                name: "monitor"
                size: 16 * root.s
                color: row.selected ? Theme.base : Theme.subtext
            }
        }

        Column {
            anchors.left: tile.right
            anchors.leftMargin: 12 * root.s
            anchors.right: badge.visible ? badge.left : check.left
            anchors.rightMargin: 10 * root.s
            anchors.verticalCenter: parent.verticalCenter
            spacing: 3 * root.s

            Text {
                width: parent.width
                text: row.session ? row.session.name : ""
                color: Theme.text
                elide: Text.ElideRight
                font.family: Theme.fontMono
                font.pixelSize: 14 * root.s
                font.bold: true
            }
            Text {
                width: parent.width
                visible: text !== ""
                text: row.session ? row.session.comment : ""
                color: Theme.subtext
                elide: Text.ElideRight
                font.family: Theme.fontMono
                font.pixelSize: 11 * root.s
            }
        }

        Rectangle {
            id: badge
            anchors.right: row.selected ? check.left : parent.right
            anchors.rightMargin: (row.selected ? 12 : 10) * root.s
            anchors.verticalCenter: parent.verticalCenter
            visible: row.session && row.session.kind !== ""
            width: badgeText.implicitWidth + 16 * root.s
            height: 22 * root.s
            radius: height / 2
            color: Theme.border

            Text {
                id: badgeText
                anchors.centerIn: parent
                text: row.session ? row.session.kind : ""
                color: Theme.text
                font.family: Theme.fontMono
                font.pixelSize: 10 * root.s
                font.bold: true
            }
        }

        Icon {
            id: check
            anchors.right: parent.right
            anchors.rightMargin: 12 * root.s
            anchors.verticalCenter: parent.verticalCenter
            name: "check"
            size: 18 * root.s
            color: Theme.primary
            visible: row.selected
        }

        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.chosen(row.index)
        }
    }
}
