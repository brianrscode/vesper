pragma Singleton

import Quickshell
import Quickshell.Services.Pam
import Quickshell.Wayland
import QtQuick
import "../components"
import "../core"

Singleton {
    id: root

    property bool locked: false
    property bool authenticating: false
    property string passwordText: ""
    property string errorMessage: ""
    property bool powerMenuOpen: false
    // Contenido de cada superficie de bloqueo (para capturarlo al desbloquear).
    property var lockContents: []
    // Se fija en lock(): si la animación estaba activada (con sus capas ya creadas).
    property bool animateUnlock: false

    function lock() {
        // Si se vuelve a bloquear a mitad de la animación de desbloqueo, se corta.
        if (unlockAnimation.busy) unlockAnimation.finish()
        // La animación solo se usa si sus capas ya existían antes de este bloqueo.
        root.animateUnlock = Settings.unlockAnimation
        root.powerMenuOpen = false
        root.errorMessage = ""
        root.passwordText = ""
        root.locked = true
    }

    function authenticate() {
        if (root.authenticating || unlockAnimation.waiting || root.passwordText === "") return
        root.authenticating = true
        root.errorMessage = ""
        if (!pam.start()) {
            root.authenticating = false
            root.errorMessage = I18n.t("lockscreen.authError")
        }
    }

    function finishAuthentication(success) {
        root.authenticating = false
        if (success) {
            root.passwordText = ""
            root.powerMenuOpen = false
            // Con la animación activada, desbloquea UnlockAnimation (unlockRequested)
            // cuando las capas ya muestran la captura de cada pantalla.
            if (root.animateUnlock && unlockAnimation.begin(root.lockContentsByScreen())) return
            root.locked = false
        } else {
            root.passwordText = ""
            root.errorMessage = I18n.t("lockscreen.invalidPassword")
        }
    }

    // nombre de pantalla -> contenido de su superficie de bloqueo.
    function lockContentsByScreen(): var {
        const items = {}
        for (const item of root.lockContents)
            if (item.screenName !== "") items[item.screenName] = item
        return items
    }

    function registerLockContent(item: var): void {
        root.lockContents = root.lockContents.concat([item])
    }

    function unregisterLockContent(item: var): void {
        root.lockContents = root.lockContents.filter(other => other !== item)
    }

    UnlockAnimation {
        id: unlockAnimation
        armed: Settings.unlockAnimation
        sessionLocked: root.locked
        onUnlockRequested: root.locked = false
    }

    PamContext {
        id: pam
        config: "login"
        user: Quickshell.env("USER") || ""

        onResponseRequiredChanged: {
            if (responseRequired) pam.respond(root.passwordText)
        }

        onCompleted: result => {
            root.finishAuthentication(result === PamResult.Success)
        }

        onError: {
            root.authenticating = false
            root.errorMessage = I18n.t("lockscreen.authError")
        }
    }

    WlSessionLock {
        id: sessionLock
        locked: root.locked

        surface: Component {
            WlSessionLockSurface {
                id: lockSurface
                color: Theme.base

                Rectangle {
                    id: lockContent
                    anchors.fill: parent
                    color: Theme.base

                    readonly property string screenName: lockSurface.screen ? lockSurface.screen.name : ""

                    Component.onDestruction: root.unregisterLockContent(lockContent)

                    // Manchas de color del fondo (degradados radiales).
                    // Cada una es un círculo que se desvanece hacia transparente.
                    Item {
                        anchors.fill: parent
                        clip: true

                        GlowBlob {
                            width: 1500; height: 1500
                            x: parent.width * 0.14 - width / 2
                            y: parent.height * 0.84 - height / 2
                            color: Theme.crimson
                            strength: 0.30
                        }

                        GlowBlob {
                            width: 1300; height: 1300
                            x: parent.width * 0.88 - width / 2
                            y: parent.height * 0.14 - height / 2
                            color: Theme.primary
                            strength: 0.24
                        }

                        GlowBlob {
                            width: 1500; height: 1500
                            x: parent.width * 0.50 - width / 2
                            y: parent.height * 0.38 - height / 2
                            color: Theme.tertiary
                            strength: 0.20
                        }
                    }

                    Rectangle {
                        width: 560
                        height: 560
                        radius: width / 2
                        anchors.centerIn: parent
                        anchors.verticalCenterOffset: -105
                        color: Theme.surfaceHigh
                        opacity: 0.72

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 18
                            radius: width / 2
                            color: Theme.base
                            opacity: 0.42
                        }
                    }

                    Image {
                        x: parent.width / 2 - 474
                        y: 0
                        width: 948
                        height: 904
                        source: Qt.resolvedUrl("../assets/icons/lockscreen/Overlay+Shadow.svg")
                        fillMode: Image.Stretch
                        opacity: 0.8
                    }

                    Rectangle {
                        width: 190
                        height: 190
                        radius: width / 2
                        x: parent.width * 0.38
                        y: parent.height * 0.18
                        color: Theme.primary
                        opacity: 0.06
                    }

                    Image {
                        anchors.fill: parent
                        anchors.margins: 28
                        source: Qt.resolvedUrl("../assets/icons/lockscreen/Border.svg")
                        fillMode: Image.Stretch
                    }

                    Image {
                        x: 28
                        y: 28
                        width: 230
                        height: 230
                        source: Qt.resolvedUrl("../assets/icons/lockscreen/left_web_icon.svg")
                        fillMode: Image.PreserveAspectFit
                    }

                    Image {
                        x: parent.width - 258
                        y: 28
                        width: 230
                        height: 230
                        source: Qt.resolvedUrl("../assets/icons/lockscreen/right_web_icon.svg")
                        fillMode: Image.PreserveAspectFit
                        transform: Scale { origin.x: 115; origin.y: 115; yScale: 1 }
                    }

                    Image {
                        x: 150
                        y: 28
                        width: 40
                        height: 250
                        source: Qt.resolvedUrl("../assets/icons/lockscreen/spider_icon.svg")
                        fillMode: Image.PreserveAspectFit
                    }

                    Image {
                        x: parent.width * 0.277
                        y: parent.height * 0.175
                        width: 136
                        height: 61
                        source: Qt.resolvedUrl("../assets/icons/lockscreen/bat_icon_five.svg")
                        fillMode: Image.PreserveAspectFit
                        transform: Rotation { origin.x: 68; origin.y: 30; angle: -14 }
                    }

                    Image {
                        x: parent.width * 0.628
                        y: parent.height * 0.102
                        width: 100
                        height: 54
                        source: Qt.resolvedUrl("../assets/icons/lockscreen/bat_icon_four.svg")
                        fillMode: Image.PreserveAspectFit
                        transform: Rotation { origin.x: 50; origin.y: 27; angle: 12 }
                    }

                    Image {
                        x: parent.width * 0.702
                        y: parent.height * 0.301
                        width: 64
                        height: 34
                        source: Qt.resolvedUrl("../assets/icons/lockscreen/bat_icon_three.svg")
                        fillMode: Image.PreserveAspectFit
                        transform: Rotation { origin.x: 32; origin.y: 17; angle: -8 }
                    }

                    Image {
                        x: parent.width * 0.243
                        y: parent.height * 0.365
                        width: 72
                        height: 38
                        source: Qt.resolvedUrl("../assets/icons/lockscreen/bat_icon_two.svg")
                        fillMode: Image.PreserveAspectFit
                        transform: Rotation { origin.x: 36; origin.y: 19; angle: -20 }
                    }

                    Image {
                        x: parent.width * 0.426
                        y: parent.height * 0.087
                        width: 46
                        height: 25
                        source: Qt.resolvedUrl("../assets/icons/lockscreen/bat_icon_one.svg")
                        fillMode: Image.PreserveAspectFit
                        transform: Rotation { origin.x: 23; origin.y: 12; angle: 6 }
                    }

                    Image {
                        x: parent.width * 0.411
                        y: parent.height * 0.213
                        width: 96
                        height: 96
                        source: Qt.resolvedUrl("../assets/icons/lockscreen/Overlay_three.svg")
                        fillMode: Image.PreserveAspectFit
                    }

                    Image {
                        x: parent.width * 0.552
                        y: parent.height * 0.306
                        width: 140
                        height: 140
                        source: Qt.resolvedUrl("../assets/icons/lockscreen/Overlay_two.svg")
                        fillMode: Image.PreserveAspectFit
                    }

                    Image {
                        x: parent.width * 0.458
                        y: parent.height * 0.519
                        width: 64
                        height: 64
                        source: Qt.resolvedUrl("../assets/icons/lockscreen/Overlay_one.svg")
                        fillMode: Image.PreserveAspectFit
                    }

                    Column {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: parent.width
                        y: parent.height * 0.22
                        spacing: 8

                        Text {
                            width: parent.width
                            // StyledText permite colorear solo los dos puntos con <font>.
                            textFormat: Text.StyledText
                            text: Time.shortTime.replace(":", "<font color=\"" + Theme.primary + "\">:</font>")
                            color: Theme.text
                            font.family: Theme.fontMono
                            font.pixelSize: Math.min(236, parent.width * 0.12)
                            font.bold: true
                            horizontalAlignment: Text.AlignHCenter
                            style: Text.Outline
                            opacity: 0.98
                        }

                        Text {
                            width: parent.width
                            text: Time.date
                            color: Theme.subtext
                            font.family: Theme.fontDisplay
                            font.pixelSize: 42
                            horizontalAlignment: Text.AlignHCenter
                        }
                    }

                    Rectangle {
                        id: passwordBox
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: parent.height * 0.704
                        width: Math.min(560, parent.width - 80)
                        height: 76
                        radius: height / 2
                        color: Theme.surface
                        border.color: root.errorMessage !== "" ? Theme.danger : Theme.border
                        border.width: 2

                        Text {
                            x: 26
                            anchors.verticalCenter: parent.verticalCenter
                            width: 22
                            height: 22
                            text: "󰌾"
                            color: Theme.subtext
                            font.family: "Symbols Nerd Font"
                            font.pixelSize: 21
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            opacity: 0.75
                        }

                        TextInput {
                            id: passwordInput
                            x: 64
                            y: 23
                            width: parent.width - 140
                            height: 30
                            color: Theme.text
                            font.family: Theme.fontMono
                            font.pixelSize: 18
                            echoMode: TextInput.Password
                            passwordCharacter: "•"
                            clip: true
                            focus: root.locked
                            enabled: !root.authenticating
                            selectByMouse: false
                            text: root.passwordText

                            Text {
                                anchors.fill: parent
                                text: I18n.t("lockscreen.password")
                                color: Theme.subtext
                                font: parent.font
                                visible: parent.text === ""
                                verticalAlignment: Text.AlignVCenter
                            }

                            onTextEdited: root.passwordText = text
                            Keys.onEscapePressed: root.powerMenuOpen = false
                            Keys.onReturnPressed: root.authenticate()
                            Keys.onEnterPressed: root.authenticate()
                        }

                        Rectangle {
                            x: parent.width - 66
                            y: 10
                            width: 56
                            height: 56
                            radius: width / 2
                            color: Theme.primary
                            opacity: root.authenticating ? 0.5 : 1

                            Image {
                                anchors.centerIn: parent
                                width: 24
                                height: 24
                                source: Qt.resolvedUrl("../assets/icons/lockscreen/input icon.svg")
                                fillMode: Image.PreserveAspectFit
                            }

                            MouseArea {
                                anchors.fill: parent
                                enabled: !root.authenticating
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.authenticate()
                            }
                        }
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: parent.height * 0.794
                        text: root.errorMessage !== ""
                            ? root.errorMessage : I18n.t("lockscreen.hint")
                        color: root.errorMessage !== "" ? Theme.danger : Theme.subtext
                        font.family: Theme.fontMono
                        font.pixelSize: 13
                        horizontalAlignment: Text.AlignHCenter
                    }

                    // Wi-Fi y batería (solo iconos; sin nombre de red).
                    LockStatus {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: parent.height - 94
                    }

                    Text {
                        x: 72
                        y: parent.height - 100
                        text: "Vesper"
                        color: Theme.text
                        font.family: Theme.fontDisplay
                        font.pixelSize: 32
                    }

                    // Clic fuera del menú de energía: lo cierra (queda debajo del menú y del botón).
                    MouseArea {
                        anchors.fill: parent
                        visible: root.powerMenuOpen
                        onClicked: root.powerMenuOpen = false
                    }

                    Rectangle {
                        id: powerButton
                        x: parent.width - 128
                        y: parent.height - 106
                        width: 56
                        height: 56
                        radius: width / 2
                        color: Theme.surface
                        border.color: root.powerMenuOpen ? Theme.primary : Theme.border
                        border.width: 2

                        Image {
                            anchors.centerIn: parent
                            width: 22
                            height: 22
                            source: Qt.resolvedUrl("../assets/icons/shared/power_icon.svg")
                            fillMode: Image.PreserveAspectFit
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.powerMenuOpen = !root.powerMenuOpen
                        }
                    }

                    LockPowerMenu {
                        anchors.right: powerButton.right
                        anchors.bottom: powerButton.top
                        anchors.bottomMargin: 16
                        visible: opacity > 0
                        opacity: root.powerMenuOpen ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: 150 } }
                        onCloseRequested: root.powerMenuOpen = false
                    }

                    Component.onCompleted: {
                        root.registerLockContent(lockContent)
                        passwordInput.forceActiveFocus()
                    }
                }
            }
        }
    }
}
