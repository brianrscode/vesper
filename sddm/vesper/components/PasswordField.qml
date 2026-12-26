import QtQuick

// Campo de contraseña: candado, puntos, ojo para mostrar y botón de enviar.
Rectangle {
    id: root

    property real s: 1
    property alias text: input.text
    property string placeholder
    property bool busy: false
    readonly property alias input: input
    signal submitted()

    width: 360 * s
    height: 50 * s
    radius: height / 2
    color: Theme.surface
    border.color: input.activeFocus ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.45) : Theme.divider
    border.width: Math.max(1, 1.5 * s)

    Behavior on border.color { ColorAnimation { duration: 150 } }

    Icon {
        id: lock
        anchors.left: parent.left
        anchors.leftMargin: 20 * root.s
        anchors.verticalCenter: parent.verticalCenter
        name: "lock"
        size: 17 * root.s
        color: Theme.subtext
    }

    TextInput {
        id: input
        anchors.left: lock.right
        anchors.leftMargin: 12 * root.s
        anchors.right: eye.left
        anchors.rightMargin: 10 * root.s
        anchors.verticalCenter: parent.verticalCenter
        echoMode: eye.revealed ? TextInput.Normal : TextInput.Password
        passwordCharacter: "•"
        passwordMaskDelay: 0
        color: Theme.text
        selectionColor: Theme.primary
        selectedTextColor: Theme.base
        font.family: Theme.fontMono
        font.pixelSize: (eye.revealed ? 14 : 15) * root.s
        font.letterSpacing: eye.revealed ? 0 : 3 * root.s
        clip: true
        enabled: !root.busy
        onAccepted: root.submitted()

        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: input.text.length === 0
            text: root.placeholder
            color: Qt.rgba(Theme.subtext.r, Theme.subtext.g, Theme.subtext.b, 0.6)
            font.family: Theme.fontMono
            font.pixelSize: 13 * root.s
        }
    }

    Item {
        id: eye
        property bool revealed: false
        anchors.right: submit.left
        anchors.rightMargin: 12 * root.s
        anchors.verticalCenter: parent.verticalCenter
        width: 26 * root.s
        height: width

        Icon {
            anchors.centerIn: parent
            name: eye.revealed ? "eye-off" : "eye"
            size: 18 * root.s
            color: eyeArea.containsMouse ? Theme.text : Theme.subtext
        }

        MouseArea {
            id: eyeArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                eye.revealed = !eye.revealed;
                input.forceActiveFocus();
            }
        }
    }

    Rectangle {
        id: submit
        anchors.right: parent.right
        anchors.rightMargin: 4 * root.s
        anchors.verticalCenter: parent.verticalCenter
        width: 42 * root.s
        height: width
        radius: width / 2
        color: submitArea.containsMouse ? Qt.lighter(Theme.primary, 1.08) : Theme.primary
        opacity: root.busy ? 0.6 : 1

        Icon {
            anchors.centerIn: parent
            name: "arrow-right"
            size: 18 * root.s
            color: Theme.base
            stroke: 2.4
        }

        MouseArea {
            id: submitArea
            anchors.fill: parent
            hoverEnabled: true
            enabled: !root.busy
            cursorShape: Qt.PointingHandCursor
            onClicked: root.submitted()
        }
    }
}
