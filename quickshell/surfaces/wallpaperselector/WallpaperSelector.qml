pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.components
import qs.services
import qs.surfaces.launcher.pages.components
import "../../lib/ColorUtils.js" as ColorUtils

// Seletor de wallpaper em paralelogramo (Fase 4b, docs/SELETOR-WALLPAPER.md).
// Os três componentes ao lado (SliceCard, SliceCarousel, HueStrip) vêm do
// skwd-wall v1, © liixini, MIT — ver LICENSE-skwd-wall-MIT.txt.
//
// Janela própria, separada do launcher de propósito: SUPER+W abre isto e não
// mexe na pilha de páginas do launcher.
PanelWindow {
    id: root

    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    // Preso ao monitor principal, igual à barra e ao launcher.
    screen: Quickshell.screens.find(s => s.name === GlobalSettings.mainMonitor) ?? Quickshell.screens[0]

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    WlrLayershell.namespace: "quickshell:wallpaperselector"

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    readonly property real uiScale: Math.max(1, (root.screen?.height ?? 1080) / 1080)
    // Com o powersaver ligado, cada card vira um retângulo reto: some a máscara
    // (uma camada com MultiEffect por card visível, uns 12 ao mesmo tempo).
    readonly property bool lightMode: GlobalSettings.isPowerSaverEnabled
    // Sai da tabela do Theme, pra andar junto com o animationSpeed global.
    readonly property int animDuration: lightMode ? Theme.animations.duration.normal : Theme.animations.duration.slower

    readonly property var model: WallpaperService.items
    readonly property int total: model.length

    function close(): void {
        GlobalStates.showWallpaperSelector = false;
    }

    // Abre no wallpaper atual. Tentado de novo a cada mudança de largura ou de
    // modelo, porque na primeira passada a janela ainda não tem tamanho.
    property bool positioned: false
    function positionAtCurrent(): void {
        if (root.positioned)
            return;
        const i = WallpaperService.indexOfCurrentWallpaper();
        if (carousel.goTo(i >= 0 ? i : 0)) {
            root.positioned = true;
            carousel.forceActiveFocus();
        }
    }

    function apply(item): void {
        if (item)
            WallpaperService.primaryAction(item);
        root.close();
    }

    // O filtro é estado do seletor, não do launcher: a página de wallpapers do
    // launcher compartilha o filteredWallpapers e abriria filtrada sem isto.
    Component.onCompleted: WallpaperService.hueFilter = -1
    Component.onDestruction: WallpaperService.hueFilter = -1

    // Fundo escurecido. Fechar clicando fora.
    Rectangle {
        anchors.fill: parent
        color: ColorUtils.transparentize(Theme.colors.bgBase, 0.45)

        MouseArea {
            anchors.fill: parent
            onClicked: root.close()
        }
    }

    Item {
        id: content
        anchors.fill: parent
        opacity: 0
        focus: true

        Component.onCompleted: opacity = 1
        Behavior on opacity {
            NumberAnimation {
                duration: Theme.animations.duration.fast
                easing.type: Theme.animations.easing.outCubic
            }
        }

        Keys.onPressed: event => {
            if (event.key === Qt.Key_Escape) {
                root.close();
                event.accepted = true;
            }
        }

        // Pílula: faixa de cores, bolinhas de destaque e o contador.
        StyledRectangle {
            id: pill

            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: carousel.top
            anchors.bottomMargin: Math.round(28 * root.uiScale)

            implicitWidth: pillRow.implicitWidth + Math.round(36 * root.uiScale)
            implicitHeight: pillRow.implicitHeight + Math.round(16 * root.uiScale)
            baseRadius: height / 2
            color: GlobalSettings.transparentize && !root.lightMode ? ColorUtils.transparentize(Theme.colors.bgBase, 0.82) : Theme.colors.bgBase
            shadow: !root.lightMode
            border.width: GlobalSettings.enableBorders ? 1 : 0
            border.color: Theme.colors.borderFrameMid

            Row {
                id: pillRow
                anchors.centerIn: parent
                spacing: Math.round(18 * root.uiScale)

                HueStrip {
                    id: hues
                    anchors.verticalCenter: parent.verticalCenter
                    uiScale: root.uiScale
                    animDuration: Theme.animations.duration.faster
                    bgColor: Theme.colors.bgBase
                    selectedValue: WallpaperService.hueFilter
                    onValueSelected: v => WallpaperService.hueFilter = v

                    // O clique no chip escreve em selectedValue e derruba o binding
                    // acima. Sem isto, mudar o filtro por fora (IPC) deixava a faixa
                    // sem destacar a cor escolhida.
                    Connections {
                        target: WallpaperService
                        function onHueFilterChanged() {
                            hues.selectedValue = WallpaperService.hueFilter;
                        }
                    }
                }

                AccentDots {
                    anchors.verticalCenter: parent.verticalCenter
                    anchored: false
                    dotSize: Math.round(22 * root.uiScale)
                }

                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.total > 0 ? `${carousel.currentIndex + 1}/${root.total}` : "0/0"
                    color: Theme.colors.textBright
                    font.pixelSize: Math.round(Theme.fontPixelSizes.normal * root.uiScale)
                    font.family: Theme.fontFamilies.main
                }
            }
        }

        SliceCarousel {
            id: carousel

            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
            // Desce o conjunto pra compensar a pílula acima e manter o grupo centrado.
            anchors.verticalCenterOffset: Math.round((pill.height + 28 * root.uiScale) / 2)
            width: parent.width
            height: sliceHeight

            // Medidas do original (1080p) em proporção da altura da tela.
            sliceHeight: Math.round((root.screen?.height ?? 1080) * 0.48)
            expandedWidth: Math.round(sliceHeight * 16 / 9)
            sliceWidth: Math.round(sliceHeight * 0.26)
            skew: root.lightMode ? 0 : Math.round(sliceHeight * 0.067)
            sliceSpacing: -Math.round(sliceWidth * 0.22)
            animDuration: root.animDuration

            model: root.model
            accent: Theme.colors.primary
            textColor: Theme.colors.textBright
            badgeBg: ColorUtils.transparentize(Theme.colors.bgBase, 0.7)
            fontFamily: Theme.fontFamilies.main
            fontScale: root.uiScale
            lightMode: root.lightMode

            onApplied: (item, index) => root.apply(item)
            onCancelled: root.close()

            Component.onCompleted: root.positionAtCurrent()
            onWidthChanged: root.positionAtCurrent()
            onModelChanged: root.positionAtCurrent()

            // Trocar o filtro troca o modelo inteiro: o índice antigo passa a
            // apontar pra outro wallpaper, ou pra fora da lista.
            Connections {
                target: WallpaperService
                function onHueFilterChanged() {
                    const i = WallpaperService.indexOfCurrentWallpaper();
                    carousel.goTo(i >= 0 ? i : 0);
                    carousel.forceActiveFocus();
                }
            }
        }

        // Lista vazia: o filtro pode não casar com nenhum wallpaper.
        StyledText {
            anchors.centerIn: parent
            visible: root.total === 0
            text: WallpaperService.hueFilter >= 0 ? "Nenhum wallpaper nessa cor" : "Nenhum wallpaper em ~/Pictures/Wallpapers"
            color: Theme.colors.textSecondary
            font.pixelSize: Math.round(Theme.fontPixelSizes.large * root.uiScale)
            font.family: Theme.fontFamilies.main
        }
    }
}
