import QtQuick
import QtQuick.Shapes

// Tarjeta "Cambiar de usuario": usuarios de SDDM y, al final, "Otro usuario…"
// para escribir el nombre a mano. `chosen(users.length)` = otro usuario.
CardFrame {
    id: root

    property var users: []        // [{ name, realName, photo, needsPassword }]
    property int selectedIndex: -1
    property var strings: ({})
    signal chosen(int index)

    model: users.length + 1
    onActivated: index => root.chosen(index)

    delegate: Item {
        id: row
        required property int index
        readonly property bool isOther: index >= root.users.length
        readonly property var user: isOther ? null : root.users[index]
        readonly property bool selected: index === root.selectedIndex
        readonly property bool current: ListView.isCurrentItem

        width: ListView.view.width
        height: (isOther ? 48 : root.rowHeight) * root.s

        Rectangle {
            anchors.fill: parent
            visible: !row.isOther
            radius: 10 * root.s
            color: row.selected || row.current || area.containsMouse ? Theme.surfaceHigh : "transparent"
            border.width: Math.max(1, root.s)
            border.color: row.selected ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.35)
                : row.current ? Theme.border : "transparent"
        }

        // Fila "Otro usuario…" con borde discontinuo.
        Shape {
            anchors.fill: parent
            visible: row.isOther
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: row.current || area.containsMouse ? Theme.subtext : Theme.divider
                strokeWidth: Math.max(1, root.s)
                strokeStyle: ShapePath.DashLine
                dashPattern: [3, 3]
                fillColor: row.current || area.containsMouse ? Qt.rgba(1, 1, 1, 0.03) : "transparent"
                PathRectangle {
                    x: 0.5
                    y: 0.5
                    width: row.width - 1
                    height: row.height - 1
                    radius: 10 * root.s
                }
            }
        }

        Row {
            visible: row.isOther
            anchors.left: parent.left
            anchors.leftMargin: 14 * root.s
            anchors.verticalCenter: parent.verticalCenter
            spacing: 12 * root.s

            Icon { name: "plus"; size: 16 * root.s; color: Theme.subtext; anchors.verticalCenter: parent.verticalCenter }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: root.strings.otherUser || ""
                color: Theme.subtext
                font.family: Theme.fontMono
                font.pixelSize: 12 * root.s
            }
        }

        Avatar {
            id: avatar
            visible: !row.isOther
            anchors.left: parent.left
            anchors.leftMargin: 10 * root.s
            anchors.verticalCenter: parent.verticalCenter
            size: 40 * root.s
            name: row.user ? row.user.name : ""
            source: row.user ? row.user.photo : ""
            letterColor: row.selected ? Theme.primary : Theme.text
            letterSize: 16 * root.s
        }

        Column {
            visible: !row.isOther
            anchors.left: avatar.right
            anchors.leftMargin: 12 * root.s
            anchors.right: check.left
            anchors.rightMargin: 8 * root.s
            anchors.verticalCenter: parent.verticalCenter
            spacing: 3 * root.s

            Text {
                width: parent.width
                text: row.user ? row.user.name : ""
                color: Theme.text
                elide: Text.ElideRight
                font.family: Theme.fontMono
                font.pixelSize: 14 * root.s
                font.bold: true
            }
            Text {
                width: parent.width
                elide: Text.ElideRight
                text: {
                    if (!row.user) return "";
                    if (row.selected) return root.strings.currentUser || "";
                    if (row.user.realName !== "" && row.user.realName !== row.user.name) return row.user.realName;
                    if (!row.user.needsPassword) return root.strings.noPassword || "";
                    return root.strings.localAccount || "";
                }
                color: Theme.subtext
                font.family: Theme.fontMono
                font.pixelSize: 11 * root.s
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
