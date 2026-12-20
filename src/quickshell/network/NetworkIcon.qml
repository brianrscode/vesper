import QtQuick
import "../core"

// Solo el icono de red (sin clic, sin texto). Lo usan la barra (dentro de NetworkStatus,
// que añade el clic) y la lock screen, donde un clic no debe abrir ningún panel.
Text {
    text: NetworkService.icon
    color: NetworkService.wifiEnabled ? Theme.primary : Theme.danger
    font.family: Theme.fontMono
    font.pixelSize: 15
}
