// SliceCard.qml — um card em paralelogramo do carrossel de wallpapers.
// Adaptado do skwd-wall v1 (SliceDelegate.qml), © 2026 liixini, licença MIT.
// Simplificado: sem vídeo, sem "virar" o card, sem tags. Só QtQuick puro (sem Quickshell).
//
// Espera um item do modelo com: { image, thumb, title, ext }.

import QtQuick
import QtQuick.Shapes
import QtQuick.Effects

Item {
    id: card

    required property int index
    required property var modelData

    property int expandedWidth: 924
    property int sliceWidth: 135
    property int skew: 35
    property color accent: "#8BC34A"
    property color badgeBg: Qt.rgba(0, 0, 0, 0.7)
    property color textColor: "#FFFFFF"
    property string fontFamily: ""
    // As medidas do original são de uma tela 1080p. Em tela maior, o selo e o
    // nome do arquivo ficariam ilegíveis sem escalar junto.
    property real fontScale: 1.0
    property int animDuration: 350
    // ADAPTADO: as animações secundárias do card (sombra, fade da imagem, selo)
    // eram 200ms fixos e não acompanhavam o animDuration vindo do Theme, então
    // ficavam destoando quando as animações globais ficaram mais rápidas.
    readonly property int subDuration: Math.round(card.animDuration * 0.6)
    // Modo leve (powersaver): sem máscara em camada. O card vira um retângulo
    // reto — cada card visível custaria uma layer com MultiEffect, e são uns 12.
    property bool lightMode: false

    signal activated(int index)

    readonly property ListView _view: ListView.view
    readonly property bool isCurrent: ListView.isCurrentItem
    readonly property bool isHovered: mouse.containsMouse

    width: isCurrent ? expandedWidth : sliceWidth
    height: _view ? _view.height : 0
    Behavior on width { NumberAnimation { duration: card.animDuration; easing.type: Easing.OutCubic } }

    // Os 4 cantos do paralelogramo (topo deslocado pra direita = inclinação "/").
    readonly property real _tl: skew
    readonly property real _tr: width
    readonly property real _br: width - skew
    readonly property real _bl: 0

    // O card atual fica por cima; os outros empilham pela distância até ele.
    z: isCurrent ? 100 : (isHovered ? 90 : 50 - Math.min(Math.abs(index - (_view ? _view.currentIndex : 0)), 50))

    // Some aos poucos nas pontas do carrossel.
    readonly property real _viewCenterX: _view ? _view.contentX + _view.width / 2 : 0
    readonly property real _halfView: _view ? Math.max(1, _view.width / 2) : 1
    readonly property real _fullZone: Math.min(0.6, (expandedWidth / 2 + 2 * (sliceWidth + (_view ? _view.spacing : 0))) / _halfView)
    readonly property real _normDist: Math.abs(x + width / 2 - _viewCenterX) / _halfView
    opacity: _normDist <= _fullZone ? 1.0 : Math.max(0, 1.0 - (_normDist - _fullZone) / (1.2 - _fullZone))
    readonly property bool _near: opacity > 0.01

    // Clique só conta dentro do paralelogramo.
    containmentMask: Item {
        function contains(p) {
            if (card.height <= 0 || p.y < 0 || p.y > card.height) return false
            const t = p.y / card.height
            return p.x >= card._tl * (1 - t) + card._bl * t && p.x <= card._tr * (1 - t) + card._br * t
        }
    }

    // Componentes inline não enxergam os ids de fora, então a geometria entra por propriedade.
    component Parallelogram: Shape {
        id: pg
        property color fill: "transparent"
        property color stroke: "transparent"
        property real strokeW: 0
        property real tl: 0
        property real tr: width
        property real br: width
        property real bl: 0
        antialiasing: true
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: pg.fill
            strokeColor: pg.stroke
            strokeWidth: pg.strokeW
            joinStyle: ShapePath.MiterJoin
            startX: pg.tl; startY: 0
            PathLine { x: pg.tr; y: 0 }
            PathLine { x: pg.br; y: pg.height }
            PathLine { x: pg.bl; y: pg.height }
            PathLine { x: pg.tl; y: 0 }
        }
    }

    // Máscara usada pela imagem.
    Item {
        id: maskItem
        anchors.fill: parent
        visible: false
        layer.enabled: card._near && !card.lightMode
        layer.smooth: true
        Parallelogram { anchors.fill: parent; fill: "white"; tl: card._tl; tr: card._tr; br: card._br; bl: card._bl }
    }

    // Sombra.
    Parallelogram {
        z: -1
        fill: "black"
        tl: card._tl; tr: card._tr; br: card._br; bl: card._bl
        width: card.width; height: card.height
        x: card.isCurrent ? 4 : 2
        y: card.isCurrent ? 10 : 5
        opacity: card.isCurrent ? 0.5 : 0.3
        Behavior on x { NumberAnimation { duration: card.subDuration } }
        Behavior on y { NumberAnimation { duration: card.subDuration } }
    }

    // Imagem + escurecimento, recortados no formato do card.
    Item {
        anchors.fill: parent
        layer.enabled: card._near && !card.lightMode
        layer.smooth: true
        layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: maskItem
            maskThresholdMin: 0.3
            maskSpreadAtMin: 0.3
        }

        Rectangle { anchors.fill: parent; color: Qt.rgba(0.12, 0.12, 0.12, 1) }

        Image {
            id: img
            anchors.fill: parent
            source: card.modelData.thumb ? "file://" + card.modelData.thumb : ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: true
            smooth: true
            sourceSize.width: 640
            sourceSize.height: 360
            opacity: status === Image.Ready ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: card.subDuration; easing.type: Easing.OutCubic } }
        }

        Rectangle {
            anchors.fill: parent
            color: Qt.rgba(0, 0, 0, card.isCurrent ? 0 : (card.isHovered ? 0.15 : 0.4))
            Behavior on color { ColorAnimation { duration: card.subDuration } }
        }
    }

    // Borda: destaque no atual, discreta nos outros.
    Parallelogram {
        anchors.fill: parent
        tl: card._tl; tr: card._tr; br: card._br; bl: card._bl
        stroke: card.isCurrent ? card.accent
              : card.isHovered ? Qt.rgba(card.accent.r, card.accent.g, card.accent.b, 0.4)
              : Qt.rgba(0, 0, 0, 0.6)
        strokeW: card.isCurrent ? 3 : 1
    }

    // Selo com o tipo do arquivo (PNG, JPG…), encostado na borda inclinada.
    Rectangle {
        id: badge
        readonly property string label: (card.modelData.ext || "").replace(".", "").toUpperCase()
        visible: label.length > 0 && card.width > width + card.skew + 16
        width: badgeText.implicitWidth + Math.round(12 * card.fontScale)
        height: Math.round(16 * card.fontScale)
        radius: 3
        color: card.badgeBg
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 8
        x: card._br - width - 8
        Text {
            id: badgeText
            anchors.centerIn: parent
            text: badge.label
            color: card.textColor
            font.pixelSize: Math.round(9 * card.fontScale)
            font.bold: true
            font.family: card.fontFamily
        }
    }

    // Nome do arquivo, só no card aberto.
    Rectangle {
        visible: opacity > 0
        opacity: card.isCurrent && card.width > card.expandedWidth * 0.9 ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: card.subDuration } }
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.horizontalCenterOffset: -card.skew * 0.4
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 14
        width: Math.min(caption.implicitWidth + Math.round(24 * card.fontScale), card.expandedWidth * 0.6)
        height: Math.round(24 * card.fontScale)
        radius: 4
        color: card.badgeBg
        Text {
            id: caption
            anchors.centerIn: parent
            width: parent.width - Math.round(24 * card.fontScale)
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideMiddle
            text: card.modelData.title || ""
            color: card.textColor
            font.pixelSize: Math.round(11 * card.fontScale)
            font.family: card.fontFamily
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            if (card.isCurrent) card.activated(card.index)
            else if (card._view) card._view.currentIndex = card.index
        }
    }
}
