pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell.Networking
import "../components"
import "../core"

// Panel de Wi-Fi. Dos páginas en el mismo espacio:
//   1. Lista: Ethernet, red conectada, guardadas al alcance, disponibles y red oculta.
//   2. Contraseña: para una red protegida nueva, una guardada cuya clave falló, o una red oculta.
// Dibuja su propio fondo (modo "bare" en shell/ModeRegistry.qml).
Item {
    id: root

    readonly property int maxListHeight: 540

    // Red a la que se le pide contraseña (null = lista). `hiddenMode` pide además el SSID.
    property var pendingNetwork: null
    property bool hiddenMode: false
    property bool pendingWasKnown: false
    property string errorText: ""
    // true desde que se envía la contraseña hasta que conecta o falla.
    property bool submitting: false
    // Última red guardada a la que se intentó conectar desde la lista: si falla por la
    // contraseña, se abre la página de contraseña con el error.
    property var lastAttempt: null

    readonly property bool askingPassword: pendingNetwork !== null || hiddenMode
    readonly property bool busy: hiddenMode ? NetworkService.hiddenBusy : submitting

    implicitWidth: 400
    implicitHeight: page.implicitHeight + 32

    // Escanea solo mientras el panel está abierto, para no gastar batería de fondo.
    Component.onCompleted: NetworkService.setScanning(NetworkService.wifiEnabled)
    Component.onDestruction: NetworkService.setScanning(false)

    Connections {
        target: NetworkService

        function onWifiEnabledChanged(): void {
            NetworkService.setScanning(NetworkService.wifiEnabled)
            if (!NetworkService.wifiEnabled) root.closePasswordPage()
        }

        function onWifiDeviceChanged(): void {
            NetworkService.setScanning(NetworkService.wifiEnabled)
        }

        function onHiddenConnected(): void {
            if (root.hiddenMode) root.closePasswordPage()
        }

        function onHiddenErrorChanged(): void {
            if (root.hiddenMode) root.errorText = NetworkService.hiddenError
        }
    }

    // Resultado de la conexión con contraseña.
    Connections {
        target: root.pendingNetwork
        ignoreUnknownSignals: true

        function onConnectedChanged(): void {
            if (root.pendingNetwork && root.pendingNetwork.connected) root.closePasswordPage()
        }

        function onConnectionFailed(reason): void {
            if (!root.submitting) return
            root.submitting = false
            root.errorText = root.failureText(reason)
            // Una red nueva con la clave mal queda guardada en NetworkManager: se borra para
            // que el siguiente intento vuelva a pedir la contraseña.
            if (!root.pendingWasKnown && root.pendingNetwork && root.pendingNetwork.known)
                root.pendingNetwork.forget()
        }
    }

    // Una red guardada que falla por la contraseña pasa a la página de contraseña.
    Connections {
        target: root.lastAttempt
        ignoreUnknownSignals: true

        function onConnectionFailed(reason): void {
            const network = root.lastAttempt
            root.lastAttempt = null
            if (reason === ConnectionFailReason.NoSecrets || reason === ConnectionFailReason.WifiAuthTimeout) {
                root.openPasswordPage(network)
                root.errorText = I18n.t("network.wrongPassword")
            }
        }
    }

    function failureText(reason): string {
        if (reason === ConnectionFailReason.NoSecrets || reason === ConnectionFailReason.WifiClientFailed
                || reason === ConnectionFailReason.WifiAuthTimeout)
            return I18n.t("network.wrongPassword")
        return I18n.t("network.connectFailed")
    }

    function openPasswordPage(network): void {
        pendingWasKnown = network.known
        errorText = ""
        submitting = false
        pendingNetwork = network
    }

    function openHiddenPage(): void {
        errorText = ""
        hiddenMode = true
    }

    // Volver a la lista descarga la página, y con ella la contraseña escrita.
    function closePasswordPage(): void {
        pendingNetwork = null
        hiddenMode = false
        submitting = false
        errorText = ""
    }

    // Clic en una red: guardada o abierta conecta directo; protegida y nueva pide contraseña.
    function activate(network): void {
        if (network.connected || NetworkService.isConnecting(network)) return
        if (network.known || !NetworkService.isSecured(network)) {
            lastAttempt = network.known ? network : null
            NetworkService.connect(network)
        } else {
            openPasswordPage(network)
        }
    }

    function submit(ssid: string, password: string): void {
        if (busy) return
        if (hiddenMode) {
            if (ssid.length === 0) return
            errorText = ""
            NetworkService.connectHidden(ssid, password)
            return
        }
        if (!pendingNetwork || password.length === 0) return
        errorText = ""
        submitting = true
        NetworkService.connect(pendingNetwork, password)
    }

    function networkDetails(network, withRate: bool): string {
        const parts = []
        const band = NetworkService.bandFor(network)
        if (band !== "") parts.push(band)
        const security = NetworkService.securityLabel(network)
        if (security !== "") parts.push(security)
        const rate = NetworkService.rateFor(network)
        if (withRate && rate > 0) parts.push(rate + " Mb/s")
        return parts.join(" · ")
    }

    Rectangle {
        anchors.fill: parent
        radius: 24
        color: Theme.base
        border.color: Theme.border
        border.width: 2
    }

    Loader {
        id: page
        x: 16
        y: 16
        width: parent.width - 32
        sourceComponent: root.askingPassword ? passwordPage : listPage
    }

    MoreMenu { id: moreMenu }

    Component {
        id: listPage

        ColumnLayout {
            spacing: 8

            // Encabezado: título, volver a escanear e interruptor.
            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: 44
                spacing: 0

                Text {
                    Layout.fillWidth: true
                    Layout.leftMargin: 4
                    text: I18n.t("network.title")
                    color: Theme.text
                    font.family: Theme.fontMono
                    font.pixelSize: 16
                    font.bold: true
                }

                IconButton {
                    visible: NetworkService.wifiEnabled
                    enabled: !!NetworkService.wifiDevice
                    icon: "shared/panel_refresh.svg"
                    onClicked: {
                        NetworkService.rescan()
                        NetworkService.refreshDetails()
                    }
                }

                Item {
                    Layout.preferredWidth: 56
                    Layout.preferredHeight: 44

                    ToggleSwitch {
                        anchors.centerIn: parent
                        checked: NetworkService.wifiEnabled
                        onToggled: NetworkService.toggleWifi()
                    }
                }
            }

            // Ethernet en una franja compacta (solo si hay puerto).
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 44
                visible: !!NetworkService.wiredDevice
                radius: 14
                color: Theme.surface

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    spacing: 10

                    Image { source: Qt.resolvedUrl("../assets/icons/network/panel_ethernet.svg") }

                    Text {
                        Layout.fillWidth: true
                        text: I18n.t("network.ethernet")
                        color: Theme.text
                        font.family: Theme.fontMono
                        font.pixelSize: 13
                        font.weight: Font.Medium
                    }

                    Rectangle {
                        Layout.preferredWidth: 8
                        Layout.preferredHeight: 8
                        radius: 4
                        color: NetworkService.wiredConnected ? Theme.success : Theme.divider
                    }

                    Text {
                        color: Theme.subtext
                        font.family: Theme.fontMono
                        font.pixelSize: 11
                        text: {
                            if (NetworkService.wiredConnected)
                                return I18n.t("network.connected")
                                    + (NetworkService.wiredSpeed > 0 ? " · " + NetworkService.wiredSpeed + " Mb/s" : "")
                            if (!NetworkService.wiredHasLink) return I18n.t("network.cableUnplugged")
                            return I18n.t("network.disconnected")
                        }
                    }
                }
            }

            // Estado vacío: Wi-Fi apagado, sin adaptador o aún buscando.
            Text {
                Layout.fillWidth: true
                Layout.topMargin: 12
                Layout.bottomMargin: 12
                horizontalAlignment: Text.AlignHCenter
                color: Theme.subtext
                font.family: Theme.fontMono
                font.pixelSize: 13
                visible: !NetworkService.wifiEnabled || !NetworkService.wifiDevice
                    || NetworkService.networks.length === 0
                text: {
                    if (!NetworkService.wifiEnabled) return I18n.t("network.wifiOff")
                    if (!NetworkService.wifiDevice) return I18n.t("network.noAdapter")
                    return I18n.t("network.searching")
                }
            }

            Flickable {
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(sections.implicitHeight, root.maxListHeight)
                visible: NetworkService.wifiEnabled && !!NetworkService.wifiDevice
                contentHeight: sections.implicitHeight
                boundsBehavior: Flickable.StopAtBounds
                clip: true

                ColumnLayout {
                    id: sections
                    width: parent.width
                    spacing: 8

                    ConnectedCard {
                        Layout.fillWidth: true
                        visible: !!NetworkService.active
                        icon: "network/panel_wifi_active.svg"
                        title: NetworkService.active ? NetworkService.active.name : ""
                        statusText: I18n.t("network.connected")
                        details: NetworkService.active ? root.networkDetails(NetworkService.active, true) : ""
                        disconnectText: I18n.t("network.disconnect")
                        onDisconnectClicked: NetworkService.disconnect()
                        onMoreClicked: anchor => {
                            const network = NetworkService.active
                            moreMenu.open(anchor, [{
                                text: I18n.t("network.forget"), danger: true,
                                action: () => NetworkService.forget(network)
                            }])
                        }

                        SignalBars {
                            strength: NetworkService.signal
                            onColor: Theme.primary
                        }
                    }

                    SectionHeader {
                        Layout.fillWidth: true
                        visible: NetworkService.savedNetworks.length > 0
                        title: I18n.t("network.saved")
                        count: NetworkService.savedNetworks.length
                    }

                    Repeater {
                        model: NetworkService.savedNetworks

                        ListRow {
                            id: savedRow
                            required property var modelData
                            readonly property bool connecting: NetworkService.isConnecting(modelData)

                            Layout.fillWidth: true
                            icon: "network/panel_wifi.svg"
                            title: modelData.name
                            subtitle: connecting ? I18n.t("network.connecting") : root.networkDetails(modelData, false)

                            PillAction {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: savedRow.hovered || savedRow.connecting
                                text: I18n.t("network.connect")
                                busy: savedRow.connecting
                                onClicked: root.activate(savedRow.modelData)
                            }

                            IconButton {
                                id: savedMore
                                anchors.verticalCenter: parent.verticalCenter
                                visible: savedRow.hovered && !savedRow.connecting
                        icon: "shared/panel_more.svg"
                                onClicked: {
                                    const network = savedRow.modelData
                                    moreMenu.open(savedMore, [{
                                        text: I18n.t("network.forget"), danger: true,
                                        action: () => NetworkService.forget(network)
                                    }])
                                }
                            }
                        }
                    }

                    SectionHeader {
                        Layout.fillWidth: true
                        visible: NetworkService.availableNetworks.length > 0 || NetworkService.scanning
                        title: I18n.t("network.available")
                        count: NetworkService.availableNetworks.length
                        busy: NetworkService.scanning
                        busyText: I18n.t("network.scanning")
                    }

                    Repeater {
                        model: NetworkService.availableNetworks

                        ListRow {
                            id: availableRow
                            required property var modelData
                            readonly property bool connecting: NetworkService.isConnecting(modelData)
                            readonly property bool secured: NetworkService.isSecured(modelData)

                            Layout.fillWidth: true
                            clickable: !connecting
                            icon: "network/panel_wifi.svg"
                            title: modelData.name
                            subtitle: secured ? root.networkDetails(modelData, false)
                                : [NetworkService.bandFor(modelData), I18n.t("network.open")].filter(t => t !== "").join(" · ")
                            subtitleColor: secured ? Theme.subtext : Theme.warning
                            onClicked: root.activate(modelData)

                            Row {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: availableRow.connecting
                                spacing: 6

                                Spinner { anchors.verticalCenter: parent.verticalCenter }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: I18n.t("network.connecting")
                                    color: Theme.subtext
                                    font.family: Theme.fontMono
                                    font.pixelSize: 11
                                }
                            }

                            Image {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: availableRow.secured && !availableRow.connecting
                                source: Qt.resolvedUrl("../assets/icons/network/panel_lock.svg")
                            }

                            SignalBars {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: !availableRow.connecting
                                strength: availableRow.modelData.signalStrength
                            }
                        }
                    }

                    // Red oculta: botón con borde discontinuo.
                    Item {
                        id: hiddenButton
                        Layout.fillWidth: true
                        Layout.preferredHeight: 48

                        Rectangle {
                            anchors.fill: parent
                            radius: 14
                            color: hiddenMouse.containsMouse ? Theme.surface : "transparent"
                        }

                        Shape {
                            anchors.fill: parent
                            preferredRendererType: Shape.CurveRenderer

                            ShapePath {
                                strokeColor: Theme.divider
                                strokeWidth: 1
                                strokeStyle: ShapePath.DashLine
                                dashPattern: [4, 3]
                                fillColor: "transparent"

                                PathRectangle {
                                    x: 0.5
                                    y: 0.5
                                    width: hiddenButton.width - 1
                                    height: hiddenButton.height - 1
                                    radius: 14
                                }
                            }
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            spacing: 10

                            Image { source: Qt.resolvedUrl("../assets/icons/network/panel_plus.svg") }

                            Text {
                                Layout.fillWidth: true
                                text: I18n.t("network.hiddenNetwork")
                                color: Theme.subtext
                                font.family: Theme.fontMono
                                font.pixelSize: 12
                                font.weight: Font.Medium
                            }
                        }

                        MouseArea {
                            id: hiddenMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.openHiddenPage()
                        }
                    }
                }
            }
        }
    }

    Component {
        id: passwordPage

        ColumnLayout {
            id: form
            spacing: 8

            Connections {
                target: passwordField.input
                function onTextEdited(): void {
                    if (!root.hiddenMode) root.errorText = ""
                }
            }

            function submit(): void {
                root.submit(ssidField.input.text.trim(), passwordField.input.text)
            }

            Component.onCompleted: {
                if (root.hiddenMode) ssidField.input.forceActiveFocus()
                else passwordField.input.forceActiveFocus()
            }

            Keys.onEscapePressed: root.closePasswordPage()

            RowLayout {
                Layout.fillWidth: true
                spacing: 12

                IconButton {
                    round: true
                    baseColor: Theme.surfaceHigh
                    hoverColor: Theme.border
                    icon: "network/panel_back.svg"
                    onClicked: root.closePasswordPage()
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1

                    Text {
                        text: I18n.t("network.connectTo")
                        color: Theme.subtext
                        font.family: Theme.fontMono
                        font.pixelSize: 11
                    }

                    Text {
                        Layout.fillWidth: true
                        text: root.hiddenMode ? I18n.t("network.hiddenTitle")
                            : root.pendingNetwork ? root.pendingNetwork.name : ""
                        elide: Text.ElideRight
                        color: Theme.text
                        font.family: Theme.fontMono
                        font.pixelSize: 16
                        font.bold: true
                    }

                    Row {
                        visible: !root.hiddenMode && !!root.pendingNetwork
                        spacing: 6

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.pendingNetwork
                                ? [NetworkService.securityLabel(root.pendingNetwork), NetworkService.bandFor(root.pendingNetwork)]
                                    .filter(t => t !== "").join(" · ") + " ·"
                                : ""
                            color: Theme.subtext
                            font.family: Theme.fontMono
                            font.pixelSize: 11
                        }

                        SignalBars {
                            anchors.verticalCenter: parent.verticalCenter
                            size: 14
                            strength: root.pendingNetwork ? root.pendingNetwork.signalStrength : 0
                        }
                    }
                }
            }

            Item { Layout.preferredHeight: 4 }

            PanelField {
                id: ssidField
                visible: root.hiddenMode
                icon: "network/panel_wifi.svg"
                placeholder: I18n.t("network.ssid")
                onAccepted: passwordField.input.forceActiveFocus()
                onEscaped: root.closePasswordPage()
            }

            PanelField {
                id: passwordField
                icon: "network/panel_lock_field.svg"
                placeholder: I18n.t("network.password")
                secret: true
                error: root.errorText !== ""
                onAccepted: form.submit()
                onEscaped: root.closePasswordPage()
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 4
                Layout.rightMargin: 4
                visible: root.errorText !== ""
                spacing: 8

                Image {
                    Layout.alignment: Qt.AlignTop
                    source: Qt.resolvedUrl("../assets/icons/network/panel_alert.svg")
                }

                Text {
                    Layout.fillWidth: true
                    text: root.errorText
                    color: Theme.danger
                    wrapMode: Text.Wrap
                    font.family: Theme.fontMono
                    font.pixelSize: 12
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: 8
                spacing: 8

                Item { Layout.fillWidth: true }

                PillAction {
                    text: I18n.t("network.cancel")
                    onClicked: root.closePasswordPage()
                }

                PillAction {
                    primary: true
                    busy: root.busy
                    text: I18n.t("network.connect")
                    onClicked: form.submit()
                }
            }

            Text {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                text: I18n.t("network.enterHint")
                color: Theme.subtext
                font.family: Theme.fontMono
                font.pixelSize: 11
            }
        }
    }
}
