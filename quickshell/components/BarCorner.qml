import QtQuick
import QtQuick.Shapes
import qs

/**
 * Canto côncavo pra pendurar sob as pontas da barra: um quadrado de lado
 * `cornerRadius` com o quarto de círculo vazado, de forma que a faixa pareça
 * derreter na tela em vez de terminar em ângulo reto.
 *
 * Mora fora da zona exclusiva (é só enfeite por cima do wallpaper), então
 * janela passa por baixo normalmente.
 */
Item {
    id: root

    property real cornerRadius: Theme.sizes.barCornerRadius
    property color fillColor: Theme.colors.bgBase
    // Espelha no eixo X pra servir também na ponta direita.
    property bool mirrored: false

    implicitWidth: cornerRadius
    implicitHeight: cornerRadius

    transform: Scale {
        origin.x: root.width / 2
        xScale: root.mirrored ? -1 : 1
    }

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        antialiasing: true

        // O contorno fecha o canto (0,0) contra o arco de centro (r,r): sobra
        // a casquinha entre a quina e o círculo, que é justamente o côncavo.
        ShapePath {
            fillColor: root.fillColor
            strokeWidth: 0
            strokeColor: "transparent"

            startX: 0
            startY: 0

            PathLine {
                x: 0
                y: root.cornerRadius
            }

            PathArc {
                x: root.cornerRadius
                y: 0
                radiusX: root.cornerRadius
                radiusY: root.cornerRadius
                direction: PathArc.Counterclockwise
            }

            PathLine {
                x: 0
                y: 0
            }
        }
    }
}
