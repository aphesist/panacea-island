#!/usr/bin/env python3
# panacea-island - site icons for the island's lists (the vault's logins), from the browsers' OWN
# favicon store: the same icons Zen keeps (favicons.sqlite, the store panacea-dock.uc.js reads for
# $XDG_RUNTIME_DIR/panacea-zen-icons). Local only: nothing is fetched, nothing is sent, nothing is
# printed (the hosts can be private).
#   site-icons.py HOST...    save the icons it finds for these hosts (skips the ones already saved)
# Writes ~/.local/share/panacea-island/site-icons/<host>.png and index.json
# ({host: {"file": "<host>.png", "dark": bool}}): "dark" = a black logo on clear (GitHub, X...),
# which the island puts on a light plate (as ZenTagIcon does).
import glob, importlib.util, json, os, re, sqlite3, subprocess, sys

HOME = os.path.expanduser("~")
OUT = os.path.join(HOME, ".local/share/panacea-island/site-icons")
INDEX = os.path.join(OUT, "index.json")
STORES = (sorted(glob.glob(os.path.join(HOME, ".config/zen/*/favicons.sqlite")))
          + sorted(glob.glob(os.path.join(HOME, ".zen/*/favicons.sqlite")))
          + sorted(glob.glob(os.path.join(HOME, ".config/mozilla/firefox/*/favicons.sqlite"))))


_ZTI = []


def is_dark(data):
    """zen-tag-icons.py's test (one rule for both)."""
    try:
        if not _ZTI:
            p = os.path.join(os.path.dirname(os.path.abspath(__file__)), "zen-tag-icons.py")
            spec = importlib.util.spec_from_file_location("zen_tag_icons", p)
            m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
            _ZTI.append(m)
        return bool(_ZTI[0].is_dark(data))
    except Exception:
        return False


def best(rows):
    """The icon closest to 64 px (SVG counts as large), as bytes."""
    def score(r):
        w = r[0] if r[0] != 65535 else 64
        return abs(w - 64) + (0 if w >= 32 else 100)
    rows = [r for r in rows if r[1]]
    return min(rows, key=score)[1] if rows else None


def lookup(db, host):
    hosts = [host]
    parts = host.split(".")
    if len(parts) > 2:
        hosts.append(".".join(parts[-2:]))        # accounts.example.com -> example.com
    for h in hosts:
        pats = [f"https://{h}/%", f"http://{h}/%", f"https://www.{h}/%"]
        rows = []
        for p in pats:
            rows += db.execute("select i.width, i.data from moz_pages_w_icons p join moz_icons_to_pages ip on ip.page_id = p.id "
                               "join moz_icons i on i.id = ip.icon_id where p.page_url like ?", (p,)).fetchall()
            rows += db.execute("select width, data from moz_icons where root = 1 and icon_url like ?", (p,)).fetchall()
        data = best(rows)
        if data:
            return data
    return None


def to_png(data):
    if data[:8] == b"\x89PNG\r\n\x1a\n":
        return data
    if b"<svg" in data[:4000]:
        r = subprocess.run(["rsvg-convert", "-w", "64", "-h", "64", "-a", "-f", "png"], input=data,
                           capture_output=True, timeout=20)
        if r.returncode == 0 and r.stdout[:8] == b"\x89PNG\r\n\x1a\n":
            return r.stdout
    return None


def main():
    hosts = [h.lower() for h in sys.argv[1:] if re.fullmatch(r"[a-z0-9.-]{1,253}", h.lower())]
    os.makedirs(OUT, exist_ok=True)
    try: index = json.load(open(INDEX))
    except Exception: index = {}
    todo = [h for h in dict.fromkeys(hosts) if h not in index]
    if not todo:
        return
    dbs = []
    for s in STORES:
        try: dbs.append(sqlite3.connect("file:" + s.replace("?", "%3f") + "?immutable=1", uri=True))
        except Exception: pass
    changed = False
    for h in todo:
        for db in dbs:
            try: data = lookup(db, h)
            except Exception: data = None
            png = to_png(data) if data else None
            if png:
                name = h + ".png"
                with open(os.path.join(OUT, name), "wb") as f: f.write(png)
                index[h] = {"file": name, "dark": is_dark(png)}
                changed = True
                break
    if changed:
        with open(INDEX, "w") as f:   # in place: the island watches it
            json.dump(index, f, indent=1)


if __name__ == "__main__":
    main()
