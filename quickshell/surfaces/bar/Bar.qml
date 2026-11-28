pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs
import qs.services
import qs.components
import qs.surfaces.bar.modules
import "../../lib/ColorUtils.js" as ColorUtils

Scope {
    PanelWindow {
        screen: Quickshell.screens.find(s => s.name === GlobalSettings.mainMonitor) ?? Quickshell.screens[0]

        anchors {
            top: true
            left: true
            right: true
        }

        implicitHeight: Theme.sizes.barHeight
        exclusionMode: ExclusionMode.Normal
        exclusiveZone: Theme.sizes.barHeight

        WlrLayershell.namespace: "quickshell:bar"
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        HyprlandWindow.visibleMask: Region {}

        mask: Region {}
        color: "transparent"
        visible: GlobalStates.showBar && !GlobalSettings.hideTopBar
    }

    PanelWindow {
        id: rootSurface
        screen: Quickshell.screens.find(s => s.name === GlobalSettings.mainMonitor) ?? Quickshell.screens[0]

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        readonly property HyprlandMonitor monitor: HyprlandService.getMonitorOfScreen(screen)
        readonly property string maskTarget: GlobalStates.expandedBarModule
        readonly property Item maskItem: maskTarget === "dateTime" ? dateTimeModule : maskTarget === "background" ? background : maskTarget === "workspaces" ? workspacesModule : maskTarget === "resources" ? resourcesModule : maskTarget === "mprisPlayers" ? mprisPlayersModule : maskTarget === "weather" ? weatherModule : maskTarget === "stocks" ? stocksModule : maskTarget === "controlCenter" ? controlCenterModule : maskTarget === "battery" ? batteryModule : null
        // CORRIGIDO: o monitor ainda é null nos primeiros frames (o Quickshell
        // só casa tela com monitor do Hyprland depois), e o upstream acessa
        // .activeWorkspace direto. Num monitor só isso passa despercebido;
        // aqui dava TypeError no log a cada início.
        readonly property bool compactBar: (GlobalSettings.forceCompactBar || ((rootSurface.monitor?.activeWorkspace?.hasFullscreen ?? false) && !HyprlandService.focusedWorkspaceHasNoWindows))
        property bool revealHovered: false
        readonly property bool barRevealed: GlobalSettings.hideTopBar && !GlobalCache.loadLockScreen && (revealHovered || GlobalStates.expandedBarModule !== "")
        readonly property bool barHidden: GlobalSettings.hideTopBar && !GlobalCache.loadLockScreen && !barRevealed

        exclusionMode: ExclusionMode.Ignore
        visible: GlobalStates.showBar && background.anchors.topMargin >= -Theme.sizes.barHeight - 1
        color: "transparent"

        WlrLayershell.namespace: "quickshell:bar"
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.keyboardFocus: (GlobalStates.expandedBarModule !== "" || PolkitService.active) && rootSurface.screen.name === (Hyprland.focusedMonitor?.name ?? "") ? WlrKeyboardFocus.Exclusive : GlobalSettings.hideTopBar ? WlrKeyboardFocus.None : WlrKeyboardFocus.OnDemand

        mask: Region {
            item: rootSurface.maskItem === null ? rootSurface.maskItem : contentRow
            height: rootSurface.maskItem === null ? (rootSurface.barHidden ? 1 : Theme.sizes.barHeight) : 0
            width: rootSurface.maskItem === null ? rootSurface.width : 0
        }

        Item {
            id: revealArea

            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: rootSurface.barRevealed ? Theme.sizes.barHeight : 1
            z: 100

            HoverHandler {
                acceptedButtons: Qt.NoButton
                blocking: false

                onHoveredChanged: rootSurface.revealHovered = hovered
            }
        }

        MouseArea {
            anchors.fill: parent
            enabled: rootSurface.maskTarget !== ""
            visible: enabled
            onClicked: GlobalStates.expandedBarModule = ""
        }

        StyledRectangle {
            id: background

            readonly property real calculatedTopMargin: (rootSurface.compactBar ? 0 : contentRow.margin) + ((Theme.sizes.barHeight - Theme.sizes.barModuleBaseHeight) / 2) - gap
            property int gap: 3

            implicitHeight: Theme.sizes.barModuleBaseHeight + (gap * 2)
            height: rootSurface.compactBar ? Theme.sizes.barHeight : implicitHeight

            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.topMargin: (GlobalCache.loadLockScreen || rootSurface.barHidden) ? -Theme.sizes.barHeight - 1 : (rootSurface.compactBar ? 0 : calculatedTopMargin)
            anchors.leftMargin: contentRow.anchors.leftMargin - gap
            anchors.rightMargin: contentRow.anchors.rightMargin - gap

            baseRadius: rootSurface.compactBar ? 0 : implicitHeight - gap
            color: GlobalSettings.transparentize && !GlobalSettings.isPowerSaverEnabled ? ColorUtils.transparentize(Theme.colors.bgBase, 0.88) : Theme.colors.bgBase
            opacity: rootSurface.compactBar ? 1 : 0

            Behavior on radius {
                NumberAnimation {
                    duration: Theme.animations.duration.verySlow
                    easing.type: Theme.animations.easing.outExpo
                }
            }

            Behavior on anchors.topMargin {
                NumberAnimation {
                    duration: rootSurface.barHidden ? Theme.animations.duration.fast : Theme.animations.duration.slow
                    easing.type: Theme.animations.easing.outQuad
                }
            }

            Rectangle {
                height: 1
                width: parent.width
                anchors.top: parent.bottom
                color: Theme.colors.borderFrame
                opacity: rootSurface.compactBar && (!GlobalCache.loadLockScreen || GlobalSettings.hideTopBar) ? 1 : 0
            }
        }

        Rectangle {
            id: overlay

            color: rootSurface.maskItem === null ? "transparent" : ColorUtils.transparentize(Theme.colors.black, 0.14)
            anchors.fill: parent

            Behavior on color {
                ColorAnimation {
                    duration: Theme.animations.duration.normal
                    easing.type: Easing.Linear
                }
            }
        }

        Item {
            id: contentRow

            readonly property int gap: 10
            readonly property int margin: 4
            readonly property real normalMargin: (rootSurface.compactBar ? 0 : margin) + (Theme.sizes.barHeight - Theme.sizes.barModuleBaseHeight) / 2
            readonly property real hiddenMargin: -Theme.sizes.barHeight

            focus: true
            anchors.fill: parent
            anchors.topMargin: (GlobalCache.loadLockScreen || rootSurface.barHidden) ? hiddenMargin : normalMargin
            anchors.leftMargin: normalMargin
            anchors.rightMargin: normalMargin
            Keys.onEscapePressed: GlobalStates.expandedBarModule = ""

            Behavior on anchors.topMargin {
                NumberAnimation {
                    duration: rootSurface.barHidden ? Theme.animations.duration.fast : Theme.animations.duration.slow
                    easing.type: Theme.animations.easing.outQuad
                }
            }

            Workspaces {
                id: workspacesModule
                anchors.left: parent.left
                anchors.leftMargin: isExpanded ? contentRow.margin : 0
                compactBar: rootSurface.compactBar
            }

            Resources {
                id: resourcesModule
                x: Math.max(workspacesModule.baseWidth + contentRow.gap + (baseWidth / 2) - (implicitWidth / 2), 0)
                compactBar: rootSurface.compactBar
            }

            // ADAPTADO: não existe no upstream. Ilha de cotações, ocupando o vão
            // entre o Resources e o visualizador de mídia.
            //
            // A largura sai da geometria dos vizinhos em vez de ser fixa, então
            // ela se reajusta sozinha se mudar o número de workspaces ou se o
            // cava for desligado (o que encolhe o módulo de mídia).
            //
            // De propósito tudo aqui usa `baseWidth`, nunca `implicitWidth`: o
            // implicitWidth de um vizinho dispara quando ELE expande, e a ilha
            // seria arrastada junto no meio da animação.
            Stocks {
                id: stocksModule

                readonly property real gapLeft: workspacesModule.baseWidth + contentRow.gap + resourcesModule.baseWidth + contentRow.gap
                readonly property real gapRight: (parent.width / 2) - (dateTimeModule.baseWidth / 2) - mprisPlayersModule.baseWidth - (contentRow.gap * 2)

                baseWidth: Math.max(0, gapRight - gapLeft)
                // Num monitor estreito o vão não dá pra nada legível; some em
                // vez de virar uma tira espremida.
                visible: baseWidth >= 120
                // Centra o popup expandido sobre a ilha, igual aos outros.
                x: gapLeft + (baseWidth / 2) - (implicitWidth / 2)
                compactBar: rootSurface.compactBar
            }

            MprisPlayers {
                id: mprisPlayersModule
                x: parent.width / 2 - dateTimeModule.baseWidth / 2 - baseWidth / 2 - implicitWidth / 2 - contentRow.gap
                compactBar: rootSurface.compactBar
            }

            DateTime {
                id: dateTimeModule
                x: parent.width / 2 - implicitWidth / 2
                compactBar: rootSurface.compactBar
            }

            Weather {
                id: weatherModule
                x: parent.width / 2 + dateTimeModule.baseWidth / 2 + baseWidth / 2 - implicitWidth / 2 + contentRow.gap
                compactBar: rootSurface.compactBar
            }

            ControlCenter {
                id: controlCenterModule
                // ADAPTADO: sem bateria (desktop) o módulo não existe, então o
                // espaço dele e o respiro também não entram na conta.
                readonly property real rightAnchor: parent.width - (batteryModule.visible ? batteryModule.baseWidth + contentRow.gap : 0) - powerProfileModule.baseWidth - contentRow.gap
                // ADAPTADO: o x centra o painel expandido (520px) no pill, mas
                // aqui o pill fica colado na direita (sem bateria à direita
                // dele), então a metade direita do painel saía da tela. O
                // Math.min prende a borda direita no mesmo recuo que os outros
                // módulos expandidos usam; enquanto cabe, segue centrado.
                x: Math.min(rightAnchor - (baseWidth / 2) - (implicitWidth / 2), parent.width - implicitWidth - contentRow.margin)
                // ADAPTADO: o upstream amarrava a largura à do lado esquerdo
                // (workspaces + resources), então o pill ficava fixo e o
                // ListView só espalhava os ícones pra preencher. Com os
                // inativos escondidos isso virou um vão enorme — agora a
                // largura sai do próprio conteúdo (ver iconSpacing lá).
                compactBar: rootSurface.compactBar
            }

            PowerProfileToggle {
                id: powerProfileModule
                x: parent.width - (batteryModule.visible ? batteryModule.baseWidth + contentRow.gap : 0) - baseWidth
                compactBar: rootSurface.compactBar
            }

            Battery {
                id: batteryModule
                anchors.right: parent.right
                anchors.rightMargin: isExpanded ? contentRow.margin : 0
                compactBar: rootSurface.compactBar
            }
        }
    }
}
