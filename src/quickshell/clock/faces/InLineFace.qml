import QtQuick
import "../../core"

// Estilo "en línea" del reloj: hora | día y mes en una fila.
// Solo dibuja; el clic para abrir el centro lo maneja ClockWidget.qml.
Item {
    implicitWidth: clockRow.implicitWidth
    implicitHeight: clockRow.implicitHeight

    Row {
        id: clockRow
        anchors.centerIn: parent
        spacing: 8

        // Time display
        Text {
            text: Time.shortTime
            font.family: Theme.fontMono
            font.pixelSize: 15
            font.weight: Font.Bold
            color: Theme.text
        }

        Rectangle {
            width: 1
            height: 15
            color: "#FF6B8B"
        }

        // Day of the week with first letter capitalized
        Text {
            text: Time.weekdayDay
            font.family: Theme.fontMono
            font.pixelSize: 10
            font.weight: Font.Bold
            color: Theme.subtext
        }

        // Month name with first letter capitalized
        Text {
            text: Time.month.charAt(0).toUpperCase() + Time.month.slice(1)
            font.family: Theme.fontDisplay
            font.pixelSize: 16
            color: "#FF6B8B"
        }
    }
}
