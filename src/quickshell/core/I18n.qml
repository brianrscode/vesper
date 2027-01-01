pragma Singleton

import QtQuick
import Quickshell

Singleton {
    id: root

    property string currentLang: Settings.language || systemLanguage()
    property int revision: 0

    readonly property string qtLocaleName: currentLang === "es" ? "es_ES" : "en_US"
    readonly property var supportedLanguages: ["en", "es"]

    readonly property var translations: ({
        en: ({
            media: ({
                nothing: "Nothing playing",
                unknownTitle: "Unknown title"
            }),
            network: ({
                title: "Wi-Fi",
                ethernet: "Ethernet",
                cableUnplugged: "Cable unplugged",
                disconnected: "Disconnected",
                wifiOff: "Wi-Fi is off",
                noAdapter: "No Wi-Fi adapter was found",
                searching: "Searching for networks...",
                connected: "Connected",
                connecting: "Connecting…",
                saved: "Saved",
                available: "Available",
                scanning: "Searching…",
                connect: "Connect",
                disconnect: "Disconnect",
                forget: "Forget",
                cancel: "Cancel",
                open: "Open · unencrypted",
                connectTo: "Connect to",
                password: "Password",
                ssid: "Network name",
                hiddenNetwork: "Connect to a hidden network…",
                hiddenTitle: "Hidden network",
                wrongPassword: "Wrong password. Check caps lock and try again.",
                connectFailed: "Could not connect to the network.",
                enterHint: "Enter to connect · Esc to go back",
                qrTitle: "Scan QR code",
                qrHint: "Point the camera at the Wi-Fi network's QR code",
                qrEscHint: "Esc to close",
                qrDetected: "Network detected: %1",
                qrInvalid: "This code is not a Wi-Fi network",
                qrTryAnother: "Try another code",
                qrNoCamera: "No camera was found",
                qrCameraError: "Could not open the camera",
                qrMissingTool: "zbarimg is not installed (zbar package)",
                qrUnavailable: "Camera support is not installed (Qt Multimedia)"
            }),
            bluetooth: ({
                name: "Bluetooth",
                title: "Bluetooth",
                off: "Off",
                disabled: "Bluetooth is off",
                noAdapter: "No Bluetooth adapter was found",
                noDevices: "No devices found",
                connected: "Connected",
                paired: "Paired",
                available: "Available",
                scanning: "Searching…",
                pairing: "Pairing…",
                pair: "Pair",
                connect: "Connect",
                disconnect: "Disconnect",
                forget: "Forget",
                typeHeadphones: "Headphones",
                typeSpeaker: "Speaker",
                typeMouse: "Mouse",
                typeKeyboard: "Keyboard",
                typeGamepad: "Controller",
                typePhone: "Phone",
                typeComputer: "Computer",
                typeGeneric: "Bluetooth"
            }),
            audio: ({
                muted: "Muted",
                muteHint: "Right click on the bar to mute",
                title: "Audio",
                output: "Output",
                input: "Input",
                level: "Level",
                perApp: "Per-app volume",
                noApps: "No application is playing audio",
                openMixer: "Open audio mixer",
                muteOutput: "Mute output",
                muteInput: "Mute microphone",
                speakers: "Speakers",
                internalMic: "Built-in microphone",
                builtin: "Built-in audio",
                hdmi: "HDMI / DisplayPort",
                hfp: "HFP (low quality)"
            }),
            brightness: ({
                title: "Brightness",
                internalDisplay: "Internal display",
                displays: "Displays",
                noDdc: "No DDC/CI",
                noControl: "No brightness control",
                noDisplays: "No displays with brightness control",
                showAll: "Show all displays"
            }),
            notifications: ({
                title: "Notifications",
                clear: "Clear all",
                empty: "No notifications",
            }),
            time: ({
                dateFormat: "dddd, MMMM dd"
            }),
            center: ({
                dnd: "DnD",
                caffeine: "Caffeine",
                nightLight: "Moon light",
                powerSaver: "Power Saver",
                balanced: "Balanced",
                performance: "Performance"
            }),
            clipboard: ({
                search: "Search...",
                clear: "Clear",
                empty: "Clipboard is empty",
                image: "Image",
                pinsFull: "Up to %1 pinned items"
            }),
            lockscreen: ({
                password: "Password",
                hint: "Type your password and press Enter",
                invalidPassword: "Invalid password",
                authError: "Authentication error"
            }),
            wallpaper: ({
                search: "Search wallpapers...",
                empty: "No images in ~/Pictures/Wallpapers",
                noMatches: "No matches"
            }),
            powermenu: ({
                suspend: "Suspend",
                hibernate: "Hibernate",
                logout: "Log out",
                lock: "Lock",
                reboot: "Reboot",
                poweroff: "Power off",
                hibernateFailed: "Could not hibernate"
            }),
            launcher: ({
                placeholder: "Search applications...",
                noResults: "No applications found",
                searchGoogle: "Search Google for",
                applicationsText: "Applications",
                inputText: "Search...",
                searchAccessibleName: "Search applications",
                applicationFallback: "Application",
            }),
            settings: ({
                title: "Settings",
                general: "General",
                themes: "Themes",
                workspaces: "Workspaces",
                clock: "Clock",
                avatar: "Avatar",
                language: "Language",
                wallpaperDir: "Wallpaper directory",
                about: "About",
                lockscreen: "Lock screen",
                unlockAnimation: "Bat animation on unlock",
                clipboardLimit: "Clipboard limit",
                clipboardItems: "items"
            }),
            update: ({
                installed: "Installed version",
                latest: "Latest version",
                lastCheck: "Last check",
                never: "Never",
                checking: "Checking…",
                unavailable: "Unavailable",
                upToDate: "Up to date",
                available: "Update available",
                checkNow: "Check now",
                update: "Update",
                releaseNotes: "Release notes",
                unknown: "Unknown",
                view: "View",
                notifyTitle: "Vesper update available",
                notifyBody: "Version %1 is ready to install.",
                noTerminal: "No terminal found to run the update",
                pressEnter: "Press Enter to close…"
            }),
            faces: ({
                candles: "Candles",
                bats: "Bats",
                stacked: "Stacked",
                inline: "Inline"
            }),
            screenshot: ({
                capture: "Capture",
                cancel: "Cancel",
                hint: "Drag to select an area · Esc to cancel",
                saved: "Screenshot saved",
                openFolder: "Open folder",
                failed: "Screenshot failed"
            })
        }),
        es: ({
            media: ({
                nothing: "No se está reproduciendo nada",
                unknownTitle: "Título desconocido"
            }),
            network: ({
                title: "Wi-Fi",
                ethernet: "Ethernet",
                cableUnplugged: "Cable desconectado",
                disconnected: "Desconectado",
                wifiOff: "El Wi-Fi está apagado",
                noAdapter: "No se encontró un adaptador Wi-Fi",
                searching: "Buscando redes...",
                connected: "Conectado",
                connecting: "Conectando…",
                saved: "Guardadas",
                available: "Disponibles",
                scanning: "Buscando…",
                connect: "Conectar",
                disconnect: "Desconectar",
                forget: "Olvidar",
                cancel: "Cancelar",
                open: "Abierta · sin cifrado",
                connectTo: "Conectar a",
                password: "Contraseña",
                ssid: "Nombre de la red",
                hiddenNetwork: "Conectarse a una red oculta…",
                hiddenTitle: "Red oculta",
                wrongPassword: "Contraseña incorrecta. Revisa mayúsculas y vuelve a intentarlo.",
                connectFailed: "No se pudo conectar a la red.",
                enterHint: "Enter para conectar · Esc para volver",
                qrTitle: "Escanear código QR",
                qrHint: "Apunta la cámara al código QR de la red Wi-Fi",
                qrEscHint: "Esc para cerrar",
                qrDetected: "Red detectada: %1",
                qrInvalid: "Este código no es de una red Wi-Fi",
                qrTryAnother: "Prueba con otro código",
                qrNoCamera: "No se encontró ninguna cámara",
                qrCameraError: "No se pudo abrir la cámara",
                qrMissingTool: "zbarimg no está instalado (paquete zbar)",
                qrUnavailable: "Falta el soporte de cámara (Qt Multimedia)"
            }),
            bluetooth: ({
                name: "Bluetooth",
                title: "Bluetooth",
                off: "Apagado",
                disabled: "El Bluetooth está apagado",
                noAdapter: "No se encontró un adaptador Bluetooth",
                noDevices: "No se encontraron dispositivos",
                connected: "Conectado",
                paired: "Emparejados",
                available: "Disponibles",
                scanning: "Buscando…",
                pairing: "Emparejando…",
                pair: "Emparejar",
                connect: "Conectar",
                disconnect: "Desconectar",
                forget: "Olvidar",
                typeHeadphones: "Audífonos",
                typeSpeaker: "Bocina",
                typeMouse: "Mouse",
                typeKeyboard: "Teclado",
                typeGamepad: "Control",
                typePhone: "Teléfono",
                typeComputer: "Equipo",
                typeGeneric: "Bluetooth"
            }),
            audio: ({
                muted: "Silenciado",
                muteHint: "Click derecho para silenciar",
                title: "Audio",
                output: "Salida",
                input: "Entrada",
                level: "Nivel",
                perApp: "Volumen por aplicación",
                noApps: "Ninguna aplicación está reproduciendo audio",
                openMixer: "Abrir mezclador de audio",
                muteOutput: "Silenciar salida",
                muteInput: "Silenciar micrófono",
                speakers: "Altavoces",
                internalMic: "Micrófono integrado",
                builtin: "Audio integrado",
                hdmi: "HDMI / DisplayPort",
                hfp: "HFP (baja calidad)"
            }),
            brightness: ({
                title: "Brillo",
                internalDisplay: "Pantalla interna",
                displays: "Pantallas",
                noDdc: "Sin DDC/CI",
                noControl: "Sin control de brillo",
                noDisplays: "No hay pantallas con control de brillo",
                showAll: "Ver todas las pantallas"
            }),
            notifications: ({
                title: "Notificaciones",
                clear: "Limpiar todo",
                empty: "Sin notificaciones"
            }),
            time: ({
                dateFormat: "dddd, dd 'de' MMMM"
            }),
            center: ({
                dnd: "No molestar",
                caffeine: "Cafeína",
                nightLight: "Luz nocturna",
                powerSaver: "Ahorro",
                balanced: "Equilibrado",
                performance: "Rendimiento"
            }),
            clipboard: ({
                search: "Buscar...",
                clear: "Limpiar",
                empty: "El clipboard está vacío",
                image: "Imagen",
                pinsFull: "Máximo %1 elementos fijados"
            }),
            lockscreen: ({
                password: "Contraseña",
                hint: "Escribe tu contraseña y presiona Enter",
                invalidPassword: "Contraseña incorrecta",
                authError: "Error de autenticación"
            }),
            wallpaper: ({
                search: "Buscar fondos...",
                empty: "No hay imágenes en ~/Pictures/Wallpapers",
                noMatches: "Sin resultados"
            }),
            powermenu: ({
                suspend: "Suspender",
                hibernate: "Hibernar",
                logout: "Cerrar sesión",
                lock: "Bloquear",
                reboot: "Reiniciar",
                poweroff: "Apagar",
                hibernateFailed: "No se pudo hibernar"
            }),
            launcher: ({
                placeholder: "Buscar aplicaciones...",
                noResults: "No se encontraron aplicaciones",
                searchGoogle: "Buscar en Google:",
                applicationsText: "Aplicaciones",
                inputText: "Escribir...",
                searchAccessibleName: "Buscar aplicaciones",
                applicationFallback: "Aplicación",
            }),
            settings: ({
                title: "Configuración",
                general: "General",
                themes: "Temas",
                workspaces: "Espacios de trabajo",
                clock: "Reloj",
                avatar: "Avatar",
                language: "Idioma",
                wallpaperDir: "Directorio de fondos",
                about: "Acerca de",
                lockscreen: "Pantalla de bloqueo",
                unlockAnimation: "Animación de murciélagos al desbloquear",
                clipboardLimit: "Límite portapapeles",
                clipboardItems: "elementos"
            }),
            update: ({
                installed: "Versión instalada",
                latest: "Última versión",
                lastCheck: "Última comprobación",
                never: "Nunca",
                checking: "Comprobando…",
                unavailable: "No disponible",
                upToDate: "Al día",
                available: "Actualización disponible",
                checkNow: "Comprobar ahora",
                update: "Actualizar",
                releaseNotes: "Notas de la versión",
                unknown: "Desconocida",
                view: "Ver",
                notifyTitle: "Hay una actualización de Vesper",
                notifyBody: "La versión %1 está lista para instalarse.",
                noTerminal: "No se encontró una terminal para actualizar",
                pressEnter: "Enter para cerrar…"
            }),
            faces: ({
                candles: "Velas",
                bats: "Murciélagos",
                stacked: "Apilado",
                inline: "En línea"
            }),
            screenshot: ({
                capture: "Capturar",
                cancel: "Cancelar",
                hint: "Arrastra para seleccionar un área · Esc para cancelar",
                saved: "Captura guardada",
                openFolder: "Abrir carpeta",
                failed: "No se pudo tomar la captura"
            })
        })
    })

    signal languageChanged()

    Connections {
        target: Settings
        function onChanged(): void {
            if (Settings.language !== "") root.setLanguage(Settings.language)
        }
    }

    function systemLanguage() {
        const localeName = Qt.locale().name || "en_US";
        const language = localeName.split("_")[0].toLowerCase();
        return language === "es" ? "es" : "en";
    }

    function normalizeLanguage(language) {
        const normalized = String(language || "").toLowerCase().split("_")[0];
        return normalized === "es" ? "es" : "en";
    }

    function setLanguage(language) {
        const nextLanguage = normalizeLanguage(language);
        if (nextLanguage === currentLang) return;
        currentLang = nextLanguage;
        revision++;
        languageChanged();
    }

    function resolve(language, key) {
        const dictionary = translations[language];
        if (!dictionary) return null;

        let value = dictionary;
        for (const part of String(key).split(".")) {
            if (value === null || value === undefined || value[part] === undefined)
                return null;
            value = value[part];
        }
        return typeof value === "string" ? value : null;
    }

    function t(key, fallback) {
        revision;
        const translated = resolve(currentLang, key) || resolve("en", key);
        return translated !== null ? translated : (fallback !== undefined ? fallback : key);
    }
}
