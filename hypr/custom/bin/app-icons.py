#!/usr/bin/env python3
"""One icon shape for every app in the launcher (macOS-like): each app's artwork on a tile with the
kit's G2 corners, and developer leftovers hidden.

Only per-user files change: tiles in ~/.local/share/panacea-island/app-icons, and .desktop copies in
~/.local/share/applications whose Icon= points at them (the original name is kept in X-Panacea-Icon).
`app-icons.py --undo` removes all of it. Re-run by panacea-app-icons.path when apps are installed.
"""
import configparser, glob, hashlib, json, math, os, re, shutil, struct, subprocess, sys, time, zlib

HOME = os.path.expanduser("~")
USER = HOME + "/.local/share/applications"
SYS = ["/usr/local/share/applications", "/usr/share/applications", "/var/lib/flatpak/exports/share/applications",
       HOME + "/.local/share/flatpak/exports/share/applications"]
OUT = HOME + "/.local/share/panacea-island/app-icons"
HERE = os.path.dirname(os.path.abspath(__file__))
SHADER = os.path.join(HERE, "..", "ui", "shaders", "PkAppIcon.frag.qsb")
MARK = "X-Panacea-Override=true"
HIDE = {"cmake-gui", "jconsole-java-openjdk", "jshell-java-openjdk", "lstopo", "qv4l2", "qvidcap", "foot-server",
        "footclient", "voxtype-configure", "btop", "yazi", "avahi-discover", "bssh", "bvnc",
        "panacea-files", "panacea-media", "panacea-text"}      # Panacea's three that open nothing



DARK = ("#2e2e34", "#0c0c0e")      # the system icons' tile, top / bottom
STROKE = 52
G1, G2, G3 = "#d9d9df", "#9c9ca6", "#5a5a63"      # the greys: bright, mid, dim


def grad(i, top, bottom):
    return f'<linearGradient id="{i}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{top}"/><stop offset="1" stop-color="{bottom}"/></linearGradient>'


def rect(x, y, w, h, r, fill):
    return f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{r}" fill="{fill}"/>'


def stroke(d, c, w=STROKE):
    return f'<path d="{d}" fill="none" stroke="{c}" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round"/>'


def mix(h, o, t):
    a = [int(h[i:i + 2], 16) for i in (1, 3, 5)]
    b = [int(o[i:i + 2], 16) for i in (1, 3, 5)]
    return "#%02x%02x%02x" % tuple(round(x + (y - x) * t) for x, y in zip(a, b))


def gear(cx, cy, r, teeth, depth):
    pts = []
    for i in range(teeth):
        for f, rr in ((0.00, r - depth), (0.16, r), (0.50, r), (0.66, r - depth)):
            an = (i + f) / teeth * 2 * math.pi
            pts.append(f"{cx + rr * math.cos(an):.1f},{cy + rr * math.sin(an):.1f}")
    return "M" + " L".join(pts) + "Z"


LIGHT = ("#ffffff", "#e8eaf0")      # the light tile, top / bottom


