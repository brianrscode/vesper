import QtQuick
import "BatSwarmLogic.js" as Logic

// Contenido de una pantalla durante el desbloqueo:
//   - arriba, la captura de la lock screen (A), recortada desde arriba: su alto baja de
//     completo a 0 y deja ver debajo el escritorio real (B);
//   - encima, el enjambre, más denso alrededor del borde entre A y B.
// Emite `painted` cuando la captura ya se dibujó en pantalla (3 frames + 50 ms).
Item {
    id: root

    property url shotSource: ""
    property real progress: 0
    property bool running: false
    property int durationMs: 2000
    property int seed: 1337
    property int batCount: 70

    readonly property real wipe: Logic.wipeProgress(root.progress)
    property bool isPainted: false

    signal painted()

    // Una captura nueva invalida la espera de pintado de la anterior.
    onShotSourceChanged: { settle.stop(); root.isPainted = false }

    Item {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: root.height * (1 - root.wipe)
        clip: true

        // La imagen mantiene el tamaño completo: solo se recorta el contenedor.
        Image {
            id: shot
            width: root.width
            height: root.height
            source: root.shotSource
            fillMode: Image.Stretch
            cache: false
            smooth: true
        }
    }

    BatSwarm {
        anchors.fill: parent
        visible: root.running
        progress: root.progress
        durationMs: root.durationMs
        seed: root.seed
        count: root.batCount
    }

    // Tras cargar la captura, esperar 3 frames dibujados y luego 50 ms más.
    FrameAnimation {
        running: shot.status === Image.Ready && !root.isPainted && !settle.running
        onTriggered: if (currentFrame >= 3) settle.start()
    }

    Timer {
        id: settle
        interval: 50
        onTriggered: {
            root.isPainted = true
            root.painted()
        }
    }
}
