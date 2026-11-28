pragma ComponentBehavior: Bound

import QtQuick
import qs
import qs.services

// Desenha o último quadro do CavaService como barras em pílula, centradas na
// vertical. Quem usa manda o tamanho; a cor sai do Theme (bnchroma) e o
// arredondamento respeita o GlobalSettings, igual ao resto da bar.
Item {
    id: root

    property var values: CavaService.values
    property real barThickness: 3
    property real barGap: 3
    // Mesmo token do ícone de play que as barras substituem (MaterialSymbol usa
    // Theme.colors.white por padrão). Trocar aqui por Theme.colors.primary &cia
    // tinge o visualizer sem mexer em mais nada.
    property color barColor: Theme.colors.white

    // Com silêncio absoluto o cava manda 0 em tudo; o mínimo mantém a barra
    // como um ponto, em vez de sumir.
    readonly property real minBarHeight: barThickness

    readonly property int barCount: CavaService.bars

    implicitWidth: (barCount * barThickness) + (Math.max(barCount - 1, 0) * barGap)

    Row {
        anchors.centerIn: parent
        spacing: root.barGap

        Repeater {
            model: root.barCount

            StyledRectangle {
                id: bar
                required property int index

                readonly property real level: root.values[index] ?? 0

                width: root.barThickness
                height: root.minBarHeight + (level * Math.max(root.height - root.minBarHeight, 0))
                anchors.verticalCenter: parent.verticalCenter
                baseRadius: width / 2
                color: root.barColor

                // O quadro do cava chega a ~45 Hz; essa interpolação curta só
                // tira o degrau entre um quadro e outro. No powersaver ela sai,
                // que é o que o resto da bar faz.
                Behavior on height {
                    enabled: !GlobalSettings.isPowerSaverEnabled
                    NumberAnimation {
                        duration: Theme.animations.duration.fastest
                        easing.type: Theme.animations.easing.outQuad
                    }
                }
            }
        }
    }
}
