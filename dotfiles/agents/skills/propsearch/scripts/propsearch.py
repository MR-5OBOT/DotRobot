#!/usr/bin/env python3
"""Read official prop firm pages, prove every value, print the black PDF. Standard library only.

  propsearch.py links <domain> [word ...]     official page addresses that contain any of the words
  propsearch.py fetch <dir> <url> [url ...]   save each official page as text, hidden tabs included
  propsearch.py pdf <dir> <report.json>       check every value against the saved pages, then print
"""
import concurrent.futures, datetime, glob, gzip, html, json, os, re, shutil, subprocess, sys, tempfile, urllib.request
from pathlib import Path
from urllib.parse import urljoin, urlsplit

UA = "Mozilla/5.0 (compatible; propsearch)"
OUT = Path.home() / "Documents/propsearch"
BLOCK = re.compile(r"Security Checkpoint|<title>Just a moment|cf-chl-|Edge IP Restricted|Attention Required! \| Cloudflare")
NOISE = re.compile(r"^(class(Name)?|style|src\w*|href|url|link|guid|id|ID|uid|key|nonce|type|mime_type|subtype|icon|filename|filesize|width|height|sizes|status|name|slug|lang|rel|media|as|crossOrigin|integrity|property|content|charSet|author|date(_gmt)?|modified(_gmt)?|menu_order|filter|ping\w*|to_ping|comment_\w+|post_(?!content$|title$)\w+|@\w+)$")


def base(host):
    p = host.lower().split(":")[0].split(".")
    return ".".join(p[-3:] if len(p) > 2 and len(p[-1]) == 2 and p[-2] in ("co", "com", "org") else p[-2:])


def browser():
    found = sorted(glob.glob(str(Path.home() / ".cache/ms-playwright/chromium*/*/chrome-headless-shell"))
                   + glob.glob(str(Path.home() / ".cache/ms-playwright/chromium*/*/chrome")))
    names = ("chromium", "google-chrome-stable", "google-chrome", "brave", "brave-browser", "helium-browser")
    exe = os.environ.get("PROPSEARCH_BROWSER") or (found and found[-1]) or next(filter(None, map(shutil.which, names)), None)
    return exe or sys.exit("No Chromium browser found. Install one, or set PROPSEARCH_BROWSER to its path.")


def chrome(*args):
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as prof:
        return subprocess.run([browser(), "--headless", "--disable-gpu", "--no-first-run", f"--user-data-dir={prof}", *args],
                              capture_output=True, timeout=60).stdout.decode("utf8", "ignore")


def get(url):
    with urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": UA}), timeout=25) as r:
        if base(urlsplit(r.url).hostname or "") != base(urlsplit(url).hostname or ""):
            raise ValueError(f"left the official site: {r.url}")
        raw = r.read()
    return (gzip.decompress(raw) if raw[:2] == b"\x1f\x8b" else raw).decode("utf8", "ignore")


def clean(t):
    return re.sub(r"[ \t\xa0]+", " ", re.sub(r"<[^>]+>", " ", html.unescape(t))).strip()


def visible(h):
    h = re.sub(r"<(script|style|svg|noscript)\b.*?</\1>", " ", h, flags=re.S | re.I)
    h = re.sub(r"</?(p|div|li|ul|tr|td|th|h\d|br|section|button|option|label)\b[^>]*>", "\n", h, flags=re.I)
    return [x for x in map(clean, h.split("\n")) if x]


def embedded(h):
    """Plan data inside scripts. This is where tabs you have not clicked live."""
    rsc = "".join(json.loads(f'"{m}"') for m in re.findall(r'self\.__next_f\.push\(\[1,"(.*?)"\]\)</script>', h, re.S))
    raw, chunks = rsc.encode(), {}
    for m in re.finditer(rb"(?<![0-9a-f])([0-9a-f]{1,4}):T([0-9a-f]+),", raw):
        chunks["$" + m[1].decode()] = raw[m.end():m.end() + int(m[2], 16)].decode("utf8", "ignore")
    other = [s for s in re.findall(r"<script\b[^>]*>(.*?)</script>", h, re.S)
             if "__next_f" not in s and re.search(r"profit.?target|drawdown|daily.?loss|\"price", s, re.I)]
    lines, seen = [], set()
    for src in [rsc, *other]:
        for k, v in re.findall(r'"([A-Za-z_@][\w @.-]*)":\s*("(?:[^"\\]|\\.)*"|-?\d[\d.]*|true|false)', src):
            try:
                v = json.loads(v, strict=False) if v[0] == '"' else v
            except ValueError:
                continue
            if src is rsc and v.startswith("$"):  # Next.js writes a real "$5" as "$$5"; a single "$5" points to another part
                if not v.startswith("$$") and v not in chunks:
                    continue
                v = v[1:] if v.startswith("$$") else chunks[v]
            t = clean(re.sub(r"\s*\n\s*", " ", v))
            if NOISE.match(k) or not t or re.match(r"https?://|/|#[0-9a-f]{3,8}$", t):
                continue
            if len(t) > 80 and t in seen:
                continue
            seen.add(t)
            lines.append(f"{k}: {t}")
    return lines


