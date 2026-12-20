import QtQuick
import "../core"

Item {
    id: root

    property string outputName: ""
    property string orientation: "horizontal"
    property bool isCompact: false
    property bool moduleActive: true
    property bool hideEmptyWorkspaces: true

    readonly property int activeIndex: WorkspaceService.activeIndexFor(outputName)
    readonly property int workspaceCount: Math.max(5, WorkspaceService.maxWorkspaceIndex + 1)
    readonly property var niriOccupiedMap: WorkspaceService.occupiedByOutput[outputName] || ({})

    implicitWidth: face.implicitWidth + 16
    implicitHeight: face.implicitHeight

    function s(value) {
        return value;
    }

    function isOccupied(index) {
        return WorkspaceService.isOccupied(outputName, index);
    }

    function isShown(index) {
        return !hideEmptyWorkspaces || index === activeIndex || isOccupied(index);
    }

    function focusWorkspace(index) {
        WorkspaceService.focusWorkspace(index);
    }

    // Estilo visual ("face") elegido en Settings.workspaceFace (ver WorkspaceFaces.qml).
    // Un estilo nuevo solo necesita la propiedad `widget` y leer de ella activeIndex,
    // workspaceCount, isShown(), isOccupied() y focusWorkspace().
    // El Loader toma el tamaño implícito de la face cargada.
    Loader {
        id: face
        anchors.centerIn: parent
        source: WorkspaceFaces.sourceFor(Settings.workspaceFace)
    }

    // Pasa este host como `widget` a la face cargada (y a cada nueva al cambiar de estilo).
    Binding {
        target: face.item
        property: "widget"
        value: root
        when: face.status === Loader.Ready
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.NoButton
        onWheel: wheel => {
            if (wheel.angleDelta.y > 0) WorkspaceService.focusWorkspaceUp();
            else if (wheel.angleDelta.y < 0) WorkspaceService.focusWorkspaceDown();
        }
    }
}
