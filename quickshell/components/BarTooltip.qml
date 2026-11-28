pragma ComponentBehavior: Bound

import QtQuick
import qs
import "../lib/ColorUtils.js" as ColorUtils

/**
 * A etiqueta que aparece sob um módulo da barra no hover.
 *
 * Existe uma só, no `Bar.qml`, alimentada pelo `GlobalStates.hoveredBarModule`
 * — o módulo diz que está sob o mouse e a barra, que é quem conhece a posição
 * dele, resolve o resto. Não é janela nem gaveta: é desenhada dentro da mesma
 * superfície de tela cheia, com o material da faixa.
 */
Item {
    id: root

    property string text: ""
    property real centerX: 0
    property real edgeMargin: Theme.sizes.barPaddingH

    anchors.fill: parent

    // O atraso é o que separa "parei pra ler o ícone" de "passei o mouse por
    // cima indo pra outro lugar".
    Timer {
        id: delay
        interval: Theme.delays.tooltip
        onTriggered: pill.shown = true
    }

    onTextChanged: {
        if (root.text === "") {
            delay.stop();
            pill.shown = false;
        } else {
            delay.restart();
        }
    }

    StyledRectangle {
        id: pill

        property bool shown: false

        x: Math.round(Math.max(root.edgeMargin, Math.min(root.centerX - (width / 2), root.width - width - root.edgeMargin)))
        y: Theme.sizes.barHeight + Theme.sizes.barSegmentGap

        implicitWidth: label.implicitWidth + 20
        implicitHeight: label.implicitHeight + 10
        width: implicitWidth
        height: implicitHeight
        baseRadius: height / 2

        color: GlobalSettings.transparentize && !GlobalSettings.isPowerSaverEnabled ? ColorUtils.transparentize(Theme.colors.bgElevated, Theme.opacities.barBackground) : Theme.colors.bgElevated

        opacity: shown ? 1 : 0
        visible: opacity > 0

        Behavior on opacity {
            NumberAnimation {
                duration: Theme.animations.duration.normal
                easing.type: Theme.animations.easing.outExpo
            }
        }

        StyledText {
            id: label

            anchors.centerIn: parent
            text: root.text
            font.family: Theme.fontFamilies.main
            font.pixelSize: Theme.fontPixelSizes.small
            font.weight: Font.Medium
            color: Theme.colors.textPrimary
        }
    }
}
