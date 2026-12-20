pragma Singleton

import QtQuick
import Quickshell

// Registro de estilos ("faces") de los workspaces.
// Para añadir un estilo: crear el archivo en faces/ (con la propiedad `widget`) y una entrada en `entries`.
// Campos de cada entrada:
//   id      Nombre que se guarda en Settings.workspaceFace.
//   label   Clave de I18n con el nombre visible del estilo.
//   source  URL del archivo QML de la face (solo la usa el host; el panel de settings no la necesita).
Singleton {
    id: root

    readonly property string defaultId: "candles"

    readonly property var entries: [
        { id: "candles", label: "faces.candles", source: Qt.resolvedUrl("faces/CandlesFace.qml") },
        { id: "bats", label: "faces.bats", source: Qt.resolvedUrl("faces/BatFace.qml") }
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
