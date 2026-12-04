#!/usr/bin/env python3
# panacea-island - fetches the real site icon (the one the site uses as its favicon, 128 px) for
# every @tag in zen-tags.json, for the island's Zen bar. Cached in
# ~/.local/share/panacea-island/zen-tag-icons/<tag>.png plus index.json ({tag: {"dark": bool, "color": "#rrggbb"|null}}):
# "dark" icons (a black logo on transparent, like X or GitHub) get a light plate behind them.
#   zen-tag-icons.py            fetch the missing ones
#   zen-tag-icons.py --force    fetch all again
#   zen-tag-icons.py --tag NAME fetch one (the bar runs this after "@+ name url")
# Sources, first that works: the logo itself as a cut-out SVG (tag "logo", else LOGOS below):
#   "logos:<name>[/<hex>]" full-colour logos, github.com/gilbarbara/logos (CC0); /hex recolours a one-colour one
#   "si:<slug>[/<hex>]" Simple Icons (CC0), one colour: the brand's, or the one given (white for black logos)
# rendered to PNG with rsvg-convert; else the site's favicon via Google's favicon service.
# Nothing personal is sent.
import json, os, struct, sys, urllib.parse, urllib.request, zlib

HOME = os.path.expanduser("~")
TAGS = os.path.join(HOME, ".config/panacea/scripts/custom/zen-tags.json")
OUT = os.path.join(HOME, ".local/share/panacea-island/zen-tag-icons")
INDEX = os.path.join(OUT, "index.json")


LOGOS = {
    "google": "logos:google-icon", "images": "logos:google-icon", "maps": "logos:google-maps",
    "translate": "si:googletranslate", "scholar": "si:googlescholar",
    "ddg": "logos:duckduckgo", "bing": "logos:bing", "brave": "logos:brave",
    "startpage": "si:startpage", "kagi": "si:kagi",
    "youtube": "logos:youtube-icon", "x": "si:x/ffffff", "reddit": "logos:reddit-icon",
    "instagram": "si:instagram", "tiktok": "logos:tiktok-icon", "twitch": "logos:twitch",
    "pinterest": "logos:pinterest", "linkedin": "logos:linkedin-icon", "hn": "logos:ycombinator",
    "wiki": "si:wikipedia/ffffff", "wikipt": "si:wikipedia/ffffff", "dict": "si:wikipedia/ffffff",
    "wolfram": "si:wolfram", "claude": "logos:claude-icon", "chatgpt": "logos:openai-icon/ffffff",
    "perplexity": "logos:perplexity-icon", "github": "si:github/ffffff", "code": "si:github/ffffff",
    "so": "logos:stackoverflow-icon", "mdn": "si:mdnwebdocs/ffffff", "archwiki": "logos:archlinux",
    "aur": "logos:archlinux", "pkg": "logos:archlinux", "npm": "logos:npm-icon", "pypi": "logos:pypi",
    "spotify": "logos:spotify-icon", "soundcloud": "si:soundcloud", "genius": "si:genius",
    "imdb": "si:imdb", "letterboxd": "si:letterboxd/ffffff", "steam": "si:steam/ffffff",
    "protondb": "si:protondb", "mail": "si:protonmail",
}


def svg_logo(spec):
    """PNG bytes of a cut-out logo, or None."""
    import subprocess
    kind, _, name = spec.partition(":")
    tint = ""
    if kind == "logos":
        name, _, tint = name.partition("/")   # "logos:name/ffffff": a one-colour logo, recoloured
        url = f"https://raw.githubusercontent.com/gilbarbara/logos/main/logos/{name}.svg"
    elif kind == "si":
        url = f"https://cdn.simpleicons.org/{name}"
    else:
        return None
    req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
    with urllib.request.urlopen(req, timeout=15) as r:
        svg = r.read()
    if b"<svg" not in svg[:2000]:
        return None
    if tint:
        import re
        svg = re.sub(rb"(<svg[^>]*>)", rb"\1<style>path,circle,rect,polygon,ellipse,g{fill:#" + tint.encode() + rb" !important}</style>", svg, count=1)
    out = subprocess.run(["rsvg-convert", "-w", "128", "-h", "128", "-a", "-f", "png"], input=svg,
                         capture_output=True, timeout=20)
    return out.stdout if out.returncode == 0 and out.stdout[:8] == b"\x89PNG\r\n\x1a\n" else None


