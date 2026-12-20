import QtQuick
// QtQuick.Layouts trae RowLayout, que acomoda ícono, barra y porcentaje en una fila.
import QtQuick.Layouts

// Componente reutilizable: ícono + barra deslizante + porcentaje.
// No conoce ningún servicio; solo muestra los valores que recibe y avisa con señales
// cuando el usuario interactúa. Cada vista (volumen, brillo) lo conecta a su servicio.
// No dibuja el fondo de "píldora": ese fondo es de la isla dinámica que lo contiene.
Item {
    id: root

    // Glifo del ícono (viene de la propiedad "icon" de cada servicio).
    property string icon: ""
    // Texto que se muestra a la derecha, por ejemplo "83%".
    property string label: ""
    // Valor actual de la barra. Lo define quien usa el componente (nunca la barra misma).
    property real value: 0
    // Valor que corresponde a la barra completamente llena (1.0 = 100 %).
    property real maxValue: 1.0
    // Si es true, el relleno se atenúa (útil para mostrar que el audio está silenciado).
    property bool dimmed: false

    // Apariencia. Se pueden sobrescribir desde cada vista o desde la isla.
    property color fillColor
    property color trackColor
    property color textColor
    // Los íconos de los servicios son glifos Nerd Font: cambia esto por la fuente que uses.
    property string iconFontFamily: "Symbols Nerd Font"
    property int iconSize: 20
    property int textSize: 15
    property int trackHeight: 8

    // Se emite mientras el usuario presiona o arrastra la barra, con el nuevo valor
    // ya convertido a la escala de maxValue. La vista decide qué servicio actualizar.
    signal moved(real newValue)
    // Se emite al hacer clic sobre el ícono (por ejemplo, para alternar el mute).
    signal iconClicked()

    // Tamaño preferido del contenido. La isla puede leer estos valores para animar
    // su propio tamaño según la vista que esté mostrando.
    implicitWidth: 320
    implicitHeight: iconSize

    // Proporción de la barra que está llena (0.0–1.0), protegida contra valores fuera de rango.
    readonly property real ratio: maxValue > 0 ? Math.max(0, Math.min(1, value / maxValue)) : 0

    // Mide el ancho del texto más ancho posible ("100%") para reservar siempre ese espacio.
    // Así la barra no se encoge ni se mueve cuando el número cambia de 9% a 10% o a 100%.
    TextMetrics {
        id: labelMetrics
        font.pixelSize: root.textSize
        font.bold: false
        text: "100%"
    }

    RowLayout {
        anchors.fill: parent
        spacing: 14

        // Ícono. Tiene ancho fijo porque cada glifo mide distinto y la barra se movería.
        Text {
            Layout.preferredWidth: root.iconSize + 6
            Layout.alignment: Qt.AlignVCenter
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            text: root.icon
            color: root.textColor
            font.family: root.iconFontFamily
            font.pixelSize: root.iconSize

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.iconClicked()
            }
        }

        // Zona interactiva de la barra. Es tan alta como la fila para que sea fácil
        // hacer clic, aunque la barra dibujada sea delgada.
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.alignment: Qt.AlignVCenter

            // Riel: la parte gris de fondo.
            Rectangle {
                id: track
                width: parent.width
                height: root.trackHeight
                anchors.verticalCenter: parent.verticalCenter
                radius: height / 2
                color: root.trackColor

                // Relleno: la parte blanca que crece con el valor.
                Rectangle {
                    height: parent.height
                    width: parent.width * root.ratio
                    radius: height / 2
                    color: root.fillColor
                    opacity: root.dimmed ? 0.4 : 1

                    // Animación suave al cambiar por teclas. Se desactiva mientras se arrastra
                    // para que el relleno siga al cursor sin retraso.
                    Behavior on width {
                        enabled: !area.pressed
                        NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
                    }
                }
            }

            MouseArea {
                id: area
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor

                // Convierte la posición horizontal del cursor en un valor y avisa a la vista.
                // Nunca se asigna root.value aquí: así el enlace con el servicio no se rompe
                // y la barra sigue reflejando cambios hechos con las teclas.
                function update(x) {
                    const position = Math.max(0, Math.min(1, x / width))
                    root.moved(position * root.maxValue)
                }

                onPressed: mouse => update(mouse.x)
                onPositionChanged: mouse => { if (pressed) update(mouse.x) }
            }
        }

        // Porcentaje, alineado a la derecha con el ancho reservado.
        Text {
            Layout.preferredWidth: labelMetrics.width
            Layout.alignment: Qt.AlignVCenter
            horizontalAlignment: Text.AlignRight
            verticalAlignment: Text.AlignVCenter
            text: root.label
            color: root.textColor
            font.pixelSize: root.textSize
            font.bold: false
        }
    }
}