def page(url):
    why = ""
    try:
        h = get(url)
    except Exception as e:
        h, why = "", str(e)
    text, data = visible(h), embedded(h)
    if BLOCK.search(h) or len(" ".join(text + data)) < 1500:  # refused or drawn by JavaScript: open it in a plain browser
        h = chrome("--virtual-time-budget=20000", "--dump-dom", url)
        text, data = visible(h), embedded(h)
    if not h or BLOCK.search(h) or len(" ".join(text + data)) < (1500 if why else 200):  # a refused page that stays short is an error page
        return None, f"BLOCKED or empty ({why or 'nothing readable on the page'})"
    return "\n".join([*text, "", "== page data, hidden tabs included ==", *data]), ""


def fetch(out, urls):
    out = Path(out)
    out.mkdir(parents=True, exist_ok=True)

    def one(url):
        text, err = page(url)
        if err:
            return f"{url}  {err}"
        u = urlsplit(url)
        f = out / (re.sub(r"[^a-z0-9]+", "-", (u.hostname.removeprefix("www.") + u.path).lower()).strip("-") + ".txt")
        f.write_text(f"{url}\n{datetime.datetime.now().isoformat(timespec='seconds')}\n{text}")
        return f"{f}  {len(text) // 1000}k"
    with concurrent.futures.ThreadPoolExecutor(6) as ex:
        print(*ex.map(one, urls), sep="\n")


def links(domain, words):
    root = "https://" + re.sub(r"^https?://|/.*$", "", domain)
    site, found, maps, done = base(urlsplit(root).hostname), {root + "/"}, [root + "/sitemap.xml"], 0
    try:
        home = get(root)
        if BLOCK.search(home):
            raise ValueError
    except Exception:
        home = chrome("--virtual-time-budget=20000", "--dump-dom", root)
    found |= {urljoin(root, html.unescape(x)).split("#")[0] for x in re.findall(r'href="([^"]+)"', home)}
    try:
        maps = re.findall(r"(?im)^sitemap:\s*(\S+)", get(root + "/robots.txt")) or maps
    except Exception:
        pass
    while maps and done < 25:  # shortcut: 25 sitemap files at most, raise it if a firm's pages go missing
        done += 1
        try:
            locs = re.findall(r"<loc>\s*(?:<!\[CDATA\[)?([^<\]\s]+)", get(maps.pop(0)))
        except Exception:
            continue
        maps += [x for x in locs if ".xml" in x]
        found |= {x for x in locs if ".xml" not in x}
    asset = re.compile(r"\.(css|js|png|jpe?g|svg|webp|avif|ico|woff2?|pdf|mp4)(\?|$)|/_next/|/wp-(content|json|admin)", re.I)
    keep = [u for u in found if u.startswith("http") and base(urlsplit(u).hostname or "") == site and not asset.search(u)
            and (not words or any(w.lower() in u.lower() for w in words))]
    print(*sorted(keep, key=lambda u: (-sum(w.lower() in u.lower() for w in words), len(urlsplit(u).path.split("/")), len(u)))[:80], sep="\n")


def norm(t):
    t = re.sub(r"(?<=\d),(?=\d{3})", "", t.lower())
    t = re.sub(r"(\d+(?:\.\d+)?) ?k\b", lambda m: f"{float(m[1]) * 1000:g}" if float(m[1]) < 1000 else m[0], t)
    t = re.sub(r"(?<!\d)[.:/]|[.:/](?!\d)", " ", t)
    return " ".join(re.sub(r"[^a-z0-9%.:/]+", " ", t).split())


def nums(t):
    return set(re.findall(r"\d+(?:\.\d+)?", norm(t)))


def on_page(quote, text):
    """"a ... b" means b comes after a, close by and inside the same plan tab."""
    parts = [re.escape(norm(q)) for q in quote.split("...")]
    return all(parts) and re.search(r"(?<!\S)" + r"(?!\S)(?:(?!tab title).){0,1500}?(?<!\S)".join(parts) + r"(?!\S)", text)


def near(quote, text):
    """Is Morocco named in the quoted list or just around it?"""
    i = text.find(norm(quote))
    return i < 0 or "morocc" in text[max(0, i - 800):i + len(norm(quote)) + 800]


