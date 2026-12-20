import QtQuick
import QtQuick.Layouts
import "../components"
import "../core"

// Campo de texto del panel de Wi-Fi (52 px): icono, texto y, si es `secret`, botón para
// mostrar la contraseña. `error` pinta el borde rojo.
Rectangle {
    id: field
    property alias input: fieldInput
    property string icon
    property string placeholder
    property bool error: false
    property bool secret: false
    property bool revealed: false
    signal accepted()
    signal escaped()

    Layout.fillWidth: true
    Layout.preferredHeight: 52
    radius: 14
    color: Theme.surfaceHigh
    border.width: error ? 1.5 : 1
    border.color: error ? Theme.danger
        : fieldInput.activeFocus ? Qt.alpha(Theme.primary, 0.5) : "transparent"

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 14
        anchors.rightMargin: field.secret ? 4 : 14
        spacing: 8

        Image { source: Qt.resolvedUrl("../assets/icons/network/" + field.icon) }

        TextInput {
            id: fieldInput
            Layout.fillWidth: true
            color: Theme.text
            font.family: Theme.fontMono
            font.pixelSize: field.secret && !field.revealed ? 16 : 14
            font.letterSpacing: field.secret && !field.revealed ? 3.2 : 0
            echoMode: field.secret && !field.revealed ? TextInput.Password : TextInput.Normal
            passwordCharacter: "•"
            clip: true
            selectByMouse: true
            onAccepted: field.accepted()
            Keys.onEscapePressed: field.escaped()

            Text {
                anchors.fill: parent
                verticalAlignment: Text.AlignVCenter
                visible: fieldInput.text === ""
                text: field.placeholder
                color: Theme.subtext
                font.family: Theme.fontMono
                font.pixelSize: 14
            }
        }

        IconButton {
            visible: field.secret
            icon: "network/panel_eye.svg"
            onClicked: field.revealed = !field.revealed
        }
    }
}
