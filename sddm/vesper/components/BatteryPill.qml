import QtQuick
import QtQuick.Shapes

// Batería leída de /sys/class/power_supply/BAT*/capacity. SDDM no tiene API de
// batería: se lee el archivo con XMLHttpRequest, que necesita la variable
// QML_XHR_ALLOW_FILE_READ=1 en el entorno del greeter (la pone install.sh).
// Si no hay batería o no se puede leer, la cápsula no se muestra.
Pill {
    id: root

    property int capacity: -1
    property bool charging: false
    property string batteryPath: ""
    readonly property var candidates: ["BAT0", "BAT1", "BAT2", "BATT", "BAT"]

    visible: capacity >= 0

    function readFile(path, done) {
        const xhr = new XMLHttpRequest();
        xhr.onreadystatechange = function() {
            if (xhr.readyState === XMLHttpRequest.DONE)
                done((xhr.status === 200 || xhr.status === 0) ? String(xhr.responseText || "").trim() : "");
        };
        try {
            xhr.open("GET", "file://" + path);
            xhr.send();
        } catch (e) {
            done("");
        }
    }

    function probe(i) {
        if (i >= candidates.length) return;
        const dir = "/sys/class/power_supply/" + candidates[i];
        readFile(dir + "/capacity", function(text) {
            const value = parseInt(text, 10);
            if (isNaN(value)) {
                root.probe(i + 1);
                return;
            }
            root.batteryPath = dir;
            root.apply(value);
        });
    }

    function apply(value) {
        capacity = Math.max(0, Math.min(100, value));
        readFile(batteryPath + "/status", function(text) {
            root.charging = text === "Charging" || text === "Full";
        });
    }

    function refresh() {
        if (batteryPath === "") {
            probe(0);
            return;
        }
        readFile(batteryPath + "/capacity", function(text) {
            const value = parseInt(text, 10);
            if (!isNaN(value)) root.apply(value);
        });
    }

    Component.onCompleted: refresh()

    Timer {
        interval: 60000
        running: root.visible || root.batteryPath === ""
        repeat: true
        onTriggered: root.refresh()
    }

    // Icono de batería con el nivel relleno.
    Item {
        id: icon
        width: 17 * root.s
        height: 17 * root.s
        anchors.verticalCenter: parent.verticalCenter
        readonly property color tint: root.capacity <= 15 && !root.charging ? Theme.danger : Theme.success

        Shape {
            width: 24
            height: 24
            scale: icon.width / 24
            transformOrigin: Item.TopLeft
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                strokeColor: icon.tint
                strokeWidth: 2
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                joinStyle: ShapePath.RoundJoin
                PathSvg { path: "M4 6h12a2 2 0 0 1 2 2v8a2 2 0 0 1-2 2H4a2 2 0 0 1-2-2V8a2 2 0 0 1 2-2z M22 11v2" }
            }
            ShapePath {
                strokeColor: "transparent"
                fillColor: icon.tint
                PathRectangle {
                    x: 5
                    y: 9
                    width: Math.max(1.5, 10 * root.capacity / 100)
                    height: 6
                    radius: 0.8
                }
            }
        }
    }

    Text {
        anchors.verticalCenter: parent.verticalCenter
        text: root.capacity + "%"
        color: Theme.text
        font.family: Theme.fontMono
        font.pixelSize: 13 * root.s
        font.bold: true
    }
}
