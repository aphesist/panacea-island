#!/usr/bin/env python3
# Bake the brand marks for PkIcon (ui/DESIGN.md "Brand marks") into ui/PkBrands.js.
#
#   venv: python -m venv /tmp/bv && /tmp/bv/bin/pip install skia-pathops fonttools
#   run:  /tmp/bv/bin/python ui/tools/bake-brands.py            (writes ui/PkBrands.js)
#         /tmp/bv/bin/python ui/tools/bake-brands.py --svg DIR  (also one SVG per mark x state x size, to look at)
#
# Source: tools/brands/simple-icons.json (Simple Icons, CC0; see tools/brands/LICENSE). Each mark x
# state x size is ONE filled path (nonzero) in a size x size box: no masks, no runtime strokes.
#   in    (idle):     the glyph's OUTSIDE-stroke outline (ring = stroke(S, 2w) - S, so the inside of the
#                     glyph keeps the whole drawing and no two strokes meet inside it); Discord adds its
#                     solid eyes. Solid / line-like marks (Claude, Zen, Firefox, Spotify, Mullvad) are
#                     the logo a touch thinner (true offset inwards).
#   hover:            the same, heavier (one weight: 1.35 w, or half the thinning).
#   on    (selected): the clean solid logo, its own inner details intact (Telegram's fold, Discord's
#                     eyes, GitHub's tail), the same footprint as the outline: no stroke added.
# Glyph only, no disc (Telegram, Spotify, GitHub, YouTube: the glyph knocked out of the disc).
import json, os, re, sys
import pathops
from fontTools.svgLib.path import parse_path
from fontTools.pens.svgPathPen import SVGPathPen

HERE = os.path.dirname(os.path.abspath(__file__))
LOGOS = json.load(open(os.path.join(HERE, "brands", "simple-icons.json")))
OUT_JS = sys.argv[sys.argv.index("--out") + 1] if "--out" in sys.argv else os.path.join(HERE, "..", "PkBrands.js")
R, J = pathops.LineCap.ROUND_CAP, pathops.LineJoin.ROUND_JOIN

def P(d):
    p = pathops.Path(); parse_path(d, p.getPen()); return p
def dstr(p):
    pen = SVGPathPen(None, ntos=lambda v: ("%.2f" % v).rstrip("0").rstrip(".")); p.draw(pen); return pen.getCommands()
def U(a, b): return pathops.op(a, b, pathops.PathOp.UNION)
def D(a, b): return pathops.op(a, b, pathops.PathOp.DIFFERENCE)
def I(a, b): return pathops.op(a, b, pathops.PathOp.INTERSECTION)
def simp(p): return pathops.simplify(p, fix_winding=True)
def stroke(p, w):
    q = pathops.Path(); q.addPath(p); q.stroke(w, R, J, 4); q.convertConicsToQuads(); return simp(q)
def dil(p, t): return simp(p) if t <= 0 else U(p, stroke(p, 2 * t))
def ero(p, t): return simp(p) if t <= 0 else D(p, stroke(p, 2 * t))
def area(c):
    try: return abs(c.area)
    except Exception: return 0
def drop_small(p, minA):
    out = pathops.Path()
    for c in p.contours:
        if area(c) >= minA: out.addPath(c)
    return simp(out)
def circle(cx, cy, r):
    k = .5523 * r; p = pathops.Path()
    p.moveTo(cx + r, cy); p.cubicTo(cx + r, cy + k, cx + k, cy + r, cx, cy + r); p.cubicTo(cx - k, cy + r, cx - r, cy + k, cx - r, cy)
    p.cubicTo(cx - r, cy - k, cx - k, cy - r, cx, cy - r); p.cubicTo(cx + k, cy - r, cx + r, cy - k, cx + r, cy); p.close(); return p
