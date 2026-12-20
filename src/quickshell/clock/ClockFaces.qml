pragma Singleton

import QtQuick
import Quickshell

// Registro de estilos ("faces") del reloj. Misma forma que WorkspaceFaces.
// Para añadir un estilo: crear el archivo en faces/ (solo dibuja) y una entrada en `entries`.
// Campos de cada entrada:
//   id      Nombre que se guarda en Settings.clockFace.
//   label   Clave de I18n con el nombre visible del estilo.
//   source  URL del archivo QML de la face (solo la usa el host; el panel de settings no la necesita).
Singleton {
    id: root

    readonly property string defaultId: "stacked"

    readonly property var entries: [
        { id: "stacked", label: "faces.stacked", source: Qt.resolvedUrl("faces/StackedFace.qml") },
        { id: "inline", label: "faces.inline", source: Qt.resolvedUrl("faces/InLineFace.qml") }
    ]

    // Devuelve la entrada del id pedido; si no existe (p. ej. un nombre guardado que ya no está), la predeterminada.
    function entryFor(id: string): var {
        const found = entries.find(entry => entry.id === id);
        return found || entries.find(entry => entry.id === defaultId);
    }

    function sourceFor(id: string): url {
        return entryFor(id).source;
    }
}
