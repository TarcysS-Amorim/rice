#!/usr/bin/env python3
"""Cotações de ações para a ilha de bolsa da barra.

Só stdlib — nada de `requests`, pra não depender de nada que o
nix/rice-sistema.nix já não declare.

Fonte primária: endpoint de chart do Yahoo Finance (sem chave). O
`User-Agent` NÃO é opcional: sem ele o Yahoo devolve 429 ("Edge: Too Many
Requests") em toda chamada.

Fallback: brapi.dev, que só cobre a B3. No plano gratuito ele responde sem
token, com limite de 20 requisições por janela (~1 min) e concorrência 1 —
por isso é sequencial e só entra quando o Yahoo falha num ticker .SA.

Modos (sempre escrevem um JSON no stdout, e só isso):

    --quote SIM[,SIM...]            preço de agora, abertura, máx/mín do dia,
                                    volume, fechamento anterior, mercado
                                    aberto/fechado. É o que roda de 30 em 30 s.

    --history SIM[,SIM...] --range  série do período (sparkline), fechamento no
                                    início do período, máx/mín do período e de
                                    52 semanas. Caro: fica em cache no serviço.

    --validate SIM                  confere se o ticker existe antes de salvar.

Saída de erro também é JSON ({"ok": false, "error": "..."}), nunca stderr com
exit != 0 sozinho — o QML lê só o stdout.
"""

import argparse
import json
import re
import ssl
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
from concurrent.futures import ThreadPoolExecutor

YAHOO_CHART = "https://query1.finance.yahoo.com/v8/finance/chart/"
BRAPI_QUOTE = "https://brapi.dev/api/quote/"

# Sem User-Agent o Yahoo responde 429 ("Edge: Too Many Requests") em tudo.
# E, medido aqui, a string de Chrome completa ("...AppleWebKit/537.36 ...
# Chrome/120.0 Safari/537.36") TAMBÉM leva 429 — o edge dele filtra justamente
# o UA mais falsificado. Um UA curto passa. Não "melhore" esta linha.
USER_AGENT = "Mozilla/5.0 (X11; Linux x86_64)"

TIMEOUT = 8
RETRIES = 1
WORKERS = 4

# Períodos da ilha -> (range do Yahoo, interval). Os ranges saem do
# meta.validRanges do próprio endpoint: 1d 5d 1mo 3mo 6mo 1y 2y 5y 10y ytd max.
PERIODS = {
    "1d": ("1d", "5m"),
    "1w": ("5d", "15m"),
    "1mo": ("1mo", "1d"),
    "3mo": ("3mo", "1d"),
    "6mo": ("6mo", "1d"),
    "ytd": ("ytd", "1d"),
    "1y": ("1y", "1d"),
    "2y": ("2y", "1wk"),
    "5y": ("5y", "1wk"),
    "10y": ("10y", "1mo"),
}

# Ticker da B3 sem sufixo: 4 letras + 1-2 dígitos, com um F opcional de
# fracionário (PETR4, KLBN11, VALE3F). AAPL não casa (não tem dígito), ^BVSP e
# BTC-USD também não (o filtro de "." "-" "^" vem antes).
B3_BARE = re.compile(r"^[A-Z]{4}\d{1,2}F?$")

_SSL = ssl.create_default_context()


def normalize(symbol):
    """PETR4 -> PETR4.SA. AAPL, ^BVSP, BTC-USD e VOO passam intactos."""
    s = (symbol or "").strip().upper()
    if not s:
        return ""
    if "." in s or "-" in s or "^" in s or "=" in s:
        return s
    if B3_BARE.match(s):
        return s + ".SA"
    return s


