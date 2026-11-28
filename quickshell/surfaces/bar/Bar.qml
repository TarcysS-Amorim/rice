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

        function moduleByName(name: string): Item {
            switch (name) {
            case "workspaces":
                return workspacesModule;
            case "resources":
                return resourcesModule;
            case "stocks":
                return stocksModule;
            case "mprisPlayers":
                return mprisPlayersModule;
            case "dateTime":
                return dateTimeModule;
            case "weather":
                return weatherModule;
            case "tray":
                return trayModule;
            case "audio":
                return audioModule;
            case "powerProfile":
                return powerProfileModule;
            case "screen":
                return screenModule;
            case "colorPicker":
                return colorPickerModule;
            case "battery":
                return batteryModule;
            // O menu do canto trata o grupo da direita inteiro como segmento.
            case "cornerMenu":
                return rightGroup;
            default:
                return null;
            }
        }

        readonly property Item activeModule: moduleByName(maskTarget)
        // Só com nada aberto: etiqueta sobre gaveta não faz sentido.
        readonly property Item tooltipModule: activeModule === null ? moduleByName(GlobalStates.hoveredBarModule) : null

        // Centro de um módulo em coordenadas do contentRow. A cadeia é
        // explícita (grupo + módulo) de propósito: mapToItem não é property e
        // não reavaliaria o binding quando um vizinho muda de largura e empurra
        // o módulo — o que acontece toda vez que a mídia vira visualizer.
        function moduleCenterX(item: Item): real {
            if (!item)
                return 0;
            // O item pode ser um módulo (dentro de um grupo) ou o próprio
            // grupo (o menu do canto usa o grupo da direita como segmento).
            const inGroup = item.parent !== contentRow;
            return contentRow.x + (inGroup ? item.parent.x : 0) + item.x + (item.width / 2);
        }

        readonly property real activeModuleCenterX: moduleCenterX(activeModule)

        // CORRIGIDO: o monitor ainda é null nos primeiros frames (o Quickshell
        // só casa tela com monitor do Hyprland depois), e o upstream acessa
        // .activeWorkspace direto. Num monitor só isso passa despercebido;
        // aqui dava TypeError no log a cada início.
        readonly property bool compactBar: (GlobalSettings.forceCompactBar || ((rootSurface.monitor?.activeWorkspace?.hasFullscreen ?? false) && !HyprlandService.focusedWorkspaceHasNoWindows))
        property bool revealHovered: false
        readonly property bool barRevealed: GlobalSettings.hideTopBar && !GlobalCache.loadLockScreen && (revealHovered || GlobalStates.expandedBarModule !== "")
        readonly property bool barHidden: GlobalSettings.hideTopBar && !GlobalCache.loadLockScreen && !barRevealed
        readonly property bool barOffscreen: GlobalCache.loadLockScreen || barHidden

        exclusionMode: ExclusionMode.Ignore
        visible: GlobalStates.showBar && background.anchors.topMargin >= -Theme.sizes.barHeight - 1
        color: "transparent"

        WlrLayershell.namespace: "quickshell:bar"
        WlrLayershell.layer: WlrLayer.Top
        // O menu do canto abre por hover, então não pode roubar o teclado de
        // quem está digitando: ele só entra em Exclusive depois que o mouse
        // chega na gaveta. Travado numa propriedade, e não lido direto do
        // hover, pra não devolver o foco quando o ponteiro volta pra barra.
        property bool cornerFocusArmed: false
        // Adiar o foco só vale pro menu aberto por hover. Aberto pelo atalho
        // ou pelo IPC ele precisa do teclado na hora, senão o Esc não fecha.
        property bool cornerOpenedByHover: false

        onMaskTargetChanged: {
            cornerFocusArmed = false;
            if (maskTarget !== rightGroup.name)
                cornerOpenedByHover = false;
        }

        readonly property bool wantsKeyboard: PolkitService.active || (GlobalStates.expandedBarModule !== "" && (!rightGroup.isExpanded || !cornerOpenedByHover || cornerFocusArmed))

        WlrLayershell.keyboardFocus: wantsKeyboard && rootSurface.screen.name === (Hyprland.focusedMonitor?.name ?? "") ? WlrKeyboardFocus.Exclusive : GlobalSettings.hideTopBar ? WlrKeyboardFocus.None : WlrKeyboardFocus.OnDemand

        mask: Region {
            item: rootSurface.activeModule === null ? rootSurface.activeModule : contentRow
            height: rootSurface.activeModule === null ? (rootSurface.barHidden ? 1 : Theme.sizes.barHeight) : 0
            width: rootSurface.activeModule === null ? rootSurface.width : 0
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

        // A faixa: uma só, colada no topo e nas duas laterais. Sem margem, sem
        // raio, sem wallpaper aparecendo entre os módulos.
        StyledRectangle {
            id: background

            height: Theme.sizes.barHeight

            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.topMargin: rootSurface.barOffscreen ? -Theme.sizes.barHeight - 1 : 0

            color: GlobalSettings.transparentize && !GlobalSettings.isPowerSaverEnabled ? ColorUtils.transparentize(Theme.colors.bgBase, Theme.opacities.barBackground) : Theme.colors.bgBase

            // O caminho do canto até a gaveta passa por cima da faixa: sem
            // isto o menu fecharia no meio do trajeto.
            HoverHandler {
                id: barHover
                acceptedButtons: Qt.NoButton
                blocking: false
            }

            Behavior on anchors.topMargin {
                NumberAnimation {
                    duration: rootSurface.barHidden ? Theme.animations.duration.fast : Theme.animations.duration.slow
                    easing.type: Theme.animations.easing.outQuad
                }
            }

            // Cantos côncavos pendurados nas duas pontas, na cor da faixa.
            BarCorner {
                anchors.top: parent.bottom
                anchors.left: parent.left
                fillColor: background.color
            }

            BarCorner {
                anchors.top: parent.bottom
                anchors.right: parent.right
                mirrored: true
                fillColor: background.color
                // O menu do canto encosta na borda e passa por cima desta
                // esquina. Duas camadas de 88% empilhadas deixam o quadradinho
                // mais escuro que o resto (armadilha 5), e a gaveta já faz o
                // papel da casquinha enquanto está aberta. A condição olha o
                // painel, e não o estado do módulo: no fechamento ele deixa de
                // estar "aberto" 150ms antes de sair da frente.
                visible: !(barPopup.shown === rightGroup && barPopup.reveal > 0)
            }
        }

        Rectangle {
            id: overlay

            color: rootSurface.activeModule === null ? "transparent" : ColorUtils.transparentize(Theme.colors.black, 0.14)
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

            // Folga de cima e de baixo do segmento dentro da faixa.
            readonly property real segmentMargin: (Theme.sizes.barHeight - Theme.sizes.barModuleBaseHeight) / 2

            focus: true
            anchors.fill: parent
            anchors.topMargin: rootSurface.barOffscreen ? -Theme.sizes.barHeight : segmentMargin
            Keys.onEscapePressed: GlobalStates.expandedBarModule = ""

            Behavior on anchors.topMargin {
                NumberAnimation {
                    duration: rootSurface.barHidden ? Theme.animations.duration.fast : Theme.animations.duration.slow
                    easing.type: Theme.animations.easing.outQuad
                }
            }

            // ----------------------------------------------- grupo esquerdo
            Row {
                id: leftGroup

                anchors.left: parent.left
                anchors.leftMargin: Theme.sizes.barPaddingH
                anchors.top: parent.top
                spacing: Theme.sizes.barSegmentGap

                Workspaces {
                    id: workspacesModule
                    compactBar: rootSurface.compactBar
                }

                Resources {
                    id: resourcesModule
                    compactBar: rootSurface.compactBar
                }
            }

            // ------------------------------------------------ bloco central
            // Centrado na tela como bloco, e não cada módulo no seu lugar —
            // é o que a referência faz (lá o bloco vai de 376 a 1190 de 1568,
            // centro em 783 contra 784 da tela).
            //
            // Por isso a ilha de cotações tem largura estável (ver Stocks.qml):
            // largura que mudasse a cada preço arrastaria o relógio junto.
            Row {
                id: centerGroup

                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: parent.top
                spacing: Theme.sizes.barSegmentGap

                Stocks {
                    id: stocksModule
                    compactBar: rootSurface.compactBar
                }

                MprisPlayers {
                    id: mprisPlayersModule
                    compactBar: rootSurface.compactBar
                }

                DateTime {
                    id: dateTimeModule
                    compactBar: rootSurface.compactBar
                }

                Weather {
                    id: weatherModule
                    compactBar: rootSurface.compactBar
                }
            }

            // ------------------------------------------------ grupo direito
            // Os ícones de status ficam soltos na faixa, sem fundo de grupo,
            // como na referência (medido: do x=1200 ao 1545 o fundo não muda).
            Row {
                id: rightGroup

                anchors.right: parent.right
                anchors.rightMargin: Theme.sizes.barPaddingH
                anchors.top: parent.top
                spacing: Theme.sizes.barSegmentGap

                // O grupo inteiro é o segmento do menu do canto: nome próprio
                // no expandedBarModule, tamanho de gaveta, conteúdo, e a boca
                // da gaveta é a largura dele (`width`, que o BarPopup lê).
                readonly property string name: "cornerMenu"
                readonly property int expandedWidth: Theme.sizes.barCornerMenuWidth
                readonly property int expandedHeight: Theme.sizes.barCornerMenuHeight
                readonly property real popupRadius: Theme.rounding.large
                readonly property Component expandedContent: cornerMenuComponent
                readonly property bool isExpanded: GlobalStates.expandedBarModule === name
                // O único que fica exatamente no canto.
                readonly property bool flushToEdge: true

                // Mesma regra dos segmentos: com a gaveta aberta o conteúdo
                // some, e por opacity, pra continuar clicável.
                opacity: isExpanded ? 0 : 1

                Behavior on opacity {
                    NumberAnimation {
                        duration: Theme.animations.duration.normal
                        easing.type: Theme.animations.easing.outExpo
                    }
                }

                Tray {
                    id: trayModule
                    compactBar: rootSurface.compactBar
                }

                Audio {
                    id: audioModule
                    compactBar: rootSurface.compactBar
                }

                PowerProfileToggle {
                    id: powerProfileModule
                    showSegment: false
                    compactBar: rootSurface.compactBar
                }

                Screen {
                    id: screenModule
                    compactBar: rootSurface.compactBar
                }

                ColorPicker {
                    id: colorPickerModule
                    compactBar: rootSurface.compactBar
                }

                Battery {
                    id: batteryModule
                    compactBar: rootSurface.compactBar
                }
            }

            Component {
                id: cornerMenuComponent

                CornerMenu {
                    modules: [trayModule, audioModule, powerProfileModule, screenModule, colorPickerModule]
                }
            }
        }

        // ------------------------------------------------------ canto quente
        // Só os últimos pixels da quina: os ícones param a barPaddingH da
        // borda, então não há sobreposição, e é a parede da tela que faz o
        // cursor acertar um alvo desse tamanho.
        Item {
            id: hotCorner

            anchors.top: parent.top
            anchors.right: parent.right
            width: Theme.sizes.barHotCornerSize
            height: Theme.sizes.barHotCornerSize
            // Acima da faixa de revelação do hideTopBar, que cobre o topo
            // inteiro. As duas não brigam porque nenhuma bloqueia o evento.
            z: 101

            HoverHandler {
                id: cornerHover
                acceptedButtons: Qt.NoButton
                blocking: false
                // Em tela cheia a barra já se apaga; com a barra escondida
                // quem manda no topo é a revealArea.
                enabled: !rootSurface.compactBar && !rootSurface.barHidden && !GlobalCache.loadLockScreen
            }

            // O atraso é o que separa "fui pro canto" de "passei por aqui
            // indo pro botão de fechar da janela".
            Timer {
                interval: Theme.delays.hotCornerOpen
                running: cornerHover.hovered && GlobalStates.expandedBarModule === ""
                onTriggered: {
                    // Marca antes de abrir: o onMaskTargetChanged lê isto.
                    rootSurface.cornerOpenedByHover = true;
                    GlobalStates.expandedBarModule = rightGroup.name;
                }
            }
        }

        // Fecha sozinha quando o mouse abandona o conjunto canto + faixa +
        // gaveta. As outras gavetas não fazem isso: só esta abre sem clique.
        Timer {
            interval: Theme.delays.hotCornerClose
            // Só pra quem abriu por hover: aberto pelo atalho, com o mouse
            // longe, isto fecharia o menu 400ms depois de aparecer.
            running: rightGroup.isExpanded && rootSurface.cornerOpenedByHover && !barPopup.panelHovered && !barHover.hovered && !cornerHover.hovered
            onTriggered: if (rightGroup.isExpanded)
                GlobalStates.expandedBarModule = ""
        }

        Connections {
            target: barPopup

            function onPanelHoveredChanged() {
                if (barPopup.panelHovered && rightGroup.isExpanded)
                    rootSurface.cornerFocusArmed = true;
            }
        }

        BarPopup {
            id: barPopup

            activeModule: rootSurface.activeModule
            anchorCenterX: rootSurface.activeModuleCenterX
            joinColor: background.color
        }

        BarTooltip {
            text: rootSurface.tooltipModule?.tooltip ?? ""
            centerX: rootSurface.moduleCenterX(rootSurface.tooltipModule)
        }
    }
}
