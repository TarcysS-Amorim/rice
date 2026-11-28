pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Networking
import qs
import qs.services
import qs.components

/**
 * O que sobra do shell em modo gamer: um botão de 28px na quina superior
 * direita do monitor principal, e o menu que ele abre.
 *
 * Regras que valem aqui e em lugar nenhum mais do shell:
 *
 *  - **WlrLayer.Top, não Overlay.** Top é coberto por janela em tela cheia, e
 *    é isso que se quer: o botão existe fora do jogo e some dentro dele, sem
 *    bloquear direct scanout nem tearing. Em Overlay ele ficaria por cima do
 *    jogo e custaria exatamente o que o modo gamer veio economizar.
 *  - **Cor sólida, sem animação, blur, sombra ou transparência.** Nada aqui
 *    pode custar um frame.
 *  - A janela tem o tamanho do botão quando fechada — não existe superfície
 *    de tela cheia nem máscara pra manter.
 */
PanelWindow {
    id: win

    property bool menuOpen: false

    screen: Quickshell.screens.find(s => s.name === GlobalSettings.mainMonitor) ?? Quickshell.screens[0]

    anchors {
        top: true
        right: true
    }

    implicitWidth: menuOpen ? Theme.sizes.gamerMenuWidth : Theme.sizes.gamerButtonSize
    implicitHeight: menuOpen ? Theme.sizes.gamerMenuHeight : Theme.sizes.gamerButtonSize

    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    WlrLayershell.namespace: "quickshell:gamer"
    WlrLayershell.layer: WlrLayer.Top
    // Só pega o teclado com o menu aberto: fechado ele não pode tirar o foco
    // do jogo.
    WlrLayershell.keyboardFocus: menuOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    // O scanner de Wi-Fi roda só enquanto o menu está aberto. É o maior custo
    // do menu e não faz sentido nenhum com ele fechado.
    onMenuOpenChanged: {
        if (NetworkService.wifiInterface)
            NetworkService.wifiInterface.scannerEnabled = win.menuOpen;
    }

    Component.onDestruction: {
        if (NetworkService.wifiInterface)
            NetworkService.wifiInterface.scannerEnabled = false;
    }

    Keys.onEscapePressed: win.menuOpen = false

    // ------------------------------------------------------------- botão
    Rectangle {
        id: button

        anchors.top: parent.top
        anchors.right: parent.right
        width: Theme.sizes.gamerButtonSize
        height: Theme.sizes.gamerButtonSize

        color: win.menuOpen ? Theme.colors.primary : Theme.colors.bgElevated

        MaterialSymbol {
            anchors.centerIn: parent
            iconName: "sports_esports"
            iconSize: 18
            color: Theme.colors.textBright
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: win.menuOpen = !win.menuOpen
        }
    }

    // -------------------------------------------------------------- menu
    Rectangle {
        id: menu

        anchors.top: button.bottom
        anchors.right: parent.right
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        visible: win.menuOpen
        color: Theme.colors.bgElevated

        component SectionHeader: Item {
            property string label: ""
            property bool toggled: false
            property string toggleLabel: ""
            signal toggleClicked

            width: parent ? parent.width : 0
            height: 34

            StyledText {
                anchors.left: parent.left
                anchors.leftMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                text: parent.label
                font.family: Theme.fontFamilies.main
                font.pixelSize: Theme.fontPixelSizes.small
                font.weight: Font.DemiBold
                color: Theme.colors.textBright
            }

            Rectangle {
                id: toggle

                anchors.right: parent.right
                anchors.rightMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                width: 54
                height: 22
                color: parent.toggled ? Theme.colors.primary : Theme.colors.bgSurface

                StyledText {
                    anchors.centerIn: parent
                    text: toggle.parent.toggleLabel
                    font.family: Theme.fontFamilies.main
                    font.pixelSize: Theme.fontPixelSizes.smaller
                    color: Theme.colors.textBright
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: toggle.parent.toggleClicked()
                }
            }
        }

        component RowItem: Rectangle {
            property string label: ""
            property string detail: ""
            property bool highlighted: false
            signal activated

            width: ListView.view ? ListView.view.width : 0
            height: 30
            color: highlighted ? Theme.colors.bgOverlay : Theme.colors.bgElevated

            StyledText {
                anchors.left: parent.left
                anchors.leftMargin: 14
                anchors.right: detailText.left
                anchors.verticalCenter: parent.verticalCenter
                horizontalAlignment: Text.AlignLeft
                text: parent.label
                elide: Text.ElideRight
                font.family: Theme.fontFamilies.main
                font.pixelSize: Theme.fontPixelSizes.small
                color: Theme.colors.textBright
            }

            StyledText {
                id: detailText

                anchors.right: parent.right
                anchors.rightMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                text: parent.detail
                font.family: Theme.fontFamilies.main
                font.pixelSize: Theme.fontPixelSizes.smaller
                color: Theme.colors.textSecondary
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: parent.activated()
            }
        }

        Column {
            anchors.fill: parent

            SectionHeader {
                label: "Wi-Fi"
                toggled: NetworkService.wifiOn
                toggleLabel: NetworkService.wifiOn ? "ligado" : "desligado"
                onToggleClicked: NetworkService.toggleWifi()
            }

            ListView {
                width: parent.width
                height: 150
                clip: true
                model: NetworkService.wifiOn ? NetworkService.wifiNetworks : []

                delegate: RowItem {
                    required property var modelData

                    label: modelData.name
                    detail: modelData.connected ? "conectado" : `${Math.round(modelData.signalStrength * 100)}%`
                    highlighted: modelData.connected
                    onActivated: modelData.connected ? modelData.disconnect() : modelData.connect()
                }
            }

            SectionHeader {
                label: "Bluetooth"
                toggled: BluetoothService.bluetoothEnabled
                toggleLabel: BluetoothService.bluetoothEnabled ? "ligado" : "desligado"
                onToggleClicked: BluetoothService.toggleBluetooth()
            }

            ListView {
                width: parent.width
                height: 120
                clip: true
                // Só os pareados: parear exige PIN, e isso não é coisa de se
                // fazer por cima de um jogo.
                model: BluetoothService.bluetoothEnabled ? BluetoothService.devices.filter(d => d.paired) : []

                delegate: RowItem {
                    required property var modelData

                    label: modelData.name
                    detail: modelData.connected ? "conectado" : ""
                    highlighted: modelData.connected
                    onActivated: modelData.connected ? modelData.disconnect() : modelData.connect()
                }
            }

            Item {
                width: parent.width
                height: 10
            }

            Rectangle {
                width: parent.width - 20
                x: 10
                height: 34
                color: Theme.colors.primary

                StyledText {
                    anchors.centerIn: parent
                    text: "Desativar modo gamer"
                    font.family: Theme.fontFamilies.main
                    font.pixelSize: Theme.fontPixelSizes.small
                    font.weight: Font.DemiBold
                    color: Theme.colors.textBright
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    // Pelo script, não pelo IPC: sair do modo é também
                    // restaurar o Hyprland e religar os daemons externos.
                    onClicked: {
                        win.menuOpen = false;
                        Quickshell.execDetached(["gamer-mode", "off"]);
                    }
                }
            }
        }
    }
}
