import QtQuick
import "../../core"

// Estilo "apilado" del reloj: hora y segundos arriba, fecha abajo.
// Solo dibuja; el clic para abrir el centro lo maneja ClockWidget.qml.
Item {
    implicitWidth: clockColumn.implicitWidth
    implicitHeight: clockColumn.implicitHeight

    Column {
        id: clockColumn
        spacing: -2
        anchors.centerIn: parent

        // Separa horas y minutos de los segundos para darles distinto tamaño y color.
        Item {
            // Ajusta el tamaño al texto para que la columna conserve su ancho correcto.
            implicitWidth: timeText.implicitWidth + secondsText.implicitWidth + 3
            implicitHeight: timeText.implicitHeight

            Text {
                id: timeText
                text: Time.shortTime
                font.family: Theme.fontMono
                font.pixelSize: 15
                font.weight: Font.Black
                color: Theme.primary
            }

            // Los segundos se muestran más pequeños y con el color de acento terciario.
            Text {
                id: secondsText
                text: ":" + Time.seconds
                font.family: Theme.fontMono
                font.pixelSize: 11
                font.weight: Font.Bold
                color: Theme.warning
                anchors.left: timeText.right
                anchors.leftMargin: 3
                // Alinea la base del texto para bajar los segundos respecto al centrado anterior.
                anchors.baseline: timeText.baseline
            }
        }

        // Fecha
        Text {
            text: Time.date
            font.family: Theme.fontMono
            font.pixelSize: 10
            font.weight: Font.Bold
            color: Theme.subtext
        }
    }
}
