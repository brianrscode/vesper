import QtQuick
import "../core"
import "../components"

// Vista del brillo para la isla dinámica (y el OSD de pantalla completa).
// Muestra el monitor que se está ajustando (el enfocado) junto a la barra y el porcentaje.
// Un clic en el nombre o en el ícono despliega el panel con todas las pantallas ("displays").
Item {
    id: root

    // Qué hacer cuando el usuario interactúa (ver VolumeView): la isla usa Mode.touch
    // por defecto y el OSD de pantalla completa lo reemplaza.
    property var interacted: function () { Mode.touch() }

    // El OSD de pantalla completa lo pone en false: ahí la isla queda tapada por la
    // aplicación, así que no tiene sentido abrir el panel.
    property bool expandable: true

    readonly property string targetName: BrightnessService.targetName

    implicitWidth: nameLabel.width + 12 + slider.implicitWidth
    implicitHeight: slider.implicitHeight

    function expand(): void {
        if (!root.expandable) return
        Mode.show("displays", Mode.targetScreen)
    }

    Text {
        id: nameLabel
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        width: Math.min(implicitWidth, 120)
        elide: Text.ElideRight
        text: BrightnessService.labelFor(root.targetName)
        color: Theme.subtext
        font.family: Theme.fontMono
        font.pixelSize: 13
        Accessible.role: root.expandable ? Accessible.Button : Accessible.StaticText
        Accessible.name: I18n.t("brightness.showAll")

        MouseArea {
            anchors.fill: parent
            enabled: root.expandable
            cursorShape: Qt.PointingHandCursor
            onClicked: root.expand()
        }
    }

    // Conecta SliderRow con BrightnessService: lee su estado y le envía los cambios del usuario.
    SliderRow {
        id: slider
        anchors.left: nameLabel.right
        anchors.leftMargin: 12
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        height: implicitHeight

        // Datos que se muestran. Todos son reactivos: cambian solos con las teclas de brillo.
        icon: BrightnessService.icon
        label: BrightnessService.percent + "%"
        value: BrightnessService.brightness
        maxValue: BrightnessService.maxBrightness

        // Apariencia: sale del tema, no de quien instancia la vista.
        fillColor: Theme.primary
        trackColor: Theme.surfaceHigh
        textColor: Theme.text

        // Al mover la barra se fija el brillo de la pantalla mostrada. BrightnessService
        // ya limita el mínimo para que la pantalla no se apague por completo.
        onMoved: newValue => {
            BrightnessService.setLevel(root.targetName, newValue, true)
            root.interacted()
        }

        onIconClicked: root.expand()
    }
}