def subpaths(d):
    idx = [m.start() for m in re.finditer(r"[Mm]", d)]; parts = []; start = (0, 0)
    for i, s0 in enumerate(idx):
        s = d[s0:(idx[i + 1] if i + 1 < len(idx) else len(d))]
        mm = re.match(r"^[Mm]\s*(-?(?:\d+\.?\d*|\.\d+))\s*,?\s*(-?(?:\d+\.?\d*|\.\d+))", s)
        x, y = float(mm.group(1)), float(mm.group(2))
        if s[0] == "m" and i > 0: x += start[0]; y += start[1]
        start = (x, y); parts.append("M%.4f %.4f" % (x, y) + s[mm.end():])
    return parts
def tf_fit(p, px, box):
    x0, y0, x1, y1 = p.bounds; s = box / max(x1 - x0, y1 - y0)
    return (s, 0, 0, s, px / 2 - (x0 + x1) / 2 * s, px / 2 - (y0 + y1) / 2 * s)
def fit(p, px, box): return p.transform(*tf_fit(p, px, box))

# ---- source shapes (logo units, 24 x 24)
def glyph_of(slug):
    d = LOGOS[slug]["d"]
    cont = circle(12, 12, 11.95) if slug == "github" else P(subpaths(d)[0])
    g = D(cont, P(d))
    if slug == "github":   # the rim is not a perfect circle: open by 0.15 to cut the slivers, keep the cat
        g = dil(ero(g, .15), .15); cs = sorted(g.contours, key=area, reverse=True); out = pathops.Path(); out.addPath(cs[0]); return simp(out)
    return drop_small(g, 0.6)
SRC = {s: glyph_of(s) for s in ["telegram", "youtube", "github", "spotify"]}
dd = subpaths(LOGOS["discord"]["d"])
SRC["discord_face"] = simp(P(dd[0])); SRC["discord"] = simp(P(LOGOS["discord"]["d"]))
SRC["discord_eyes"] = D(SRC["discord_face"], SRC["discord"])
for s in ["claude", "zenbrowser", "firefoxbrowser"]: SRC[s] = simp(P(LOGOS[s]["d"]))
SRC["mullvad"] = drop_small(D(P(subpaths(LOGOS["mullvad"]["d"])[0]), P(LOGOS["mullvad"]["d"])), 0.6)   # the mole

# Bots: the bot's face as the island draws its orb (bin/BotOrb.qml, boopis; Apache 2.0, (c) aphesist): a
# rounded square with two upright eyes. Treated like Discord: idle = the face outlined + solid eyes,
# selected = the solid face with the eyes knocked out.
def rrect(x, y, w, h, r):
    k = .5523 * r; p = pathops.Path()
    p.moveTo(x + r, y); p.lineTo(x + w - r, y); p.cubicTo(x + w - r + k, y, x + w, y + r - k, x + w, y + r)
    p.lineTo(x + w, y + h - r); p.cubicTo(x + w, y + h - r + k, x + w - r + k, y + h, x + w - r, y + h)
    p.lineTo(x + r, y + h); p.cubicTo(x + r - k, y + h, x, y + h - r + k, x, y + h - r)
    p.lineTo(x, y + r); p.cubicTo(x, y + r - k, x + r - k, y, x + r, y); p.close(); return p
def bots_face(px, box):
    x0 = (px - box) / 2; return rrect(x0, x0, box, box, box * .34)
def bots_eyes(px, box):
    # two upright eyes, a touch above the middle (the orb's idle face)
    ew, eh, gap = box * .15, box * .27, box * .16
    x0, y0 = px / 2 - ew - gap / 2, px / 2 - eh * .62; out = pathops.Path()
    for i in range(2): out.addPath(rrect(x0 + i * (ew + gap), y0, ew, eh, ew / 2))
    return simp(out)

# optical box per mark at 20 px (footprint, px), scales with the size
TGT = {"telegram": 16, "youtube": 13, "github": 17, "spotify": 16.5, "discord": 18.2, "claude": 16.8,
       "zenbrowser": 16.8, "firefoxbrowser": 17.2, "mullvad": 17.5}
