pragma Singleton
import QtQuick
import Quickshell

Singleton {
    // Fondos
    readonly property color base:        "#0F0F14"
    readonly property color surface:     "#14131f"
    readonly property color surfaceHigh: "#1e1c2e"
    readonly property color border:      "#2B2B3B"
    readonly property color overlay:     "#88000000"
    readonly property color control:     "#333333" // botones circulares (power menu)
    readonly property color selection:   "#2f344f" // fila seleccionada (dispositivos de audio)
    readonly property color sliderTrack: "#3b3b3b"
    readonly property color sliderBorder: "#858585"
    readonly property color divider:     "#3a3850" // borde discontinuo y barras de señal apagadas

    // Texto
    readonly property color text:        "#e8e3ef"
    readonly property color subtext:     "#a39db8"
    readonly property color muted:       "#a6adc8" // #625e7a

    // Acentos
    readonly property color primary:     "#89b4fa" // Claude: #8fa8ff Figma: #88B4FA #89b4fa
    readonly property color secondary:   "#8FA8FF"
    readonly property color tertiary:    "#a77bd6"
    readonly property color crimson:     "#c2185b" // manchas de fondo (lock screen)

    // Estados
    readonly property color success:     "#5fb3a1"
    readonly property color warning:     "#e0a458"
    readonly property color danger:      "#ff5d73"

    // ── Tipografía ──
    // (JetBrainsMono Nerd Font Mono), (Adwaita Mono) (SF Compact Display)
    readonly property string fontMono:    "Adwaita Mono"   // barra, datos, reloj
    readonly property string fontDisplay: gothic.name                 // títulos decorativos

    readonly property int fontXs: 10
    readonly property int fontSm: 12
    readonly property int fontMd: 14
    readonly property int fontLg: 18
    readonly property int fontXl: 26

    // ── Espaciado y forma ──
    readonly property int spacing: 8
    readonly property int padding: 12
    readonly property int radius:  10
    readonly property int barHeight: 36

    // Fuente incluida en tu proyecto (no necesita estar instalada en el sistema)
    FontLoader {
        id: gothic
        source: Qt.resolvedUrl("../assets/fonts/PirataOne-Regular.ttf")
    }
}