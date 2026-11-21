pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs
import qs.components
import qs.services
import "../../../../lib/ColorUtils.js" as ColorUtils

// Shared wallpaper accent-color dots overlay.
// Anchors itself to the bottom of its parent; parent must be the grid container.
Item {
    id: root

    // Tamanho da bolinha. O seletor em paralelogramo usa bolinhas menores, pra
    // caber na mesma pílula da faixa de cores; o launcher fica no tamanho do upstream.
    property int dotSize: 40

    // Ancorado, as bolinhas cobrem a largura do pai (uso do launcher, sobre a
    // grade). Desligado, o item se dimensiona pela própria linha e pode entrar
    // numa Row junto de outras coisas — é o caso da pílula do seletor.
    property bool anchored: true

    anchors.bottom: root.anchored ? parent.bottom : undefined
    anchors.left: root.anchored ? parent.left : undefined
    anchors.right: root.anchored ? parent.right : undefined
    implicitWidth: dotsRow.implicitWidth
    implicitHeight: root.dotSize + 16
    height: implicitHeight
    z: 10

    RowLayout {
        id: dotsRow
        anchors.centerIn: parent
        spacing: 8

        Repeater {
            model: 8

            delegate: StyledRectangle {
                id: colorDot
                required property var index
                property int indicatorIndex: index + 1
                property bool focused: indicatorIndex === WallpaperService.currentAccentColorIndex
                property int size: focused ? Math.round(root.dotSize * 1.4) : root.dotSize

                shadow: true
                implicitWidth: size
                implicitHeight: root.dotSize
                color: WallpaperService.accentColors[index] ?? "transparent"
                baseRadius: width / 2

                StyledRectangle {
                    anchors.fill: parent
                    border.width: GlobalSettings.enableBorders ? 1 : 0
                    border.color: ColorUtils.transparentize(Theme.colors.white, 0.65)
                    baseRadius: parent.radius
                    color: "transparent"
                }

                Behavior on color {
                    ColorAnimation {
                        duration: Theme.animations.duration.verySlow
                        easing.type: Theme.animations.easing.outCirc
                    }
                }

                Behavior on size {
                    NumberAnimation {
                        duration: Theme.animations.duration.normal
                        easing.type: Theme.animations.easing.outCirc
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: WallpaperService.setColorIndex(colorDot.indicatorIndex)
                }
            }
        }
    }
}