SIZES = [18, 20, 24]
def wpx(px): return {18: 1.25, 20: 1.3, 24: 1.5}[px]   # outline weight = Fluent Regular's at that size
HOVER = 1.35                                          # hover outline weight, x w
THIN = {"spotify": .3, "claude": .14, "zenbrowser": .2, "firefoxbrowser": .3, "mullvad": .22}   # idle thinning (px / side at 20)

def outside(S, w): return D(stroke(S, 2 * w), S)
def inner(S, w): return I(S, stroke(S, 2 * w))

GH = sys.argv[sys.argv.index("--gh") + 1] if "--gh" in sys.argv else "A"   # A: picked (build 6; build 5 had B, /tmp/pk/build5/gh-options.png)   # GitHub idle / hover treatment
def gh_split(S):
    # the tail = what a wide opening (r 1) removes, its biggest piece; the body = the cat minus it, so
    # the ears and the body keep their own corners
    k = (S.bounds[2] - S.bounds[0]) / 17                  # 1 at the 20 px master
    cs = sorted(D(S, dil(ero(S, 1.4 * k), 1.4 * k)).contours, key=area, reverse=True)
    tail = pathops.Path(); tail.addPath(cs[0]); tail = simp(tail)
    opened = dil(ero(S, 1.4 * k), 1.4 * k)                  # smooth where the tail was, round elsewhere
    body = U(opened, D(S, dil(tail, 1.2 * k)))             # ... so put back the cat away from the tail
    bs = sorted(body.contours, key=area, reverse=True); b = pathops.Path(); b.addPath(bs[0])
    return simp(b), tail
def github_ring(S, w):
    # GitHub's tail is thinner than two outline strokes and hugs the body, so a plain outside outline
    # swells it into a blob. Three treatments (render them with --gh A|B|C):
    #   A: one silhouette: close the gap under the tail first, then outline the whole cat as one shape
    #   B: the body outlined, the tail left out (it comes back, solid, when selected)
    #   C: the body outlined, the tail a solid line of the outline's weight growing out of the ring
    body, tail = gh_split(S)
    if GH == "A":
        k = (S.bounds[2] - S.bounds[0]) / 17
        return outside(ero(dil(S, 1.6 * k), 1.6 * k), w)
    ring = outside(body, w)
    if GH == "B":
        return ring
    t = D(dil(tail, max(0, (w - .8) / 2)), body)           # the tail at the outline's weight, off the body's inside
    return U(ring, t)

# Claude and Zen, selected (owner, build 6: "don't feel heavier when selected"; Home's filled house is the
# reference): clearly heavier than the thin idle outline, not +0.2 px. Claude: the spark with much thicker
# rays and a filled centre; Zen: the rings swollen bold (the gaps close to hairlines). Same footprint as
# the idle mark: the logo is fitted smaller by the added weight first.
BOLD_ON = {"claude": float(os.environ.get("PK_CLAUDE_ON", ".38")), "zenbrowser": float(os.environ.get("PK_ZEN_ON", ".3"))}
CLAUDE_CORE = float(os.environ.get("PK_CLAUDE_CORE", ".12"))   # filled centre: radius as a share of the footprint
def heavy_on(slug, px, k):
    g = BOLD_ON[slug] * k
    S = fit(SRC[slug], px, TGT[slug] * k - 2 * g)
    out = dil(S, g)
    if slug == "claude":
        x0, y0, x1, y1 = S.bounds
        out = U(out, circle((x0 + x1) / 2, (y0 + y1) / 2, CLAUDE_CORE * TGT[slug] * k))
    return out

OUT = {}
def put(name, st, px, p): OUT.setdefault(name, {}).setdefault(st, {})[str(px)] = dstr(p)
def clean_mole(S): return dil(ero(dil(ero(S, .3), .3), .3), .3)   # opening + closing: drops sub-pixel crumbs