def check(rep, pages):
    """Every shown value needs a quote that is on an official page and contains the same numbers."""
    bad, every = [], set()

    def prove(where, shown, proof):
        shown = " ".join(map(str, shown))
        if not proof and re.sub(r"Not stated[^|]*|-|\s", "", shown.replace(" | ", "|")) in ("", "|", "||", "|||"):
            return
        if not proof:
            bad.append(f"{where}: no proof")
        for url, quote in proof:
            if url not in pages:
                bad.append(f"{where}: page was not fetched: {url}")
            elif not on_page(quote, pages[url]):
                bad.append(f"{where}: quote is not on {url}: {quote[:90]}")
        have = nums(" ".join(q for _, q in proof))
        every.update(have)
        if proof and nums(shown) - have:
            bad.append(f"{where}: numbers missing from the quotes: {sorted(nums(shown) - have)}")

    if not rep.get("morocco"):
        bad.append("morocco is missing: say if the firm accepts people living in Morocco")
    for m in rep.get("morocco", []):
        where, status, proof = f"Morocco, {m['firm']}", m["status"], m.get("proof", [])
        prove(where, [status, m.get("text", "")], proof)
        named = any("morocc" in q.lower() for _, q in proof)
        if status not in ("Accepted", "Not accepted", "Not on the banned list", "Not stated"):
            bad.append(f"{where}: unknown status {status}")
        elif status in ("Accepted", "Not accepted") and not named:
            bad.append(f"{where}: '{status}' needs a quote that names Morocco")
        elif status == "Not on the banned list" and any(near(q, pages.get(u, "")) for u, q in proof):
            bad.append(f"{where}: Morocco is named in or right next to the quoted list, read it again")
    for p in rep.get("plans", []):
        prove(p["name"], [p["price"], p.get("max_loss") or "", p.get("daily_loss") or "", *p.get("targets", [])], p.get("proof", []))
    for s in rep.get("sheets", []):
        prove(s["title"] + " phases", [v for _, v in s.get("phases", [])], s.get("proof", []))
        for r in s["rows"]:
            prove(f"{s['title']}, {r['rule']}", [" | ".join(r["by"]) if "by" in r else r["all"]], r.get("proof", []))
    for r in rep.get("rules", []):
        prove(r["rule"], [r["status"], r.get("text", "")], r.get("proof", []))
    for c in rep.get("conflicts", []):
        for v in c["values"]:
            prove(c["title"], [v["value"]], v.get("proof", []))
    for d in rep.get("differences", []):
        prove(d["name"], [d["text"]], d.get("proof", []))
    free = " ".join([rep["headline"], rep.get("note", ""), *(s.get("sub", "") for s in rep.get("sheets", []))])
    if nums(free) - every:
        bad.append(f"headline, note or sub: numbers without proof: {sorted(nums(free) - every)}")
    return bad


def pdf(folder, report):
    rep, pages, times = json.loads(Path(report).read_text()), {}, {}
    for f in Path(folder).glob("*.txt"):
        url, when, text = f.read_text().split("\n", 2)
        pages[url], times[url] = norm(text), datetime.datetime.fromisoformat(when)
    bad = check(rep, pages)
    if bad:
        sys.exit("NOT PRINTED. Fix these in the report, never loosen a quote to fit:\n- " + "\n- ".join(bad))
    used = sorted({u for u in pages if u in json.dumps(rep, ensure_ascii=False)})
    oldest = min(times[u] for u in used)
    if datetime.datetime.now() - oldest > datetime.timedelta(hours=2):
        sys.exit("NOT PRINTED. The saved pages are over 2 hours old. Fetch them again.")
    rep.update(checked=f"{oldest.day} {oldest:%B %Y, %H:%M}", pages=used)
    data = json.dumps(rep, ensure_ascii=False).replace("<", "\\u003c")
    page_html = (Path(__file__).parent.parent / "template.html").read_text().replace("__DATA__", data)
    OUT.mkdir(parents=True, exist_ok=True)
    name = re.sub(r"[^a-z0-9]+", "-", f"{rep['firm']} {rep['topic']}".lower()).strip("-")
    out = OUT / f"{name}-{oldest:%Y-%m-%d-%H%M}.pdf"
    with tempfile.TemporaryDirectory() as tmp:
        src = Path(tmp) / "report.html"
        src.write_text(page_html)
        chrome("--virtual-time-budget=8000", "--no-pdf-header-footer", f"--print-to-pdf={out}", src.as_uri())
    print(out if out.exists() and out.stat().st_size > 5000 else sys.exit("The browser did not make the PDF."))


if __name__ == "__main__":
    a = sys.argv[1:]
    if len(a) >= 2 and a[0] == "links":
        links(a[1], a[2:])
    elif len(a) >= 3 and a[0] == "fetch":
        fetch(a[1], a[2:])
    elif len(a) == 3 and a[0] == "pdf":
        pdf(a[1], a[2])
    else:
        sys.exit(__doc__)
