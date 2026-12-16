"""
Social & Public Network Intelligence (XAUUSD / Gold).

Aggregates genuinely public sources without paid APIs:
  - Google News RSS (search: gold / XAUUSD)
  - Reddit public search JSON
  - Yahoo Finance news search
  - Telegram public channel preview (t.me/s/<channel>)
  - StockTwits public symbol stream (XAUUSD / GLD)
  - YouTube public channel feed (only when YOUTUBE_CHANNEL_ID is configured)
  - X / Twitter recent search (only when X_BEARER_TOKEN is configured)

Every fetched text is scored with a transparent keyword/sentiment lexicon.
Failures are reported per-source; the endpoint never silently fakes data.
"""

from __future__ import annotations

import asyncio
import os
import re
import xml.etree.ElementTree as ET
from collections import Counter
from datetime import datetime, timezone
from typing import Any

import httpx

UA = {"User-Agent": "Mozilla/5.0 (compatible; NEXUS-Intelligence/2.0)"}

BULL_WORDS = (
    "rally", "surge", "gain", "rise", "rises", "rising", "high", "higher",
    "bull", "bullish", "soar", "jump", "record", "breakout", "upside", "strong",
    "inflation", "dovish", "cut", "safe haven", "demand", "buy",
)
BEAR_WORDS = (
    "drop", "fall", "falls", "slump", "dip", "bear", "bearish", "slide",
    "decline", "lower", "loss", "sell", "hawkish", "rate hike", "weak", "risk-off",
    "correction", "pressure", "dump",
)
GOLD_WORDS = (
    "gold", "xau", "xauusd", "gold price", "spot gold", "bullion", "fed",
    "inflation", "rate", "dollar", "treasury", "safe haven", "central bank",
)

_CHANNELS = ("goldprice", "gold_signals", "xauusd", "forexsignals", "tradingview")


def _clean(text: str) -> str:
    text = re.sub(r"<[^>]+>", " ", text or "")
    text = re.sub(r"&nbsp;|&#160;", " ", text)
    text = re.sub(r"&amp;", "&", text)
    return re.sub(r"\s+", " ", text).strip()


def _score(text: str) -> dict[str, Any]:
    low = text.lower()
    bull = sum(1 for w in BULL_WORDS if w in low)
    bear = sum(1 for w in BEAR_WORDS if w in low)
    hits = [w for w in GOLD_WORDS if w in low]
    score = bull - bear
    if score >= 2:
        sentiment = "BULLISH"
    elif score <= -2:
        sentiment = "BEARISH"
    elif score == 1:
        sentiment = "LEANS_BULL"
    elif score == -1:
        sentiment = "LEANS_BEAR"
    else:
        sentiment = "NEUTRAL"
    impact = "HIGH" if len(hits) >= 3 or abs(score) >= 3 else "MED" if hits else "LOW"
    return {
        "sentiment": sentiment,
        "sentiment_score": score,
        "keywords": hits[:6],
        "impact": impact,
    }


def _item(source: str, category: str, title: str, url: str, meta: str = "") -> dict[str, Any]:
    title = _clean(title)[:240]
    sc = _score(title)
    return {
        "source": source,
        "category": category,
        "title": title,
        "url": url,
        "meta": meta[:100],
        **sc,
    }


async def _google_news(client: httpx.AsyncClient) -> list[dict[str, Any]]:
    url = "https://news.google.com/rss/search"
    params = {"q": "gold price XAUUSD", "hl": "en-US", "gl": "US", "ceid": "US:en"}
    r = await client.get(url, params=params, headers=UA)
    r.raise_for_status()
    root = ET.fromstring(r.text)
    out = []
    for it in root.findall(".//item")[:10]:
        title = it.findtext("title") or ""
        link = it.findtext("link") or ""
        pub = it.findtext("pubDate") or ""
        out.append(_item("Google News", "news", title, link, pub[:40]))
    return out


async def _reddit(client: httpx.AsyncClient) -> list[dict[str, Any]]:
    url = "https://www.reddit.com/search.json"
    params = {"q": "gold price", "sort": "new", "limit": 10, "raw_json": 1}
    r = await client.get(url, params=params, headers=UA)
    r.raise_for_status()
    data = r.json().get("data", {}).get("children", [])
    out = []
    for ch in data:
        d = ch.get("data", {})
        title = d.get("title") or ""
        if not title:
            continue
        out.append(_item(
            f"Reddit r/{d.get('subreddit', '?')}", "social",
            title,
            f"https://www.reddit.com{d.get('permalink', '')}",
            f"score {d.get('score', 0)} • {d.get('num_comments', 0)} comments",
        ))
    return out


async def _yahoo(client: httpx.AsyncClient) -> list[dict[str, Any]]:
    r = await client.get(
        "https://query1.finance.yahoo.com/v1/finance/search",
        params={"q": "Gold XAUUSD", "newsCount": 10, "quotesCount": 0},
        headers=UA,
    )
    r.raise_for_status()
    out = []
    for n in r.json().get("news", [])[:10]:
        title = n.get("title") or ""
        if title:
            out.append(_item(
                str(n.get("publisher", "Yahoo Finance")), "news",
                title, str(n.get("link", "")), "Yahoo Finance",
            ))
    return out


async def _telegram(client: httpx.AsyncClient) -> list[dict[str, Any]]:
    out: list[dict[str, Any]] = []
    for channel in _CHANNELS:
        try:
            r = await client.get(f"https://t.me/s/{channel}", headers=UA)
            r.raise_for_status()
            blocks = re.findall(
                r'class="tgme_widget_message_text[^"]*"[^>]*>(.*?)</div>',
                r.text, flags=re.S,
            )
            for b in blocks[-4:]:
                text = _clean(b)
                if len(text) > 25:
                    out.append(_item(f"Telegram @{channel}", "social", text,
                                     f"https://t.me/s/{channel}", "public preview"))
        except Exception:
            continue
        if len(out) >= 8:
            break
    return out[:8]


