pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs
import qs.components
import qs.surfaces.launcher
import "../../lib/ColorUtils.js" as ColorUtils

PanelWindow {
    id: root

    color: "transparent"
    exclusionMode: ExclusionMode.Ignore

    // ADAPTADO: sem `screen`, a layer nasce no monitor que estiver em foco, e o
    // launcher pulava pro monitor vertical. Fica preso ao monitor principal,
    // igual à barra (Bar.qml).
    screen: Quickshell.screens.find(s => s.name === GlobalSettings.mainMonitor) ?? Quickshell.screens[0]

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    WlrLayershell.namespace: "quickshell:launcher"
    implicitWidth: 1000
    implicitHeight: 750

    property Item currentPage: null

    // Animações do launcher.
    //
    // Deliberadamente NÃO presas ao powersaver, ao contrário do blur e da
    // sombra. Aqueles custam a cada frame enquanto a superfície existe; estes
    // são 250 ms na abertura e 100 ms na troca de página, e prendê-los ao
    // powersaver deixaria a máquina sem animação nenhuma no dia a dia, já que
    // é o modo em que ela costuma ficar.
    readonly property bool animEnabled: true
    readonly property int pageOutDuration: animEnabled ? Theme.animations.duration.faster : 0
    readonly property int pageInDuration: animEnabled ? Theme.animations.duration.fast : 0
    readonly property int pageSlide: 28
    readonly property int openDuration: animEnabled ? Theme.animations.duration.standard : 0
    readonly property int openFadeDuration: animEnabled ? Theme.animations.duration.fast : 0
    // Tem que caber no closeHold do Launcher.qml, senão a janela some no meio.
    readonly property int closeDuration: animEnabled ? Theme.animations.duration.faster : 0

    // Troca a página na marra, sem animação nenhuma. É o showItem original.
    function swapTo(item) {
        if (!item)
            return;
        if (root.currentPage && root.currentPage !== item)
            root.currentPage.visible = false;
        if (item.parent !== pageHost)
            item.parent = pageHost;
        item.anchors.fill = pageHost;
        item.visible = true;
        root.currentPage = item;
        if (item.pageName !== undefined)
            GlobalStates.currentLauncherPage = item.pageName;
        const shown = item;
        Qt.callLater(() => {
            if (GlobalStates.showLauncher && LauncherService.currentItem === shown && shown.onShown)
                shown.onShown();
        });
    }

    // direction: 1 entrando numa página (push), -1 voltando (pop), 0 troca seca.
    // Sem animação quando o launcher está fechado, senão a troca que o reset faz
    // ao fechar apareceria na próxima abertura.
    function showItem(item, direction) {
        if (!item)
            return;
        if (!root.animEnabled || !root.currentPage || root.currentPage === item || !GlobalStates.showLauncher) {
            root.swapTo(item);
            return;
        }
        pageTransition.stop();
        pageTransition.pendingItem = item;
        pageTransition.direction = direction ?? 0;
        pageTransition.start();
    }

    StyledClippingRectangle {
        id: container
        width: 868
        height: 568
        shadow: true
        color: GlobalSettings.transparentize && !GlobalSettings.isPowerSaverEnabled ? ColorUtils.transparentize(Theme.colors.bgBase, 0.85) : Theme.colors.bgBase
        focus: !searchbar.visible || !searchbar.enabled
        anchors.centerIn: parent
        anchors.verticalCenterOffset: -48
        baseRadius: Theme.rounding.large
        border.color: Theme.colors.borderFrameMid
        border.width: GlobalSettings.enableBorders ? 1 : 0

        property bool ctrlPressed: false

        // Valores de partida = fechado. Quem abre é a openAnim abaixo.
        //
        // O upstream usava `scale: GlobalStates.showLauncher ? 1.0 : 0.95` com
        // Behavior, e isso nunca animava: o LazyLoader do Launcher.qml só cria
        // esta janela quando showLauncher já é true, então o binding nascia
        // valendo 1.0 — e Behavior não anima valor inicial. Medido com grim: a
        // 70 ms de aberto o painel já estava assentado. Animação explícita com
        // `from` resolve, porque não depende de mudança de binding.
        scale: 0.95
        opacity: 0.0

        transform: Translate {
            id: openShift
            y: 16
        }

        // Abre subindo, com outQuint, que freia no fim.
        ParallelAnimation {
            id: openAnim
            running: true

            NumberAnimation {
                target: container
                property: "scale"
                from: 0.95
                to: 1.0
                duration: root.openDuration
                easing.type: Theme.animations.easing.outQuint
            }
            NumberAnimation {
                target: container
                property: "opacity"
                from: 0.0
                to: 1.0
                duration: root.openFadeDuration
                easing.type: Theme.animations.easing.outCubic
            }
            NumberAnimation {
                target: openShift
                property: "y"
                from: 16
                to: 0
                duration: root.openDuration
                easing.type: Theme.animations.easing.outQuint
            }
        }

        // Fecha mais rápido e com inQuad: sair depressa é o que dá sensação de
        // resposta no ESC. Só roda porque o Launcher.qml segura o LazyLoader
        // ligado durante a saída — senão a janela seria destruída na hora.
        ParallelAnimation {
            id: closeAnim

            NumberAnimation {
                target: container
                property: "scale"
                to: 0.95
                duration: root.closeDuration
                easing.type: Theme.animations.easing.inQuad
            }
            NumberAnimation {
                target: container
                property: "opacity"
                to: 0.0
                duration: root.closeDuration
                easing.type: Theme.animations.easing.inQuad
            }
            NumberAnimation {
                target: openShift
                property: "y"
                to: 16
                duration: root.closeDuration
                easing.type: Theme.animations.easing.inQuad
            }
        }

        Connections {
            target: GlobalStates
            function onShowLauncherChanged() {
                if (GlobalStates.showLauncher) {
                    closeAnim.stop();
                    openAnim.restart();
                } else {
                    openAnim.stop();
                    closeAnim.restart();
                }
            }
        }

        Keys.onPressed: event => {
            if (event.key === Qt.Key_Control) {
                LauncherService.ctrlHolded = true;
            }

            if (event.key === Qt.Key_Escape) {
                if (event.modifiers & Qt.ShiftModifier) {
                    const currentItem = LauncherService.currentItem;
                    if (currentItem && currentItem.catchEscape) {
                        currentItem.escapeAction();
                    } else if (currentItem && currentItem.searchText !== "") {
                        currentItem.searchText = "";
                    } else if (LauncherService.stack.length > 1) {
                        LauncherService.pop();
                    } else {
                        GlobalStates.showLauncher = false;
                    }
                    event.accepted = true;
                } else {
                    // ADAPTADO: o upstream chamava LauncherService.reset() aqui,
                    // logo depois de mandar fechar. O reset troca a página visível
                    // pela home, e isso acontecia COM A JANELA AINDA NA TELA,
                    // durante a animação de saída: fechar a página de wallpapers
                    // piscava o launcher de aplicativos antes de sumir.
                    // Agora quem reseta é o resetToHome(), na abertura.
                    GlobalStates.showLauncher = false;
                    event.accepted = true;
                }
                return;
            }

            if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                if (root.currentPage) {
                    if (event.modifiers & Qt.ControlModifier) {
                        root.currentPage.secondaryAction();
                    } else {
                        root.currentPage.primaryAction();
                    }
                }
                event.accepted = true;
                return;
            }

            if (event.key === Qt.Key_Tab) {
                if (root.currentPage)
                    root.currentPage.nextItem();
                event.accepted = true;
            } else if (event.key === Qt.Key_Backtab) {
                if (root.currentPage)
                    root.currentPage.previousItem();
                event.accepted = true;
            } else if (event.key === Qt.Key_Down) {
                if (root.currentPage)
                    root.currentPage.downItem();
                event.accepted = true;
            } else if (event.key === Qt.Key_Up) {
                if (root.currentPage)
                    root.currentPage.upItem();
                event.accepted = true;
            } else if (event.key === Qt.Key_Right) {
                if (root.currentPage)
                    root.currentPage.rightItem();
                event.accepted = true;
            } else if (event.key === Qt.Key_Left) {
                if (root.currentPage)
                    root.currentPage.leftItem();
                event.accepted = true;
            } else if (event.modifiers & Qt.ControlModifier) {
                if (root.currentPage) {
                    if (event.key === Qt.Key_H) {
                        root.currentPage.leftItem();
                        event.accepted = true;
                    } else if (event.key === Qt.Key_J) {
                        root.currentPage.downItem();
                        event.accepted = true;
                    } else if (event.key === Qt.Key_K) {
                        root.currentPage.upItem();
                        event.accepted = true;
                    } else if (event.key === Qt.Key_L) {
                        root.currentPage.rightItem();
                        event.accepted = true;
                    } else if (event.key >= Qt.Key_1 && event.key <= Qt.Key_9) {
                        root.currentPage.selectItem(event.key - Qt.Key_1);
                        event.accepted = true;
                    } else if (event.key === Qt.Key_N) {
                        root.currentPage.nextItem();
                        event.accepted = true;
                    } else if (event.key === Qt.Key_P) {
                        root.currentPage.previousItem();
                        event.accepted = true;
                    }
                }
            }
        }

        Keys.onReleased: event => {
            if (event.key === Qt.Key_Control) {
                LauncherService.ctrlHolded = false;
                event.accepted = true;
            }
        }

        Component.onCompleted: {
            LauncherService.ctrlHolded = false;
        }

        // Searchbar disabled overlay
        Rectangle {
            anchors.top: mainColumn.top
            width: mainColumn.width
            height: mainColumn.height - content.height
            color: !searchbar.enabled && LauncherService.currentItem?.showSearchbarOverlay ? ColorUtils.transparentize(Theme.colors.bgBase, 0.72) : "transparent"

            Behavior on color {
                ColorAnimation {
                    duration: Theme.animations.duration.normal
                }
            }
        }

        ColumnLayout {
            id: mainColumn
            anchors.fill: parent
            spacing: 0

            // Searchbar
            StyledTextField {
                id: searchbar
                Layout.fillWidth: true
                Layout.minimumHeight: 60
                Layout.margins: 15
                Layout.topMargin: 12
                Layout.bottomMargin: 0
                Layout.leftMargin: 20
                font.pixelSize: Theme.fontPixelSizes.larger
                font.weight: Font.Medium
                placeholderText: LauncherService.currentItem ? LauncherService.currentItem.placeHolder : ""
                visible: LauncherService.currentItem ? LauncherService.currentItem.showSearchbar : false
                enabled: LauncherService.currentItem ? LauncherService.currentItem.enableSearchbar : false
                text: LauncherService.currentItem ? LauncherService.currentItem.searchText : ""
                focus: visible && enabled
                Keys.forwardTo: [container]

                actions: Repeater {
                    model: LauncherService.currentItem ? LauncherService.currentItem.searchbarActions : []
                    delegate: Loader {
                        required property var modelData
                        sourceComponent: modelData
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                onTextChanged: {
                    if (LauncherService.currentItem && text !== LauncherService.currentItem.searchText) {
                        LauncherService.currentItem.searchText = text;
                    }
                }

                Component.onCompleted: {
                    searchbar.select(0, searchbar.text.length);
                }

                Connections {
                    target: LauncherService
                    function onCurrentItemChanged() {
                        if (LauncherService.currentItem) {
                            searchbar.select(0, searchbar.text.length);
                        }
                    }
                }
            }

            // Separator
            Rectangle {
                id: separator
                Layout.fillWidth: true
                Layout.preferredHeight: 2
                Layout.leftMargin: 1
                Layout.rightMargin: 1
                color: ColorUtils.transparentize(Theme.colors.borderDim, 0.2)
                clip: true

                // The moving highlight
                LoadingIndicator {
                    containerWidth: separator.width
                    indicatorColor: (root.currentPage && root.currentPage.loadingBarColor) || Theme.colors.color12
                    isLoading: (root.currentPage && root.currentPage.isLoading) ?? false
                }
            }

            // Content
            Item {
                id: content
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.margins: root.currentPage ? root.currentPage?.outerMargins : 12
                Layout.topMargin: searchbar.visible ? 0 : (root.currentPage ? root.currentPage.outerMargins : 12)

                Item {
                    id: pageHost
                    anchors.fill: parent

                    transform: Translate {
                        id: pageShift
                    }
                }

                // Troca de página: a que sai desliza no sentido contrário ao da
                // navegação e some; a que entra vem do lado oposto. Entrar numa
                // página puxa para a esquerda, voltar puxa para a direita, e um
                // reset (direction 0) vira só um cross-fade.
                //
                // O swap acontece no meio, com o pageHost já invisível, então as
                // duas páginas nunca aparecem juntas — que é o motivo de isto ser
                // uma SequentialAnimation e não duas animações concorrentes.
                SequentialAnimation {
                    id: pageTransition

                    property int direction: 0
                    property var pendingItem: null

                    ParallelAnimation {
                        NumberAnimation {
                            target: pageHost
                            property: "opacity"
                            to: 0.0
                            duration: root.pageOutDuration
                            easing.type: Theme.animations.easing.inQuad
                        }
                        NumberAnimation {
                            target: pageShift
                            property: "x"
                            to: -pageTransition.direction * root.pageSlide
                            duration: root.pageOutDuration
                            easing.type: Theme.animations.easing.inQuad
                        }
                    }

                    ScriptAction {
                        script: {
                            root.swapTo(pageTransition.pendingItem);
                            pageShift.x = pageTransition.direction * root.pageSlide;
                        }
                    }

                    ParallelAnimation {
                        NumberAnimation {
                            target: pageHost
                            property: "opacity"
                            to: 1.0
                            duration: root.pageInDuration
                            easing.type: Theme.animations.easing.outCubic
                        }
                        NumberAnimation {
                            target: pageShift
                            property: "x"
                            to: 0
                            duration: root.pageInDuration
                            easing.type: Theme.animations.easing.outCubic
                        }
                    }
                }

                Connections {
                    target: LauncherService
                    function onPushed(item, replace) {
                        root.showItem(item, 1);
                    }
                    function onPopped() {
                        root.showItem(LauncherService.currentItem, -1);
                    }
                    function onResetStack() {
                        root.showItem(LauncherService.currentItem, 0);
                    }
                }

                // Fechar no meio de uma transição deixaria o pageHost invisível
                // ou deslocado na próxima abertura.
                Connections {
                    target: GlobalStates
                    function onShowLauncherChanged() {
                        if (!GlobalStates.showLauncher) {
                            pageTransition.stop();
                            pageHost.opacity = 1.0;
                            pageShift.x = 0;
                        }
                    }
                }

                Component.onCompleted: root.showItem(LauncherService.currentItem, 0)
            }
        }
    }
}
