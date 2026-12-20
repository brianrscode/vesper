import QtQuick
import "../core"
import "../components"


// Vista del volumen para la isla dinámica.
// Conecta SliderRow con AudioService: lee su estado y le envía los cambios del usuario.
SliderRow {
    // Datos que se muestran. Todos son reactivos: cambian solos con las teclas de volumen.
    icon: AudioService.icon
    label: AudioService.vol + "%"
    value: AudioService.volumeNormalized
    // Usa el máximo del servicio, así si algún día permites sobreamplificación la barra se ajusta sola.
    maxValue: AudioService.maxVolume
    // Atenúa el relleno cuando la salida está silenciada.
    dimmed: AudioService.muted

    // Apariencia: sale del tema, no de quien instancia la vista.
    fillColor: Theme.primary
    trackColor: Theme.surfaceHigh
    textColor: Theme.text

    // Al mover la barra se fija el volumen. También se quita el silencio,
    // porque ajustar el volumen estando en mute suele significar que quieres escuchar.
    onMoved: newValue => {
        AudioService.setMuted(false)
        AudioService.setVolume(newValue)
        Mode.touch()
    }

    // Un clic en el ícono alterna el mute.
    onIconClicked: {
        AudioService.setMuted(!AudioService.muted)
        Mode.touch()
    }
}
