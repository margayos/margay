#!/usr/bin/env python3
"""Builds the website: each page in pages/, inside the shared parts in parts/, becomes a file in docs/site.
   Run it after changing a page, a part, docs/install.md, docs/using.md, CHANGELOG.md, download.json, the shortcuts or
   the app list. site.css and page.js are edited in place in docs/site: run it after that too, because the pages name
   the version they need, so that nobody gets a new page with an old saved script. It stops if a link leads nowhere.

   A page starts with a comment holding its title and description. Inside it can use:
     <!--cat mood=happy cls=f-->    the cat (tag=g inside another drawing)
     <!--guide docs/using.md-->     a guide, with its table of contents
     <!--if release-->..<!--else-->..<!--end-->   depends on "version" in download.json
     <!--if shots-->..<!--end-->    only when there are screenshots (add_shots.py brings them in)"""
import hashlib, html, json, re, sys
from pathlib import Path
here = Path(__file__).resolve().parent; top = here.parents[1]; out = Path(sys.argv[1]) if len(sys.argv) > 1 else top/"docs/site"
sys.path.insert(0, str(here.parent))
from make_margay import HEAD, EARS, STRIPES, EYE, SHUT, GLAD, flip, FLAT, BENT, SAD, DROP, oval

SITE = "https://margayos.github.io/margay/"   # link previews and the 404 page need full addresses: change it when the site moves
REPO = "https://github.com/margayos/margay"
system = top/"packages/margay-system/root"
groups = json.load(open(system/"usr/share/margay/apps.json"))
release = json.load(open(sys.argv[2] if len(sys.argv) > 2 else here/"download.json"))
shots = json.load(open(here/"shots.json"))   # made by add_shots.py
esc = lambda t: html.escape(t, False)

# ---------- drawings ----------
def cat(mood="awake", cls="", tag="svg", all=""):
    """The logo without its ledge, with eyes that can move. all=1: it can also look worried, with its ears laid back."""
    both = lambda c, d: f'<path class="e {c} hole" d="{d}{flip(d)}"/>'
    eye = lambda d, x: f'<g class="e o"><path class="hole" d="{d}"/><ellipse class="p" cx="{x}" cy="120" rx="7.5" ry="17"/></g>'
    inner = (f'<path class="fur" d="{HEAD}"/><path class="hole marks" d="{"".join(EARS+[flip(e) for e in EARS]+STRIPES)}"/>'
             + eye(EYE, 70) + eye(flip(EYE), 130) + both("s", SHUT) + both("g", GLAD))
    two = lambda d: d + flip(d)
    if all: inner = f'<g class="n">{inner}</g><g class="w" transform="translate(26 38.5) scale(.74)"><path class="fur" d="{FLAT}"/><path class="fur sweat" d="{DROP}"/><path class="hole" d="{two(BENT)}{"".join(STRIPES)}{two(SAD)}"/><path class="fur" d="{two(oval(72, 121, 11, 13))}"/></g>'
    box = ' viewBox="20 26 160 122" aria-hidden="true"' if tag == "svg" else ""
    return f'<{tag} class="cat {cls}" data-mood="{mood}"{box}>{inner}</{tag}>'

def keyboard():
    """Four rows of keys, drawn from 0,0 and 480 wide."""
    s, rows = "", [("", list("QWERTYUIOP")), (12, list("ASDFGHJKL")), (34, list("ZXCVBNM"))]
    key = lambda x, y, w, t, k, c="": f'<g class="key {c}" data-k="{k}"><rect x="{x:g}" y="{y}" width="{w:g}" height="36" rx="7"/><text x="{x+w/2:g}" y="{y+23}">{t}</text></g>'
    for i, (dx, letters) in enumerate(rows):
        x = 16 + (dx or 0); w = 38.8
        for t in letters: s += key(x, 16 + i*43, w, t, t.lower()); x += w + 6.6
        if x < 440: s += key(x, 16 + i*43, 464 - x, "" if i == 1 else "Shift", "enter" if i == 1 else "shift")
    return s + key(16, 145, 92, "SUPER", "meta", "hot") + key(114.6, 145, 240, "", " ") + key(361.2, 145, 48, "F1", "f1") + key(415.8, 145, 48.2, "Esc", "escape")

# ---------- screenshots ----------
def picture(name, sizes):
    s = shots[name]; at = f"img/shots/{name}"
    return (f'<a class="shot" href="{at}.webp"><img src="{at}.webp" srcset="{at}-small.webp {s["w"]//2}w, {at}.webp {s["w"]}w" sizes="{sizes}" '
            f'width="{s["w"]}" height="{s["h"]}" loading="lazy" alt="{html.escape(s["alt"])}"></a>')
def views():
    """The ones with a "tab" are on the home page, in this order."""
    names = [n for n, s in shots.items() if s.get("tab")]
    return ('<fieldset class="views"><legend class="sr">Screenshots</legend>'
            + "".join(f'<label><input class="sr" type="radio" name="v"{" checked" if i == 0 else ""}><span>{esc(shots[n]["tab"])}</span></label>' for i, n in enumerate(names))
            + '</fieldset>\n  <div class="shots"><!--cat mood=curious cls=f-->' + "".join(picture(n, "(max-width:1380px) 90vw, 1240px") for n in names) + "</div>")

