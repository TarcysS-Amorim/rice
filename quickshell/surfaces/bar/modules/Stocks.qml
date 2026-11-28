pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs
import qs.services
import qs.components
import qs.surfaces.bar.modules.stocks
import "../../../lib/ColorUtils.js" as ColorUtils

/**
 * Ilha de cotações. Ocupa o vão entre o Resources e o visualizador de mídia —
 * a largura chega pronta do Bar.qml, que é quem conhece os vizinhos.
 *
 * Dois modos, configuráveis no popup:
 *   - sideBySide: todos os tickers lado a lado (padrão; é o que faz sentido na
 *     largura do vão).
 *   - rotate: um por vez, trocando a cada N segundos. A roda do mouse troca na
 *     mão e segura a rotação automática por um tempo.
 */
BarModule {
    id: root
    name: "stocks"

    expandedWidth: 580
    expandedHeight: 660
    // Igual ao Weather: enquanto aberto, o clique é do conteúdo, não da ilha.
    enableClickToExpand: !isExpanded

    // Mesmo cuidado que o MprisPlayers documenta, e esta ilha precisa mais dele:
    // a largura dela é o vão entre os vizinhos, então muda sozinha quando o cava
    // liga ou desliga (o módulo de mídia vai de 64 pra 101 px) ou quando muda o
    // número de workspaces.
    //
    // O `to:` das sequências de abrir/recolher é lido uma vez só, no início da
    // animação, e a atribuição delas sobrescreve o animWidth. Medido aqui: se a
    // largura mudar NO MEIO da transição, a ilha para na largura antiga
    // (base=907 com implicit=904) e não se corrige mais sozinha. Fora da
    // animação o vínculo com o baseWidth continua valendo — por isso o guarda
    // `!isAnimating` nos dois.
    onBaseWidthChanged: if (!isExpanded && !isAnimating)
        animWidth = baseWidth

    onIsAnimatingChanged: if (!isAnimating && !isExpanded && animWidth !== baseWidth)
        animWidth = baseWidth

    // Verde/vermelho presos à paleta do wallpaper: mantém o matiz (senão
    // "alta" deixaria de ser verde) e só acerta saturação e um toque de
    // accent. Ver ColorUtils.harmonize.
    readonly property color upColor: ColorUtils.harmonize(Theme.colors.success, Theme.colors.primary)
    readonly property color downColor: ColorUtils.harmonize(Theme.colors.error, Theme.colors.primary)
    readonly property color flatColor: Theme.colors.textSecondary

    function colorForChange(change) {
        if (!change || Math.abs(change.pct) < 0.005)
            return root.flatColor;
        return change.pct > 0 ? root.upColor : root.downColor;
    }

    // Sobrevive à troca de conteúdo do Loader quando a ilha abre e fecha.
    property int rotateIndex: 0

    readonly property var visibleSymbols: StocksService.symbols
    readonly property string rotatingSymbol: root.visibleSymbols.length > 0 ? root.visibleSymbols[root.rotateIndex % root.visibleSymbols.length] : ""

    function cycle(delta) {
        const n = root.visibleSymbols.length;
        if (n === 0)
            return;
        root.rotateIndex = ((root.rotateIndex + delta) % n + n) % n;
    }

    // ------------------------------------------------------------- conteúdo
    initialContent: Item {
        id: content

        // Rotação automática. Para enquanto o mouse está em cima, pra não
        // trocar o ticker justo quando o usuário foi ler.
        Timer {
            running: StocksService.displayMode === "rotate" && root.visibleSymbols.length > 1 && !root.isHovered && !manualHold.running
            interval: Math.max(2, StocksService.rotateSeconds) * 1000
            repeat: true
            onTriggered: root.cycle(1)
        }

        // Depois de um giro na roda, segura a troca automática pra dar tempo
        // de ler o que foi escolhido.
        Timer {
            id: manualHold
            interval: Math.max(4, StocksService.rotateSeconds * 2) * 1000
        }

        WheelHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: event => {
                if (root.visibleSymbols.length < 2)
                    return;
                if (StocksService.displayMode === "marquee") {
                    // No carrossel a roda empurra a fita, não troca de item.
                    marquee.nudge(event.angleDelta.y < 0 ? 90 : -90);
                } else {
                    root.cycle(event.angleDelta.y < 0 ? 1 : -1);
                    if (StocksService.displayMode === "rotate")
                        manualHold.restart();
                }
                event.accepted = true;
            }
        }

        // Sem ticker nenhum: convida a abrir o popup em vez de ficar vazio.
        RowLayout {
            anchors.centerIn: parent
            spacing: 6
            visible: root.visibleSymbols.length === 0

            MaterialSymbol {
                iconName: "trending_up"
                iconSize: Theme.fontPixelSizes.large
                color: Theme.colors.textMuted
            }

            StyledText {
                text: "Sem tickers — clique para adicionar"
                font.family: Theme.fontFamilies.main
                font.pixelSize: Theme.fontPixelSizes.small
                color: Theme.colors.textMuted
            }
        }

        // ------------------------------------------------------ carrossel
        // Fita contínua da direita pra esquerda. Cada ação ocupa a largura que
        // precisa, então nada fica espremido nem elidido — é o ganho sobre o
        // modo lado a lado, que repartia o vão em partes iguais.
        //
        // O laço é feito com N cópias da sequência lado a lado e um `offset`
        // que anda módulo o comprimento de UMA cópia: quando ele dá a volta, as
        // cópias trocam de papel e a emenda não aparece.
        Item {
            id: marquee

            anchors.fill: parent
            clip: true
            visible: StocksService.displayMode === "marquee" && root.visibleSymbols.length > 0

            property real offset: 0
            // Comprimento de uma volta. O respiro final entra na conta, senão a
            // última ação encostaria na primeira na emenda.
            readonly property real cycleWidth: Math.max(1, sequenceMetrics.implicitWidth)
            // Cópias suficientes pra cobrir a ilha inteira mesmo com um ticker
            // só (aí uma volta é bem menor que o vão).
            readonly property int copies: Math.max(2, Math.ceil(width / cycleWidth) + 1)

            function nudge(px) {
                marquee.offset = ((marquee.offset + px) % marquee.cycleWidth + marquee.cycleWidth) % marquee.cycleWidth;
                manualHold.restart();
            }

            // Régua invisível: mede uma volta sem participar do desenho. Medir
            // na primeira cópia visível daria dependência circular com o x dela.
            Row {
                id: sequenceMetrics
                visible: false
                spacing: 0

                Repeater {
                    model: root.visibleSymbols

                    MarqueeEntry {
                        required property string modelData
                        symbol: modelData
                        height: marquee.height
                    }
                }
            }

            Repeater {
                model: marquee.copies

                Row {
                    id: copyRow
                    required property int index

                    height: marquee.height
                    spacing: 0
                    x: -marquee.offset + (copyRow.index * marquee.cycleWidth)

                    Repeater {
                        model: root.visibleSymbols

                        MarqueeEntry {
                            required property string modelData
                            symbol: modelData
                            height: marquee.height
                        }
                    }
                }
            }

            // Tique de ~30 fps, e NÃO um FrameAnimation.
            //
            // Medido: com FrameAnimation (que anda a cada frame) o `qs` subiu de
            // 14,5% pra ~23,5% de CPU. A razão é a soma de duas coisas desta
            // máquina: a tela é 100 Hz e o PanelWindow da barra é ancorado nos
            // quatro lados, ou seja, cada repintura compõe uma superfície de
            // 3440x1440. A 22 px/s, 100 fps avança 0,22 px por frame — gasto
            // puro. A 30 fps o passo é 0,73 px, que num movimento lento continua
            // liso, e a repintura cai pra um terço.
            //
            // O passo sai do tempo decorrido de verdade, não do `interval`, pra
            // velocidade não depender da pontualidade do timer.
            Timer {
                id: marqueeTick

                // Medido neste PC (tela 100 Hz, superfície da barra 3440x1440):
                //   30 fps -> 17,7%   20 fps -> 16,5%   15 fps -> 16,1%
                // contra 14,5% com a fita parada. Abaixo de 20 fps o ganho
                // praticamente some e o passo começa a aparecer, então o
                // intervalo mira um passo de ~1 px e trava entre 30 e 15 fps.
                interval: Math.max(33, Math.min(66, Math.round(1100 / Math.max(1, StocksService.marqueeSpeed))))
                repeat: true
                running: marquee.visible && !root.isHovered && !root.isExpanded && !manualHold.running && !GlobalSettings.isPowerSaverEnabled && !root.compactBar && root.visibleSymbols.length > 0

                property double lastTick: 0

                onRunningChanged: lastTick = Date.now()

                onTriggered: {
                    const now = Date.now();
                    // O teto evita um salto feio quando o timer volta de uma
                    // pausa longa (hover demorado, fim do modo economia).
                    const dt = Math.min((now - marqueeTick.lastTick) / 1000, 0.25);
                    marqueeTick.lastTick = now;

                    let next = marquee.offset + (StocksService.marqueeSpeed * dt);
                    if (next >= marquee.cycleWidth)
                        next -= marquee.cycleWidth;
                    marquee.offset = next;
                }
            }

            // No modo economia a fita para e volta pro começo, em vez de
            // congelar no meio de uma ação cortada. Mesma lógica do resto do
            // rice, que desliga sombra e blur pra jogar.
            onVisibleChanged: if (!visible)
                offset = 0

            Connections {
                target: GlobalSettings
                function onIsPowerSaverEnabledChanged() {
                    if (GlobalSettings.isPowerSaverEnabled)
                        resetOffset.start();
                }
            }

            NumberAnimation {
                id: resetOffset
                target: marquee
                property: "offset"
                to: 0
                duration: Theme.animations.duration.verySlow
                easing.type: Theme.animations.easing.outCubic
            }
        }

        // Lado a lado: reparte o vão igualmente entre os tickers.
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            spacing: 0
            visible: StocksService.displayMode === "sideBySide" && root.visibleSymbols.length > 0

            Repeater {
                id: cells
                model: StocksService.displayMode === "sideBySide" ? root.visibleSymbols : []

                delegate: RowLayout {
                    required property string modelData
                    required property int index

                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 0

                    StockCell {
                        symbol: parent.modelData
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                    }

                    // Divisória entre as células, no mesmo peso do resto da barra.
                    StyledRectangle {
                        visible: parent.index < cells.count - 1
                        Layout.preferredWidth: 1
                        Layout.preferredHeight: Theme.sizes.barModuleBaseHeight * 0.45
                        Layout.alignment: Qt.AlignVCenter
                        baseRadius: width / 2
                        color: Theme.colors.borderFrameDim
                    }
                }
            }
        }

        // Rotação: um ticker por vez, centrado.
        StockCell {
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            visible: StocksService.displayMode === "rotate" && root.visibleSymbols.length > 0
            symbol: root.rotatingSymbol
            centered: true

            // Pontinhos de posição, só quando há mais de um.
            Row {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 3
                visible: root.visibleSymbols.length > 1

                Repeater {
                    model: root.visibleSymbols.length

                    StyledRectangle {
                        required property int index
                        width: 4
                        height: 4
                        baseRadius: 2
                        color: Theme.colors.textPrimary
                        opacity: index === (root.rotateIndex % root.visibleSymbols.length) ? 0.9 : 0.25
                    }
                }
            }
        }
    }

    expandedContent: StocksPopup {
        upColor: root.upColor
        downColor: root.downColor
        flatColor: root.flatColor
        islandRadius: root.radius
    }

    // ------------------------------------------------------ entrada da fita
    /** Uma ação na fita: a célula em largura natural, o respiro e a divisória
     *  que separa da próxima. */
    component MarqueeEntry: Item {
        id: entry

        property string symbol: ""
        readonly property int gap: 34

        implicitWidth: entryCell.implicitWidth + entry.gap

        StockCell {
            id: entryCell
            symbol: entry.symbol
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: implicitWidth
        }

        StyledRectangle {
            anchors.right: parent.right
            anchors.rightMargin: (entry.gap / 2) - 0.5
            anchors.verticalCenter: parent.verticalCenter
            implicitWidth: 1
            implicitHeight: Theme.sizes.barModuleBaseHeight * 0.45
            baseRadius: width / 2
            color: Theme.colors.borderFrameDim
        }
    }

    // --------------------------------------------------------------- célula
    /** Um ticker na ilha: ponto de pregão, nome, preço, variação, e as
     *  estatísticas que o usuário marcou no popup. */
    component StockCell: Item {
        id: cell

        required property string symbol
        property bool centered: false

        readonly property var quote: StocksService.quotes[cell.symbol] ?? null
        readonly property var change: StocksService.changeOf(cell.symbol)
        readonly property string currency: cell.quote?.currency ?? ""
        readonly property bool hasData: !!cell.quote
        readonly property bool marketOpen: cell.quote?.marketState === "open"

        // Dado velho ou sem conexão: mostra o último valor, esmaecido. Nunca
        // apaga o número — sumir com ele é pior que mostrá-lo apagado.
        readonly property bool dimmed: !cell.hasData || StocksService.stale

        // Tira o sufixo de bolsa: na ilha "PETR4" basta.
        readonly property string shortSymbol: cell.symbol.replace(/\.(SA|TO|L|PA|DE|MX)$/, "")

        readonly property var extraStats: {
            const q = cell.quote;
            if (!q)
                return [];
            const out = [];
            const c = cell.change;
            if (StocksService.isStatEnabled("changeAbs") && c)
                out.push(StocksService.fmtSignedPrice(c.abs, cell.currency, StocksService.priceDecimals(cell.symbol)));
            if (StocksService.isStatEnabled("open"))
                out.push("abt " + StocksService.fmtNumber(q.open));
            if (StocksService.isStatEnabled("previousClose"))
                out.push("ant " + StocksService.fmtNumber(q.previousClose));
            if (StocksService.isStatEnabled("dayRange"))
                out.push(`${StocksService.fmtNumber(q.dayLow)}–${StocksService.fmtNumber(q.dayHigh)}`);
            if (StocksService.isStatEnabled("periodRange")) {
                const h = StocksService.history[cell.symbol];
                if (h)
                    out.push(`per ${StocksService.fmtNumber(h.periodLow)}–${StocksService.fmtNumber(h.periodHigh)}`);
            }
            if (StocksService.isStatEnabled("week52")) {
                const h = StocksService.history[cell.symbol];
                if (h && typeof h.week52Low === "number")
                    out.push(`52s ${StocksService.fmtNumber(h.week52Low)}–${StocksService.fmtNumber(h.week52High)}`);
            }
            if (StocksService.isStatEnabled("volume"))
                out.push("vol " + StocksService.fmtVolume(q.volume));
            if (StocksService.isStatEnabled("updatedAt"))
                out.push(StocksService.fmtClock(q.fetchedAt));
            return out;
        }

        readonly property bool showSparkline: StocksService.isStatEnabled("sparkline") && StocksService.seriesOf(cell.symbol).length >= 2

        opacity: cell.dimmed ? 0.45 : 1

        Behavior on opacity {
            NumberAnimation {
                duration: Theme.animations.duration.slow
                easing.type: Theme.animations.easing.outQuad
            }
        }

        // Largura natural do conteúdo. É o que o carrossel usa pra dar a cada
        // ação o espaço que ela precisa, em vez de repartir o vão igualmente e
        // espremer todo mundo (no modo lado a lado, com 4 tickers, a sparkline
        // chegava a sumir).
        implicitWidth: cellContent.implicitWidth

        RowLayout {
            id: cellContent
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: cell.centered ? undefined : parent.left
            anchors.horizontalCenter: cell.centered ? parent.horizontalCenter : undefined
            width: Math.min(implicitWidth, parent.width)
            spacing: 6

            // Pregão aberto/fechado. Discreto de propósito: 5px, e só o
            // preenchimento muda.
            StyledRectangle {
                Layout.alignment: Qt.AlignVCenter
                implicitWidth: 5
                implicitHeight: 5
                baseRadius: 2.5
                color: cell.marketOpen ? root.upColor : "transparent"
                border.width: 1
                border.color: cell.marketOpen ? root.upColor : Theme.colors.textMuted

                Behavior on color {
                    ColorAnimation {
                        duration: Theme.animations.duration.slow
                    }
                }
            }

            StyledText {
                text: cell.shortSymbol
                font.family: Theme.fontFamilies.main
                font.pixelSize: Theme.fontPixelSizes.small
                font.weight: Font.DemiBold
                color: Theme.colors.textBright
                elide: Text.ElideNone
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0

                RowLayout {
                    spacing: 5

                    StyledText {
                        text: StocksService.fmtPrice(cell.quote?.price, cell.currency)
                        font.family: Theme.fontFamilies.main
                        font.pixelSize: Theme.fontPixelSizes.small
                        color: Theme.colors.textPrimary
                        elide: Text.ElideNone
                    }

                    StyledText {
                        text: `${StocksService.arrowOf(cell.change)} ${StocksService.fmtPct(cell.change?.pct)}`
                        font.family: Theme.fontFamilies.main
                        font.pixelSize: Theme.fontPixelSizes.small
                        font.weight: Font.Medium
                        color: root.colorForChange(cell.change)
                        elide: Text.ElideNone
                    }
                }

                // Segunda linha só existe se o usuário marcou alguma estatística.
                StyledText {
                    Layout.fillWidth: true
                    visible: cell.extraStats.length > 0
                    text: cell.extraStats.join("  ·  ")
                    font.family: Theme.fontFamilies.main
                    font.pixelSize: Theme.fontPixelSizes.smallest
                    color: Theme.colors.textMuted
                    horizontalAlignment: Text.AlignLeft
                    elide: Text.ElideRight
                }
            }

            StocksSparkline {
                visible: cell.showSparkline
                Layout.preferredWidth: 46
                // Sem o minimumWidth o RowLayout espreme a sparkline até zero
                // quando há muitos tickers (com 4 ela sumia por completo), já
                // que o texto ao lado pede mais espaço do que a célula tem.
                // Quem cede é o texto das estatísticas, que tem elide.
                Layout.minimumWidth: cell.showSparkline ? 46 : 0
                Layout.preferredHeight: Theme.sizes.barModuleBaseHeight * 0.5
                Layout.alignment: Qt.AlignVCenter
                series: cell.showSparkline ? StocksService.seriesOf(cell.symbol) : []
                lineColor: root.colorForChange(cell.change)
            }
        }
    }
}
