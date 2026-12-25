pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell.Networking
import "../components"
import "../core"

// Panel de Wi-Fi. Tres páginas en el mismo espacio:
//   1. Lista: Ethernet, red conectada, guardadas al alcance, disponibles y red oculta.
//   2. Contraseña: para una red protegida nueva, una guardada cuya clave falló, o una red oculta.
//   3. Escáner QR: cámara en vivo que lee el QR de una red y se conecta sola.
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

    // Escáner de QR (reemplaza a las otras páginas mientras está abierto).
    property bool scannerOpen: false
    // "scanning" | "detected" (conectando) | "invalid" (código que no es Wi-Fi, ~2 s).
    property string qrState: "scanning"
    property string qrSsid: ""
    // Red de la lista a la que se conecta desde el QR; el resultado llega por Connections.
    property var qrNetwork: null
    property bool qrNetworkWasKnown: false
    // true mientras nmcli conecta por SSID una red del QR que no está en la lista.
    property bool qrBySsid: false
    // Error de la última conexión desde un QR que no tiene página propia: se ve en la lista.
    property string listError: ""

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
            if (!NetworkService.wifiEnabled) {
                root.closePasswordPage()
                root.closeScanner()
            }
        }

        function onWifiDeviceChanged(): void {
            NetworkService.setScanning(NetworkService.wifiEnabled)
        }

        function onHiddenConnected(): void {
            if (root.hiddenMode) root.closePasswordPage()
            else if (root.qrBySsid) root.closeScanner()
        }

        function onHiddenErrorChanged(): void {
            if (root.hiddenMode) root.errorText = NetworkService.hiddenError
            else if (root.qrBySsid && NetworkService.hiddenError !== "") root.finishQr(NetworkService.hiddenError)
        }
    }

    // Resultado de la conexión a una red de la lista leída del QR.
    Connections {
        target: root.qrNetwork
        ignoreUnknownSignals: true

        function onConnectedChanged(): void {
            if (root.qrNetwork && root.qrNetwork.connected) root.closeScanner()
        }

        function onConnectionFailed(reason): void {
            const network = root.qrNetwork
            const wasKnown = root.qrNetworkWasKnown
            if (!network) return
            root.closeScanner()
            // Igual que con la contraseña escrita: una red nueva que falla no queda guardada.
            if (!wasKnown && network.known) network.forget()
            if (NetworkService.isSecured(network)) {
                // Reutiliza la página de contraseña con su error para reintentar a mano.
                root.openPasswordPage(network)
                root.pendingWasKnown = wasKnown
                root.errorText = root.failureText(reason)
            } else {
                root.listError = root.failureText(reason)
            }
        }
    }

    // Un código no válido se muestra un momento y se vuelve a escanear.
    Timer {
        id: invalidTimer
        interval: 2000
        onTriggered: if (root.qrState === "invalid") root.qrState = "scanning"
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

    function openScanner(): void {
        closePasswordPage()
        listError = ""
        qrState = "scanning"
        qrSsid = ""
        qrNetwork = null
        qrBySsid = false
        scannerOpen = true
    }

    // Cerrar descarga la página y con ella la cámara. Una conexión ya pedida sigue en
    // NetworkManager, pero su resultado deja de llevar a otra página.
    function closeScanner(): void {
        invalidTimer.stop()
        scannerOpen = false
        qrState = "scanning"
        qrSsid = ""
        qrNetwork = null
        qrBySsid = false
    }

    function finishQr(error: string): void {
        closeScanner()
        listError = error
    }

    function showInvalidQr(): void {
        if (qrState !== "scanning") return
        qrState = "invalid"
        invalidTimer.restart()
    }

    // QR leído: si la red está en la lista se usa Quickshell; si no (oculta o fuera del
    // escaneo) se conecta por SSID con nmcli. La contraseña nunca se muestra ni se registra.
    function connectFromQr(info): void {
        if (qrState === "detected") return
        invalidTimer.stop()
        qrState = "detected"
        qrSsid = info.ssid
        const password = info.security === "nopass" ? "" : info.password
        const network = NetworkService.networks.find(n => n.name === info.ssid) ?? null
        if (network) {
            if (network.connected) {
                closeScanner()
                return
            }
            qrNetworkWasKnown = network.known
            qrNetwork = network
            NetworkService.connect(network, password)
            return
        }
        qrBySsid = true
        if (!NetworkService.connectBySsid(info.ssid, password, info.hidden))
            finishQr(I18n.t("network.connectFailed"))
    }

    // Clic en una red: guardada o abierta conecta directo; protegida y nueva pide contraseña.
    function activate(network): void {
        listError = ""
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
        sourceComponent: root.scannerOpen ? scannerPage : root.askingPassword ? passwordPage : listPage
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

                QrButton {
                    visible: NetworkService.wifiEnabled
                    enabled: !!NetworkService.wifiDevice
                    open: root.scannerOpen
                    onClicked: root.openScanner()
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

            // Error de la última conexión desde un QR.
            ErrorLine {
                Layout.fillWidth: true
                Layout.leftMargin: 4
                Layout.rightMargin: 4
                visible: root.listError !== ""
                text: root.listError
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

    Component {
        id: scannerPage

        ColumnLayout {
            id: scannerForm
            spacing: 12

            // Error del escáner: sin QtMultimedia el componente no carga; si carga, el suyo.
            readonly property string cameraError: scannerLoader.status === Loader.Error
                ? I18n.t("network.qrUnavailable")
                : scannerLoader.item ? scannerLoader.item.errorText : ""
            readonly property string view: cameraError !== "" ? "error" : root.qrState
            readonly property color accent: view === "detected" ? Theme.success
                : view === "invalid" || view === "error" ? Theme.danger : Theme.primary

            Component.onCompleted: forceActiveFocus()

            // Esc cierra solo el escáner, no el panel.
            Keys.onEscapePressed: event => {
                event.accepted = true
                root.closeScanner()
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: 44
                spacing: 0

                Text {
                    Layout.fillWidth: true
                    Layout.leftMargin: 4
                    text: I18n.t("network.qrTitle")
                    elide: Text.ElideRight
                    color: Theme.text
                    font.family: Theme.fontMono
                    font.pixelSize: 16
                    font.bold: true
                }

                CloseButton { onClicked: root.closeScanner() }
            }

            // Recuadro de la cámara con las esquinas de encuadre y la línea de escaneo.
            Item {
                id: viewport
                Layout.fillWidth: true
                Layout.preferredHeight: 352

                readonly property real targetSize: Math.min(width, height) - 96
                readonly property real targetX: (width - targetSize) / 2
                readonly property real targetY: (height - targetSize) / 2

                Rectangle {
                    anchors.fill: parent
                    radius: 20
                    color: Theme.surface
                }

                // QrScanner importa QtMultimedia: se carga por URL para que, si falta,
                // solo falle el escáner y no todo el panel.
                Loader {
                    id: scannerLoader
                    anchors.fill: parent
                    source: Qt.resolvedUrl("QrScanner.qml")
                }

                Binding {
                    target: scannerLoader.item
                    property: "paused"
                    value: root.qrState !== "scanning"
                    when: scannerLoader.status === Loader.Ready
                }

                Connections {
                    target: scannerLoader.item
                    ignoreUnknownSignals: true

                    function onDetected(info): void {
                        root.connectFromQr(info)
                    }

                    function onInvalid(): void {
                        root.showInvalidQr()
                    }
                }

                // Redondea las esquinas del vídeo tapándolas con el fondo del panel.
                Shape {
                    anchors.fill: parent
                    preferredRendererType: Shape.CurveRenderer

                    ShapePath {
                        strokeColor: "transparent"
                        fillColor: Theme.base
                        fillRule: ShapePath.OddEvenFill

                        PathRectangle { x: 0; y: 0; width: viewport.width; height: viewport.height }
                        PathRectangle { x: 0; y: 0; width: viewport.width; height: viewport.height; radius: 20 }
                    }
                }

                Repeater {
                    model: 4

                    CornerBracket {
                        required property int index
                        visible: scannerForm.view !== "error"
                        color: scannerForm.accent
                        rotation: index * 90
                        x: index === 0 || index === 3 ? viewport.targetX : viewport.targetX + viewport.targetSize - width
                        y: index < 2 ? viewport.targetY : viewport.targetY + viewport.targetSize - height
                    }
                }

                // Línea de escaneo: sube y baja dentro del encuadre mientras busca.
                Rectangle {
                    id: scanLine
                    visible: scannerForm.view === "scanning"
                    x: viewport.targetX + 12
                    width: viewport.targetSize - 24
                    height: 2
                    radius: 1
                    color: Theme.danger

                    SequentialAnimation on y {
                        running: scanLine.visible
                        loops: Animation.Infinite

                        NumberAnimation {
                            from: viewport.targetY + 12
                            to: viewport.targetY + viewport.targetSize - 14
                            duration: 1600
                            easing.type: Easing.InOutSine
                        }

                        NumberAnimation {
                            from: viewport.targetY + viewport.targetSize - 14
                            to: viewport.targetY + 12
                            duration: 1600
                            easing.type: Easing.InOutSine
                        }
                    }
                }

                Image {
                    anchors.centerIn: parent
                    visible: scannerForm.view === "error"
                    source: Qt.resolvedUrl("../assets/icons/network/panel_alert.svg")
                }
            }

            // Estado bajo la cámara: instrucción, red detectada, código no válido o error.
            ColumnLayout {
                Layout.fillWidth: true
                Layout.bottomMargin: 4
                spacing: 4

                Text {
                    Layout.fillWidth: true
                    Layout.leftMargin: 8
                    Layout.rightMargin: 8
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    color: scannerForm.view === "invalid" || scannerForm.view === "error" ? Theme.danger : Theme.text
                    font.family: Theme.fontMono
                    font.pixelSize: 13
                    font.weight: Font.Medium
                    text: {
                        switch (scannerForm.view) {
                        case "error": return scannerForm.cameraError
                        case "invalid": return I18n.t("network.qrInvalid")
                        case "detected": return I18n.t("network.qrDetected").replace("%1", () => root.qrSsid)
                        default: return I18n.t("network.qrHint")
                        }
                    }
                }

                Row {
                    Layout.alignment: Qt.AlignHCenter
                    spacing: 6

                    Spinner {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: scannerForm.view === "detected"
                    }

                    Text {
                        color: Theme.subtext
                        font.family: Theme.fontMono
                        font.pixelSize: 11
                        text: {
                            switch (scannerForm.view) {
                            case "invalid": return I18n.t("network.qrTryAnother")
                            case "detected": return I18n.t("network.connecting")
                            default: return I18n.t("network.qrEscHint")
                            }
                        }
                    }
                }
            }
        }
    }

    // Línea de error con icono, en rojo.
    component ErrorLine: RowLayout {
        property alias text: errorLabel.text
        spacing: 8

        Image {
            Layout.alignment: Qt.AlignTop
            source: Qt.resolvedUrl("../assets/icons/network/panel_alert.svg")
        }

        Text {
            id: errorLabel
            Layout.fillWidth: true
            color: Theme.danger
            wrapMode: Text.Wrap
            font.family: Theme.fontMono
            font.pixelSize: 12
        }
    }

    // Botón ✕ de 44 px para cerrar el escáner.
    component CloseButton: Rectangle {
        id: closeButton
        signal clicked()

        implicitWidth: 44
        implicitHeight: 44
        radius: 14
        color: closeMouse.containsMouse ? Theme.surfaceHigh : "transparent"

        Behavior on color { ColorAnimation { duration: 100 } }

        Shape {
            anchors.centerIn: parent
            width: 20
            height: 20
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                strokeColor: Theme.text
                strokeWidth: 2
                capStyle: ShapePath.RoundCap
                fillColor: "transparent"

                PathMove { x: 5; y: 5 }
                PathLine { x: 15; y: 15 }
                PathMove { x: 15; y: 5 }
                PathLine { x: 5; y: 15 }
            }
        }

        MouseArea {
            id: closeMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: closeButton.clicked()
        }
    }

    // Esquina de encuadre (arriba a la izquierda); el resto se obtiene girando.
    component CornerBracket: Shape {
        id: bracket
        property color color: Theme.primary

        width: 32
        height: 32
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeColor: bracket.color
            strokeWidth: 4
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            fillColor: "transparent"

            PathMove { x: 2; y: 30 }
            PathLine { x: 2; y: 12 }
            PathArc { x: 12; y: 2; radiusX: 10; radiusY: 10 }
            PathLine { x: 30; y: 2 }
        }
    }
}