# ---------- guides: the part of Markdown they use ----------
slug = lambda t: re.sub(r"\s", "-", re.sub(r"[^\w\s-]", "", t.lower()))   # the same names GitHub gives them
def link(u):
    if m := re.fullmatch(r"(?:docs/)?(install|using)\.md(#.*)?", u): return f"{m[1]}.html{m[2] or ''}"
    return u if u.startswith(("http", "#")) or ".html" in u else f"{REPO}/blob/main/{u.removeprefix('../')}"
def inline(t):
    code = []
    def hold(m): code.append(f"<code>{esc(m[1])}</code>"); return f"\0{len(code)-1}\0"
    t = esc(re.sub(r"`([^`]+)`", hold, t))
    t = re.sub(r"\[([^]]+)\]\(([^)]+)\)", lambda m: f'<a href="{link(m[2])}">{m[1]}</a>', t)
    t = re.sub(r'(?<!["\w>])(https?://[^\s<]*[\w/])', r'<a href="\1">\1</a>', t)
    t = re.sub(r"\*(.+?)\*", r"<em>\1</em>", re.sub(r"\*\*(.+?)\*\*", r"<b>\1</b>", t))
    return re.sub("\0(\\d+)\0", lambda m: code[int(m[1])], t)
item = re.compile(r"(- |\d+\. )")
def md(text):
    s, L, i = "", text.strip("\n").split("\n"), 0
    while i < len(L):
        l, j = L[i], i + 1
        if not l.strip(): i = j; continue
        if l.startswith("```"):
            while not L[j].startswith("```"): j += 1
            s += '<pre class="cmd" tabindex="0">' + re.sub(r"(?m)((?:^|\s)#.*)$", r"<i>\1</i>", esc("\n".join(L[i+1:j]))) + "</pre>"; j += 1
        elif m := re.match(r"(#+) (.*)", l): s += f'<h{len(m[1])} id="{slug(m[2])}">{inline(m[2])}</h{len(m[1])}>'
        elif m := re.fullmatch(r"!\[.*\]\(site/img/shots/([\w-]+)\.webp\)", l): s += picture(m[1], "(max-width:900px) 90vw, 720px")
        elif l[0] == "|":
            while j < len(L) and L[j][:1] == "|": j += 1
            rows = [[inline(c.strip()) for c in r.strip("|").split("|")] for r in L[i:j]]
            s += ('<div class="wide"><table><thead><tr>' + "".join(f"<th>{c}</th>" for c in rows[0]) + "</tr></thead><tbody>"
                  + "".join("<tr>" + "".join(f"<td>{c}</td>" for c in r) + "</tr>" for r in rows[2:]) + "</tbody></table></div>")
        elif item.match(l):
            more = lambda k: k < len(L) and (item.match(L[k]) or L[k][:1] == " " or (not L[k] and more(k + 1)))
            while more(j): j += 1
            items = []
            for r in L[i:j]:
                if item.match(r): items.append([item.sub("", r, count=1)])
                else: items[-1].append(re.sub(r"^ {1,3}", "", r))
            tag = "ul" if l[0] == "-" else "ol"
            s += f"<{tag}>" + "".join("<li>" + re.sub(r"^<p>(.*?)</p>", r"\1", md("\n".join(x)), flags=re.S) + "</li>" for x in items) + f"</{tag}>"
        else:
            while j < len(L) and L[j].strip() and not re.match(r"#|```|\||- |\d+\. ", L[j]): j += 1
            s += f"<p>{inline(' '.join(L[i:j]))}</p>"
        i = j
    return s
def guide(path, *extra):
    body = md(re.sub(r"^# .*\n", "", (top/path).read_text())); intro, *_ = body.split("<h2", 1)
    toc = re.findall(r'<h2 id="([^"]+)">(.*?)</h2>', body) + [tuple(e.split("|")) for e in extra]
    return ('<div class="band guide"><details class="toc" open><summary>On this page</summary><ul>'
            + "".join(f'<li><a href="#{a}">{t}</a></li>' for a, t in toc) + f'</ul></details><div class="doc">{body}<!--more--></div></div>')

# ---------- lists made from the project's own files ----------
def apps():
    tick = lambda p, on: (f'<label><input class="sr" type="checkbox" data-mb="{p["size"]}"{" checked" if on else ""}><span>{esc(p["name"])}</span></label>')
    return "".join(f'<fieldset><legend>{esc(g["name"])}</legend>{"".join(tick(p, g["selected"]) for p in g["packages"])}</fieldset>' for g in groups)
