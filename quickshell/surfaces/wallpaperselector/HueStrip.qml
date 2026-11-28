// HueStrip.qml — filtro por cor: 12 matizes + 1 cinza, em paralelogramos.
// Adaptado do skwd-wall v1 (ColorFilterStrip.qml), © 2026 liixini, licença MIT.
//
// selectedValue: -1 = sem filtro, 0..11 = matiz, 99 = tons de cinza.
// Clicar no que já está selecionado limpa o filtro.

import QtQuick
import QtQuick.Shapes

Row {
    id: strip

    property int selectedValue: -1
    property real uiScale: 1.0
    // ADAPTADO: era 100ms fixo; agora o WallpaperSelector alimenta a partir do Theme.
    property int animDuration: 100
    property color bgColor: Qt.rgba(0.1, 0.1, 0.1, 1)

    signal valueSelected(int value)

    readonly property real _skew: 10 * uiScale
    spacing: -_skew

    Repeater {
        model: 13

        Item {
            id: chip
            required property int index
            readonly property int value: index < 12 ? index : 99
            readonly property bool selected: strip.selectedValue === value
            readonly property color base: index === 12 ? Qt.hsla(0, 0, 0.45, 1) : Qt.hsla(index / 12, 0.65, 0.45, 1)
            readonly property color bright: index === 12 ? Qt.hsla(0, 0, 0.6, 1) : Qt.hsla(index / 12, 0.75, 0.55, 1)
            readonly property real innerSkew: strip._skew * (height - 2) / height

            width: 28 * strip.uiScale
            height: 24 * strip.uiScale
            z: selected ? 10 : (hover.hovered ? 5 : 1)
            scale: selected ? 1.15 : 1.0
            Behavior on scale { NumberAnimation { duration: strip.animDuration; easing.type: Easing.OutBack } }

            Shape {
                anchors.fill: parent
                antialiasing: true
                preferredRendererType: Shape.CurveRenderer
                // Contorno escuro
                ShapePath {
                    fillColor: strip.bgColor
                    strokeColor: "transparent"
                    startX: strip._skew; startY: 0
                    PathLine { x: chip.width; y: 0 }
                    PathLine { x: chip.width - strip._skew; y: chip.height }
                    PathLine { x: 0; y: chip.height }
                    PathLine { x: strip._skew; y: 0 }
                }
                // Cor
                ShapePath {
                    fillColor: hover.hovered ? Qt.lighter(chip.selected ? chip.bright : chip.base, 1.2)
                                             : (chip.selected ? chip.bright : chip.base)
                    strokeColor: "transparent"
                    startX: 1 + chip.innerSkew; startY: 1
                    PathLine { x: chip.width - 1; y: 1 }
                    PathLine { x: chip.width - 1 - chip.innerSkew; y: chip.height - 1 }
                    PathLine { x: 1; y: chip.height - 1 }
                    PathLine { x: 1 + chip.innerSkew; y: 1 }
                }
            }

            HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
            TapHandler {
                onTapped: {
                    const v = chip.selected ? -1 : chip.value
                    strip.selectedValue = v
                    strip.valueSelected(v)
                }
            }
        }
    }
}
