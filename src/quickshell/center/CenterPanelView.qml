import Quickshell
import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import "../core"
import "../caffeine" as CaffeineSlice
import "../nightlight" as NightLightSlice
import "../notifications" as NotificationsSlice
import "../powerprofiles" as PowerProfilesSlice
import "../settings" as SettingsSlice

Item {
    id: root

    property int calendarMonth: new Date().getMonth()
    property int calendarYear: new Date().getFullYear()
    readonly property bool dndEnabled: NotificationsSlice.NotificationsService.dndEnabled
    readonly property bool caffeineEnabled: CaffeineSlice.CaffeineService.enabled
    // Locale del idioma activo para nombres de mes y días del calendario.
    readonly property var locale: Qt.locale(I18n.qtLocaleName)

    function toggleQuickAccess(name) {
        if (name === "dnd") NotificationsSlice.NotificationsService.toggleDnd()
        else if (name === "caffeine") CaffeineSlice.CaffeineService.toggle()
        else if (name === "moon") NightLightSlice.NightLightService.toggle()
    }

    implicitWidth: 644
    implicitHeight: 746

    function monthDate() {
        return new Date(root.calendarYear, root.calendarMonth, 1)
    }

    function daysInMonth() {
        return new Date(root.calendarYear, root.calendarMonth + 1, 0).getDate()
    }

    function firstDay() {
        return root.monthDate().getDay()
    }

    function dayNumber(index) {
        const day = index - root.firstDay() + 1
        return day > 0 && day <= root.daysInMonth() ? String(day) : ""
    }

    function isToday(index) {
        const today = new Date()
        const day = index - root.firstDay() + 1
        return day > 0 && day <= root.daysInMonth()
            && today.getFullYear() === root.calendarYear
            && today.getMonth() === root.calendarMonth
            && today.getDate() === day
    }

    function shiftMonth(delta) {
        const next = new Date(root.calendarYear, root.calendarMonth + delta, 1)
        root.calendarMonth = next.getMonth()
        root.calendarYear = next.getFullYear()
    }

    component IconButton: Rectangle {
        property string source: ""
        property string glyph: ""
        signal clicked()

        implicitWidth: 44
        implicitHeight: 44
        radius: height / 2
        color: area.containsMouse ? Theme.surfaceHigh : Theme.surface

        Image {
            anchors.centerIn: parent
            width: 20
            height: 20
            source: parent.source
            fillMode: Image.PreserveAspectFit
            visible: parent.source !== ""
        }

        Text {
            anchors.centerIn: parent
            text: parent.glyph
            color: Theme.text
            font.family: Theme.fontMono
            font.pixelSize: 24
            visible: parent.glyph !== ""
        }

        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: parent.clicked()
        }
    }

    component QuickButton: Rectangle {
        property string label: ""
        property string source: ""
        property bool selected: false
        property bool available: true
        signal clicked()

        Layout.fillWidth: true
        opacity: available ? 1 : 0.4
        Layout.preferredHeight: 103
        radius: Theme.radius
        color: selected ? Theme.primary : Theme.surface
        border.color: selected ? Theme.primary : Theme.border
        border.width: 1

        Image {
            id: quickIcon
            readonly property bool selected: parent.selected
            anchors.horizontalCenter: parent.horizontalCenter
            y: 28
            width: 26
            height: 26
            source: parent.source
            sourceSize: Qt.size(52, 52)
            fillMode: Image.PreserveAspectFit
            opacity: parent.selected ? 1 : 0.8
            // Los SVG traen su propio color; se recolorean igual que el texto del botón
            // (oscuro sobre el fondo azul cuando está activo).
            layer.enabled: true
            layer.effect: MultiEffect {
                colorization: 1.0
                colorizationColor: quickIcon.selected ? Theme.base : Theme.text
            }
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 60
            text: parent.label
            color: parent.selected ? Theme.base : Theme.text
            font.family: Theme.fontMono
            font.pixelSize: 12
            font.bold: parent.selected
        }

        MouseArea {
            anchors.fill: parent
            enabled: parent.available
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: parent.clicked()
        }
    }

    RowLayout {
        id: topSection
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: 300
        spacing: 12

        ColumnLayout {
            Layout.preferredWidth: 332
            Layout.fillHeight: true
            spacing: 8

            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 16
                Layout.rightMargin: 16
                height: 44

                IconButton {
                    glyph: "‹"
                    onClicked: root.shiftMonth(-1)
                }

                Text {
                    Layout.fillWidth: true
                    text: {
                        const name = root.locale.standaloneMonthName(root.calendarMonth, Locale.LongFormat)
                        return name.charAt(0).toUpperCase() + name.slice(1) + " " + root.calendarYear
                    }
                    color: Theme.text
                    font.family: Theme.fontMono
                    font.pixelSize: 16
                    font.bold: true
                    horizontalAlignment: Text.AlignHCenter
                }

                IconButton {
                    glyph: "›"
                    onClicked: root.shiftMonth(1)
                }
            }

            Row {
                Layout.fillWidth: true
                Layout.leftMargin: 16
                Layout.rightMargin: 16
                spacing: 0

                Repeater {
                    // Empieza en domingo para coincidir con getDay() de la cuadrícula.
                    model: [0, 1, 2, 3, 4, 5, 6].map(day =>
                        root.locale.dayName(day, Locale.ShortFormat).replace(/\.$/, "").toUpperCase())

                    Text {
                        width: 300 / 7
                        text: modelData
                        color: Theme.subtext
                        font.family: Theme.fontMono
                        font.pixelSize: 10
                        horizontalAlignment: Text.AlignHCenter
                    }
                }
            }

            Grid {
                id: calendarGrid
                Layout.fillWidth: true
                Layout.leftMargin: 16
                Layout.rightMargin: 16
                columns: 7
                rows: 6
                spacing: 0

                Repeater {
                    model: 42

                    Rectangle {
                        required property int index
                        width: 300 / 7
                        height: 34
                        radius: height / 2
                        color: root.isToday(index) ? Theme.primary : "transparent"

                        Text {
                            anchors.centerIn: parent
                            text: root.dayNumber(index)
                            color: root.isToday(index) ? Theme.base : Theme.text
                            font.family: Theme.fontMono
                            font.pixelSize: 12
                            visible: text !== ""
                        }
                    }
                }
            }
        }

        ColumnLayout {
            Layout.preferredWidth: 300
            Layout.fillHeight: true
            spacing: 10

            RowLayout {
                Layout.fillWidth: true
                height: 76
                spacing: 12

                Rectangle {
                    Layout.preferredWidth: 38
                    Layout.preferredHeight: 38
                    radius: height / 2
                    color: Theme.primary

                    Image {
                        id: avatarImage
                        anchors.fill: parent
                        source: Settings.avatarPath === "" ? "" : "file://" + Settings.avatarPath
                        visible: Settings.avatarPath !== ""
                        fillMode: Image.PreserveAspectCrop
                        // clip:true de la Rectangle no respeta el radius; la máscara sí.
                        layer.enabled: visible
                        layer.effect: MultiEffect {
                            maskEnabled: true
                            maskSource: avatarMask
                        }
                    }

                    Rectangle {
                        id: avatarMask
                        anchors.fill: parent
                        radius: width / 2
                        visible: false
                        layer.enabled: true
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: Settings.avatarPath === ""
                        text: (Quickshell.env("USER") || "U").substring(0, 1).toUpperCase()
                        color: Theme.base
                        font.family: Theme.fontMono
                        font.pixelSize: 18
                        font.bold: true
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: Quickshell.env("USER") || "User"
                    color: Theme.text
                    font.family: Theme.fontMono
                    font.pixelSize: 14
                    elide: Text.ElideRight
                }

                IconButton {
                    source: Qt.resolvedUrl("../assets/icons/center/gear_icon.svg")
                    onClicked: SettingsSlice.SettingsService.toggle(Mode.targetScreen)
                }

                IconButton {
                    source: Qt.resolvedUrl("../assets/icons/shared/power_icon.svg")
                    onClicked: Mode.show("powermenu", Mode.targetScreen)
                }
            }

            GridLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                columns: 3
                rowSpacing: 10
                columnSpacing: 10

                QuickButton {
                    label: I18n.t("center.dnd")
                    source: Qt.resolvedUrl("../assets/icons/center/dnd_icon.svg")
                    selected: root.dndEnabled
                    onClicked: root.toggleQuickAccess("dnd")
                }
                QuickButton {
                    label: I18n.t("center.caffeine")
                    source: Qt.resolvedUrl("../assets/icons/center/coffee_icon.svg")
                    selected: root.caffeineEnabled
                    onClicked: root.toggleQuickAccess("caffeine")
                }
                QuickButton {
                    label: I18n.t("center.nightLight")
                    source: Qt.resolvedUrl("../assets/icons/center/moon_light_icon.svg")
                    selected: NightLightSlice.NightLightService.enabled
                    onClicked: root.toggleQuickAccess("moon")
                }
                QuickButton {
                    label: I18n.t("center.powerSaver")
                    source: Qt.resolvedUrl("../assets/icons/center/power_saver_icon.svg")
                    selected: PowerProfilesSlice.PowerProfilesService.current === "power-saver"
                    available: PowerProfilesSlice.PowerProfilesService.isAvailable("power-saver")
                    onClicked: PowerProfilesSlice.PowerProfilesService.set("power-saver")
                }
                QuickButton {
                    label: I18n.t("center.balanced")
                    source: Qt.resolvedUrl("../assets/icons/center/balanced_icon.svg")
                    selected: PowerProfilesSlice.PowerProfilesService.current === "balanced"
                    available: PowerProfilesSlice.PowerProfilesService.isAvailable("balanced")
                    onClicked: PowerProfilesSlice.PowerProfilesService.set("balanced")
                }
                QuickButton {
                    label: I18n.t("center.performance")
                    source: Qt.resolvedUrl("../assets/icons/center/performance_icon.svg")
                    selected: PowerProfilesSlice.PowerProfilesService.current === "performance"
                    available: PowerProfilesSlice.PowerProfilesService.isAvailable("performance")
                    onClicked: PowerProfilesSlice.PowerProfilesService.set("performance")
                }
            }
        }
    }

    ColumnLayout {
        anchors.top: topSection.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.topMargin: 12
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: 16
            Layout.rightMargin: 16
            height: 44

            Text {
                Layout.fillWidth: true
                text: I18n.t("notifications.title")
                color: Theme.text
                font.family: Theme.fontMono
                font.pixelSize: 16
                font.bold: true
            }

            Rectangle {
                width: 24
                height: 22
                radius: height / 2
                color: Theme.surfaceHigh

                Text {
                    anchors.centerIn: parent
                    text: NotificationsSlice.NotificationsService.historyModel.count
                    color: Theme.text
                    font.family: Theme.fontMono
                    font.pixelSize: 11
                }
            }

            Rectangle {
                // El ancho sigue al texto para que quepa en cualquier idioma.
                Layout.preferredWidth: Math.max(72, clearLabel.implicitWidth + 24)
                Layout.preferredHeight: 44
                radius: 12
                color: Theme.surface

                Text {
                    id: clearLabel
                    anchors.centerIn: parent
                    text: I18n.t("notifications.clear")
                    color: NotificationsSlice.NotificationsService.historyModel.count > 0
                        ? Theme.text : Theme.muted
                    font.family: Theme.fontMono
                    font.pixelSize: 12
                }

                MouseArea {
                    anchors.fill: parent
                    enabled: NotificationsSlice.NotificationsService.historyModel.count > 0
                    onClicked: NotificationsSlice.NotificationsService.clearHistory()
                }
            }
        }

        ListView {
            id: notificationList
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.leftMargin: 16
            Layout.rightMargin: 16
            model: NotificationsSlice.NotificationsService.historyModel
            spacing: 8
            clip: true

            delegate: Rectangle {
                required property string summary
                required property string body
                required property string appName
                required property string time
                id: historyCard
                width: notificationList.width
                height: historyRow.implicitHeight + 24
                radius: 8
                color: Theme.surface

                property bool expanded: false

                RowLayout {
                    id: historyRow
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 12

                    Rectangle {
                        Layout.preferredWidth: 36
                        Layout.preferredHeight: 36
                        radius: 8
                        color: Theme.surfaceHigh

                        Text {
                            anchors.centerIn: parent
                            text: appName.substring(0, 1).toUpperCase()
                            color: Theme.text
                            font.family: Theme.fontMono
                            font.pixelSize: 16
                            font.bold: true
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        RowLayout {
                            Layout.fillWidth: true

                            Text {
                                Layout.fillWidth: true
                                text: appName
                                color: Theme.subtext
                                font.family: Theme.fontMono
                                font.pixelSize: 11
                                elide: Text.ElideRight
                            }

                            Text {
                                text: time
                                color: Theme.subtext
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            text: summary
                            color: Theme.text
                            font.family: Theme.fontMono
                            font.pixelSize: 12
                            font.bold: true
                            elide: Text.ElideRight
                        }

                        Text {
                            id: historyBody
                            Layout.fillWidth: true
                            visible: text !== ""
                            text: body
                            color: Theme.subtext
                            font.family: Theme.fontMono
                            font.pixelSize: 11
                            wrapMode: Text.WordWrap
                            maximumLineCount: historyCard.expanded ? 1000 : 2
                            elide: Text.ElideRight
                        }
                    }

                    NotificationsSlice.NotificationExpandButton {
                        Layout.alignment: Qt.AlignTop
                        visible: historyCard.expanded || historyBody.truncated
                        expanded: historyCard.expanded
                        onToggled: historyCard.expanded = !historyCard.expanded
                    }
                }
            }

            Column {
                anchors.centerIn: parent
                spacing: 8
                visible: notificationList.count === 0

                Image {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 75
                    height: 75
                    source: Qt.resolvedUrl("../assets/icons/center/no_notifications_icon.svg")
                    opacity: 0.8
                }

                Text {
                    text: I18n.t("notifications.empty")
                    color: Theme.subtext
                    font.family: Theme.fontMono
                    font.pixelSize: 13
                }
            }
        }
    }
}