def shortcuts():
    s = ""
    for part in re.split(r"(?m)^## ", (system/"etc/skel/.config/margay/KEYBINDS.md").read_text())[1:]:
        name, *lines = part.strip().split("\n")
        if name == "Special keys": continue
        rows = [re.split(r"(?<!or)\s{2,}(?!or )", l.strip(), maxsplit=1) for l in lines if l.strip()]
        keys = lambda k: " or ".join("<span>" + " + ".join(f"<kbd>{esc(x)}</kbd>" for x in a.split(" + ")) + "</span>" for a in re.split(r"\s+or\s+", k))
        s += f"<h3>{esc(name)}</h3><dl class=\"facts keys\">" + "".join(f"<div><dt>{keys(k)}</dt><dd>{esc(re.sub(r'Margay(?!OS)', 'MargayOS', t))}</dd></div>" for k, t in rows) + "</dl>"
    return s
def releases():
    s = ""
    for part in re.split(r"(?m)^## ", (top/"CHANGELOG.md").read_text())[1:]:
        name, body = part.split("\n", 1); m = re.match(r"\s*\*(.+)\*\n", body)
        s += (f'<article id="{slug(name)}"><div class="when"><h2>{esc(name)}</h2><p class="pill">{esc(m[1])}</p></div>'
              f'<div class="doc">{md(body[m.end():])}</div></article>')
    return re.sub(r"(<h3) id=\"[^\"]*\"", r"\1", s)

# ---------- putting the pages together ----------
def fill(s):
    have = {"release": release["version"], "shots": shots}
    s = re.sub(r"<!--if (\w+)-->(.*?)(?:<!--else-->(.*?))?<!--end-->", lambda m: (m[2] if have[m[1]] else m[3]) or "", s, flags=re.S)
    s = re.sub(r"<!--guide (\S+) ?(.*?)-->", lambda m: guide(m[1], *filter(None, m[2].split(";"))), s)
    for name, make in (("APPS", apps), ("SHORTCUTS", shortcuts), ("RELEASES", releases), ("KEYBOARD", keyboard), ("VIEWS", views)):
        if f"<!--{name}-->" in s: s = s.replace(f"<!--{name}-->", make())
    s = re.sub(r"<!--cat ?([^>]*?)-->", lambda m: cat(**dict(a.split("=", 1) for a in m[1].replace("+", "\0").split())).replace("\0", " "), s)
    s = s.replace("{{N}}", str(sum(len(g["packages"]) for g in groups))).replace("{{SITE}}", SITE).replace("{{REPO}}", REPO)
    return re.sub(r"\{\{r\.(\w+)\}\}", lambda m: esc(str(release[m[1]])), s)
part = lambda n: (here/f"parts/{n}.html").read_text()
pages = {}
for f in sorted((here/"pages").glob("*.html")):
    m = re.match(r"<!--\n(.*?)\n-->\n", s := f.read_text(), re.S); about = dict(l.split(": ", 1) for l in m[1].split("\n"))
    head = part("head").replace("{{PATH}}", "" if f.stem == "index" else f.name)
    for k in ("title", "description"): head = head.replace("{{%s}}" % k.upper(), html.escape(about[k]))
    header = part("header").replace(f'href="{f.name}"', f'href="{f.name}" aria-current="page"')
    body, _, more = s[m.end():].partition("<!--more-->\n")
    page = fill(head + f'<body class="p-{f.stem}">\n' + header + '<main id="main">\n' + body + "</main>\n" + part("footer") + "</body>\n</html>\n")
    pages[f.name] = page.replace("<!--more-->", fill(more))
# GitHub shows 404.html at any address, so its own links must be full paths
base = re.sub(r"https://[^/]+", "", SITE)
pages["404.html"] = re.sub(r'\b(href|src)="(?!https?:|#|data:|/)', rf'\1="{base}', pages["404.html"])

bad = []
for name, s in pages.items():
    ids = lambda t: set(re.findall(r'\bid="([^"]+)"', t))
    if len(ids(s)) != len(re.findall(r'\bid="', s)): bad.append(f"{name}: an id is used twice")
    for u in re.findall(r'\b(?:href|src)="([^"]*)"', s) + re.findall(r'([^"\s]+) \d+w\b', s):
        if u.startswith(("http", "data:")): continue
        file, _, anchor = u.removeprefix(base).partition("#"); file = file or name
        if file not in pages and not (top/"docs/site"/file).exists() or anchor and anchor not in ids(pages.get(file, "")): bad.append(f"{name}: {u}")
    bad += [f"{name}: {x}" for x in re.findall(r"\{\{.*?\}\}|<!--[A-Za-z].*?-->|Margay Linux", s)]
if bad: sys.exit("Not written:\n  " + "\n  ".join(bad))
for f in ("site.css", "page.js"):
    v = hashlib.sha256((top/"docs/site"/f).read_bytes()).hexdigest()[:8]
    pages = {n: s.replace(f'{f}"', f'{f}?v={v}"') for n, s in pages.items()}
out.mkdir(exist_ok=True)
for name, s in pages.items(): (out/name).write_text(s); print(f"{name:15}{len(s)//1024:4} KB")
