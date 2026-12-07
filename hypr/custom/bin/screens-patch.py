#!/usr/bin/env python3
"""The island's round-2 screens on Panacea's own views and scripts (build 7): Recording,
Power, Files grid, the picture viewer, press feedback (0.97 only) and the English strings.

The changes live in modules next to this file, bin/screens/mod_*.py, each one a dict per
target (a path relative to ~/.config/panacea):
    PATCHES = {"RecordView.qml": [(old, new), ...]}     # every old must occur exactly once
    REGEX   = {"AudioView.qml": [(pattern, repl, min_count), ...]}
    FILES   = {"RecordView.qml": ("RecordView.qml", ["startRecord()", ...])}
              # the whole file is ours (bin/screens/<src>); applied only while Panacea's
              # original still has every listed anchor (its API), else left alone
    COPY    = ["PkNav.js"]                                # ui/ or bin/screens/ files copied as is
    NEEDS   = {"FilesView.qml": "panacea-local portal patch"}   # only on top of that patch

Per file all-or-nothing and idempotent. The file as it was before this patch is kept as
<file>.screens-base (the next version re-applies from it, as long as the other patchers'
tags in it still match); a tag line at the end carries a hash of the modules. Files that
portal-patch.py also patches are patched only after it (NEEDS), so its .pristine copies
never contain this patch. Re-run by panacea-screens-patch.path after updates.
Undo: copy <file>.screens-base back over <file> (in place).
"""
import hashlib, importlib.util, os, re, shutil, sys

D = os.path.expanduser("~/.config/panacea")
HERE = os.path.dirname(os.path.abspath(__file__))
MODDIR = os.path.join(HERE, "screens")
UI = os.path.join(HERE, "..", "ui")
PREFIX = "panacea-local screens patch "
OTHER_TAG = re.compile(r"panacea-local (?!screens)[\w-]+ patch v?[\w.]+")


def load_modules():
    mods = []
    if not os.path.isdir(MODDIR):
        return mods
    for name in sorted(os.listdir(MODDIR)):
        if not (name.startswith("mod_") and name.endswith(".py")):
            continue
        spec = importlib.util.spec_from_file_location(name[:-3], os.path.join(MODDIR, name))
        m = importlib.util.module_from_spec(spec)
        try:
            spec.loader.exec_module(m)
        except Exception as e:   # one broken module must not take the others down
            print(f"screens-patch: module {name} failed to load: {e}", file=sys.stderr)
            continue
        mods.append((name, m))
    return mods


def comment(path, text):
    return ("# " if path.endswith((".sh", ".py")) else "// ") + text


def write(path, text):
    # in place: Quickshell's file watcher loses a file that is swapped for a new one
    with open(path, "r+" if os.path.exists(path) else "w", encoding="utf-8") as f:
        f.seek(0)
        f.write(text)
        f.truncate()


def strip_tag(text):
    return "".join(l for l in text.splitlines(True) if PREFIX not in l)


def apply(rel, specs):
    """specs: list of (modname, kind, data). -> True if changed, False if untouched, None on error."""
    path = os.path.join(D, rel)
    if not os.path.exists(path):
        print(f"screens-patch: {rel} missing - skipped", file=sys.stderr)
        return None
    digest = hashlib.sha1()
    for mod, kind, data in specs:
        digest.update(f"{mod}:{kind}:{data!r}".encode())
        if kind == "file":
            digest.update(open(os.path.join(MODDIR, data[0]), "rb").read())
    tag = PREFIX + digest.hexdigest()[:10]
    cur = open(path, encoding="utf-8").read()
    for mod, kind, data in specs:
        if kind == "needs" and data not in cur:
            print(f"screens-patch: {rel} waits for '{data}' - skipped for now")
            return False
    if tag in cur:
        return False
    base_path = path + ".screens-base"
    if PREFIX in cur:
        if not os.path.exists(base_path):
            print(f"screens-patch: {rel} has an older patch but no .screens-base - untouched", file=sys.stderr)
            return None
        src = open(base_path, encoding="utf-8").read()
        if set(OTHER_TAG.findall(src)) != set(OTHER_TAG.findall(cur)):
            print(f"screens-patch: {rel}: another patcher changed it since - untouched", file=sys.stderr)
            return None
        fresh = False
    else:
        src, fresh = cur, True
    out = src
    for mod, kind, data in specs:
        if kind == "file":
            name, anchors = data
            missing = [a for a in anchors if a not in src]
            if missing:
                print(f"screens-patch: {rel}: Panacea's version lacks {missing[0]!r} ({mod}) - untouched", file=sys.stderr)
                return None
            out = open(os.path.join(MODDIR, name), encoding="utf-8").read()
        elif kind == "patch":
            pv = re.search(r"panacea-local portal patch (v\d+)", out)
            for old, new in data:
                if pv:   # anchors may quote portal-patch's tag: follow its current version
                    old = re.sub(r"(panacea-local portal patch )v\d+", r"\g<1>" + pv.group(1), old)
                    new = re.sub(r"(panacea-local portal patch )v\d+", r"\g<1>" + pv.group(1), new)
                if out.count(old) != 1:
                    print(f"screens-patch: {rel}: anchor not found ({mod}): {old.strip()[:70]!r} - untouched", file=sys.stderr)
                    return None
                out = out.replace(old, new, 1)
        elif kind == "regex":
            for pat, repl, least in data:
                out, n = re.subn(pat, repl, out)
                if n < least:
                    print(f"screens-patch: {rel}: pattern matched {n} < {least} ({mod}): {pat[:60]!r} - untouched", file=sys.stderr)
                    return None
    if not out.endswith("\n"):
        out += "\n"
    out += comment(rel, tag) + "\n"
    if fresh:
        write(base_path, src)
    write(path, out)
    return True


def main():
    mods = load_modules()
    targets, copies = {}, []
    for name, m in mods:
        for rel, pat in getattr(m, "NEEDS", {}).items():
            targets.setdefault(rel, []).append((name, "needs", pat))
        for rel, data in getattr(m, "FILES", {}).items():
            targets.setdefault(rel, []).append((name, "file", data))
        for rel, data in getattr(m, "PATCHES", {}).items():
            targets.setdefault(rel, []).append((name, "patch", data))
        for rel, data in getattr(m, "REGEX", {}).items():
            targets.setdefault(rel, []).append((name, "regex", data))
        copies += getattr(m, "COPY", [])
    status = 0
    for f in copies:   # new files of ours that Panacea's views use: written first
        src = os.path.join(MODDIR, f) if os.path.exists(os.path.join(MODDIR, f)) else os.path.join(UI, f)
        dst = os.path.join(D, f)
        new = open(src, encoding="utf-8").read()
        if not os.path.exists(dst) or open(dst, encoding="utf-8").read() != new:
            write(dst, new)
            print(f"screens-patch: copied {f}")
    # "file" specs first in each target (they replace the text the patches then edit)
    order = {"needs": 0, "file": 1, "patch": 2, "regex": 3}
    for rel in sorted(targets):
        specs = sorted(targets[rel], key=lambda s: order[s[1]])
        r = apply(rel, specs)
        if r is None:
            status = 2
        elif r:
            print(f"screens-patch: patched {rel}")
    return status


if __name__ == "__main__":
    sys.exit(main())
