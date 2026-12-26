import QtQuick
import QtQuick.Effects

// Avatar circular: la foto del usuario recortada al círculo o, si no hay foto (o
// no se puede leer), la inicial del nombre; sin nombre, "U".
Item {
    id: root

    property string source        // ruta o URL de la imagen; vacío = sin foto
    property string name          // de aquí sale la inicial
    property real size: 40
    property color fill: Theme.tile
    property color letterColor: Theme.text
    property color ringColor: "transparent"
    property real ringWidth: 0
    property real letterSize: size * 0.38

    readonly property bool hasPhoto: photo.status === Image.Ready
    readonly property string letter: {
        const n = String(name || "").trim();
        return n.length > 0 ? n.charAt(0).toUpperCase() : "U";
    }

    width: size
    height: size

    Rectangle {
        anchors.fill: parent
        radius: width / 2
        color: root.fill
    }

    Image {
        id: photo
        anchors.fill: parent
        source: root.source === "" ? ""
            : (root.source.indexOf("/") === 0 ? "file://" + root.source : root.source)
        sourceSize.width: Math.ceil(root.size * 2)
        sourceSize.height: Math.ceil(root.size * 2)
        fillMode: Image.PreserveAspectCrop
        smooth: true
        mipmap: true
        cache: false
        visible: false
        layer.enabled: true
    }

    Item {
        id: mask
        anchors.fill: parent
        visible: false
        layer.enabled: true
        layer.smooth: true

        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: "black"
        }
    }

    MultiEffect {
        anchors.fill: parent
        source: photo
        visible: root.hasPhoto
        maskEnabled: true
        maskSource: mask
        maskThresholdMin: 0.5
        maskSpreadAtMin: 1.0
    }

    Text {
        anchors.centerIn: parent
        visible: !root.hasPhoto
        text: root.letter
        color: root.letterColor
        font.family: Theme.fontMono
        font.pixelSize: root.letterSize
        font.bold: true
    }

    Rectangle {
        anchors.fill: parent
        radius: width / 2
        color: "transparent"
        border.color: root.ringColor
        border.width: root.ringWidth
        visible: root.ringWidth > 0
    }
}
