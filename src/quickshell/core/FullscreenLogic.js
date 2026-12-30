.pragma library

// Lógica pura para saber si una pantalla tiene una ventana en pantalla completa.
// Trabaja con objetos planos (o con los Toplevel de Quickshell, que exponen las mismas
// propiedades), así se puede probar sin compositor.
//
// niri marca como fullscreen también ventanas de espacios de trabajo inactivos, por eso
// solo cuenta la ventana que además está activada (con foco) y está en esa pantalla.

// `list` puede ser un arreglo de JS o una lista de Qt (tiene length e índices).
function containsScreen(list, screenName) {
    if (!list) return false
    for (let index = 0; index < list.length; index++) {
        const screen = list[index]
        if (screen && screen.name === screenName) return true
    }
    return false
}

// true si algún toplevel está en pantalla completa, activado y en la pantalla `screenName`.
function isFullscreen(toplevels, screenName) {
    if (!toplevels || !screenName) return false
    for (let index = 0; index < toplevels.length; index++) {
        const toplevel = toplevels[index]
        if (toplevel && toplevel.fullscreen && toplevel.activated
                && containsScreen(toplevel.screens, screenName))
            return true
    }
    return false
}