def _get(url, params=None):
    """GET que devolve JSON. Levanta RuntimeError com mensagem legível."""
    if params:
        url = url + "?" + urllib.parse.urlencode(params)
    req = urllib.request.Request(url, headers={
        "User-Agent": USER_AGENT,
        "Accept": "application/json",
    })
    last = None
    for attempt in range(RETRIES + 1):
        try:
            with urllib.request.urlopen(req, timeout=TIMEOUT, context=_SSL) as r:
                return json.loads(r.read().decode("utf-8", "replace"))
        except urllib.error.HTTPError as e:
            body = ""
            try:
                body = e.read().decode("utf-8", "replace")[:400]
            except Exception:
                pass
            # 404 é "não existe", não adianta repetir.
            if e.code == 404:
                desc = _yahoo_error(body) or "símbolo não encontrado"
                raise RuntimeError(desc)
            last = RuntimeError(f"HTTP {e.code}")
            if e.code == 429:
                last = RuntimeError("limite de requisições (429)")
        except urllib.error.URLError as e:
            last = RuntimeError(f"sem conexão ({e.reason})")
        except (TimeoutError, OSError) as e:
            last = RuntimeError(f"falha de rede ({e})")
        except ValueError:
            last = RuntimeError("resposta inválida")
        if attempt < RETRIES:
            time.sleep(0.6)
    raise last or RuntimeError("falha desconhecida")


def _yahoo_error(body):
    try:
        return json.loads(body)["chart"]["error"]["description"]
    except Exception:
        return None


def _clean(seq):
    """Série de PREÇO limpa.

    Dois lixos diferentes vêm do Yahoo e os dois estragam a mínima:
    `null` nos candles sem negócio, e **0.0** no último candle de um range
    agregado — em range=2y/interval=1wk a PETR4.SA devolve o índice 105 com
    open/high/low/volume zerados e só o close válido, porque a semana ainda
    está em curso. Preço 0 não existe pra ação, índice ou cripto, então
    descartar <= 0 é seguro e é o que impede a mínima de virar 0,00.
    """
    return [v for v in (seq or []) if isinstance(v, (int, float)) and v > 0]


def _clean_volume(seq):
    """Volume aceita zero de verdade (candle sem negócio, índice como ^BVSP),
    então aqui só cai o `null`."""
    return [v for v in (seq or []) if isinstance(v, (int, float)) and v >= 0]


def _chart(symbol, rng, interval):
    data = _get(YAHOO_CHART + urllib.parse.quote(symbol), {
        "range": rng,
        "interval": interval,
    })
    chart = (data or {}).get("chart") or {}
    err = chart.get("error")
    if err:
        raise RuntimeError(err.get("description") or "erro do Yahoo")
    results = chart.get("result") or []
    if not results:
        raise RuntimeError("sem dados para o símbolo")
    return results[0]


def _market_state(meta, now):
    """open / closed / pre / post. Cripto negocia direto."""
    if (meta.get("instrumentType") or "").upper() == "CRYPTOCURRENCY":
        return "open"
    periods = meta.get("currentTradingPeriod") or {}
    regular = periods.get("regular") or {}
    start, end = regular.get("start"), regular.get("end")
    if isinstance(start, int) and isinstance(end, int):
        if start <= now < end:
            return "open"
        pre = periods.get("pre") or {}
        if isinstance(pre.get("start"), int) and pre["start"] <= now < start:
            return "pre"
        post = periods.get("post") or {}
        if isinstance(post.get("end"), int) and end <= now < post["end"]:
            return "post"
    return "closed"


