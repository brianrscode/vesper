pragma ComponentBehavior: Bound

import Quickshell
import QtQuick
import QtQuick.Layouts
import "../core"
import "../workspaces" as WorkspaceSlice
import "../clock" as ClockSlice
import "../update" as UpdateSlice
import "../components"

Item {
    id: root

    implicitWidth: 544
    implicitHeight: 457
    property bool languageOpen: false
    property bool clipboardLimitOpen: false
    // Página visible del panel ("general", "themes" o "about"); vive en SettingsService
    // para que el aviso de actualización pueda abrir directamente "about".
    readonly property string page: SettingsService.page

    // Páginas de la barra lateral (label = clave de I18n).
    readonly property var pages: [
        { id: "general", label: "settings.general", icon: "../assets/icons/center/gear_icon.svg" },
        { id: "themes", label: "settings.themes", icon: "../assets/icons/settings/image.svg" },
        { id: "about", label: "settings.about", icon: "../assets/icons/settings/folder.svg" }
    ]

    // `widget` falso para las vistas previas de workspaces: datos fijos y
    // focusWorkspace() sin efecto, para que la miniatura nunca cambie de workspace real.
    QtObject {
        id: previewWorkspaces

        readonly property int activeIndex: 1
        readonly property int workspaceCount: 5
        readonly property string orientation: "horizontal"
        readonly property bool isCompact: false
        readonly property bool moduleActive: true
        readonly property bool hideEmptyWorkspaces: false
        readonly property string outputName: ""
        readonly property var niriOccupiedMap: ({ 0: true, 1: true, 3: true })

        function isOccupied(index) {
            return index === 0 || index === 1 || index === 3;
        }

        function isShown(index) {
            return true;
        }

        function focusWorkspace(index) {
        }

        function s(value) {
            return value;
        }
    }

    function fileUrl(path: string): string {
        return path === "" ? "" : "file://" + path.split("/").map(encodeURIComponent).join("/")
    }

    // Texto de "Última versión" según el estado del buscador de actualizaciones.
    function latestText(): string {
        const service = UpdateSlice.UpdateService
        if (service.checking) return I18n.t("update.checking")
        if (service.status === "unavailable") return I18n.t("update.unavailable")
        return service.remoteVersion !== "" ? service.remoteVersion : "—"
    }

    function lastCheckText(): string {
        const date = UpdateSlice.UpdateService.lastChecked
        return date ? date.toLocaleString(Qt.locale(I18n.qtLocaleName), Locale.ShortFormat) : I18n.t("update.never")
    }

    function languageName(language: string): string {
        return language === "es" ? "Español" : "English"
    }

    Rectangle {
        anchors.fill: parent
        radius: 24
        color: Theme.surface
        border.color: Theme.border
        border.width: 1

        Rectangle {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: 56
            color: "transparent"

            Text {
                anchors.left: parent.left
                anchors.leftMargin: 20
                anchors.verticalCenter: parent.verticalCenter
                text: I18n.t("settings.title")
                color: Theme.text
                font.family: Theme.fontMono
                font.pixelSize: 16
                font.bold: true
            }

            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: 1
                color: Theme.border
            }
        }

        Rectangle {
            anchors.top: parent.top
            anchors.topMargin: 56
            anchors.left: parent.left
            anchors.bottom: parent.bottom
            width: 144
            color: "transparent"

            Column {
                anchors.top: parent.top
                anchors.topMargin: 18
                anchors.left: parent.left
                anchors.leftMargin: 12
                anchors.right: parent.right
                anchors.rightMargin: 12
                spacing: 8

                Repeater {
                    model: root.pages

                    Rectangle {
                        id: pageItem
                        required property var modelData
                        readonly property bool active: root.page === modelData.id

                        width: parent.width
                        height: 40
                        radius: 12
                        color: active ? Qt.alpha(Theme.primary, 0.12) : "transparent"
                        border.color: active ? Qt.alpha(Theme.primary, 0.28) : "transparent"
                        border.width: 1

                        Image {
                            anchors.left: parent.left
                            anchors.leftMargin: 11
                            anchors.verticalCenter: parent.verticalCenter
                            width: 16
                            height: 16
                            source: Qt.resolvedUrl(pageItem.modelData.icon)
                        }

                        Text {
                            anchors.left: parent.left
                            anchors.leftMargin: 35
                            anchors.verticalCenter: parent.verticalCenter
                            text: I18n.t(pageItem.modelData.label)
                            color: pageItem.active ? Theme.primary : Theme.text
                            font.family: Theme.fontMono
                            font.pixelSize: 13
                            font.weight: Font.Medium
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.languageOpen = false
                                root.clipboardLimitOpen = false
                                SettingsService.page = pageItem.modelData.id
                            }
                        }
                    }
                }
            }

            Rectangle {
                anchors.top: parent.top
                anchors.topMargin: 56
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                width: 1
                color: Theme.border
            }
        }

        // Página "Themes": tarjetas con vista previa de cada estilo registrado.
        Item {
            anchors.top: parent.top
            anchors.topMargin: 56
            anchors.left: parent.left
            anchors.leftMargin: 144
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            visible: root.page === "themes"

            Text {
                x: 16
                y: 16
                text: I18n.t("settings.themes")
                color: Theme.text
                font.family: Theme.fontMono
                font.pixelSize: 16
                font.bold: true
            }

            // Desplazable por si en el futuro hay más estilos de los que caben.
            Flickable {
                x: 16
                y: 50
                width: parent.width - 32
                height: parent.height - 50 - 16
                clip: true
                contentWidth: width
                contentHeight: themesColumn.implicitHeight
                boundsBehavior: Flickable.StopAtBounds

                Column {
                    id: themesColumn
                    width: parent.width
                    spacing: 16

                    Column {
                        width: parent.width
                        spacing: 8

                        Text {
                            text: I18n.t("settings.workspaces")
                            color: Theme.text
                            font.family: Theme.fontMono
                            font.pixelSize: 13
                            font.weight: Font.Medium
                        }

                        Flow {
                            width: parent.width
                            spacing: 12

                            Repeater {
                                model: WorkspaceSlice.WorkspaceFaces.entries

                                FaceCard {
                                    required property var modelData
                                    entry: modelData
                                    faceWidget: previewWorkspaces
                                    selected: WorkspaceSlice.WorkspaceFaces.entryFor(Settings.workspaceFace).id === modelData.id
                                    onPicked: Settings.setValue("workspaceFace", modelData.id)
                                }
                            }
                        }
                    }

                    Column {
                        width: parent.width
                        spacing: 8

                        Text {
                            text: I18n.t("settings.clock")
                            color: Theme.text
                            font.family: Theme.fontMono
                            font.pixelSize: 13
                            font.weight: Font.Medium
                        }

                        Flow {
                            width: parent.width
                            spacing: 12

                            Repeater {
                                model: ClockSlice.ClockFaces.entries

                                FaceCard {
                                    required property var modelData
                                    entry: modelData
                                    selected: ClockSlice.ClockFaces.entryFor(Settings.clockFace).id === modelData.id
                                    onPicked: Settings.setValue("clockFace", modelData.id)
                                }
                            }
                        }
                    }

                    Column {
                        width: parent.width
                        spacing: 8

                        Text {
                            text: I18n.t("settings.lockscreen")
                            color: Theme.text
                            font.family: Theme.fontMono
                            font.pixelSize: 13
                            font.weight: Font.Medium
                        }

                        // Animación de murciélagos al desbloquear (activada por defecto).
                        Rectangle {
                            width: parent.width
                            height: 44
                            radius: 12
                            color: Theme.surfaceHigh

                            Text {
                                anchors.left: parent.left
                                anchors.leftMargin: 14
                                anchors.right: unlockToggle.left
                                anchors.rightMargin: 12
                                anchors.verticalCenter: parent.verticalCenter
                                text: I18n.t("settings.unlockAnimation")
                                color: Theme.text
                                font.family: Theme.fontMono
                                font.pixelSize: 12
                                elide: Text.ElideRight
                            }

                            ToggleSwitch {
                                id: unlockToggle
                                anchors.right: parent.right
                                anchors.rightMargin: 14
                                anchors.verticalCenter: parent.verticalCenter
                                checked: Settings.unlockAnimation
                                onToggled: Settings.setValue("unlockAnimation", Settings.unlockAnimation ? "false" : "true")
                            }
                        }
                    }
                }
            }
        }

        // Página "About": versión instalada, última publicada y botón de actualizar.
        Item {
            anchors.top: parent.top
            anchors.topMargin: 56
            anchors.left: parent.left
            anchors.leftMargin: 144
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            visible: root.page === "about"

            Text {
                x: 16
                y: 16
                text: I18n.t("settings.about")
                color: Theme.text
                font.family: Theme.fontMono
                font.pixelSize: 16
                font.bold: true
            }

            Rectangle {
                x: 16
                y: 50
                width: parent.width - 32
                height: aboutColumn.implicitHeight + 28
                radius: 18
                color: Theme.surfaceHigh

                Column {
                    id: aboutColumn
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 14
                    spacing: 12

                    Repeater {
                        model: [
                            { label: "update.installed", value: UpdateSlice.UpdateService.localVersion || I18n.t("update.unknown") },
                            { label: "update.latest", value: root.latestText() },
                            { label: "update.lastCheck", value: root.lastCheckText() }
                        ]

                        Item {
                            id: infoRow
                            required property var modelData
                            width: parent.width
                            height: 20

                            Text {
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                text: I18n.t(infoRow.modelData.label)
                                color: Theme.subtext
                                font.family: Theme.fontMono
                                font.pixelSize: 12
                            }

                            Text {
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                text: infoRow.modelData.value
                                color: Theme.text
                                font.family: Theme.fontMono
                                font.pixelSize: 12
                                font.weight: Font.Medium
                            }
                        }
                    }

                    Rectangle { width: parent.width; height: 1; color: Theme.border }

                    Text {
                        visible: UpdateSlice.UpdateService.status === "available"
                            || UpdateSlice.UpdateService.status === "upToDate"
                        text: UpdateSlice.UpdateService.updateAvailable
                            ? I18n.t("update.available") : I18n.t("update.upToDate")
                        color: UpdateSlice.UpdateService.updateAvailable ? Theme.primary : Theme.subtext
                        font.family: Theme.fontMono
                        font.pixelSize: 13
                        font.weight: Font.Medium
                    }

                    Row {
                        spacing: 8

                        PillAction {
                            text: I18n.t("update.checkNow")
                            busy: UpdateSlice.UpdateService.checking
                            onClicked: UpdateSlice.UpdateService.check()
                        }

                        PillAction {
                            text: I18n.t("update.update")
                            primary: true
                            enabled: UpdateSlice.UpdateService.updateAvailable
                            onClicked: UpdateSlice.UpdateService.startUpdate()
                        }
                    }

                    Text {
                        visible: UpdateSlice.UpdateService.releaseUrl !== ""
                        text: I18n.t("update.releaseNotes") + " ↗"
                        color: notesMouse.containsMouse ? Theme.text : Theme.primary
                        font.family: Theme.fontMono
                        font.pixelSize: 12
                        font.underline: notesMouse.containsMouse

                        MouseArea {
                            id: notesMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: UpdateSlice.UpdateService.openReleaseNotes()
                        }
                    }
                }
            }
        }

        // Página "General".
        Item {
            anchors.top: parent.top
            anchors.topMargin: 56
            anchors.left: parent.left
            anchors.leftMargin: 144
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            visible: root.page === "general"

            Text {
                x: 16
                y: 16
                text: I18n.t("settings.general")
                color: Theme.text
                font.family: Theme.fontMono
                font.pixelSize: 16
                font.bold: true
            }

            Rectangle {
                x: 16
                y: 50
                width: parent.width - 32
                height: 334
                radius: 18
                color: Theme.surfaceHigh
                clip: false

                Column {
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: 12

                    Column {
                        width: parent.width
                        spacing: 8

                        Text {
                            text: I18n.t("settings.avatar")
                            color: Theme.text
                            font.family: Theme.fontMono
                            font.pixelSize: 13
                            font.weight: Font.Medium
                        }

                        Rectangle {
                            width: 56
                            height: 56
                            radius: 28
                            clip: true
                            gradient: Gradient {
                                GradientStop { position: 0; color: Theme.primary }
                                GradientStop { position: 1; color: Theme.crimson }
                            }

                            Image {
                                anchors.fill: parent
                                source: root.fileUrl(Settings.avatarPath)
                                visible: Settings.avatarPath !== ""
                                fillMode: Image.PreserveAspectCrop
                            }

                            Text {
                                anchors.centerIn: parent
                                visible: Settings.avatarPath === ""
                                text: (Quickshell.env("USER") || "U").substring(0, 1).toUpperCase()
                                color: Theme.base
                                font.family: Theme.fontMono
                                font.pixelSize: 21
                                font.bold: true
                            }
                        }

                        Rectangle {
                            width: parent.width
                            height: 38
                            radius: 10
                            color: Theme.base
                            border.color: Theme.divider
                            border.width: 1

                            Image {
                                anchors.left: parent.left
                                anchors.leftMargin: 11
                                anchors.verticalCenter: parent.verticalCenter
                                width: 16
                                height: 16
                                source: Qt.resolvedUrl("../assets/icons/settings/image.svg")
                            }

                            Text {
                                anchors.left: parent.left
                                anchors.leftMargin: 38
                                anchors.right: parent.right
                                anchors.rightMargin: 11
                                anchors.verticalCenter: parent.verticalCenter
                                visible: avatarInput.text === ""
                                text: "~/.face"
                                color: Theme.subtext
                                font.family: Theme.fontMono
                                font.pixelSize: 12
                                elide: Text.ElideRight
                            }

                            TextInput {
                                id: avatarInput
                                anchors.left: parent.left
                                anchors.leftMargin: 38
                                anchors.right: parent.right
                                anchors.rightMargin: 11
                                anchors.verticalCenter: parent.verticalCenter
                                text: Settings.avatarPath
                                color: Theme.text
                                font.family: Theme.fontMono
                                font.pixelSize: 12
                                clip: true
                                onEditingFinished: Settings.setValue("avatarPath", text.trim())

                                Connections {
                                    target: Settings
                                    function onChanged(): void { avatarInput.text = Settings.avatarPath }
                                }
                            }
                        }
                    }

                    Rectangle { width: parent.width; height: 1; color: Theme.border }

                    // Idioma y límite del portapapeles, lado a lado.
                    Row {
                        width: parent.width
                        spacing: 12
                        z: 100

                        Column {
                            width: (parent.width - parent.spacing) / 2
                            spacing: 8
                            z: root.languageOpen ? 101 : 100

                            Text {
                                text: I18n.t("settings.language")
                                color: Theme.text
                                font.family: Theme.fontMono
                                font.pixelSize: 13
                                font.weight: Font.Medium
                            }

                            Item {
                                width: parent.width
                                height: 38
                                z: 100

                                Rectangle {
                                    anchors.fill: parent
                                    radius: 10
                                    color: Theme.base
                                    border.color: Theme.divider
                                    border.width: 1

                                    Text {
                                        anchors.left: parent.left
                                        anchors.leftMargin: 11
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: root.languageName(I18n.currentLang)
                                        color: Theme.text
                                        font.family: Theme.fontMono
                                        font.pixelSize: 12
                                    }

                                    Image {
                                        anchors.right: parent.right
                                        anchors.rightMargin: 11
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 16
                                        height: 16
                                        source: Qt.resolvedUrl("../assets/icons/settings/chevron.svg")
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        onClicked: {
                                            root.clipboardLimitOpen = false
                                            root.languageOpen = !root.languageOpen
                                        }
                                    }
                                }

                                Rectangle {
                                    visible: root.languageOpen
                                    anchors.top: parent.bottom
                                    anchors.left: parent.left
                                    width: parent.width
                                    height: 76
                                    radius: 10
                                    color: Theme.base
                                    border.color: Theme.divider
                                    border.width: 1
                                    z: 1000

                                    Column {
                                        anchors.fill: parent
                                        anchors.margins: 4

                                        Repeater {
                                            model: ["en", "es"]

                                            Text {
                                                required property string modelData
                                                width: parent.width
                                                height: 34
                                                leftPadding: 8
                                                verticalAlignment: Text.AlignVCenter
                                                text: root.languageName(modelData)
                                                color: Theme.text
                                                font.family: Theme.fontMono
                                                font.pixelSize: 12

                                                MouseArea {
                                                    anchors.fill: parent
                                                    onClicked: {
                                                        Settings.setValue("language", modelData)
                                                        root.languageOpen = false
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // Límite del historial del portapapeles (max-items de cliphist).
                        // El menú se abre hacia arriba: hacia abajo no cabe en el panel.
                        Column {
                            width: (parent.width - parent.spacing) / 2
                            spacing: 8
                            z: root.clipboardLimitOpen ? 101 : 100

                            Text {
                                width: parent.width
                                text: I18n.t("settings.clipboardLimit")
                                color: Theme.text
                                font.family: Theme.fontMono
                                font.pixelSize: 13
                                font.weight: Font.Medium
                                elide: Text.ElideRight
                            }

                            Item {
                                width: parent.width
                                height: 38
                                z: 100

                                Rectangle {
                                    anchors.fill: parent
                                    radius: 10
                                    color: Theme.base
                                    border.color: Theme.divider
                                    border.width: 1

                                    Text {
                                        anchors.left: parent.left
                                        anchors.leftMargin: 11
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: Settings.clipboardLimit + " " + I18n.t("settings.clipboardItems")
                                        color: Theme.text
                                        font.family: Theme.fontMono
                                        font.pixelSize: 12
                                    }

                                    Image {
                                        anchors.right: parent.right
                                        anchors.rightMargin: 11
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 16
                                        height: 16
                                        source: Qt.resolvedUrl("../assets/icons/settings/chevron.svg")
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        onClicked: {
                                            root.languageOpen = false
                                            root.clipboardLimitOpen = !root.clipboardLimitOpen
                                        }
                                    }
                                }

                                Rectangle {
                                    visible: root.clipboardLimitOpen
                                    anchors.bottom: parent.top
                                    anchors.left: parent.left
                                    width: parent.width
                                    height: Settings.clipboardLimitOptions.length * 34 + 8
                                    radius: 10
                                    color: Theme.base
                                    border.color: Theme.divider
                                    border.width: 1
                                    z: 1000

                                    Column {
                                        anchors.fill: parent
                                        anchors.margins: 4

                                        Repeater {
                                            model: Settings.clipboardLimitOptions

                                            Text {
                                                id: limitOption
                                                required property int modelData
                                                width: parent.width
                                                height: 34
                                                leftPadding: 8
                                                verticalAlignment: Text.AlignVCenter
                                                text: modelData + " " + I18n.t("settings.clipboardItems")
                                                color: modelData === Settings.clipboardLimit ? Theme.primary : Theme.text
                                                font.family: Theme.fontMono
                                                font.pixelSize: 12

                                                MouseArea {
                                                    anchors.fill: parent
                                                    onClicked: {
                                                        Settings.setValue("clipboardLimit", String(limitOption.modelData))
                                                        root.clipboardLimitOpen = false
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Rectangle { width: parent.width; height: 1; color: Theme.border }

                    Column {
                        width: parent.width
                        spacing: 8

                        Text {
                            text: I18n.t("settings.wallpaperDir")
                            color: Theme.text
                            font.family: Theme.fontMono
                            font.pixelSize: 13
                            font.weight: Font.Medium
                        }

                        Rectangle {
                            width: parent.width
                            height: 38
                            radius: 10
                            color: Theme.base
                            border.color: Theme.divider
                            border.width: 1

                            Image {
                                anchors.left: parent.left
                                anchors.leftMargin: 11
                                anchors.verticalCenter: parent.verticalCenter
                                width: 16
                                height: 16
                                source: Qt.resolvedUrl("../assets/icons/settings/folder.svg")
                            }

                            Text {
                                anchors.left: parent.left
                                anchors.leftMargin: 38
                                anchors.right: parent.right
                                anchors.rightMargin: 11
                                anchors.verticalCenter: parent.verticalCenter
                                visible: wallpaperInput.text === ""
                                text: "~/Pictures/Wallpapers/"
                                color: Theme.subtext
                                font.family: Theme.fontMono
                                font.pixelSize: 12
                                elide: Text.ElideRight
                            }

                            TextInput {
                                id: wallpaperInput
                                anchors.left: parent.left
                                anchors.leftMargin: 38
                                anchors.right: parent.right
                                anchors.rightMargin: 11
                                anchors.verticalCenter: parent.verticalCenter
                                text: Settings.wallpaperDir
                                color: Theme.text
                                font.family: Theme.fontMono
                                font.pixelSize: 12
                                clip: true
                                onEditingFinished: Settings.setValue("wallpaperDir", text.trim())

                                Connections {
                                    target: Settings
                                    function onChanged(): void { wallpaperInput.text = Settings.wallpaperDir }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
