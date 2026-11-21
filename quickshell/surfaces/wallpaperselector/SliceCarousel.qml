// SliceCarousel.qml — carrossel horizontal de paralelogramos.
// Adaptado do skwd-wall v1 (WallpaperSelector.qml), © 2026 liixini, licença MIT.
// Só QtQuick puro: quem usa entrega o modelo (array de { image, thumb, title, ext }) e as cores.

import QtQuick

FocusScope {
    id: root

    property var model: []
    property alias currentIndex: list.currentIndex
    readonly property var currentItem: model && model.length > 0 && list.currentIndex >= 0 ? model[list.currentIndex] : null

    // Medidas do original (tela grande). Em tela menor, quem usa reduz.
    property int sliceHeight: 520
    property int expandedWidth: 924
    property int sliceWidth: 135
    property int sliceSpacing: -30
    property int skew: 35
    property int animDuration: 350
    property bool lightMode: false

    property color accent: "#8BC34A"
    property color badgeBg: Qt.rgba(0, 0, 0, 0.7)
    property color textColor: "#FFFFFF"
    property string fontFamily: ""
    property real fontScale: 1.0

    signal applied(var item, int index)
    signal cancelled()

    implicitHeight: sliceHeight
    focus: true

    function step(n) {
        if (!model || model.length === 0) return
        list.currentIndex = Math.max(0, Math.min(model.length - 1, list.currentIndex + n))
    }

    // Pula direto pro índice, sem rolar a lista inteira na frente de quem olha.
    // Só funciona com a lista já medida: numa layer do Wayland a largura chega
    // depois, quando o compositor configura a superfície — definir o índice antes
    // disso é silenciosamente descartado. Devolve false enquanto não dá pra ir.
    property bool instantJump: false
    function goTo(i) {
        if (!model || model.length === 0 || list.width <= 0) return false
        const idx = Math.max(0, Math.min(model.length - 1, i))
        instantJump = true
        list.currentIndex = idx
        list.forceLayout()
        list.positionViewAtIndex(idx, ListView.Center)
        Qt.callLater(() => root.instantJump = false)
        return true
    }

    ListView {
        id: list
        objectName: "sliceList"
        anchors.fill: parent
        focus: true
        orientation: ListView.Horizontal
        model: root.model
        spacing: root.sliceSpacing
        clip: false
        boundsBehavior: Flickable.StopAtBounds
        flickDeceleration: 1500
        maximumFlickVelocity: 3000
        cacheBuffer: root.expandedWidth
        highlightMoveDuration: root.instantJump ? 0 : root.animDuration
        highlightRangeMode: ListView.StrictlyEnforceRange
        preferredHighlightBegin: (width - root.expandedWidth) / 2
        preferredHighlightEnd: (width + root.expandedWidth) / 2
        header: Item { width: (list.width - root.expandedWidth) / 2; height: 1 }
        footer: Item { width: (list.width - root.expandedWidth) / 2; height: 1 }

        delegate: SliceCard {
            expandedWidth: root.expandedWidth
            sliceWidth: root.sliceWidth
            skew: root.skew
            accent: root.accent
            badgeBg: root.badgeBg
            textColor: root.textColor
            fontFamily: root.fontFamily
            fontScale: root.fontScale
            animDuration: root.animDuration
            lightMode: root.lightMode
            onActivated: idx => root.applied(root.model[idx], idx)
        }

        Keys.onPressed: event => {
            const big = (event.modifiers & Qt.ShiftModifier) ? 5 : 1
            switch (event.key) {
            case Qt.Key_Left: case Qt.Key_H: root.step(-big); break
            case Qt.Key_Right: case Qt.Key_L: root.step(big); break
            case Qt.Key_Home: list.currentIndex = 0; break
            case Qt.Key_End: list.currentIndex = root.model.length - 1; break
            case Qt.Key_Return: case Qt.Key_Enter:
                if (root.currentItem) root.applied(root.currentItem, list.currentIndex)
                break
            case Qt.Key_Escape: root.cancelled(); break
            default: return
            }
            event.accepted = true
        }

        // Roda do mouse anda um card por "clique".
        WheelHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: event => {
                const d = event.angleDelta.y !== 0 ? event.angleDelta.y : event.angleDelta.x
                if (Math.abs(d) >= 60) root.step(d > 0 ? -1 : 1)
            }
        }
    }
}
