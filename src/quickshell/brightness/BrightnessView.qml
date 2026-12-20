import QtQuick
import "../core"
import "../components"

// Vista del brillo para la isla dinámica.
// Conecta SliderRow con BrightnessService: lee su estado y le envía los cambios del usuario.
SliderRow {
    // Datos que se muestran. Todos son reactivos: cambian solos con las teclas de brillo.
    icon: BrightnessService.icon
    label: BrightnessService.percent + "%"
    value: BrightnessService.brightness
    maxValue: BrightnessService.maxBrightness

    // Apariencia: sale del tema, no de quien instancia la vista.
    fillColor: Theme.primary
    trackColor: Theme.surfaceHigh
    textColor: Theme.text

    // Al mover la barra se fija el brillo. BrightnessService ya limita el mínimo
    // para que la pantalla no se apague por completo.
    onMoved: newValue => {
        BrightnessService.setBrightness(newValue)
        Mode.touch()
    }
}
