pragma Singleton

import Quickshell
// Quickshell.Io contiene Process (para ejecutar programas externos como brightnessctl).
import Quickshell.Io
import QtQuick

Singleton {
    // Identificador local para referirse a esta instancia dentro del archivo.
    id: root

    // Quickshell no trae un servicio de brillo integrado como el de PipeWire para el audio,
    // así que este servicio usa `brightnessctl` para leer y escribir el brillo de la pantalla.
    // Requisitos: tener brightnessctl instalado y permisos para modificar el brillo
    // (normalmente estar en el grupo "video" o tener las reglas udev que trae el paquete).

    // Cuánto cambia el brillo con cada pulsación de las teclas de subir/bajar.
    // 0.05 equivale a 5 puntos porcentuales, en una escala de 0.0 a 1.0.
    readonly property real brightnessStep: 0.05

    // Brillo mínimo permitido. Se evita llegar a 0 porque en muchas pantallas
    // significa apagar la luz de fondo y quedarte con la pantalla negra.
    readonly property real minBrightness: 0.01

    // Brillo máximo permitido (1.0 es el 100 %).
    // Al ser pública, un slider puede usarla directamente como su valor máximo.
    readonly property real maxBrightness: 1.0

    // Valores crudos tal como los reporta el hardware (por ejemplo, 4800 de un máximo de 9600).
    // Son estado interno: no se deben modificar desde fuera del servicio.
    property real rawCurrent: 0
    property real rawMax: 0

    // Indica si ya leímos el brillo del hardware y conocemos su valor máximo.
    readonly property bool ready: rawMax > 0

    // Brillo normalizado (0.0–1.0), calculado a partir de los valores crudos.
    // Es el valor ideal para enlazar a un slider, igual que volumeNormalized en AudioService.
    readonly property real brightness: ready ? rawCurrent / rawMax : 0

    // Convierte el brillo normalizado a porcentaje entero para mostrarlo en la interfaz.
    readonly property int percent: Math.round(brightness * 100)

    readonly property string icon: {
        if (!ready) return String.fromCodePoint(0xF00DF)

        if (percent < 34) return String.fromCodePoint(0xF00DE)
        if (percent < 67) return String.fromCodePoint(0xF00DF)

        return String.fromCodePoint(0xF00E0)
    }

    // Último valor pedido mientras brightnessctl todavía estaba ocupado con otro cambio.
    // -1 significa que no hay nada pendiente. Evita lanzar varios procesos a la vez
    // cuando se presiona la tecla muchas veces seguidas o se arrastra un slider.
    property real pendingValue: -1

    // Envía el brillo (0.0–1.0) al hardware ejecutando `brightnessctl set N%`.
    // Es una función interna: desde fuera se debe usar setBrightness o changeBrightness.
    function applyBrightness(value: real): void {
        // Process ejecuta un programa externo. Primero se define el comando y luego se inicia.
        writer.command = ["brightnessctl", "set", Math.round(value * 100) + "%"]
        writer.running = true
    }

    // Establece el brillo a un valor absoluto (0.0–1.0). Es la función que llamaría un slider.
    // Aquí vive toda la lógica de límites, para que el resto del código no la repita.
    function setBrightness(value: real): void {
        // Si todavía no conocemos el hardware, no hay nada que modificar.
        if (!ready) return

        // Limita el valor al rango [minBrightness, maxBrightness].
        const clamped = Math.min(root.maxBrightness, Math.max(root.minBrightness, value))

        // Redondeamos a 2 decimales para evitar errores de punto flotante acumulados.
        const rounded = Math.round(clamped * 100) / 100

        // Actualización optimista: cambiamos el valor local de inmediato para que la interfaz
        // responda al instante, sin esperar a que brightnessctl termine.
        rawCurrent = Math.round(rounded * rawMax)

        // Si brightnessctl sigue ocupado, guardamos solo el último valor pedido y salimos;
        // se aplicará cuando termine el proceso actual.
        if (writer.running) {
            pendingValue = rounded
            return
        }

        applyBrightness(rounded)
    }

    // Cambia el brillo sumando "delta" al valor actual (positivo sube, negativo baja).
    // Solo calcula el nuevo valor y delega en setBrightness, que se encarga de los límites.
    function changeBrightness(delta: real): void {
        if (!ready) return

        setBrightness(brightness + delta)
    }

    // Proceso que LEE el brillo actual del hardware.
    // `brightnessctl -m` imprime una línea con formato de máquina, por ejemplo:
    // intel_backlight,backlight,4800,50%,9600  → dispositivo, clase, actual, porcentaje, máximo
    Process {
        id: reader
        command: ["brightnessctl", "-m"]
        // Se ejecuta una vez al iniciar el servicio para conocer el brillo inicial.
        running: true

        // StdioCollector acumula toda la salida del programa y avisa al terminar.
        stdout: StdioCollector {
            onStreamFinished: {
                // Separa la línea por comas y valida que tenga los 5 campos esperados.
                const parts = text.trim().split(",")
                if (parts.length < 5) return

                // El campo 2 es el valor actual y el campo 4 el máximo.
                root.rawCurrent = parseInt(parts[2])
                root.rawMax = parseInt(parts[4])
            }
        }
    }

    // Proceso que ESCRIBE el brillo en el hardware. Su comando se define en applyBrightness.
    Process {
        id: writer

        // Se ejecuta cada vez que brightnessctl termina de aplicar un cambio.
        onExited: {
            if (root.pendingValue >= 0) {
                // Hubo cambios pedidos mientras estaba ocupado: aplicamos el más reciente.
                const next = root.pendingValue
                root.pendingValue = -1
                root.applyBrightness(next)
            } else {
                // No queda nada pendiente: volvemos a leer el hardware para sincronizar
                // el valor local con el real (por si brightnessctl lo ajustó o redondeó).
                reader.running = true
            }
        }
    }
}