def quote_one(symbol):
    """Cotação de agora. O range=1d já traz o dia inteiro, então máx/mín e
    volume saem da série — o meta devolve 0.0 nesses campos em boa parte dos
    tickers da B3 (conferido na PETR4.SA), não dá pra usar."""
    sym = normalize(symbol)
    try:
        res = _chart(sym, "1d", "5m")
    except RuntimeError as e:
        fb = _brapi_quote(sym, str(e))
        if fb:
            return fb
        return {"ok": False, "symbol": sym, "input": symbol, "error": str(e)}

    meta = res.get("meta") or {}
    quote = ((res.get("indicators") or {}).get("quote") or [{}])[0]
    closes = _clean(quote.get("close"))
    highs = _clean(quote.get("high"))
    lows = _clean(quote.get("low"))
    opens = _clean(quote.get("open"))
    volumes = _clean_volume(quote.get("volume"))
    now = int(time.time())

    price = meta.get("regularMarketPrice")
    if not isinstance(price, (int, float)) and closes:
        price = closes[-1]

    return {
        "ok": True,
        "symbol": sym,
        "input": symbol,
        "source": "yahoo",
        "shortName": meta.get("shortName") or sym,
        "longName": meta.get("longName") or meta.get("shortName") or sym,
        "currency": meta.get("currency") or "",
        "instrumentType": meta.get("instrumentType") or "",
        "price": price,
        "previousClose": meta.get("chartPreviousClose") or meta.get("previousClose"),
        "open": opens[0] if opens else None,
        "dayHigh": max(highs) if highs else None,
        "dayLow": min(lows) if lows else None,
        "volume": sum(volumes) if volumes else None,
        "marketState": _market_state(meta, now),
        "marketTime": meta.get("regularMarketTime") or now,
        "fetchedAt": now,
    }


def _brapi_quote(sym, yahoo_error):
    """Fallback só pra B3 — o brapi não tem ação dos EUA, índice global nem
    cripto. Sem token: 20 req/janela, concorrência 1 (headers ratelimit-*)."""
    if not sym.endswith(".SA"):
        return None
    base = sym[:-3]
    try:
        data = _get(BRAPI_QUOTE + urllib.parse.quote(base))
    except RuntimeError:
        return None
    results = (data or {}).get("results") or []
    if not results:
        return None
    r = results[0]
    price = r.get("regularMarketPrice")
    if not isinstance(price, (int, float)):
        return None
    now = int(time.time())
    return {
        "ok": True,
        "symbol": sym,
        "input": sym,
        "source": "brapi",
        "degraded": yahoo_error,
        "shortName": r.get("shortName") or base,
        "longName": r.get("longName") or r.get("shortName") or base,
        "currency": r.get("currency") or "BRL",
        "instrumentType": "EQUITY",
        "price": price,
        "previousClose": r.get("regularMarketPreviousClose"),
        "open": r.get("regularMarketOpen"),
        "dayHigh": r.get("regularMarketDayHigh"),
        "dayLow": r.get("regularMarketDayLow"),
        "volume": r.get("regularMarketVolume"),
        # O brapi não expõe pregão; sem essa informação é melhor não inventar.
        "marketState": "unknown",
        "marketTime": now,
        "fetchedAt": now,
    }


def history_one(symbol, period):
    """Série do período + 52 semanas. É a chamada cara: o serviço guarda em
    cache e só repete quando o período muda ou o cache vence."""
    sym = normalize(symbol)
    rng, interval = PERIODS.get(period, PERIODS["1d"])
    try:
        res = _chart(sym, rng, interval)
    except RuntimeError as e:
        return {"ok": False, "symbol": sym, "input": symbol, "error": str(e)}

    meta = res.get("meta") or {}
    quote = ((res.get("indicators") or {}).get("quote") or [{}])[0]
    closes = _clean(quote.get("close"))
    highs = _clean(quote.get("high")) or closes
    lows = _clean(quote.get("low")) or closes

    out = {
        "ok": True,
        "symbol": sym,
        "input": symbol,
        "period": period,
        "range": rng,
        "interval": interval,
        "currency": meta.get("currency") or "",
        # Fechamento imediatamente antes do início do período: é exatamente a
        # base da variação que a ilha mostra, em qualquer range.
        "periodPreviousClose": meta.get("chartPreviousClose") or meta.get("previousClose"),
        "periodHigh": max(highs) if highs else None,
        "periodLow": min(lows) if lows else None,
        "series": [round(c, 6) for c in closes],
        "fetchedAt": int(time.time()),
    }

    # 52 semanas: o meta devolve 0.0 em parte dos tickers, então vem da série
    # de 1 ano. Se o período já é >= 1 ano, reaproveita o que já foi baixado.
    if period in ("1y", "2y", "5y", "10y"):
        window = _last_year_window(res, highs, lows)
    else:
        window = None
        try:
            y = _chart(sym, "1y", "1d")
            yq = ((y.get("indicators") or {}).get("quote") or [{}])[0]
            yh, yl = _clean(yq.get("high")), _clean(yq.get("low"))
            if yh and yl:
                window = (max(yh), min(yl))
        except RuntimeError:
            pass
    if window:
        out["week52High"], out["week52Low"] = window
    return out


