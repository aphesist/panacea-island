#!/usr/bin/env python3
"""One icon shape for every app in the launcher (macOS-like): each app's artwork on a tile with the
kit's G2 corners, and developer leftovers hidden.

Only per-user files change: tiles in ~/.local/share/panacea-island/app-icons, and .desktop copies in
~/.local/share/applications whose Icon= points at them (the original name is kept in X-Panacea-Icon).
`app-icons.py --undo` removes all of it. Re-run by panacea-app-icons.path when apps are installed.
"""
import configparser, glob, json, os, re, shutil, subprocess, sys

HOME = os.path.expanduser("~")
USER = HOME + "/.local/share/applications"
SYS = ["/usr/local/share/applications", "/usr/share/applications", "/var/lib/flatpak/exports/share/applications",
       HOME + "/.local/share/flatpak/exports/share/applications"]
OUT = HOME + "/.local/share/panacea-island/app-icons"
HERE = os.path.dirname(os.path.abspath(__file__))
MARK = "X-Panacea-Override=true"
HIDE = {"cmake-gui", "jconsole-java-openjdk", "jshell-java-openjdk", "lstopo", "qv4l2", "qvidcap", "foot-server",
        "footclient", "voxtype-configure", "btop", "yazi", "avahi-discover", "bssh", "bvnc",
        "panacea-files", "panacea-media", "panacea-text"}      # Panacea's three that open nothing
ZEN = "".join(f'<circle cx="512" cy="512" r="{r}" fill="none" stroke="#F76F53" stroke-width="{w}"/>'
              for r, w in ((273, 54), (181, 39), (104, 23)))
ART = {   # drawn here where an app has no good artwork of its own
    "zen-browser": f'<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024">{ZEN}</svg>',
    "figma": '<svg xmlns="http://www.w3.org/2000/svg" width="342" height="513" viewBox="0 0 38 57">'
             '<path fill="#1abcfe" d="M19 28.5a9.5 9.5 0 1 1 19 0 9.5 9.5 0 0 1-19 0z"/>'
             '<path fill="#0acf83" d="M0 47.5A9.5 9.5 0 0 1 9.5 38H19v9.5a9.5 9.5 0 1 1-19 0z"/>'
             '<path fill="#ff7262" d="M19 0v19h9.5a9.5 9.5 0 1 0 0-19H19z"/>'
             '<path fill="#f24e1e" d="M0 9.5A9.5 9.5 0 0 0 9.5 19H19V0H9.5A9.5 9.5 0 0 0 0 9.5z"/>'
             '<path fill="#a259ff" d="M0 28.5A9.5 9.5 0 0 0 9.5 38H19V19H9.5A9.5 9.5 0 0 0 0 28.5z"/></svg>',
    "foot": '<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 24 24" fill="none" '
            'stroke="#ffffff" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round">'
            '<path d="M4 6l6 6-6 6"/><path d="M13 18h7"/></svg>',
}
BRANDS = {"discord": ("#5865f2", "#ffffff"), "spotify-client": ("#000000", "#1ed760")}   # Simple Icons paths
STYLE = {   # icon name -> (mode, tile colour, scale)
    "discord": ("glyph", "#5865f2", .66), "spotify-client": ("glyph", "#26262a", .66),
    "zen-browser": ("glyph", "#26262a", .70), "figma": ("glyph", "#26262a", .66), "foot": ("glyph", "#101012", .56),
    "boopis": ("glyph", "#26262a", .60), "chromium": ("glyph", "#ffffff", .78), "firefox": ("glyph", "#ffffff", .80),
    "mullvad-vpn": ("full", "#192e45", 1.0), "mpv": ("glyph", "#2a1236", .80), "moonlight": ("glyph", "#53606c", .80),
    "claude-desktop": ("full", None, 1.04), "obsidian": ("full", "#262626", 1.08),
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


def main():
    if "--undo" in sys.argv:
        return undo()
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
        else:
            name = e.get("X-Panacea-Icon") or e.get("Icon")
            if not name:
                continue
            slug = re.sub(r"\W+", "-", os.path.splitext(os.path.basename(name))[0])
            if slug not in done:
                src = source(slug if slug in ART or slug.startswith("panacea-") else name)
                if not src:
                    print(f"app-icons: no artwork for {app} ({name})")
                    continue
                out = f"{OUT}/{slug}.png"
                mode, bg, scale = STYLE.get(slug, ("full", "#26262a", 1.1) if slug.startswith("panacea-") else ("auto", None, None))
                if slug.startswith("libreoffice"):
                    mode, bg, scale = "glyph", "#ffffff", .76
                if not os.path.exists(out) or os.path.getmtime(out) < max(os.path.getmtime(src), os.path.getmtime(__file__)):
                    jobs.append({"src": src, "out": out, "mode": mode, "bg": bg, "scale": scale})
                done[slug] = out
            keys = {"Icon": done[slug], "X-Panacea-Icon": name}
        new = with_keys(text, keys)
        if own:
            put(path, new)
        else:
            put(f"{USER}/{app}.desktop", with_keys(new, {"X-Panacea-Override": "true"}))

    if jobs:
        jf = OUT + "/src/jobs.json"
        json.dump(jobs, open(jf, "w"))
        env = dict(os.environ, QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software", QML_XHR_ALLOW_FILE_READ="1",
                   QT_FORCE_STDERR_LOGGING="1")
        r = subprocess.run(["qml6", os.path.join(HERE, "app-icons.qml"), "--", jf], env=env, timeout=180, capture_output=True, text=True)
        print("".join(l + "\n" for l in r.stderr.splitlines() if "app-icons" in l), end="")
        for f in glob.glob(OUT + "/*.raster.png"):
            os.remove(f)
    print(f"app-icons: {len(done)} apps, {len(jobs)} tiles drawn")
    subprocess.run(["update-desktop-database", "-q", USER], check=False)


main()
