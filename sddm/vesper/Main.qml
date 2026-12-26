import QtQuick
import QtQuick.Effects
import "components"

// Tema de SDDM de Vesper. Usa solo la API del greeter de SDDM (0.21):
//   sddm         login(), powerOff(), reboot(), suspend(), can*, loginFailed…
//   userModel    roles name, realName, homeDir, icon, needsPassword; lastIndex
//   sessionModel roles name, comment, file, type; lastIndex
//   primaryScreen, keyboard (capsLock), config (theme.conf)
// El formulario solo aparece en el monitor principal; los demás muestran el fondo.
Item {
    id: root

    width: 1440
    height: 810

    readonly property bool isPrimary: typeof primaryScreen === "undefined" ? true : primaryScreen
    // Escala respecto al diseño (1440×810).
    readonly property real s: Math.max(0.75, Math.min(1.5, Math.min(width / 1440, height / 810)))

    // ── Idioma ──
    readonly property string systemLocale: Qt.locale().name
    readonly property string lang: {
        const forced = String(config.language || "").trim().toLowerCase();
        if (forced === "es" || forced === "en") return forced;
        return systemLocale.toLowerCase().indexOf("es") === 0 ? "es" : "en";
    }
    readonly property var locale: systemLocale.toLowerCase().indexOf(lang) === 0
        ? Qt.locale() : Qt.locale(lang === "es" ? "es_ES" : "en_US")
    readonly property var tr: lang === "es" ? {
        session: "Sesión",
        username: "Usuario",
        password: "Contraseña",
        switchUser: "Cambiar de usuario",
        currentUser: "Usuario actual",
        localAccount: "Cuenta local",
        noPassword: "Sin contraseña",
        otherUser: "Otro usuario…",
        desktop: "Entorno de escritorio",
        hint: "para elegir · Enter · Esc para volver",
        suspend: "Suspender",
        reboot: "Reiniciar",
        powerOff: "Apagar",
        loginFailed: "Contraseña incorrecta",
        capsLock: "Bloq Mayús activado",
        dateFormat: "dddd, d 'de' MMMM"
    } : {
        session: "Session",
        username: "Username",
        password: "Password",
        switchUser: "Switch user",
        currentUser: "Current user",
        localAccount: "Local account",
        noPassword: "No password",
        otherUser: "Other user…",
        desktop: "Desktop environment",
        hint: "to choose · Enter · Esc to go back",
        suspend: "Suspend",
        reboot: "Restart",
        powerOff: "Shut down",
        loginFailed: "Incorrect password",
        capsLock: "Caps Lock is on",
        dateFormat: "dddd, MMMM d"
    }

    // ── Usuarios y sesiones (copiados de los modelos de SDDM) ──
    property var users: []
    property var sessions: []
    property int userIndex: -1
    property int sessionIndex: 0
    property bool manualUser: false
    property bool busy: false
    property string errorText: ""
    property string openCard: ""     // "" | "users" | "sessions"

    readonly property var currentUser: !manualUser && userIndex >= 0 && userIndex < users.length
        ? users[userIndex] : null
    readonly property string currentUserName: currentUser ? currentUser.name : usernameInput.text.trim()
    readonly property var currentSession: sessionIndex >= 0 && sessionIndex < sessions.length
        ? sessions[sessionIndex] : null

    function cleanPath(path) {
        const p = String(path || "");
        return p.indexOf("file://") === 0 ? p.substring(7) : p;
    }

    // SDDM pone una cara genérica cuando el usuario no tiene foto; en ese caso se
    // muestra la inicial. Fotos reales: ~/.face.icon, AccountsService o FacesDir/<user>.face.icon.
    function photoFor(name, homeDir, icon) {
        const path = cleanPath(icon);
        if (path === "") return "";
        if (homeDir !== "" && path === homeDir.replace(/\/$/, "") + "/.face.icon") return path;
        if (path.indexOf("/var/lib/AccountsService/icons/") === 0) return path;
        if (name !== "" && path.endsWith("/" + name + ".face.icon")) return path;
        return "";
    }

    function sessionKind(type, file) {
        if (type === 2) return "Wayland";
        if (type === 1) return "X11";
        const text = String(type) + " " + String(file || "");
        if (/wayland/i.test(text)) return "Wayland";
        if (/x11|xsession/i.test(text)) return "X11";
        return "";
    }

    function rebuildUsers() {
        const list = [];
        for (let i = 0; i < userItems.count; i++) {
            const o = userItems.objectAt(i);
            if (!o) continue;
            list.push({
                name: o.name,
                realName: o.realName,
                needsPassword: o.needsPassword,
                photo: photoFor(o.name, o.homeDir, o.icon)
            });
        }
        users = list;
        if (userIndex < 0 || userIndex >= list.length) {
            const last = typeof userModel.lastIndex === "number" ? userModel.lastIndex : -1;
            userIndex = last >= 0 && last < list.length ? last : (list.length > 0 ? 0 : -1);
        }
        if (list.length === 0) manualUser = true;
    }

    function rebuildSessions() {
        const list = [];
        for (let i = 0; i < sessionItems.count; i++) {
            const o = sessionItems.objectAt(i);
            if (!o) continue;
            list.push({ name: o.name, comment: o.comment, kind: sessionKind(o.type, o.file) });
        }
        sessions = list;
        const last = typeof sessionModel.lastIndex === "number" ? sessionModel.lastIndex : 0;
        if (sessionIndex >= list.length || !sessionsInitialized) {
            sessionIndex = last >= 0 && last < list.length ? last : 0;
            sessionsInitialized = true;
        }
    }
    property bool sessionsInitialized: false

    Instantiator {
        id: userItems
        model: userModel
        delegate: QtObject {
            readonly property string name: model.name || ""
            readonly property string realName: model.realName || ""
            readonly property string homeDir: model.homeDir || ""
            readonly property string icon: model.icon || ""
            readonly property bool needsPassword: model.needsPassword !== false
        }
        onObjectAdded: Qt.callLater(root.rebuildUsers)
        onObjectRemoved: Qt.callLater(root.rebuildUsers)
    }

    Instantiator {
        id: sessionItems
        model: sessionModel
        delegate: QtObject {
            readonly property string name: model.name || ""
            readonly property string comment: model.comment || ""
            readonly property string file: model.file || ""
            readonly property var type: model.type
        }
        onObjectAdded: Qt.callLater(root.rebuildSessions)
        onObjectRemoved: Qt.callLater(root.rebuildSessions)
    }

    // ── Acciones ──
    function focusForm() {
        if (manualUser && usernameInput.text.trim() === "") usernameInput.forceActiveFocus();
        else passwordField.input.forceActiveFocus();
    }

    function login() {
        if (busy || !isPrimary) return;
        if (currentUserName === "") {
            usernameInput.forceActiveFocus();
            return;
        }
        busy = true;
        errorText = "";
        sddm.login(currentUserName, passwordField.text, sessionIndex);
    }

    function showCard(name) {
        openCard = name;
        if (name === "users") userCard.open(manualUser ? users.length : userIndex);
        else if (name === "sessions") sessionCard.open(sessionIndex);
    }

    function closeCard() {
        openCard = "";
        focusForm();
    }

    function chooseUser(index) {
        manualUser = index >= users.length;
        if (!manualUser) userIndex = index;
        else usernameInput.text = "";
        passwordField.text = "";
        errorText = "";
        closeCard();
    }

    function chooseSession(index) {
        sessionIndex = index;
        closeCard();
    }

    Connections {
        target: sddm
        function onLoginFailed() {
            root.busy = false;
            passwordField.text = "";
            root.errorText = root.tr.loginFailed;
            shake.restart();
            root.focusForm();
        }
        function onLoginSucceeded() {
            ui.opacity = 0;
        }
        function onInformationMessage(message) {
            root.errorText = message;
        }
    }

    // ── Fondo ──
    Rectangle {
        anchors.fill: parent
        color: "#0c0b10"
    }

    GlowBlob {
        width: Math.max(root.width, root.height) * 0.9
        height: width
        x: root.width - width * 0.62
        y: -height * 0.42
        color: Theme.crimson
        strength: 0.2
    }

    GlowBlob {
        width: Math.max(root.width, root.height) * 0.75
        height: width
        x: -width * 0.42
        y: root.height - height * 0.5
        color: Theme.slate
        strength: 0.28
    }

    // Clic fuera de la tarjeta: cerrarla.
    MouseArea {
        anchors.fill: parent
        enabled: root.openCard !== ""
        onClicked: root.closeCard()
    }

    // ── Formulario (solo en el monitor principal) ──
    Item {
        id: ui
        anchors.fill: parent
        visible: root.isPrimary
        opacity: root.openCard === "" ? 1 : 0
        enabled: root.openCard === ""

        Behavior on opacity { NumberAnimation { duration: 160 } }

        Pill {
            id: sessionPill
            s: root.s
            x: 40 * root.s
            y: 28 * root.s
            clickable: true
            visible: root.sessions.length > 0
            onClicked: root.showCard("sessions")

            Icon {
                anchors.verticalCenter: parent.verticalCenter
                name: "monitor"
                size: 16 * root.s
                color: Theme.primary
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: root.tr.session
                color: Theme.subtext
                font.family: Theme.fontMono
                font.pixelSize: 13 * root.s
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: root.currentSession ? root.currentSession.name : ""
                color: Theme.text
                font.family: Theme.fontMono
                font.pixelSize: 13 * root.s
                font.bold: true
            }
            Icon {
                anchors.verticalCenter: parent.verticalCenter
                name: "chevron-down"
                size: 13 * root.s
                color: Theme.subtext
            }
        }

        BatteryPill {
            s: root.s
            anchors.right: parent.right
            anchors.rightMargin: 40 * root.s
            y: 28 * root.s
            enabled: String(config.showBattery) !== "false"
            opacity: enabled ? 1 : 0
        }

        // Escenario centrado con las proporciones del diseño.
        Item {
            id: stage
            width: 1440 * root.s
            height: 810 * root.s
            anchors.centerIn: parent

            Item {
                id: clockBox
                anchors.horizontalCenter: parent.horizontalCenter
                y: 102 * root.s
                width: clock.implicitWidth
                height: clock.implicitHeight

                Text {
                    id: clock
                    property date now: new Date()
                    text: Qt.formatTime(now, String(config.clockFormat || "HH:mm"))
                    color: Theme.text
                    font.family: Theme.fontMono
                    font.pixelSize: 112 * root.s
                    font.bold: true
                    layer.enabled: true
                    layer.effect: MultiEffect {
                        shadowEnabled: true
                        shadowColor: Qt.rgba(0.85, 0.83, 1, 0.55)
                        shadowBlur: 1.0
                        blurMax: 40
                        shadowHorizontalOffset: 0
                        shadowVerticalOffset: 0
                    }

                    Timer {
                        interval: 1000
                        running: true
                        repeat: true
                        onTriggered: clock.now = new Date()
                    }
                }
            }

            Row {
                id: dateRow
                anchors.horizontalCenter: parent.horizontalCenter
                y: 228 * root.s
                spacing: 14 * root.s

                Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.verticalCenterOffset: 2 * root.s
                    name: "moon"
                    size: 15 * root.s
                    color: Theme.crimson
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: clock.now.toLocaleDateString(root.locale, root.tr.dateFormat)
                    color: Theme.rose
                    font.family: Theme.fontDisplay
                    font.pixelSize: 31 * root.s
                }
            }

            GlowBlob {
                anchors.centerIn: avatar
                width: avatar.width * 1.8
                height: width
                color: Theme.primary
                strength: 0.3
            }

            Avatar {
                id: avatar
                anchors.horizontalCenter: parent.horizontalCenter
                y: 311 * root.s
                size: 98 * root.s
                name: root.currentUserName
                source: root.currentUser ? root.currentUser.photo : ""
                fill: Theme.surfaceHigh
                letterColor: Theme.primary
                letterSize: 36 * root.s
                ringColor: Theme.primary
                ringWidth: 2 * root.s
            }

            Text {
                id: usernameLabel
                anchors.horizontalCenter: parent.horizontalCenter
                y: 422 * root.s
                visible: !root.manualUser
                text: root.currentUserName
                color: Theme.text
                font.family: Theme.fontMono
                font.pixelSize: 17 * root.s
                font.bold: true
            }

            // Nombre escrito a mano ("Otro usuario…").
            TextInput {
                id: usernameInput
                anchors.horizontalCenter: parent.horizontalCenter
                y: 422 * root.s
                width: 240 * root.s
                visible: root.manualUser
                horizontalAlignment: TextInput.AlignHCenter
                color: Theme.text
                selectionColor: Theme.primary
                font.family: Theme.fontMono
                font.pixelSize: 17 * root.s
                font.bold: true
                enabled: !root.busy
                KeyNavigation.tab: passwordField.input
                onAccepted: passwordField.input.forceActiveFocus()
                Keys.onEscapePressed: root.chooseUser(Math.max(0, root.userIndex))

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    visible: usernameInput.text.length === 0
                    text: root.tr.username
                    color: Qt.rgba(Theme.subtext.r, Theme.subtext.g, Theme.subtext.b, 0.6)
                    font: usernameInput.font
                }

                Rectangle {
                    anchors.top: parent.bottom
                    anchors.topMargin: 3 * root.s
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: parent.width * 0.7
                    height: Math.max(1, root.s)
                    color: usernameInput.activeFocus ? Theme.primary : Theme.divider
                }
            }

            PasswordField {
                id: passwordField
                s: root.s
                anchors.horizontalCenter: parent.horizontalCenter
                y: 464 * root.s
                placeholder: root.tr.password
                busy: root.busy
                onSubmitted: root.login()
                onTextChanged: if (text !== "") root.errorText = ""
                input.KeyNavigation.backtab: root.manualUser ? usernameInput : null

                SequentialAnimation {
                    id: shake
                    property real d: 10 * root.s
                    NumberAnimation { target: passwordField; property: "anchors.horizontalCenterOffset"; to: -shake.d; duration: 45 }
                    NumberAnimation { target: passwordField; property: "anchors.horizontalCenterOffset"; to: shake.d; duration: 70 }
                    NumberAnimation { target: passwordField; property: "anchors.horizontalCenterOffset"; to: -shake.d * 0.6; duration: 70 }
                    NumberAnimation { target: passwordField; property: "anchors.horizontalCenterOffset"; to: shake.d * 0.4; duration: 60 }
                    NumberAnimation { target: passwordField; property: "anchors.horizontalCenterOffset"; to: 0; duration: 45 }
                }
            }

            Text {
                id: message
                anchors.horizontalCenter: parent.horizontalCenter
                y: 521 * root.s
                text: root.errorText !== "" ? root.errorText
                    : (typeof keyboard !== "undefined" && keyboard && keyboard.capsLock ? root.tr.capsLock : "")
                color: root.errorText !== "" ? Theme.danger : Theme.subtext
                font.family: Theme.fontMono
                font.pixelSize: 11 * root.s
            }

            Item {
                id: switchUser
                anchors.horizontalCenter: parent.horizontalCenter
                y: 541 * root.s
                width: switchRow.implicitWidth + 16 * root.s
                height: 20 * root.s
                visible: root.users.length > 0

                Row {
                    id: switchRow
                    anchors.centerIn: parent
                    spacing: 9 * root.s

                    Icon {
                        anchors.verticalCenter: parent.verticalCenter
                        name: "users"
                        size: 15 * root.s
                        color: switchArea.containsMouse ? Theme.text : Theme.subtext
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.tr.switchUser
                        color: switchArea.containsMouse ? Theme.text : Theme.subtext
                        font.family: Theme.fontMono
                        font.pixelSize: 12 * root.s
                    }
                }

                MouseArea {
                    id: switchArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.showCard("users")
                }
            }

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 702 * root.s
                spacing: 32 * root.s

                PowerButton {
                    s: root.s
                    enabled: sddm.canSuspend
                    opacity: enabled ? 1 : 0.45
                    icon: "moon"
                    label: root.tr.suspend
                    onClicked: sddm.suspend()
                }
                PowerButton {
                    s: root.s
                    enabled: sddm.canReboot
                    opacity: enabled ? 1 : 0.45
                    icon: "reboot"
                    label: root.tr.reboot
                    onClicked: sddm.reboot()
                }
                PowerButton {
                    s: root.s
                    enabled: sddm.canPowerOff
                    opacity: enabled ? 1 : 0.45
                    icon: "power"
                    label: root.tr.powerOff
                    onClicked: sddm.powerOff()
                }
            }
        }
    }

    // ── Tarjetas ──
    UserCard {
        id: userCard
        s: root.s
        anchors.centerIn: parent
        visible: root.isPrimary && root.openCard === "users"
        title: root.tr.switchUser
        hint: root.tr.hint
        users: root.users
        selectedIndex: root.manualUser ? -1 : root.userIndex
        strings: root.tr
        onChosen: index => root.chooseUser(index)
        onClosed: root.closeCard()
    }

    SessionCard {
        id: sessionCard
        s: root.s
        anchors.centerIn: parent
        visible: root.isPrimary && root.openCard === "sessions"
        title: root.tr.desktop
        hint: root.tr.hint
        sessions: root.sessions
        selectedIndex: root.sessionIndex
        onChosen: index => root.chooseSession(index)
        onClosed: root.closeCard()
    }

    Component.onCompleted: {
        rebuildUsers();
        rebuildSessions();
        if (isPrimary) focusTimer.start();
    }

    // SDDM da el foco a la ventana un poco después de crearla.
    Timer {
        id: focusTimer
        interval: 150
        onTriggered: root.focusForm()
    }
}
