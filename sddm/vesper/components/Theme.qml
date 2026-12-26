pragma Singleton
import QtQuick

// Copia de los tokens de src/quickshell/core/Theme.qml. El greeter de SDDM corre
// como el usuario sddm antes de iniciar sesión y no puede importar la shell.
QtObject {
    // Fondos
    readonly property color base:        "#0F0F14"
    readonly property color surface:     "#14131f"
    readonly property color surfaceHigh: "#1e1c2e"
    readonly property color card:        "#121119"
    readonly property color tile:        "#2a2838" // círculos y cuadros sin seleccionar
    readonly property color border:      "#2B2B3B"
    readonly property color control:     "#333333" // botones circulares (power menu)
    readonly property color divider:     "#3a3850"

    // Texto
    readonly property color text:        "#e8e3ef"
    readonly property color subtext:     "#a39db8"

    // Acentos
    readonly property color primary:     "#89b4fa"
    readonly property color crimson:     "#c2185b"
    readonly property color rose:        "#f2607e" // fecha (rosa sobre carmesí)
    readonly property color slate:       "#3b4a6b" // mancha inferior izquierda

    // Estados
    readonly property color success:     "#5fb3a1"
    readonly property color danger:      "#ff5d73"

    // Tipografía: Adwaita Mono es un paquete del sistema; si falta, monoespaciada.
    readonly property string fontMono: Qt.fontFamilies().indexOf("Adwaita Mono") !== -1
        ? "Adwaita Mono" : "monospace"
    readonly property string fontDisplay: gothic.status === FontLoader.Ready ? gothic.name : fontMono

    readonly property FontLoader gothic: FontLoader {
        source: Qt.resolvedUrl("../fonts/PirataOne-Regular.ttf")
    }
}
