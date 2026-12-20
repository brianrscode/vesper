import QtQuick
import "../core"

// Host del reloj: carga la face elegida en Settings.clockFace (ver ClockFaces.qml)
// y conserva la interacción. Las faces solo dibujan.
Item {
    id: root

    implicitWidth: face.implicitWidth
    implicitHeight: face.implicitHeight

    // El Loader toma el tamaño implícito de la face cargada.
    Loader {
        id: face
        anchors.centerIn: parent
        source: ClockFaces.sourceFor(Settings.clockFace)
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: Mode.toggle("center")
    }
}
