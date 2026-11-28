pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes
import qs
import "../../../../lib/ColorUtils.js" as ColorUtils

/**
 * Mini gráfico do período. Mesma receita do components/MultiChart.qml (Shape +
 * ShapePath, sem Canvas), mas sem eixo, legenda nem rótulo: aqui é só a linha.
 *
 * A cor vem de fora (`lineColor`), pra ilha e popup pintarem com o verde ou
 * vermelho já harmonizado com a paleta em vez de cada um decidir sozinho.
 */
Item {
    id: root

    property var series: []
    property color lineColor: Theme.colors.textPrimary
    property real lineWidth: 1.5
    /** Preenchimento esmaecido sob a linha. */
    property bool showFill: true
    /** Linha tracejada na base do período (o valor de referência da variação). */
    property bool showBaseline: false
    property real baselineValue: NaN

    readonly property int count: root.series ? root.series.length : 0
    readonly property bool hasData: root.count >= 2

    // Escala inclui a baselineValue quando ela é exibida, senão a linha de
    // referência sairia fora da área desenhada.
    readonly property real _rawMin: {
        let min = Infinity;
        for (const v of (root.series ?? []))
            if (typeof v === "number" && v < min)
                min = v;
        if (root.showBaseline && !isNaN(root.baselineValue))
            min = Math.min(min, root.baselineValue);
        return isFinite(min) ? min : 0;
    }
    readonly property real _rawMax: {
        let max = -Infinity;
        for (const v of (root.series ?? []))
            if (typeof v === "number" && v > max)
                max = v;
        if (root.showBaseline && !isNaN(root.baselineValue))
            max = Math.max(max, root.baselineValue);
        return isFinite(max) ? max : 1;
    }
    // Série plana (mercado fechado o dia todo) dividiria por zero.
    readonly property real _span: (root._rawMax - root._rawMin) || 1

    readonly property real _padV: root.lineWidth

    function _px(i) {
        return root.count > 1 ? (i * root.width / (root.count - 1)) : 0;
    }

    function _py(v) {
        const usable = root.height - (root._padV * 2);
        return root._padV + usable - ((v - root._rawMin) / root._span) * usable;
    }

    Shape {
        anchors.fill: parent
        visible: root.hasData
        preferredRendererType: Shape.CurveRenderer
        asynchronous: false

        // Área sob a linha, bem apagada — dá leitura de volume sem competir
        // com o texto da ilha.
        ShapePath {
            strokeWidth: 0
            strokeColor: "transparent"
            fillColor: root.showFill ? ColorUtils.transparentize(root.lineColor, 0.16) : "transparent"

            PathPolyline {
                path: {
                    if (!root.hasData)
                        return [];
                    const pts = [Qt.point(0, root.height)];
                    for (let i = 0; i < root.count; i++)
                        pts.push(Qt.point(root._px(i), root._py(root.series[i])));
                    pts.push(Qt.point(root._px(root.count - 1), root.height));
                    pts.push(Qt.point(0, root.height));
                    return pts;
                }
            }
        }

        ShapePath {
            strokeWidth: root.lineWidth
            strokeColor: root.lineColor
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin

            PathPolyline {
                path: {
                    if (!root.hasData)
                        return [];
                    const pts = [];
                    for (let i = 0; i < root.count; i++)
                        pts.push(Qt.point(root._px(i), root._py(root.series[i])));
                    return pts;
                }
            }
        }
    }

    // Referência do período. Tracejada pra não ser confundida com a série.
    Row {
        anchors.left: parent.left
        anchors.right: parent.right
        y: root.hasData && root.showBaseline && !isNaN(root.baselineValue) ? root._py(root.baselineValue) : 0
        visible: root.hasData && root.showBaseline && !isNaN(root.baselineValue)
        spacing: 3

        Repeater {
            model: Math.max(1, Math.floor(root.width / 6))

            Rectangle {
                required property int index
                width: 3
                height: 1
                color: ColorUtils.transparentize(Theme.colors.textMuted, 0.7)
            }
        }
    }
}