def png_pixels(data):
    """(width, height, rows of RGBA tuples) for 8-bit PNGs; None if unsupported."""
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        return None
    pos, idat, plte, trns, ihdr = 8, b"", None, None, None
    while pos < len(data):
        n, kind = struct.unpack(">I4s", data[pos:pos + 8])
        body = data[pos + 8:pos + 8 + n]
        pos += 12 + n
        if kind == b"IHDR": ihdr = struct.unpack(">IIBBBBB", body)
        elif kind == b"PLTE": plte = body
        elif kind == b"tRNS": trns = body
        elif kind == b"IDAT": idat += body
        elif kind == b"IEND": break
    w, h, depth, ctype, _, _, interlace = ihdr
    if depth != 8 or interlace:
        return None
    ch = {0: 1, 2: 3, 3: 1, 4: 2, 6: 4}.get(ctype)
    if not ch:
        return None
    raw, stride, prev, rows, i = zlib.decompress(idat), w * ch, bytearray(w * ch), [], 0
    for _ in range(h):
        f, line = raw[i], bytearray(raw[i + 1:i + 1 + stride]); i += 1 + stride
        for x in range(stride):
            a = line[x - ch] if x >= ch else 0
            b = prev[x]
            c = prev[x - ch] if x >= ch else 0
            if f == 1: line[x] = (line[x] + a) & 255
            elif f == 2: line[x] = (line[x] + b) & 255
            elif f == 3: line[x] = (line[x] + (a + b) // 2) & 255
            elif f == 4:
                p = a + b - c; pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
                line[x] = (line[x] + (a if pa <= pb and pa <= pc else b if pb <= pc else c)) & 255
        prev, px = line, []
        for x in range(w):
            v = line[x * ch:(x + 1) * ch]
            if ctype == 6: px.append(tuple(v))
            elif ctype == 2: px.append((v[0], v[1], v[2], 255))
            elif ctype == 0: px.append((v[0], v[0], v[0], 255))
            elif ctype == 4: px.append((v[0], v[0], v[0], v[1]))
            else:
                k = v[0]; r, g, bb = plte[k * 3:k * 3 + 3]
                px.append((r, g, bb, trns[k] if trns and k < len(trns) else 255))
        rows.append(px)
    return w, h, rows


def is_dark(data):
    """A mostly-dark logo with see-through parts: unreadable on the island's black."""
    p = png_pixels(data)
    if not p:
        return False
    _, _, rows = p
    lum, n, clear = 0.0, 0, 0
    for row in rows:
        for r, g, b, a in row:
            if a < 40: clear += 1; continue
            lum += max(r, g, b) / 255; n += 1   # brightness: a red logo is not "dark"
    total = n + clear
    return bool(n) and clear / total > 0.08 and lum / n < 0.28


def get(origin):
    q = urllib.parse.urlencode({"client": "SOCIAL", "type": "FAVICON", "fallback_opts": "TYPE,SIZE,URL", "url": origin, "size": "128"})
    req = urllib.request.Request("https://t2.gstatic.com/faviconV2?" + q, headers={"User-Agent": "Mozilla/5.0"})
    with urllib.request.urlopen(req, timeout=15) as r:
        return r.read()


GLOBE = None   # what the service sends when it has no icon for a site


def main_color(data):
    """The logo's own colour (the most common saturated hue, its typical shade) as #rrggbb; None for
    black/white/grey logos or images this can't read (JPEG)."""
    import colorsys
    p = png_pixels(data)
    if not p:
        return None
    _, _, rows = p
    buckets, seen = {}, 0
    for row in rows:
        for r, g, b, a in row:
            if a < 128: continue
            seen += 1
            h, l, sat = colorsys.rgb_to_hls(r / 255, g / 255, b / 255)
            if sat < 0.35 or l < 0.15 or l > 0.88: continue
            k = int(h * 24) % 24
            e = buckets.setdefault(k, [0, 0, 0, 0])
            e[0] += 1; e[1] += r; e[2] += g; e[3] += b
    if not buckets or not seen:
        return None
    n, r, g, b = max(buckets.values(), key=lambda e: e[0])
    if n / seen < 0.06:
        return None
    return "#%02x%02x%02x" % (r // n, g // n, b // n)


def fetch(tag):
    global GLOBE
    if GLOBE is None:
        try: GLOBE = get("https://no-such-site-panacea.invalid")
        except Exception: GLOBE = b""
    site = tag.get("home") or tag.get("url", "")
    u = urllib.parse.urlsplit(site.replace("%s", ""))
    hosts = [u.netloc]
    parts = u.netloc.split(".")
    if len(parts) > 2: hosts.append(".".join(parts[-2:]))   # mail.proton.me -> proton.me
    for host in hosts:
        try: data = get(f"{u.scheme}://{host}")
        except Exception: continue
        if data == GLOBE: continue
        if data[:8] == b"\x89PNG\r\n\x1a\n" or data[:3] == b"\xff\xd8\xff":   # PNG or JPEG
            return data
    raise ValueError("no icon known for this site")


def main():
    args = sys.argv[1:]
    force = "--force" in args
    only = args[args.index("--tag") + 1].lower() if "--tag" in args else None
    tags = json.load(open(TAGS)).get("tags", [])
    os.makedirs(OUT, exist_ok=True)
    try: index = json.load(open(INDEX))
    except Exception: index = {}
    for t in tags:
        name = str(t.get("tag", "")).lower()
        if not name or (only and name != only): continue
        path = os.path.join(OUT, name + ".png")
        if os.path.exists(path) and not force and not only: continue
        try:
            data, kind = None, "favicon"
            spec = t.get("logo") or LOGOS.get(name)
            if spec:
                try: data = svg_logo(spec)
                except Exception as e: print(f"{name}: logo {spec} failed ({e}), using the favicon")
                if data: kind = "logo"
            if not data:
                data = fetch(t)
            with open(path + ".tmp", "wb") as f: f.write(data)
            os.replace(path + ".tmp", path)
            index[name] = {"dark": kind == "favicon" and is_dark(data), "color": main_color(data), "kind": kind}
            print(f"{name}: {kind}{' (dark)' if index[name]['dark'] else ''}")
        except Exception as e:
            print(f"{name}: failed ({e})")
    with open(INDEX, "w") as f:   # in place: the island watches it
        json.dump(index, f, indent=1)


if __name__ == "__main__":
    main()
