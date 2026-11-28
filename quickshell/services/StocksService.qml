pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs
import "../lib/StringUtils.js" as StringUtils

/**
 * Serviço da ilha de bolsa.
 *
 * Divisão de trabalho com o scripts/stocks_fetcher.py:
 *   - `--quote`   é barato e roda no intervalo curto. Traz só o que muda:
 *                 preço, abertura, máx/mín do dia, volume, pregão.
 *   - `--history` é caro (uma a duas requisições por ticker) e fica em CACHE.
 *                 Só volta a rodar quando o período muda, quando a lista de
 *                 tickers muda ou quando o cache vence.
 *
 * A variação do período sai de (preço de agora) vs (periodPreviousClose do
 * cache), então o número continua correto a cada atualização curta sem
 * precisar rebaixar o histórico.
 *
 * Persistência: ~/.local/state/quickshell/stocks.json, nunca no diretório da
 * config. Arquivo inexistente ou corrompido cai nos padrões sem reclamar.
 */
Singleton {
    id: root

    // ---------------------------------------------------------------- estado
    // Preferências (persistidas)
    property var tickers: ["PETR4", "VALE3", "^BVSP", "BTC-USD"]
    property string period: "1d"
    property var perTickerPeriod: ({})          // { "PETR4.SA": "1y" }
    property var enabledStats: ["changeAbs", "sparkline"]
    property string displayMode: "marquee"      // "marquee" | "sideBySide" | "rotate"
    property int rotateSeconds: 6
    // Velocidade do carrossel em pixels por segundo. 22 é o "devagar" pedido:
    // uma volta completa com 4 tickers leva uns 45 s.
    property int marqueeSpeed: 22
    property int refreshOpenSeconds: 45
    property int refreshClosedSeconds: 900

    // Dados vivos (não persistidos)
    property var quotes: ({})                   // símbolo -> item de --quote
    property var history: ({})                  // símbolo -> item de --history
    property bool loading: false
    property bool historyLoading: false
    property string lastError: ""
    property int lastQuoteAt: 0

    readonly property var periods: [
        { id: "1d", label: "1D" },
        { id: "1w", label: "1S" },
        { id: "1mo", label: "1M" },
        { id: "3mo", label: "3M" },
        { id: "6mo", label: "6M" },
        { id: "ytd", label: "YTD" },
        { id: "1y", label: "1A" },
        { id: "2y", label: "2A" },
        { id: "5y", label: "5A" },
        { id: "10y", label: "10A" }
    ]

    readonly property var statDefs: [
        // A variação em % não entra aqui: ela é parte fixa do formato compacto
        // da ilha ("PETR4 R$ 38,12 ▲ 1,84%"), então um toggle pra ela seria um
        // controle sem efeito. No popup ela também aparece sempre.
        { id: "changeAbs", label: "Variação em R$" },
        { id: "open", label: "Abertura" },
        { id: "previousClose", label: "Fechamento anterior" },
        { id: "dayRange", label: "Máx/mín do dia" },
        { id: "periodRange", label: "Máx/mín do período" },
        { id: "week52", label: "Máx/mín de 52 semanas" },
        { id: "volume", label: "Volume" },
        { id: "sparkline", label: "Mini gráfico" },
        { id: "updatedAt", label: "Última atualização" }
    ]

    // Símbolos normalizados na mesma ordem dos tickers. O .SA é decidido no
    // Python; aqui a regra é repetida só pra indexar os mapas sem esperar a
    // primeira resposta chegar.
    readonly property var symbols: root.tickers.map(t => root.normalize(t))

    // Usado pelo INTERVALO de atualização: se tem cripto na lista, ela se mexe
    // de madrugada e vale continuar atualizando rápido.
    readonly property bool anyMarketOpen: root.symbols.some(s => root.quotes[s]?.marketState === "open")

    // Usado pelo RÓTULO de pregão, que é outra pergunta. Cripto não tem sessão,
    // então entrar na conta faria o cabeçalho dizer "Mercado aberto" de
    // madrugada com a B3 fechada só porque havia um BTC na lista.
    readonly property var _sessionSymbols: root.symbols.filter(s => {
        const q = root.quotes[s];
        return q && (q.instrumentType || "").toUpperCase() !== "CRYPTOCURRENCY" && q.marketState !== "unknown";
    })
    readonly property bool sessionOpen: root._sessionSymbols.some(s => root.quotes[s].marketState === "open")
    readonly property string sessionLabel: {
        if (root.symbols.length === 0)
            return "";
        if (root._sessionSymbols.length === 0)
            return "Negociação contínua";
        return root.sessionOpen ? "Mercado aberto" : "Mercado fechado";
    }

    // ------------------------------------------------------------- utilidades
    function normalize(ticker) {
        const s = String(ticker || "").trim().toUpperCase();
        if (!s)
            return "";
        if (s.includes(".") || s.includes("-") || s.includes("^") || s.includes("="))
            return s;
        return /^[A-Z]{4}\d{1,2}F?$/.test(s) ? s + ".SA" : s;
    }

    function periodOf(symbol) {
        return root.perTickerPeriod[symbol] || root.period;
    }

    function labelOfPeriod(id) {
        return root.periods.find(p => p.id === id)?.label ?? id;
    }

    function isStatEnabled(id) {
        return root.enabledStats.indexOf(id) !== -1;
    }

    function toggleStat(id) {
        const next = root.enabledStats.slice();
        const i = next.indexOf(id);
        if (i === -1)
            next.push(id);
        else
            next.splice(i, 1);
        root.enabledStats = next;
        root.save();
    }

    /** Variação do período: preço de agora vs fechamento do início do período.
     *  No 1D o fechamento do início do período É o fechamento anterior, então
     *  os dois casos caem na mesma conta sem ramificação. */
    function changeOf(symbol) {
        const q = root.quotes[symbol];
        const price = q?.price;
        if (typeof price !== "number")
            return null;

        const p = root.periodOf(symbol);
        const h = root.history[symbol];
        // Só serve o histórico do período que está em exibição; se o cache
        // ainda é de outro período, cai no fechamento anterior do dia.
        const base = (h && h.period === p && typeof h.periodPreviousClose === "number") ? h.periodPreviousClose : (typeof q.previousClose === "number" ? q.previousClose : null);
        if (base === null || base === 0)
            return null;

        return {
            abs: price - base,
            pct: ((price - base) / base) * 100,
            base: base
        };
    }

    function seriesOf(symbol) {
        const h = root.history[symbol];
        return (h && h.period === root.periodOf(symbol) && Array.isArray(h.series)) ? h.series : [];
    }

    // Relógio grosso, só pra alimentar o `stale` abaixo.
    //
    // Sem isto o `stale` não funciona: um binding QML só reavalia quando uma
    // PROPRIEDADE de que ele depende muda, e `Date.now()` é só uma chamada de
    // função — a passagem do tempo não notifica ninguém. Medido: com o buscador
    // quebrado de propósito, a ilha seguia acesa depois de 2,5 min. Este tick é
    // a dependência reativa que faltava. 15 s de granularidade é de sobra pra
    // um indicador de "dado velho", e mantém o custo perto de zero.
    property int _now: Math.floor(Date.now() / 1000)

    Timer {
        interval: 15000
        running: root.tickers.length > 0
        repeat: true
        triggeredOnStart: true
        onTriggered: root._now = Math.floor(Date.now() / 1000)
    }

    /** true quando o dado em tela já não corresponde ao intervalo configurado —
     *  a ilha usa isso pra esmaecer o último valor em vez de sumir com ele. */
    readonly property bool stale: {
        if (root.lastQuoteAt === 0)
            return false;
        const limit = (root.anyMarketOpen ? root.refreshOpenSeconds : root.refreshClosedSeconds) * 2.5;
        return (root._now - root.lastQuoteAt) > limit;
    }

    // ------------------------------------------------------------- formatação
    // Fica aqui, e não em cada superfície, pra ilha e popup escreverem número
    // do mesmo jeito. Locale pt-BR: vírgula decimal e ponto de milhar.
    readonly property var _ptBR: Qt.locale("pt_BR")

    readonly property var _currencyPrefix: ({
            BRL: "R$",
            USD: "US$",
            EUR: "€",
            GBP: "£",
            JPY: "¥"
        })

    function _decimals(v) {
        // Ação e índice não precisam de mais que 2 casas. Cripto barata precisa:
        // com 4 casas fixas a SHIB (US$ 0,00002341) apareceria como "0,0000".
        const a = Math.abs(v);
        if (a >= 1)
            return 2;
        if (a >= 0.01)
            return 4;
        if (a >= 0.0001)
            return 6;
        return 8;
    }

    function fmtNumber(v, decimals) {
        if (typeof v !== "number" || !isFinite(v))
            return "—";
        return v.toLocaleString(root._ptBR, "f", decimals === undefined ? root._decimals(v) : decimals);
    }

    /** Casas decimais do PREÇO do ticker.
     *
     *  Existe por causa da variação: derivar as casas do próprio delta faz uma
     *  alta de R$ 0,75 numa ação de R$ 40 sair como "R$ 0,7500", porque 0,75 é
     *  menor que 1 e cai na regra de cripto barata. A referência certa é o
     *  preço do papel, não o tamanho da variação. */
    function priceDecimals(symbol) {
        const p = root.quotes[symbol]?.price;
        return typeof p === "number" ? root._decimals(p) : 2;
    }

    function fmtPrice(v, currency, decimals) {
        if (typeof v !== "number" || !isFinite(v))
            return "—";
        const prefix = root._currencyPrefix[currency];
        const n = root.fmtNumber(v, decimals);
        return prefix ? `${prefix} ${n}` : (currency ? `${n} ${currency}` : n);
    }

    function fmtSignedPrice(v, currency, decimals) {
        if (typeof v !== "number" || !isFinite(v))
            return "—";
        return (v >= 0 ? "+" : "−") + root.fmtPrice(Math.abs(v), currency, decimals);
    }

    function fmtPct(v) {
        if (typeof v !== "number" || !isFinite(v))
            return "—";
        return root.fmtNumber(Math.abs(v), 2) + "%";
    }

    function fmtSignedPct(v) {
        if (typeof v !== "number" || !isFinite(v))
            return "—";
        return (v >= 0 ? "+" : "−") + root.fmtPct(v);
    }

    function fmtVolume(v) {
        if (typeof v !== "number" || !isFinite(v))
            return "—";
        if (v === 0)
            return "0";
        const units = [[1e12, "tri"], [1e9, "bi"], [1e6, "mi"], [1e3, "mil"]];
        for (const [factor, suffix] of units)
            if (v >= factor)
                return `${root.fmtNumber(v / factor, 1)} ${suffix}`;
        return root.fmtNumber(v, 0);
    }

    function fmtClock(epochSeconds) {
        if (!epochSeconds)
            return "—";
        return new Date(epochSeconds * 1000).toLocaleTimeString(root._ptBR, "HH:mm");
    }

    /** Seta de alta/queda/estável. Sem cor aqui — cor é assunto da superfície. */
    function arrowOf(change) {
        if (!change || Math.abs(change.pct) < 0.005)
            return "▬";
        return change.pct > 0 ? "▲" : "▼";
    }

    // ------------------------------------------------------------- requisições
    function refreshQuotes() {
        if (root.symbols.length === 0 || quoteProcess.running)
            return;
        root.loading = true;
        quoteProcess.exec([Paths.stocksFetcherScript.replace("file://", ""), "--quote", root.symbols.join(",")]);
    }

    /** O histórico é por período, e o período pode ser sobrescrito por ticker;
     *  então agrupa por período e dispara uma chamada por grupo. */
    function refreshHistory(force) {
        if (root.symbols.length === 0 || historyProcess.running)
            return;
        const groups = ({});
        for (const s of root.symbols) {
            const p = root.periodOf(s);
            const cached = root.history[s];
            if (!force && cached && cached.period === p && cached.ok)
                continue;
            (groups[p] = groups[p] || []).push(s);
        }
        const pending = Object.keys(groups).map(p => ({
                    period: p,
                    symbols: groups[p]
                }));
        if (pending.length === 0)
            return;
        historyProcess.queue = pending;
        root.historyLoading = true;
        root._runNextHistory();
    }

    function _runNextHistory() {
        const q = historyProcess.queue;
        if (!q || q.length === 0) {
            root.historyLoading = false;
            return;
        }
        const job = q[0];
        historyProcess.queue = q.slice(1);
        historyProcess.exec([Paths.stocksFetcherScript.replace("file://", ""), "--history", job.symbols.join(","), "--range", job.period]);
    }

    // ----------------------------------------------------------------- tickers
    signal validationFinished(bool ok, string symbol, string message)

    function validateAndAdd(ticker) {
        const t = String(ticker || "").trim();
        if (!t) {
            root.validationFinished(false, "", "Digite um ticker");
            return;
        }
        if (root.symbols.indexOf(root.normalize(t)) !== -1) {
            root.validationFinished(false, root.normalize(t), "Esse ticker já está na lista");
            return;
        }
        if (validateProcess.running) {
            root.validationFinished(false, "", "Aguarde a validação anterior");
            return;
        }
        validateProcess.candidate = t;
        validateProcess.exec([Paths.stocksFetcherScript.replace("file://", ""), "--validate", t]);
    }

    function removeTicker(symbol) {
        const i = root.symbols.indexOf(symbol);
        if (i === -1)
            return;
        const nextTickers = root.tickers.slice();
        nextTickers.splice(i, 1);
        root.tickers = nextTickers;

        const nextPer = Object.assign({}, root.perTickerPeriod);
        delete nextPer[symbol];
        root.perTickerPeriod = nextPer;

        const nq = Object.assign({}, root.quotes);
        delete nq[symbol];
        root.quotes = nq;
        const nh = Object.assign({}, root.history);
        delete nh[symbol];
        root.history = nh;

        root.save();
    }

    function moveTicker(from, to) {
        if (from === to || from < 0 || to < 0 || from >= root.tickers.length || to >= root.tickers.length)
            return;
        const next = root.tickers.slice();
        next.splice(to, 0, next.splice(from, 1)[0]);
        root.tickers = next;
        root.save();
    }

    function setPeriod(p) {
        if (root.period === p)
            return;
        root.period = p;
        root.save();
        root.refreshHistory(false);
    }

    function setTickerPeriod(symbol, p) {
        const next = Object.assign({}, root.perTickerPeriod);
        if (!p || p === root.period)
            delete next[symbol];
        else
            next[symbol] = p;
        root.perTickerPeriod = next;
        root.save();
        root.refreshHistory(false);
    }

    // ------------------------------------------------------------- processos
    Process {
        id: quoteProcess
        stdout: StdioCollector {
            onStreamFinished: {
                root.loading = false;
                const data = StringUtils.safeParse(text, null);
                if (!data) {
                    root.lastError = "resposta ilegível do buscador";
                    return;
                }
                if (!Array.isArray(data.items)) {
                    root.lastError = data.error || "sem dados";
                    return;
                }
                const next = Object.assign({}, root.quotes);
                let failures = [];
                for (const item of data.items) {
                    if (item.ok)
                        next[item.symbol] = item;
                    else if (item.symbol)
                        failures.push(`${item.symbol}: ${item.error}`);
                }
                root.quotes = next;
                root.lastError = failures.join(" · ");
                // Só conta como atualização se algo realmente entrou — senão a
                // ilha deixaria de esmaecer um dado que está velho de fato.
                if (data.items.some(i => i.ok))
                    root.lastQuoteAt = data.fetchedAt || Math.floor(Date.now() / 1000);
            }
        }
        onExited: code => {
            root.loading = false;
            if (code !== 0)
                root.lastError = `buscador saiu com ${code}`;
        }
    }

    Process {
        id: historyProcess
        property var queue: []
        stdout: StdioCollector {
            onStreamFinished: {
                const data = StringUtils.safeParse(text, null);
                if (data && Array.isArray(data.items)) {
                    const next = Object.assign({}, root.history);
                    for (const item of data.items)
                        if (item.ok)
                            next[item.symbol] = item;
                    root.history = next;
                }
            }
        }
        onExited: root._runNextHistory()
    }

    Process {
        id: validateProcess
        property string candidate: ""
        stdout: StdioCollector {
            onStreamFinished: {
                const data = StringUtils.safeParse(text, null);
                if (!data) {
                    root.validationFinished(false, "", "Resposta ilegível do buscador");
                    return;
                }
                if (!data.ok) {
                    root.validationFinished(false, data.symbol || "", data.error || "Ticker não encontrado");
                    return;
                }
                const next = root.tickers.slice();
                next.push(validateProcess.candidate.trim().toUpperCase());
                root.tickers = next;
                root.save();
                root.refreshQuotes();
                root.refreshHistory(false);
                root.validationFinished(true, data.symbol, data.shortName || data.symbol);
            }
        }
    }

    // ------------------------------------------------------------------ timers
    Timer {
        id: quoteTimer
        interval: (root.anyMarketOpen ? root.refreshOpenSeconds : root.refreshClosedSeconds) * 1000
        running: root.tickers.length > 0
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refreshQuotes()
    }

    // O histórico de período longo quase não muda; uma revalidação por hora é
    // suficiente e mantém o custo baixo.
    Timer {
        interval: 3600000
        running: root.tickers.length > 0
        repeat: true
        onTriggered: root.refreshHistory(true)
    }

    // --------------------------------------------------------------- persistir
    property bool _ready: false

    /** O que vai pro disco. Serve de fonte única pro save() e pra comparação
     *  que evita o laço "nós gravamos -> o watcher avisa -> aplicamos de novo". */
    function collectState() {
        return {
            tickers: root.tickers,
            period: root.period,
            perTickerPeriod: root.perTickerPeriod,
            enabledStats: root.enabledStats,
            displayMode: root.displayMode,
            rotateSeconds: root.rotateSeconds,
            marqueeSpeed: root.marqueeSpeed,
            refreshOpenSeconds: root.refreshOpenSeconds,
            refreshClosedSeconds: root.refreshClosedSeconds
        };
    }

    /** Aplica o que veio do arquivo, campo a campo e sempre validando: um
     *  período inventado, um stat que não existe mais ou um intervalo absurdo
     *  são descartados em vez de entrarem no estado. */
    function _applySaved(saved) {
        if (Array.isArray(saved.tickers))
            root.tickers = saved.tickers.filter(t => typeof t === "string" && t.trim());
        if (typeof saved.period === "string" && root.periods.some(p => p.id === saved.period))
            root.period = saved.period;
        if (saved.perTickerPeriod && typeof saved.perTickerPeriod === "object" && !Array.isArray(saved.perTickerPeriod))
            root.perTickerPeriod = saved.perTickerPeriod;
        if (Array.isArray(saved.enabledStats))
            root.enabledStats = saved.enabledStats.filter(s => root.statDefs.some(d => d.id === s));
        if (["marquee", "rotate", "sideBySide"].indexOf(saved.displayMode) !== -1)
            root.displayMode = saved.displayMode;
        if (typeof saved.marqueeSpeed === "number" && saved.marqueeSpeed >= 5)
            root.marqueeSpeed = Math.round(saved.marqueeSpeed);
        if (typeof saved.rotateSeconds === "number" && saved.rotateSeconds >= 2)
            root.rotateSeconds = Math.round(saved.rotateSeconds);
        if (typeof saved.refreshOpenSeconds === "number" && saved.refreshOpenSeconds >= 15)
            root.refreshOpenSeconds = Math.round(saved.refreshOpenSeconds);
        if (typeof saved.refreshClosedSeconds === "number" && saved.refreshClosedSeconds >= 60)
            root.refreshClosedSeconds = Math.round(saved.refreshClosedSeconds);
    }

    // Binding, não leitura dentro do onFileChanged: o reload() do FileView é
    // assíncrono, então chamar text() logo depois dele devolve o conteúdo
    // ANTIGO. Era uma corrida — às vezes a edição externa entrava, às vezes
    // não. Como binding, isto reavalia quando o conteúdo de fato chega.
    readonly property string _rawState: stateFile.text()
    on_RawStateChanged: if (root._ready)
        root._loadState()

    /** Lê o arquivo e aplica. Devolve false se o conteúdo era ilegível. */
    function _loadState() {
        const raw = root._rawState;
        const saved = StringUtils.safeParse(raw, null);
        if (!saved || typeof saved !== "object" || Array.isArray(saved))
            return !raw || raw.trim() === "";   // vazio não é corrupção
        // Se é exatamente o que nós acabamos de gravar, não há o que aplicar.
        if (JSON.stringify(saved) === JSON.stringify(root.collectState()))
            return true;
        root._applySaved(saved);
        return true;
    }

    FileView {
        id: stateFile
        path: Paths.stocksFile
        watchChanges: true
        blockLoading: true
        // Reativo de propósito: editar o stocks.json na mão vale na hora, sem
        // reiniciar o shell. A comparação em _loadState() é o que impede a
        // gravação do próprio serviço de voltar como "mudança externa".
        // O _rawState acima é quem aplica, quando o conteúdo novo chegar.
        onFileChanged: this.reload()
        onLoadFailed: error => {
            // Arquivo ainda não existe na primeira execução: grava os padrões.
            root._ready = true;
            root.save();
        }
    }

    Timer {
        id: saveTimer
        interval: 300
        onTriggered: root.save()
    }

    function save() {
        if (!root._ready)
            return;
        stateFile.setData(JSON.stringify(root.collectState(), null, 2));
    }

    Component.onCompleted: {
        // Arquivo corrompido ou vazio cai nos padrões declarados acima.
        const ok = root._loadState();
        root._ready = true;
        // Existia mas estava ilegível: reescreve já com os padrões, em vez de
        // deixar o lixo lá sendo reparseado a cada início do shell.
        if (!ok)
            root.save();
        root.refreshHistory(false);
    }
}