def _last_year_window(res, highs, lows):
    stamps = res.get("timestamp") or []
    cutoff = int(time.time()) - 365 * 86400
    if not stamps or len(stamps) != len(res["indicators"]["quote"][0].get("high") or []):
        return (max(highs), min(lows)) if highs and lows else None
    raw_h = res["indicators"]["quote"][0].get("high") or []
    raw_l = res["indicators"]["quote"][0].get("low") or []
    hs = [h for t, h in zip(stamps, raw_h)
          if t >= cutoff and isinstance(h, (int, float)) and h > 0]
    ls = [l for t, l in zip(stamps, raw_l)
          if t >= cutoff and isinstance(l, (int, float)) and l > 0]
    if hs and ls:
        return max(hs), min(ls)
    return (max(highs), min(lows)) if highs and lows else None


def validate_one(symbol):
    sym = normalize(symbol)
    if not sym:
        return {"ok": False, "input": symbol, "error": "ticker vazio"}
    try:
        res = _chart(sym, "5d", "1d")
    except RuntimeError as e:
        return {"ok": False, "symbol": sym, "input": symbol, "error": str(e)}
    meta = res.get("meta") or {}
    price = meta.get("regularMarketPrice")
    if not isinstance(price, (int, float)):
        return {"ok": False, "symbol": sym, "input": symbol,
                "error": "símbolo sem cotação"}
    return {
        "ok": True,
        "symbol": sym,
        "input": symbol,
        "shortName": meta.get("shortName") or sym,
        "longName": meta.get("longName") or meta.get("shortName") or sym,
        "currency": meta.get("currency") or "",
        "instrumentType": meta.get("instrumentType") or "",
        "price": price,
    }


def _fan_out(fn, symbols):
    """Em paralelo, mas com a ordem de entrada preservada."""
    if not symbols:
        return []
    with ThreadPoolExecutor(max_workers=min(WORKERS, len(symbols))) as pool:
        return list(pool.map(fn, symbols))


def main():
    ap = argparse.ArgumentParser(add_help=True)
    group = ap.add_mutually_exclusive_group(required=True)
    group.add_argument("--quote", metavar="SIMBOLOS")
    group.add_argument("--history", metavar="SIMBOLOS")
    group.add_argument("--validate", metavar="SIMBOLO")
    ap.add_argument("--range", dest="period", default="1d",
                    choices=sorted(PERIODS.keys()))
    args = ap.parse_args()

    try:
        if args.validate:
            payload = validate_one(args.validate)
        elif args.quote:
            syms = [s for s in (x.strip() for x in args.quote.split(",")) if s]
            items = _fan_out(quote_one, syms)
            payload = {
                "ok": any(i.get("ok") for i in items) or not items,
                "mode": "quote",
                "fetchedAt": int(time.time()),
                "items": items,
            }
        else:
            syms = [s for s in (x.strip() for x in args.history.split(",")) if s]
            items = _fan_out(lambda s: history_one(s, args.period), syms)
            payload = {
                "ok": any(i.get("ok") for i in items) or not items,
                "mode": "history",
                "period": args.period,
                "fetchedAt": int(time.time()),
                "items": items,
            }
    except Exception as e:  # nunca deixa o QML sem JSON pra ler
        payload = {"ok": False, "error": f"{type(e).__name__}: {e}"}

    json.dump(payload, sys.stdout, ensure_ascii=False, separators=(",", ":"))
    sys.stdout.write("\n")


if __name__ == "__main__":
    main()