def icons(a):
    """the system icons, dark tiles + one accent element: slug -> (tile, back, body, defs)."""
    hi, lo = mix(a, "#ffffff", .28), mix(a, "#000000", .22)
    A = grad("acc", hi, lo) + grad("g1", "#ececf0", "#b4b4bd") + grad("g2", "#8e8e98", "#62626b")
    out = {}   # slug -> (tile, back, body(centred), defs)
    # Files: grey folder, the back panel + tab is the accent
    out["panacea-files"] = (DARK, "", '<path fill="url(#acc)" d="M150 300q0-62 62-62h190q30 0 50 22l44 48h316q62 0 62 62v360q0 62-62 62H212q-62 0-62-62z"/>'
        + rect(214, 346, 596, 300, 28, "#f4f4f7") + '<path fill="url(#g1)" d="M150 460q0-52 52-52h620q52 0 52 52v270q0 62-62 62H212q-62 0-62-62z"/>', A)
    out["panacea-editor"] = (DARK, "", "".join(rect(232, y, w, 30, 15, G3) for y, w in ((340, 560), (436, 500), (532, 560), (628, 410), (724, 520), (820, 300)))
        + rect(188, 270, 8, 700, 4, "#f4f4f7"), A)
    out["panacea-editor"] = (DARK, rect(0, 0, 1024, 214, 0, "url(#acc)") + "".join(f'<circle cx="{232 + i*112}" cy="214" r="17" fill="#00000040"/>' for i in range(6)), out["panacea-editor"][2], A)
    rows = ""
    for i, (w, c) in enumerate(((470, G1), (560, G2), (390, "url(#acc)"), (600, G1), (330, G2), (520, G2))):
        y = 236 + i * 104; rows += rect(164, y, 48, 44, 15, c) + rect(250, y, w, 44, 22, c)
    out["panacea-logs"] = (DARK, "", rows, A)
    out["panacea-passwords"] = (DARK, "", '<g transform="rotate(-45 512 512)"><path fill="url(#acc)" fill-rule="evenodd" d="M330 332a180 180 0 1 0 0.1 0ZM262 452a58 58 0 1 1-0.1 0Z"/>'
        + rect(470, 462, 400, 100, 40, "url(#g1)") + rect(700, 530, 70, 122, 24, "url(#g1)") + rect(808, 530, 62, 88, 22, "url(#g1)") + "</g>", A)
    cs = ("M184 340V252q0-68 68-68h88", "M684 184h88q68 0 68 68v88", "M840 684v88q0 68-68 68h-88", "M340 840h-88q-68 0-68-68v-88")
    out["panacea-screen"] = (DARK, "", "".join(stroke(d, G1) for d in cs) + f'<circle cx="512" cy="512" r="178" fill="none" stroke="{G1}" stroke-width="{STROKE}"/>'
        '<circle cx="512" cy="512" r="104" fill="url(#red)"/>', A + grad("red", "#ff5a52", "#d71921"))
    out["panacea-updates"] = (DARK, "", '<path fill="url(#b1)" d="M512 176L824 336L512 496L200 336Z"/><path fill="url(#b2)" d="M200 336L512 496V848L200 688Z"/>'
        '<path fill="url(#b3)" d="M824 336L512 496V848L824 688Z"/><path fill="url(#acc)" d="M338 265L650 425V545L590 512L560 560V470L248 311Z"/>',
        A + grad("b1", "#f0f0f4", "#c4c4cc") + grad("b2", "#9a9aa4", "#74747e") + grad("b3", "#74747e", "#52525a"))
    grid = "".join(f'<path d="M0 {y}H1024" stroke="#ffffff1c" stroke-width="6"/>' for y in (256, 420, 584, 748))
    out["panacea-tasks"] = (DARK, grid, f'<path d="M96 590H280L356 390L470 760L572 250L664 590H928" fill="none" stroke="#f4f4f7" stroke-width="{STROKE}" stroke-linecap="round" stroke-linejoin="round"/>'
        '<circle cx="572" cy="250" r="46" fill="url(#acc)"/>', A)
    out["panacea-settings"] = (DARK, "", f'<path fill="url(#g2)" d="{gear(512, 512, 372, 22, 54)}"/><circle cx="512" cy="512" r="268" fill="#1c1c20"/>'
        f'<path fill="url(#g1)" d="{gear(512, 512, 214, 34, 22)}"/><circle cx="512" cy="512" r="96" fill="url(#acc)"/><circle cx="512" cy="512" r="34" fill="#1c1c20"/>', A)
    out["foot"] = (DARK, "", stroke("M228 330L420 512L228 694", "#f4f4f7") + rect(500, 694 - STROKE // 2, 290, STROKE, STROKE // 2, "url(#acc)"), A)
    out["desktop-pc"] = (DARK, "", rect(150, 214, 724, 478, 48, "url(#g1)") + rect(182, 246, 660, 414, 22, "url(#acc)") + '<path fill="#8e8e98" d="M446 692h132l22 108H424z"/>'
        + rect(338, 786, 348, 46, 23, "url(#g1)") + '<path fill="#ffffff" d="M462 376L610 453L462 530Z"/>', A)
    # Calculator C: grey tile, four operator cells, "=" is the accent
    cells = ""; c = 300; gap = 40; o = 512 - c - gap // 2
    glyph = lambda cx, cy, k: {"+": stroke(f"M{cx-70} {cy}H{cx+70}M{cx} {cy-70}V{cy+70}", "#fff"), "-": stroke(f"M{cx-70} {cy}H{cx+70}", "#fff"),
        "x": stroke(f"M{cx-58} {cy-58}L{cx+58} {cy+58}M{cx+58} {cy-58}L{cx-58} {cy+58}", "#fff"),
        "=": stroke(f"M{cx-66} {cy-36}H{cx+66}M{cx-66} {cy+36}H{cx+66}", "#fff")}[k]
    for i, k in enumerate("+-x="):
        x, y = o + (i % 2) * (c + gap), o + (i // 2) * (c + gap)
        cells += rect(x, y, c, c, 72, "url(#acc)" if k == "=" else "url(#cell)") + glyph(x + c // 2, y + c // 2, k)
    out["panacea-calculator"] = (DARK, "", cells, A + grad("cell", "#4a4a52", "#34343a"))
    return out


ART = {   # drawn here where an app has no good artwork of its own
    "figma": '<svg xmlns="http://www.w3.org/2000/svg" width="684" height="1026" viewBox="0 0 38 57">'
             '<path fill="#1abcfe" d="M19 28.5a9.5 9.5 0 1 1 19 0 9.5 9.5 0 0 1-19 0z"/>'
             '<path fill="#0acf83" d="M0 47.5A9.5 9.5 0 0 1 9.5 38H19v9.5a9.5 9.5 0 1 1-19 0z"/>'
             '<path fill="#ff7262" d="M19 0v19h9.5a9.5 9.5 0 1 0 0-19H19z"/>'
             '<path fill="#f24e1e" d="M0 9.5A9.5 9.5 0 0 0 9.5 19H19V0H9.5A9.5 9.5 0 0 0 0 9.5z"/>'
             '<path fill="#a259ff" d="M0 28.5A9.5 9.5 0 0 0 9.5 38H19V19H9.5A9.5 9.5 0 0 0 0 28.5z"/></svg>',
}
SYSTEM = ["panacea-files", "panacea-editor", "panacea-logs", "panacea-passwords", "panacea-screen", "panacea-updates", "panacea-tasks",
          "panacea-settings", "foot", "desktop-pc", "panacea-calculator"]      # drawn here in the accent, edge to edge on a dark tile
FLAT = set(SYSTEM)
PREFS = HOME + "/.config/hypr/custom/island-prefs.json"
STATE = {"accent": "#6C63FF", "force": False}


def accent_for_icons():
    """the colour of the system icons' one accent element, from the island's prefs (Settings > Appearance)."""
    try:
        p = json.load(open(PREFS, encoding="utf-8"))
    except Exception:
        p = {}
    c = str(p.get("accentColor") or "#6C63FF").strip()
    if re.fullmatch(r"#[0-9a-fA-F]{3}", c):
        c = "#" + "".join(ch * 2 for ch in c[1:])
    if not re.fullmatch(r"#[0-9a-fA-F]{6}([0-9a-fA-F]{2})?", c):
        c = "#6C63FF"
    return "#f2f2f2" if p.get("colourLevel") == "monochrome" else c[:7].lower()


def alpha_bbox(path):
    """exact bounds (x0, y0, x1, y1) of what is more than ~38 % opaque in an 8-bit RGBA PNG."""
    d = open(path, "rb").read()
    i, idat = 8, b""
    while i < len(d):
        n, kind = struct.unpack(">I4s", d[i:i + 8])
        if kind == b"IHDR":
            w, h = struct.unpack(">II", d[i + 8:i + 16])
        elif kind == b"IDAT":
            idat += d[i + 8:i + 8 + n]
        i += n + 12
    raw, stride = zlib.decompress(idat), w * 4
    prev, x0, y0, x1, y1 = bytearray(stride), w, h, 0, 0
    for y in range(h):
        f, line = raw[y * (stride + 1)], bytearray(raw[y * (stride + 1) + 1:(y + 1) * (stride + 1)])
        if f == 1:
            for x in range(4, stride):
                line[x] = (line[x] + line[x - 4]) & 255
        elif f == 2:
            line = bytearray((a + b) & 255 for a, b in zip(line, prev))
        elif f == 3:
            for x in range(stride):
                line[x] = (line[x] + ((line[x - 4] if x >= 4 else 0) + prev[x]) // 2) & 255
        elif f == 4:
            for x in range(stride):
                a, b, c = (line[x - 4] if x >= 4 else 0), prev[x], (prev[x - 4] if x >= 4 else 0)
                pa, pb, pc = abs(b - c), abs(a - c), abs(a + b - 2 * c)
                line[x] = (line[x] + (a if pa <= pb and pa <= pc else b if pb <= pc else c)) & 255
        prev = line
        hit = [x for x in range(w) if line[x * 4 + 3] > 96]
        if hit:
            x0, x1, y0, y1 = min(x0, hit[0]), max(x1, hit[-1] + 1), min(y0, y), y + 1
    return x0, y0, x1, y1


def system_svg(slug, accent):
    """the finished 1024 drawing: dark tile, back layer, the subject centred by its bounds (the editor's and the
    calculator's margins are the design, so they are not moved). Bounds depend on the drawing only: cached."""
    tile, back, body, defs = icons(accent)[slug]
    wrap = lambda inner: f'<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024"><defs>{defs}</defs>{inner}</svg>'
    dx = dy = 0.0
    if slug not in ("panacea-editor", "panacea-calculator"):
        cf = OUT + "/src/centre.json"
        try:
            cache = json.load(open(cf))
        except Exception:
            cache = {}
        key = slug + hashlib.md5(body.encode()).hexdigest()
        if key not in cache:
            probe = f"{OUT}/src/{slug}.probe"
            open(probe + ".svg", "w").write(wrap(body))
            subprocess.run(["rsvg-convert", "-w", "1024", "-h", "1024", probe + ".svg", "-o", probe + ".png"], check=True)
            cache[key] = alpha_bbox(probe + ".png")
            os.remove(probe + ".svg")
            os.remove(probe + ".png")
            json.dump(cache, open(cf, "w"))
        x0, y0, x1, y1 = cache[key]
        dx, dy = 512 - (x0 + x1) / 2, 512 - (y0 + y1) / 2
    svg = wrap(f'<rect width="1024" height="1024" fill="url(#bg)"/>{back}<g transform="translate({dx:.1f} {dy:.1f})">{body}</g>')
    return svg.replace("<defs>", "<defs>" + grad("bg", *tile), 1)


def system_src(slug, force=False):
    """the system icon's SVG on disk, redrawn only when asked (accent changed), missing or older than this script."""
    p, png = f"{OUT}/src/{slug}.svg", f"{OUT}/{slug}.png"
    if not force and not STATE["force"] and os.path.exists(p) and os.path.exists(png) and os.path.getmtime(png) >= os.path.getmtime(__file__):
        return p
    open(p, "w").write(system_svg(slug, STATE["accent"]))
    return p

FILES = HERE + "/app-icons-art"   # artwork shipped with the script (zen's logo, obsidian's gem on a full-bleed tile)
SHIPPED = {"zen-browser", "obsidian"}
APP_ICON = {"desktop-pc-stream": "desktop-pc", "panacea-files": "panacea-files"}      # an app that borrows another's icon gets its own
BRANDS = {"discord": ("#5865f2", "#ffffff"), "spotify-client": ("#000000", "#1ed760")}   # Simple Icons paths
STYLE = {   # icon name -> (mode, tile colour, size of the artwork against the tile); the rest is measured
    "discord": ("glyph", "#5865f2", .64), "spotify-client": ("glyph", "#17171a", .66),
    "zen-browser": ("full", None, 1.04), "figma": ("glyph", "light", .60),
    "boopis": ("glyph", "#1f1f23", .60), "chromium": ("glyph", "light", .74), "firefox": ("glyph", "light", .76),
    "mullvad-vpn": ("badge", "#192e45", .98), "com-notion-app-desktop": ("glyph", "light", .72), "mpv": ("glyph", "light", .74), "moonlight": ("glyph", "light", .72),
    "claude-desktop": ("full", None, 1.04), "obsidian": ("full", None, 1.04),
}

def entry(path):
    c = configparser.RawConfigParser(strict=False, interpolation=None)
    c.optionxform = str
    try:
        c.read(path, encoding="utf-8")
        return c["Desktop Entry"]
    except Exception:
        return None


def resolve(name):
    if name.startswith("/"):
        return name if os.path.exists(name) else None
    bases = [HOME + "/.local/share/icons/hicolor", "/usr/share/icons/hicolor", HOME + "/.local/share/flatpak/exports/share/icons/hicolor",
             "/var/lib/flatpak/exports/share/icons/hicolor"]
    for base in bases:
        p = f"{base}/scalable/apps/{name}.svg"
        if os.path.exists(p):
            return p
    found = [p for base in bases for p in glob.glob(f"{base}/*x*/apps/{name}.png")]
    if found:
        return max(found, key=lambda p: int(re.search(r"/(\d+)x\d+/", p)[1]))
    for p in [f"/usr/share/pixmaps/{name}{e}" for e in (".svg", ".png", ".xpm")] + glob.glob(f"/usr/share/icons/*/scalable/*/{name}.svg"):
        if os.path.exists(p):
            return p
    return None


def source(name):
    if name in SYSTEM:
        return system_src(name)
    if name in SHIPPED and os.path.exists(f"{FILES}/{name}.png"):
        return f"{FILES}/{name}.png"
    art = ART.get(name)
    if name in BRANDS:
        brands = os.path.join(HERE, "..", "ui", "tools", "brands", "simple-icons.json")
        if not os.path.exists(brands):
            brands = HOME + "/repos/panacea-island/hypr/custom/ui/tools/brands/simple-icons.json"
        if os.path.exists(brands):
            d = json.load(open(brands))[{"spotify-client": "spotify"}.get(name, name)]["d"]
            art = (f'<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 24 24">'
                   f'<path fill="{BRANDS[name][1]}" d="{d}"/></svg>')
    if not art and name.startswith("panacea-"):
        # the island's own icons draw a border of their own: it would show as stray strokes on our curve
        p = resolve(name)
        if p and p.endswith(".svg"):
            art = re.sub(r'<rect[^>]*stroke="[^>]*/>', "", open(p).read()).replace('fill="#0a0a0a"', 'fill="#26262a"')
    if art:
        p = f"{OUT}/src/{name}.svg"
        open(p, "w").write(art)
        return p
    return resolve(name)


def png_pixels(path):
    """-> (width, height, rows of RGBA) for the PNGs icons come as; None if it's something else."""
    d = open(path, "rb").read()
    if d[:8] != b"\x89PNG\r\n\x1a\n":
        return None
    i, idat, pal, trns = 8, b"", b"", b""
    while i < len(d):
        n, kind = struct.unpack(">I4s", d[i:i + 8])
        body = d[i + 8:i + 8 + n]
        if kind == b"IHDR":
            w, h, depth, colour, _, _, interlace = struct.unpack(">IIBBBBB", body)
        elif kind == b"PLTE":
            pal = body
        elif kind == b"tRNS":
            trns = body
        elif kind == b"IDAT":
            idat += body
        i += n + 12
    if interlace or (depth < 8 and colour != 3):
        return None
    chans = {0: 1, 2: 3, 3: 1, 4: 2, 6: 4}[colour]
    stride, bpp = (w * chans * depth + 7) // 8, max(1, chans * depth // 8)
    raw, prev, rows = zlib.decompress(idat), bytearray(stride), []
    for y in range(h):
        f = raw[y * (stride + 1)]
        line = bytearray(raw[y * (stride + 1) + 1:(y + 1) * (stride + 1)])
        for x in range(stride):
            a = line[x - bpp] if x >= bpp else 0
            b = prev[x]
            if f == 1:
                line[x] = (line[x] + a) & 255
            elif f == 2:
                line[x] = (line[x] + b) & 255
            elif f == 3:
                line[x] = (line[x] + (a + b) // 2) & 255
            elif f == 4:
                c = prev[x - bpp] if x >= bpp else 0
                p = a + b - c
                pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
                line[x] = (line[x] + (a if pa <= pb and pa <= pc else b if pb <= pc else c)) & 255
        prev = line
        step = max(1, w // 256)
        if y % max(1, h // 256):
            continue
        row = []
        for x in range(0, w, step):
            if colour == 3:
                k = (line[x * depth // 8] >> (8 - depth - x * depth % 8)) & ((1 << depth) - 1)
                row.append((*pal[k * 3:k * 3 + 3], trns[k] if k < len(trns) else 255))
            else:
                v = line[x * bpp:x * bpp + bpp:depth // 8]
                row.append((v[0], v[0], v[0], v[1] if chans == 2 else 255) if chans < 3 else (v[0], v[1], v[2], v[3] if chans == 4 else 255))
        rows.append(row)
    return w, h, rows


def measure(path):
    """the artwork's own bounds (many icons carry padding), as fractions of the image, and what it is like."""
    got = png_pixels(path)
    if not got:
        return None
    w, h, rows = got
    H, W = len(rows), len(rows[0])
    x0, y0, x1, y1, solid, lum, sx, sy = W, H, 0, 0, 0, 0.0, 0, 0
    for y, row in enumerate(rows):
        for x, (r, g, b, a) in enumerate(row):
            if a < 96:
                continue
            solid += 1
            lum += .2126 * r + .7152 * g + .0722 * b
            sx += x
            sy += y
            x0, x1, y0, y1 = min(x0, x), max(x1, x), min(y0, y), max(y1, y)
    if not solid:
        return None
    bw, bh = x1 - x0 + 1, y1 - y0 + 1
    return {"w": w, "h": h, "box": (x0 / W, y0 / H, bw / W, bh / H), "cover": solid / (bw * bh), "lum": lum / solid,
            "mid": (sx / solid / W, sy / solid / H)}


def shade(colour, by):
    v = [int(colour[i:i + 2], 16) for i in (1, 3, 5)]
    return "#" + "".join(f"{max(0, min(255, round(c + (255 - c) * by if by > 0 else c * (1 + by)))):02x}" for c in v)


def times(colour, by):
    return "#" + "".join(f"{min(255, round(int(colour[i:i + 2], 16) * by)):02x}" for i in (1, 3, 5))


def rim_colour(src, m):
    """the colour all round a disc's edge, if it is one colour; else None."""
    got = png_pixels(src)
    if not got:
        return None
    rows = got[2]
    H, W = len(rows), len(rows[0])
    bx, by, bw, bh = m["box"]
    cx, cy, r = (bx + bw / 2) * W, (by + bh / 2) * H, min(bw * W, bh * H) / 2
    seen = []
    for i in range(48):
        an = i / 48 * 2 * math.pi
        x, y = int(cx + math.cos(an) * r * .93), int(cy + math.sin(an) * r * .93)
        p = rows[min(H - 1, max(0, y))][min(W - 1, max(0, x))]
        if p[3] > 200:
            seen.append(p[:3])
    if len(seen) < 40:
        return None
    mid = [sorted(c[k] for c in seen)[len(seen) // 2] for k in range(3)]
    same = sum(all(abs(c[k] - mid[k]) < 22 for k in range(3)) for c in seen)
    return "#" + "".join(f"{v:02x}" for v in mid) if same > len(seen) * .85 else None


def cornered(src, m):
    """are all four corners filled? a rounded square is; a cube or a hexagon isn't."""
    got = png_pixels(src)
    if not got:
        return True
    rows = got[2]
    H, W = len(rows), len(rows[0])
    bx, by, bw, bh = m["box"]
    return all(rows[int((by + bh * v) * H)][int((bx + bw * u) * W)][3] > 200 for u in (.1, .9) for v in (.1, .9))


def subject(src, m, colour):
    """the bounds of what is drawn on a disc (everything that isn't the disc's colour), as fractions."""
    got = png_pixels(src)
    if not got:
        return None
    rows = got[2]
    H, W = len(rows), len(rows[0])
    bx, by, bw, bh = m["box"]
    cx, cy, r = (bx + bw / 2) * W, (by + bh / 2) * H, min(bw * W, bh * H) / 2 * .96
    c = [int(colour[i:i + 2], 16) for i in (1, 3, 5)]
    hit = [(x, y) for y, row in enumerate(rows) for x, p in enumerate(row)
           if p[3] > 200 and (x - cx) ** 2 + (y - cy) ** 2 < r * r and any(abs(p[i] - c[i]) > 30 for i in range(3))]
    if not hit:
        return None
    xs, ys = [p[0] for p in hit], [p[1] for p in hit]
    return min(xs) / W, min(ys) / H, (max(xs) + 1 - min(xs)) / W, (max(ys) + 1 - min(ys)) / H


def centred(slug, src):
    """our own drawings: move the subject so its bounds sit dead centre, whatever was typed above."""
    art = open(src, encoding="utf-8").read()
    if "<!--bg-->" not in art or slug == "panacea-editor":      # the editor is a page: its margin is the design
        return
    probe = f"{OUT}/src/{slug}.probe.svg"
    open(probe, "w").write(re.sub(r"<!--bg-->.*?<!--/bg-->", "", art, flags=re.S))
    subprocess.run(["rsvg-convert", "-w", "256", "-h", "256", probe, "-o", probe + ".png"], check=True)
    m = measure(probe + ".png")
    os.remove(probe)
    os.remove(probe + ".png")
    if m:
        bx, by, bw, bh = m["box"]
        art = art.replace('translate(0 0)', f'translate({(0.5 - bx - bw / 2) * 1024:.1f} {(0.5 - by - bh / 2) * 1024:.1f})')
        open(src, "w").write(art)


def job(slug, src, out):
    """how to place this artwork on the tile (app-icons.qml draws it)."""
    if slug in ART:
        centred(slug, src)
    if src.endswith(".svg") or src.endswith(".svgz"):
        png = f"{OUT}/src/{slug}.png"
        subprocess.run(["rsvg-convert", "-w", "1024", "-h", "1024", "-a", src, "-o", png], check=True)
        src = png
    if slug in FLAT:        # drawn edge to edge: the picture is the tile
        return {"src": src, "out": out, "full": True, "top": DARK[0], "bottom": DARK[1], "x": 0, "y": 0, "w": 512, "h": 512}
    m = measure(src) or {"w": 1, "h": 1, "box": (0, 0, 1, 1), "cover": 1.0, "lum": 128, "mid": (.5, .5)}
    bx, by, bw, bh = m["box"]
    aspect = (bw * m["w"]) / (bh * m["h"])
    mode, bg, scale = STYLE.get(slug, ("auto", None, None))
    light = bg == "light"
    if slug in ART and slug not in STYLE:
        mode, scale = "full", 1.0
    if bg == "light":
        bg = None
    if slug.startswith("libreoffice"):
        mode, bg, scale, light = "glyph", None, .72, True
    if mode == "auto":      # a solid square-ish drawing brings its own background; anything else gets a tile
        mode = "full" if m["cover"] > .88 and abs(aspect - 1) < .08 and cornered(src, m) else "glyph"
    disc = .72 < m["cover"] < .84 and abs(aspect - 1) < .05
    if disc and slug not in STYLE and slug not in ART and rim_colour(src, m):
        mode, scale = "badge", None
    if mode == "badge":     # no circle inside the square: the tile takes the disc's own colour, flat
        colour = rim_colour(src, m) or bg or "#1f1f23"
        pw, ph = bw * m["w"], bh * m["h"]
        k = 464.0 * (scale or .98) / max(pw, ph)
        sx, sy, sw, sh = subject(src, m, colour) or m["box"]     # centre what's on the disc, with room round it
        k = min(k, 464.0 * .72 / max(sw * m["w"], sh * m["h"]))
        return {"src": src, "out": out, "full": True, "top": times(colour, 1.05), "bottom": times(colour, .95),
                "x": 256 - (sx + sw / 2) * m["w"] * k, "y": 256 - (sy + sh / 2) * m["h"] * k, "w": m["w"] * k, "h": m["h"] * k}
    full = mode == "full"
    if not bg:
        bg = "#1f1f23" if m["lum"] > 190 or full else "#f7f7f9"
    if not scale:
        scale = 1.04 if full else .62 if m["cover"] > .7 else .68 if m["cover"] > .42 else .72
    tile = 464.0
    pw, ph = bw * m["w"], bh * m["h"]                      # the drawing itself, in source pixels
    k = tile * scale / (min(pw, ph) if full else max(pw, ph))
    cx, cy = bx + bw / 2, by + bh / 2
    top, bottom = (LIGHT if light else (shade(bg, .07), shade(bg, -.07)))
    return {"src": src, "out": out, "full": full, "top": top, "bottom": bottom,
            "x": 256 - cx * m["w"] * k, "y": 256 - cy * m["h"] * k, "w": m["w"] * k, "h": m["h"] * k}


def put(path, text):
    if not os.path.exists(path) or open(path, encoding="utf-8").read() != text:
        open(path, "w", encoding="utf-8").write(text)


def with_keys(text, keys):
    """text with these keys set in [Desktop Entry]."""
    head, sep, rest = text.partition("\n[Desktop Action")
    for k, v in keys.items():
        head, n = re.subn(rf"(?m)^{k}=.*$", lambda m: f"{k}={v}", head)
        if not n:
            head = head.replace("[Desktop Entry]\n", f"[Desktop Entry]\n{k}={v}\n", 1)
    return head + sep + rest


def undo():
    for f in glob.glob(USER + "/*.desktop"):
        t = open(f, encoding="utf-8").read()
        if MARK in t:
            os.remove(f)
            continue
        m = re.search(r"(?m)^X-Panacea-Icon=(.*)$", t)
        if m:
            t = re.sub(r"(?m)^Icon=.*$", lambda _: "Icon=" + m[1], t, 1)
            put(f, re.sub(r"(?m)^(X-Panacea-Icon=.*|NoDisplay=true)\n", "", t))


def bake(jobs):
    """draw the tiles (app-icons.qml) and tell the launcher: it reads OUT/rev and reloads its icons."""
    if not jobs:
        return
    jf = OUT + "/src/jobs.json"
    json.dump(jobs, open(jf, "w"))
    # on the Intel GPU (mesa), never waking the NVIDIA one
    env = dict(os.environ, QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="rhi", QSG_RHI_BACKEND="opengl",
               __GLX_VENDOR_LIBRARY_NAME="mesa", QML_XHR_ALLOW_FILE_READ="1", QT_FORCE_STDERR_LOGGING="1")
    env.setdefault("DISPLAY", ":0")
    r = subprocess.run(["qml6", os.path.join(HERE, "app-icons.qml"), "--", jf], env=env, timeout=180, capture_output=True, text=True)
    print("".join(l + "\n" for l in r.stderr.splitlines() if "app-icons" in l), end="")
    open(OUT + "/rev", "w").write(str(time.time_ns() // 1000000))      # in place: the launcher's watcher keeps its inode


def system_accent_changed():
    """set STATE: this run draws with the prefs' accent; force a redraw of the system icons if it is not the one on disk."""
    STATE["accent"] = accent_for_icons()
    try:
        have = open(OUT + "/src/system.accent").read().strip()
    except OSError:
        have = ""
    STATE["force"] = have != STATE["accent"]


def system_only():
    """--system: just the system icons, in the current accent."""
    os.makedirs(OUT + "/src", exist_ok=True)
    system_accent_changed()
    jobs = []
    for slug in SYSTEM:
        src = system_src(slug)
        out = f"{OUT}/{slug}.png"
        if STATE["force"] or not os.path.exists(out) or os.path.getmtime(out) < max(os.path.getmtime(p) for p in (__file__, os.path.join(HERE, "app-icons.qml"), SHADER)):
            jobs.append(job(slug, src, out))
    bake(jobs)
    open(OUT + "/src/system.accent", "w").write(STATE["accent"])
    print(f"app-icons: system icons in {STATE['accent']}, {len(jobs)} tiles drawn")


def main():
    if "--undo" in sys.argv:
        return undo()
    if "--system" in sys.argv:
        return system_only()
    system_accent_changed()
    os.makedirs(OUT + "/src", exist_ok=True)
    os.makedirs(USER, exist_ok=True)
    apps = {}
    for d in SYS:
        for f in glob.glob(d + "/*.desktop"):
            apps.setdefault(os.path.basename(f)[:-8], f)
    for f in glob.glob(USER + "/*.desktop"):
        if MARK not in open(f, encoding="utf-8").read():
            apps[os.path.basename(f)[:-8]] = f
    for f in glob.glob(USER + "/*.desktop"):      # an app that was uninstalled: drop our copy of it
        n = os.path.basename(f)[:-8]
        if MARK in open(f, encoding="utf-8").read() and n not in apps:
            os.remove(f)

    jobs, done = [], {}
    for app, path in sorted(apps.items()):
        e = entry(path)
        if e is None or e.get("Type") != "Application":
            continue
        text = open(path, encoding="utf-8").read()
        own = path.startswith(USER + "/")
        keys = {}
        if app in HIDE:
            keys["NoDisplay"] = "true"
        elif e.get("NoDisplay", "").lower() == "true":
            continue
        if app not in HIDE or app in SYSTEM:      # a hidden system app (panacea-files) still gets its baked tile
            name = e.get("X-Panacea-Icon") or e.get("Icon")
            if not name:
                continue
            slug = APP_ICON.get(app) or re.sub(r"\W+", "-", os.path.splitext(os.path.basename(name))[0])
            if slug not in done:
                src = source(slug if slug in ART or slug in SYSTEM or slug.startswith("panacea-") else name)
                if not src:
                    print(f"app-icons: no artwork for {app} ({name})")
                    continue
                out = f"{OUT}/{slug}.png"
                newest = max(os.path.getmtime(p) for p in (__file__, os.path.join(HERE, "app-icons.qml"), SHADER))
                if slug not in ART and slug not in BRANDS and slug not in SYSTEM:
                    newest = max(newest, os.path.getmtime(src))
                if not os.path.exists(out) or os.path.getmtime(out) < newest or (slug in SYSTEM and STATE["force"]):
                    try:
                        jobs.append(job(slug, src, out))
                    except Exception as err:      # one broken icon must not stop the others
                        print(f"app-icons: {app}: {err}")
                        continue
                done[slug] = out
            keys.update({"Icon": done[slug], "X-Panacea-Icon": name})
        new = with_keys(text, keys)
        if own:
            put(path, new)
        else:
            put(f"{USER}/{app}.desktop", with_keys(new, {"X-Panacea-Override": "true"}))

    bake(jobs)
    open(OUT + "/src/system.accent", "w").write(STATE["accent"])
    print(f"app-icons: {len(done)} apps, {len(jobs)} tiles drawn")
    subprocess.run(["update-desktop-database", "-q", USER], check=False)


main()