async def _stocktwits(client: httpx.AsyncClient) -> list[dict[str, Any]]:
    out: list[dict[str, Any]] = []
    for symbol in ("XAUUSD", "GLD"):
        try:
            r = await client.get(
                f"https://api.stocktwits.com/api/2/streams/symbol/{symbol}.json",
                headers=UA,
            )
            r.raise_for_status()
            for m in r.json().get("messages", [])[:8]:
                body = m.get("body") or ""
                if body:
                    out.append(_item(
                        f"StockTwits ${symbol}", "social", body,
                        m.get("link", ""),
                        f"sentiment {m.get('entities', {}).get('sentiment', {}).get('basic', '')}",
                    ))
        except Exception:
            continue
    return out[:10]


async def _youtube(client: httpx.AsyncClient) -> list[dict[str, Any]]:
    channel = os.environ.get("YOUTUBE_CHANNEL_ID", "").strip()
    if not channel:
        return []
    r = await client.get(
        "https://www.youtube.com/feeds/videos.xml",
        params={"channel_id": channel},
        headers=UA,
    )
    r.raise_for_status()
    root = ET.fromstring(r.text)
    ns = "{http://www.w3.org/2005/Atom}"
    out = []
    for entry in root.findall(f"{ns}entry")[:8]:
        title = entry.findtext(f"{ns}title") or ""
        link = entry.findtext(f"{ns}link") or ""
        published = entry.findtext(f"{ns}published") or ""
        if title:
            out.append(_item("YouTube", "social", title, link, published[:40]))
    return out


async def _x_twitter(client: httpx.AsyncClient) -> list[dict[str, Any]]:
    token = os.environ.get("X_BEARER_TOKEN", "").strip()
    if not token:
        return []
    r = await client.get(
        "https://api.twitter.com/2/tweets/search/recent",
        params={"query": "(gold OR XAUUSD) lang:en -is:retweet", "max_results": 10,
                "tweet.fields": "created_at,public_metrics"},
        headers={"Authorization": f"Bearer {token}"},
    )
    r.raise_for_status()
    return [
        _item("X/Twitter", "social", t.get("text", ""),
              "https://x.com", t.get("created_at", ""))
        for t in r.json().get("data", [])
        if t.get("text")
    ]


async def get_social_intelligence(limit: int = 12) -> dict[str, Any]:
    sources = [
        ("Google News", _google_news),
        ("Reddit", _reddit),
        ("Yahoo Finance", _yahoo),
        ("Telegram", _telegram),
        ("StockTwits", _stocktwits),
        ("YouTube", _youtube),
        ("X/Twitter", _x_twitter),
    ]
    async with httpx.AsyncClient(timeout=8.0) as client:
        results = await asyncio.gather(
            *(fn(client) for _, fn in sources), return_exceptions=True
        )

    items: list[dict[str, Any]] = []
    source_report: list[dict[str, Any]] = []
    for (name, _), res in zip(sources, results):
        if isinstance(res, Exception):
            source_report.append({"name": name, "ok": False, "count": 0,
                                  "error": type(res).__name__})
            continue
        source_report.append({"name": name, "ok": True, "count": len(res)})
        items.extend(res)

    # De-duplicate by normalized title, rank by impact then sentiment strength
    seen: set[str] = set()
    unique: list[dict[str, Any]] = []
    for it in items:
        key = re.sub(r"\W+", "", it["title"].lower())[:80]
        if key and key not in seen:
            seen.add(key)
            unique.append(it)
    rank = {"HIGH": 3, "MED": 2, "LOW": 1}
    unique.sort(key=lambda x: (rank.get(x["impact"], 0), abs(x["sentiment_score"])), reverse=True)
    top = unique[:max(1, min(limit, 40))]

    bull = sum(1 for x in unique if x["sentiment"] in ("BULLISH", "LEANS_BULL"))
    bear = sum(1 for x in unique if x["sentiment"] in ("BEARISH", "LEANS_BEAR"))
    net = bull - bear
    overall = "BULLISH" if net >= 3 else "BEARISH" if net <= -3 else "NEUTRAL"

    kw: Counter[str] = Counter()
    for it in unique:
        kw.update(it["keywords"])
    insights: list[str] = []
    if net > 0:
        insights.append(f"សាធារណៈអន្តរជាតិអាចគាំទ្រមាស (Bullish {bull} ទល់ Bearish {bear})")
    elif net < 0:
        insights.append(f"សារអវិជ្ជមានលើមាសកើនឡើង (Bearish {bear} ទល់ Bullish {bull})")
    else:
        insights.append("ទីផ្សារមានសារចម្រុះ — រង់ចាំ confluence បន្ថែម")
    if kw:
        insights.append("ពាក្យគន្លឹះ: " + ", ".join(f"{k}({v})" for k, v in kw.most_common(5)))
    high = [x for x in unique if x["impact"] == "HIGH"][:3]
    for it in high:
        insights.append(f"[{it['source']}] {it['title'][:110]}")

    return {
        "items": top,
        "sources": source_report,
        "summary": {
            "total": len(unique),
            "shown": len(top),
            "bullish": bull,
            "bearish": bear,
            "neutral": len(unique) - bull - bear,
            "net_sentiment": net,
            "overall_sentiment": overall,
            "top_keywords": [{"word": k, "count": v} for k, v in kw.most_common(8)],
            "key_insights": insights[:6],
        },
        "analyzed_at": datetime.now(timezone.utc).isoformat(),
        "note": "Public sources only; X/Twitter requires X_BEARER_TOKEN. No data is fabricated.",
    }