for px in SIZES:
    w = wpx(px); k = px / 20
    for slug in ["telegram", "youtube", "github"]:
        for st, ww in (("in", w), ("hover", w * HOVER)):
            S = fit(SRC[slug], px, TGT[slug] * k - 2 * ww)
            put(slug, st, px, github_ring(S, ww) if slug == "github" else outside(S, ww))
        put(slug, "on", px, fit(SRC[slug], px, TGT[slug] * k))
    # Discord: outline face + solid eyes; selected = the logo (face, eyes knocked out)
    for st, ww in (("in", w), ("hover", w * HOVER)):
        tf = tf_fit(SRC["discord_face"], px, TGT["discord"] * k - 2 * ww)
        face, eyes = SRC["discord_face"].transform(*tf), SRC["discord_eyes"].transform(*tf)
        put("discord", st, px, U(outside(face, ww), eyes))
    tf = tf_fit(SRC["discord_face"], px, TGT["discord"] * k)
    put("discord", "on", px, SRC["discord"].transform(*tf))
    # solid / line-like marks: idle thinner, hover between, selected = the logo as drawn
    for slug in ["spotify", "claude", "zenbrowser", "firefoxbrowser", "mullvad"]:
        S = fit(SRC[slug], px, TGT[slug] * k)
        if slug == "mullvad": S = clean_mole(S)
        t = THIN[slug] * k
        put(slug, "in", px, ero(S, t)); put(slug, "hover", px, ero(S, t / 2))
        put(slug, "on", px, heavy_on(slug, px, k) if slug in BOLD_ON else S)

    # Bots: the face outlined + solid eyes; selected = the solid face, eyes knocked out
    for st, ww in (("in", w), ("hover", w * HOVER)):
        bx = 16.6 * k - 2 * ww
        put("bots", st, px, U(outside(bots_face(px, bx), ww), bots_eyes(px, bx)))
    put("bots", "on", px, D(bots_face(px, 16.6 * k), bots_eyes(px, 16.6 * k)))

NAMES = {"zenbrowser": "zen", "firefoxbrowser": "firefox"}
marks = {NAMES.get(k, k): v for k, v in OUT.items()}
hdr = ("// GENERATED by ui/tools/bake-brands.py from ui/tools/brands/simple-icons.json (Simple Icons, CC0;\n"
       "// trademarks belong to their owners, see ui/tools/brands/LICENSE). Do not edit by hand: re-run the script.\n"
       "// marks[name][state][size] = an SVG path (one fill, nonzero) in a size x size box;\n"
       "// state: in (idle, outside outline) | hover (heavier) | on (selected: the clean logo). Sizes 18 / 20 / 24.\n"
       ".pragma library\n")
alias = {"discord-logo": "discord", "telegram-logo": "telegram", "spotify-logo": "spotify", "github-logo": "github",
         "youtube-logo": "youtube", "firefox-logo": "firefox", "zen-logo": "zen", "claude-logo": "claude", "mullvad-logo": "mullvad", "boopis": "bots"}
js = hdr + "var marks = " + json.dumps(marks, separators=(",", ":")) + ";\n" + \
     "var alias = " + json.dumps(alias) + ";\n" + \
     "function key(name) { return marks[name] ? name : (alias[name] || \"\"); }\n" + \
     "function path(name, state, size) {\n" \
     "    var m = marks[key(name)]; if (!m) return null;\n" \
     "    var s = size <= 18 ? 18 : size <= 21 ? 20 : 24;\n" \
     "    return { d: m[state][String(s)], vb: s };\n}\n"
open(OUT_JS, "w").write(js)
if "--svg" in sys.argv:
    od = sys.argv[sys.argv.index("--svg") + 1]; os.makedirs(od, exist_ok=True)
    for n, sts in marks.items():
        for st, sz in sts.items():
            for s, d in sz.items():
                open(os.path.join(od, f"{n}-{st}-{s}.svg"), "w").write(
                    f'<svg xmlns="http://www.w3.org/2000/svg" width="{s}" height="{s}" viewBox="0 0 {s} {s}"><path fill="#fff" d="{d}"/></svg>')
print("PkBrands.js:", len(js), "bytes;", sorted(marks))
