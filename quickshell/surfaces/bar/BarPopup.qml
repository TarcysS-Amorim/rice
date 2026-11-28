pragma ComponentBehavior: Bound

import QtQuick
import qs
import qs.components
import "../../lib/ColorUtils.js" as ColorUtils

/**
 * O painel de um módulo da barra, ancorado na borda de baixo da faixa e
 * centrado no módulo que o abriu.
 *
 * É um só pra barra inteira: ele lê `expandedContent`, `expandedWidth` e
 * `expandedHeight` do módulo ativo. Antes cada ilha virava o próprio painel
 * crescendo; numa faixa contínua o segmento não pode crescer sem empurrar os
 * vizinhos, então o painel saiu de dentro do módulo e veio pra cá.
 */
Item {
    id: root

    // Módulo ativo agora (null quando nada está aberto).
    property Item activeModule: null
    // Centro do módulo ativo em coordenadas desta Item, calculado pelo Bar.qml
    // — que é quem conhece a cadeia de grupos.
    property real anchorCenterX: 0
    property real edgeMargin: Theme.sizes.barPaddingH
    property bool enableAnimation: true

    readonly property bool open: activeModule !== null

    // Segura o módulo (e a posição dele) enquanto a animação de fechar corre,
    // senão o conteúdo sumiria no primeiro frame e o painel escorregaria pro
    // canto da tela no meio do fade.
    property Item shown: null
    property real shownCenterX: 0

    onActiveModuleChanged: if (activeModule) {
        shown = activeModule;
        shownCenterX = anchorCenterX;
    }
    onAnchorCenterXChanged: if (open)
        shownCenterX = anchorCenterX;

    anchors.fill: parent

    StyledClippingRectangle {
        id: panel

        width: root.shown ? root.shown.expandedWidth : 0
        height: root.shown ? root.shown.expandedHeight : 0

        x: Math.round(Math.max(root.edgeMargin, Math.min(root.shownCenterX - (width / 2), root.width - width - root.edgeMargin)))
        y: Theme.sizes.barHeight + Theme.sizes.barPopupGap - (root.open ? 0 : 10)

        baseRadius: root.shown ? root.shown.popupRadius : Theme.rounding.large
        color: GlobalSettings.transparentize && !GlobalSettings.isPowerSaverEnabled ? ColorUtils.transparentize(Theme.colors.bgBase, 0.72) : Theme.colors.bgBase
        border.width: GlobalSettings.enableBorders ? 1 : 0
        border.color: Theme.colors.borderFrame
        shadow: true
        clip: true

        opacity: root.open ? 1 : 0
        visible: opacity > 0

        // O conteúdo só existe enquanto o painel existe: fechado, o Loader
        // zera e os timers/gráficos de dentro morrem junto.
        onOpacityChanged: if (opacity === 0 && !root.open) {
            root.shown = null;
        }

        Behavior on opacity {
            enabled: root.enableAnimation
            NumberAnimation {
                duration: Theme.animations.duration.standard
                easing.type: Theme.animations.easing.outExpo
            }
        }

        Behavior on y {
            enabled: root.enableAnimation
            NumberAnimation {
                duration: Theme.animations.duration.standard
                easing.type: Theme.animations.easing.outExpo
            }
        }

        Behavior on x {
            enabled: root.enableAnimation && root.open
            NumberAnimation {
                duration: Theme.animations.duration.standard
                easing.type: Theme.animations.easing.outExpo
            }
        }

        Keys.onEscapePressed: GlobalStates.expandedBarModule = ""

        Loader {
            anchors.fill: parent
            active: root.shown !== null
            focus: true
            sourceComponent: root.shown ? root.shown.expandedContent : null
        }
    }
}
