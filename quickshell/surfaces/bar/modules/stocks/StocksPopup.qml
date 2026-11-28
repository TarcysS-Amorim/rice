pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs
import qs.services
import qs.components
import "../../../../lib/ColorUtils.js" as ColorUtils

/**
 * Popup da ilha de bolsa — é o `expandedContent` do BarModule, igual aos
 * outros popups da barra.
 *
 * Duas abas pra caber sem apertar: "Tickers" (lista completa, com todas as
 * estatísticas sempre visíveis, como pedido) e "Ajustes" (período, modo de
 * exibição, intervalos e os toggles que decidem o que vai pra ilha).
 */
Item {
    id: root

    // Vêm da ilha pra que os dois pintem alta e queda exatamente igual.
    property color upColor: Theme.colors.success
    property color downColor: Theme.colors.error
    property color flatColor: Theme.colors.textSecondary
    /** Raio da ilha, pra arredondar os cantos de cima do cabeçalho junto. */
    property real islandRadius: Theme.rounding.large

    property int currentTab: 0
    property string feedback: ""
    property bool feedbackOk: false

    readonly property int pad: 8

    function colorForChange(change) {
        if (!change || Math.abs(change.pct) < 0.005)
            return root.flatColor;
        return change.pct > 0 ? root.upColor : root.downColor;
    }

    // O BarModule tem um MouseArea que fecha a ilha; aqui dentro o clique é do
    // conteúdo. Mesmo truque do Weather.
    MouseArea {
        anchors.fill: parent
        onClicked: mouse => mouse.accepted = false
    }

    Connections {
        target: StocksService
        function onValidationFinished(ok, symbol, message) {
            root.feedbackOk = ok;
            root.feedback = ok ? `${symbol} adicionado (${message})` : (symbol ? `${symbol}: ${message}` : message);
            if (ok)
                tickerField.clear();
            feedbackTimer.restart();
        }
    }

    Timer {
        id: feedbackTimer
        interval: 6000
        onTriggered: root.feedback = ""
    }

    // ------------------------------------------------------------- peças base
    component Card: StyledRectangle {
        baseRadius: Theme.rounding.unsharpen
        color: ColorUtils.transparentize(Theme.colors.white, 0.05)
        border.color: ColorUtils.transparentize(Theme.colors.white, 0.12)
        border.width: GlobalSettings.enableBorders ? 1 : 0
    }

    component SectionLabel: StyledText {
        font.family: Theme.fontFamilies.main
        font.pixelSize: Theme.fontPixelSizes.smaller
        font.weight: Font.DemiBold
        color: Theme.colors.textSecondary
        horizontalAlignment: Text.AlignLeft
    }

    /** Rótulo em cima, valor embaixo — usado na grade de estatísticas. */
    component StatBox: ColumnLayout {
        property string label: ""
        property string value: "—"
        property color valueColor: Theme.colors.textPrimary
        spacing: 0

        StyledText {
            Layout.fillWidth: true
            text: parent.label
            font.family: Theme.fontFamilies.main
            font.pixelSize: Theme.fontPixelSizes.smallest
            color: Theme.colors.textMuted
            horizontalAlignment: Text.AlignLeft
            elide: Text.ElideRight
        }

        StyledText {
            Layout.fillWidth: true
            text: parent.value
            font.family: Theme.fontFamilies.main
            font.pixelSize: Theme.fontPixelSizes.smaller
            font.weight: Font.Medium
            color: parent.valueColor
            horizontalAlignment: Text.AlignLeft
            elide: Text.ElideRight
        }
    }

    // ------------------------------------------------------------------ corpo
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: root.pad
        spacing: root.pad

        // ---------------------------------------------------------- cabeçalho
        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: 6
            Layout.rightMargin: 2
            spacing: 8

            MaterialSymbol {
                iconName: "trending_up"
                iconSize: Theme.fontPixelSizes.larger
                color: Theme.colors.textBright
            }

            StyledText {
                text: "Bolsa"
                font.family: Theme.fontFamilies.main
                font.pixelSize: Theme.fontPixelSizes.normal
                font.weight: Font.DemiBold
                color: Theme.colors.textBright
            }

            Item {
                Layout.fillWidth: true
            }

            // Estado agregado: aberto se qualquer mercado da lista está aberto.
            RowLayout {
                spacing: 5

                StyledRectangle {
                    implicitWidth: 6
                    implicitHeight: 6
                    baseRadius: 3
                    color: StocksService.sessionOpen ? root.upColor : "transparent"
                    border.width: 1
                    border.color: StocksService.sessionOpen ? root.upColor : Theme.colors.textMuted
                }

                StyledText {
                    text: StocksService.sessionLabel
                    font.family: Theme.fontFamilies.main
                    font.pixelSize: Theme.fontPixelSizes.smaller
                    color: Theme.colors.textSecondary
                }
            }

            StyledIconButton {
                implicitWidth: 26
                implicitHeight: 26
                iconName: StocksService.loading ? "progress_activity" : "refresh"
                iconSize: 16
                alwaysShowBackground: false
                enabled: !StocksService.loading
                onClicked: {
                    StocksService.refreshQuotes();
                    StocksService.refreshHistory(true);
                }
            }
        }

        StyledTabBar {
            Layout.fillWidth: true
            entries: ["Tickers", "Ajustes"]
            currentIndex: root.currentTab
            iconName: entry => entry === "Tickers" ? "list" : "tune"
            entryText: entry => entry
            onClicked: index => root.currentTab = index
        }

        // ----------------------------------------------------- aba 1: tickers
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: root.currentTab === 0
            spacing: root.pad

            // Campo de adicionar, com validação antes de salvar.
            Card {
                Layout.fillWidth: true
                implicitHeight: 38

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 4
                    spacing: 6

                    MaterialSymbol {
                        iconName: "add"
                        iconSize: 18
                        color: Theme.colors.textMuted
                    }

                    StyledTextField {
                        id: tickerField
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        placeholderText: "PETR4, AAPL, ^BVSP, BTC-USD…"
                        font.pixelSize: Theme.fontPixelSizes.small
                        onAccepted: StocksService.validateAndAdd(text)
                    }

                    StyledIconButton {
                        implicitWidth: 28
                        implicitHeight: 28
                        iconName: "check"
                        iconSize: 17
                        enabled: tickerField.text.trim().length > 0
                        onClicked: StocksService.validateAndAdd(tickerField.text)
                    }
                }
            }

            // Erro ou confirmação da validação.
            StyledText {
                Layout.fillWidth: true
                Layout.leftMargin: 6
                visible: root.feedback !== ""
                text: root.feedback
                font.family: Theme.fontFamilies.main
                font.pixelSize: Theme.fontPixelSizes.smaller
                color: root.feedbackOk ? root.upColor : root.downColor
                horizontalAlignment: Text.AlignLeft
                wrapMode: Text.WordWrap
            }

            StyledText {
                Layout.fillWidth: true
                Layout.topMargin: 20
                visible: StocksService.tickers.length === 0
                text: "Nenhum ticker ainda.\nAdicione um acima para começar."
                font.family: Theme.fontFamilies.main
                font.pixelSize: Theme.fontPixelSizes.small
                color: Theme.colors.textMuted
                horizontalAlignment: Text.AlignHCenter
            }

            StyledListView {
                id: tickerList
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 6
                model: StocksService.symbols
                animationsEnabled: false

                delegate: Card {
                    id: tickerCard
                    required property string modelData
                    required property int index

                    readonly property string symbol: tickerCard.modelData
                    readonly property var quote: StocksService.quotes[tickerCard.symbol] ?? null
                    readonly property var hist: StocksService.history[tickerCard.symbol] ?? null
                    readonly property var change: StocksService.changeOf(tickerCard.symbol)
                    readonly property string currency: tickerCard.quote?.currency ?? ""
                    readonly property string overridePeriod: StocksService.perTickerPeriod[tickerCard.symbol] ?? ""

                    width: tickerList.width - (tickerList.showScrollBar ? tickerList.scrollBarWidth + 2 : 0)
                    implicitHeight: cardColumn.implicitHeight + 20

                    ColumnLayout {
                        id: cardColumn
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 6

                        // Linha 1: identificação e ações
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            StyledRectangle {
                                Layout.alignment: Qt.AlignVCenter
                                implicitWidth: 6
                                implicitHeight: 6
                                baseRadius: 3
                                color: tickerCard.quote?.marketState === "open" ? root.upColor : "transparent"
                                border.width: 1
                                border.color: tickerCard.quote?.marketState === "open" ? root.upColor : Theme.colors.textMuted
                            }

                            StyledText {
                                text: tickerCard.symbol
                                font.family: Theme.fontFamilies.main
                                font.pixelSize: Theme.fontPixelSizes.small
                                font.weight: Font.DemiBold
                                color: Theme.colors.textBright
                            }

                            StyledText {
                                Layout.fillWidth: true
                                text: tickerCard.quote?.longName ?? ""
                                font.family: Theme.fontFamilies.main
                                font.pixelSize: Theme.fontPixelSizes.smallest
                                color: Theme.colors.textMuted
                                horizontalAlignment: Text.AlignLeft
                                elide: Text.ElideRight
                            }

                            // Período próprio deste ticker (vazio = segue o global)
                            StyledRectangle {
                                Layout.alignment: Qt.AlignVCenter
                                implicitWidth: periodChip.implicitWidth + 14
                                implicitHeight: 20
                                baseRadius: height / 2
                                color: tickerCard.overridePeriod ? ColorUtils.transparentize(Theme.colors.primary, 0.25) : "transparent"
                                border.width: 1
                                border.color: tickerCard.overridePeriod ? ColorUtils.transparentize(Theme.colors.primary, 0.6) : Theme.colors.borderFrameDim

                                StyledText {
                                    id: periodChip
                                    anchors.centerIn: parent
                                    text: StocksService.labelOfPeriod(StocksService.periodOf(tickerCard.symbol))
                                    font.family: Theme.fontFamilies.main
                                    font.pixelSize: Theme.fontPixelSizes.smallest
                                    font.weight: Font.DemiBold
                                    color: tickerCard.overridePeriod ? Theme.colors.textBright : Theme.colors.textSecondary
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    // Avança pelos períodos; ao dar a volta, volta a seguir o global.
                                    onClicked: {
                                        const ids = StocksService.periods.map(p => p.id);
                                        const cur = StocksService.periodOf(tickerCard.symbol);
                                        const next = ids[(ids.indexOf(cur) + 1) % ids.length];
                                        StocksService.setTickerPeriod(tickerCard.symbol, next === StocksService.period ? "" : next);
                                    }
                                }
                            }

                            StyledIconButton {
                                implicitWidth: 22
                                implicitHeight: 22
                                iconName: "keyboard_arrow_up"
                                iconSize: 16
                                enabled: tickerCard.index > 0
                                onClicked: StocksService.moveTicker(tickerCard.index, tickerCard.index - 1)
                            }

                            StyledIconButton {
                                implicitWidth: 22
                                implicitHeight: 22
                                iconName: "keyboard_arrow_down"
                                iconSize: 16
                                enabled: tickerCard.index < StocksService.symbols.length - 1
                                onClicked: StocksService.moveTicker(tickerCard.index, tickerCard.index + 1)
                            }

                            StyledIconButton {
                                implicitWidth: 22
                                implicitHeight: 22
                                iconName: "close"
                                iconSize: 15
                                color: root.downColor
                                onClicked: StocksService.removeTicker(tickerCard.symbol)
                            }
                        }

                        // Linha 2: preço, variação e sparkline
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            StyledText {
                                text: StocksService.fmtPrice(tickerCard.quote?.price, tickerCard.currency)
                                font.family: Theme.fontFamilies.main
                                font.pixelSize: Theme.fontPixelSizes.large
                                font.weight: Font.Medium
                                color: Theme.colors.textBright
                            }

                            StyledText {
                                text: `${StocksService.arrowOf(tickerCard.change)} ${StocksService.fmtSignedPrice(tickerCard.change?.abs, tickerCard.currency, StocksService.priceDecimals(tickerCard.symbol))}  (${StocksService.fmtSignedPct(tickerCard.change?.pct)})`
                                font.family: Theme.fontFamilies.main
                                font.pixelSize: Theme.fontPixelSizes.smaller
                                font.weight: Font.Medium
                                color: root.colorForChange(tickerCard.change)
                            }

                            Item {
                                Layout.fillWidth: true
                            }

                            StocksSparkline {
                                Layout.preferredWidth: 110
                                Layout.preferredHeight: 30
                                Layout.alignment: Qt.AlignVCenter
                                series: StocksService.seriesOf(tickerCard.symbol)
                                lineColor: root.colorForChange(tickerCard.change)
                                showBaseline: true
                                baselineValue: tickerCard.change ? tickerCard.change.base : NaN
                            }
                        }

                        StyledRectangle {
                            Layout.fillWidth: true
                            Layout.topMargin: 2
                            implicitHeight: 1
                            color: Theme.colors.borderFrameDim
                        }

                        // Grade de estatísticas — no popup aparecem todas, sempre.
                        GridLayout {
                            Layout.fillWidth: true
                            columns: 4
                            columnSpacing: 10
                            rowSpacing: 6

                            StatBox {
                                Layout.fillWidth: true
                                label: "Abertura"
                                value: StocksService.fmtNumber(tickerCard.quote?.open)
                            }

                            StatBox {
                                Layout.fillWidth: true
                                label: "Fech. anterior"
                                value: StocksService.fmtNumber(tickerCard.quote?.previousClose)
                            }

                            StatBox {
                                Layout.fillWidth: true
                                label: "Máx/mín do dia"
                                value: `${StocksService.fmtNumber(tickerCard.quote?.dayLow)} – ${StocksService.fmtNumber(tickerCard.quote?.dayHigh)}`
                            }

                            StatBox {
                                Layout.fillWidth: true
                                label: "Volume"
                                value: StocksService.fmtVolume(tickerCard.quote?.volume)
                            }

                            StatBox {
                                Layout.fillWidth: true
                                label: `Máx/mín ${StocksService.labelOfPeriod(StocksService.periodOf(tickerCard.symbol))}`
                                value: tickerCard.hist ? `${StocksService.fmtNumber(tickerCard.hist.periodLow)} – ${StocksService.fmtNumber(tickerCard.hist.periodHigh)}` : "—"
                            }

                            StatBox {
                                Layout.fillWidth: true
                                Layout.columnSpan: 2
                                label: "Máx/mín de 52 semanas"
                                value: (tickerCard.hist && typeof tickerCard.hist.week52Low === "number") ? `${StocksService.fmtNumber(tickerCard.hist.week52Low)} – ${StocksService.fmtNumber(tickerCard.hist.week52High)}` : "—"
                            }

                            StatBox {
                                Layout.fillWidth: true
                                label: "Atualizado"
                                value: StocksService.fmtClock(tickerCard.quote?.fetchedAt)
                                valueColor: StocksService.stale ? root.downColor : Theme.colors.textPrimary
                            }
                        }

                        // Só aparece quando o Yahoo falhou e o brapi assumiu.
                        StyledText {
                            Layout.fillWidth: true
                            visible: !!tickerCard.quote?.degraded
                            text: `via brapi.dev — Yahoo: ${tickerCard.quote?.degraded ?? ""}`
                            font.family: Theme.fontFamilies.main
                            font.pixelSize: Theme.fontPixelSizes.smallest
                            color: Theme.colors.warning
                            horizontalAlignment: Text.AlignLeft
                            elide: Text.ElideRight
                        }
                    }
                }
            }

            StyledText {
                Layout.fillWidth: true
                Layout.leftMargin: 6
                visible: StocksService.lastError !== ""
                text: StocksService.lastError
                font.family: Theme.fontFamilies.main
                font.pixelSize: Theme.fontPixelSizes.smallest
                color: Theme.colors.warning
                horizontalAlignment: Text.AlignLeft
                elide: Text.ElideRight
            }
        }

        // ----------------------------------------------------- aba 2: ajustes
        Flickable {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: root.currentTab === 1
            contentWidth: width
            contentHeight: settingsColumn.implicitHeight
            clip: true
            flickableDirection: Flickable.VerticalFlick

            ColumnLayout {
                id: settingsColumn
                width: parent.width
                spacing: 10

                SectionLabel {
                    Layout.fillWidth: true
                    Layout.leftMargin: 6
                    text: "Período"
                }

                StyledSelector {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 30
                    entries: StocksService.periods
                    currentIndex: Math.max(0, StocksService.periods.findIndex(p => p.id === StocksService.period))
                    displayText: entry => entry.label
                    onClicked: StocksService.setPeriod(StocksService.periods[currentIndex].id)
                }

                StyledText {
                    Layout.fillWidth: true
                    Layout.leftMargin: 6
                    text: "A variação é o preço de agora contra o fechamento do início do período. No 1D, contra o fechamento anterior."
                    font.family: Theme.fontFamilies.main
                    font.pixelSize: Theme.fontPixelSizes.smallest
                    color: Theme.colors.textMuted
                    horizontalAlignment: Text.AlignLeft
                    wrapMode: Text.WordWrap
                }

                SectionLabel {
                    Layout.fillWidth: true
                    Layout.leftMargin: 6
                    Layout.topMargin: 4
                    text: "Exibição na ilha"
                }

                StyledSelector {
                    id: modeSelector
                    readonly property var modes: ["marquee", "sideBySide", "rotate"]

                    Layout.fillWidth: true
                    Layout.preferredHeight: 30
                    entries: [
                        {
                            id: "marquee",
                            label: "Carrossel"
                        },
                        {
                            id: "sideBySide",
                            label: "Lado a lado"
                        },
                        {
                            id: "rotate",
                            label: "Rotação"
                        }
                    ]
                    currentIndex: Math.max(0, modeSelector.modes.indexOf(StocksService.displayMode))
                    displayText: entry => entry.label
                    onClicked: {
                        StocksService.displayMode = modeSelector.modes[currentIndex];
                        StocksService.save();
                    }
                }

                StyledText {
                    Layout.fillWidth: true
                    Layout.leftMargin: 6
                    visible: StocksService.displayMode === "sideBySide"
                    text: "No lado a lado o vão é repartido em partes iguais, então com muitos tickers o texto é cortado. O carrossel dá a cada ação a largura que ela precisa."
                    font.family: Theme.fontFamilies.main
                    font.pixelSize: Theme.fontPixelSizes.smallest
                    color: Theme.colors.textMuted
                    horizontalAlignment: Text.AlignLeft
                    wrapMode: Text.WordWrap
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: 6
                    Layout.rightMargin: 6
                    visible: StocksService.displayMode === "marquee"
                    spacing: 8

                    StyledText {
                        Layout.fillWidth: true
                        text: "Velocidade"
                        font.family: Theme.fontFamilies.main
                        font.pixelSize: Theme.fontPixelSizes.smaller
                        color: Theme.colors.textPrimary
                        horizontalAlignment: Text.AlignLeft
                    }

                    StyledSelector {
                        id: speedSelector
                        readonly property var speeds: [12, 22, 35, 55]

                        Layout.preferredWidth: 260
                        Layout.preferredHeight: 26
                        entries: [
                            {
                                v: 12,
                                label: "Lenta"
                            },
                            {
                                v: 22,
                                label: "Devagar"
                            },
                            {
                                v: 35,
                                label: "Média"
                            },
                            {
                                v: 55,
                                label: "Rápida"
                            }
                        ]
                        currentIndex: Math.max(0, speedSelector.speeds.indexOf(StocksService.marqueeSpeed))
                        displayText: entry => entry.label
                        onClicked: {
                            StocksService.marqueeSpeed = speedSelector.speeds[currentIndex];
                            StocksService.save();
                        }
                    }
                }

                StyledText {
                    Layout.fillWidth: true
                    Layout.leftMargin: 6
                    visible: StocksService.displayMode === "marquee"
                    text: "A fita para com o mouse em cima, em tela cheia e no modo economia. A roda do mouse empurra ela na mão."
                    font.family: Theme.fontFamilies.main
                    font.pixelSize: Theme.fontPixelSizes.smallest
                    color: Theme.colors.textMuted
                    horizontalAlignment: Text.AlignLeft
                    wrapMode: Text.WordWrap
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: 6
                    Layout.rightMargin: 6
                    visible: StocksService.displayMode === "rotate"
                    spacing: 8

                    StyledText {
                        Layout.fillWidth: true
                        text: "Troca a cada"
                        font.family: Theme.fontFamilies.main
                        font.pixelSize: Theme.fontPixelSizes.smaller
                        color: Theme.colors.textPrimary
                        horizontalAlignment: Text.AlignLeft
                    }

                    StyledSelector {
                        Layout.preferredWidth: 200
                        Layout.preferredHeight: 26
                        entries: [4, 6, 10, 15]
                        currentIndex: Math.max(0, [4, 6, 10, 15].indexOf(StocksService.rotateSeconds))
                        displayText: entry => `${entry}s`
                        onClicked: {
                            StocksService.rotateSeconds = [4, 6, 10, 15][currentIndex];
                            StocksService.save();
                        }
                    }
                }

                SectionLabel {
                    Layout.fillWidth: true
                    Layout.leftMargin: 6
                    Layout.topMargin: 4
                    text: "Intervalo de atualização"
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: 6
                    Layout.rightMargin: 6
                    spacing: 8

                    StyledText {
                        Layout.fillWidth: true
                        text: "Mercado aberto"
                        font.family: Theme.fontFamilies.main
                        font.pixelSize: Theme.fontPixelSizes.smaller
                        color: Theme.colors.textPrimary
                        horizontalAlignment: Text.AlignLeft
                    }

                    StyledSelector {
                        Layout.preferredWidth: 200
                        Layout.preferredHeight: 26
                        entries: [30, 45, 60]
                        currentIndex: Math.max(0, [30, 45, 60].indexOf(StocksService.refreshOpenSeconds))
                        displayText: entry => `${entry}s`
                        onClicked: {
                            StocksService.refreshOpenSeconds = [30, 45, 60][currentIndex];
                            StocksService.save();
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: 6
                    Layout.rightMargin: 6
                    spacing: 8

                    StyledText {
                        Layout.fillWidth: true
                        text: "Mercado fechado"
                        font.family: Theme.fontFamilies.main
                        font.pixelSize: Theme.fontPixelSizes.smaller
                        color: Theme.colors.textPrimary
                        horizontalAlignment: Text.AlignLeft
                    }

                    StyledSelector {
                        Layout.preferredWidth: 200
                        Layout.preferredHeight: 26
                        entries: [300, 900, 1800]
                        currentIndex: Math.max(0, [300, 900, 1800].indexOf(StocksService.refreshClosedSeconds))
                        displayText: entry => `${Math.round(entry / 60)} min`
                        onClicked: {
                            StocksService.refreshClosedSeconds = [300, 900, 1800][currentIndex];
                            StocksService.save();
                        }
                    }
                }

                SectionLabel {
                    Layout.fillWidth: true
                    Layout.leftMargin: 6
                    Layout.topMargin: 4
                    text: "Estatísticas na ilha"
                }

                StyledText {
                    Layout.fillWidth: true
                    Layout.leftMargin: 6
                    text: "No popup aparecem todas. O que marcar aqui também vai para a ilha."
                    font.family: Theme.fontFamilies.main
                    font.pixelSize: Theme.fontPixelSizes.smallest
                    color: Theme.colors.textMuted
                    horizontalAlignment: Text.AlignLeft
                    wrapMode: Text.WordWrap
                }

                Repeater {
                    model: StocksService.statDefs

                    delegate: RowLayout {
                        required property var modelData

                        Layout.fillWidth: true
                        Layout.leftMargin: 6
                        Layout.rightMargin: 6
                        spacing: 8

                        StyledText {
                            Layout.fillWidth: true
                            text: parent.modelData.label
                            font.family: Theme.fontFamilies.main
                            font.pixelSize: Theme.fontPixelSizes.smaller
                            color: Theme.colors.textPrimary
                            horizontalAlignment: Text.AlignLeft
                        }

                        StyledSwitch {
                            implicitWidth: 44
                            implicitHeight: 22
                            checked: StocksService.isStatEnabled(parent.modelData.id)
                            onClicked: StocksService.toggleStat(parent.modelData.id)
                        }
                    }
                }

                Item {
                    Layout.preferredHeight: 4
                }
            }
        }
    }
}
