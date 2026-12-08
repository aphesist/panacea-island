#!/usr/bin/env python3
"""Apple's springs (ui/PkMotion.qml) across every screen of the shell, Panacea's own included.

Rewrites ease-out easings to PkMotion's spring curve and points the island's morph timing at it.
Idempotent (a rewritten line no longer matches), so it can run after the other patchers any time.
Files the lock screen loads are left alone: a motion mistake must never break locking.
Also copies the kit's compiled shaders (ui/shaders/*.qsb). Re-run by panacea-motion-patch.path.
"""
import glob, os, re

D = os.path.expanduser("~/.config/panacea")
HERE = os.path.dirname(os.path.abspath(__file__))
TAG = "// panacea-local motion v1\n"
EASE = r"Easing\.(?:OutCubic|OutBack|OutQuint|OutQuad|OutExpo)"
PAT = re.compile(r"easing\.type:(?P<expr>[^;{}\n]*?" + EASE + r"[^;{}\n]*?)(?P<end>[ \t]*(?:;|\}|//|\n))")
SHELL = [
    (r"(property int animMs:\s*noMotion \? 0 : )cfg\.animMove\b", r"\1PkMotion.ms"),
    (r"(property real animBounce:\s*noMotion \? 0 : )cfg\.animBounce / 100", r"\1PkMotion.bounce"),
    (r"Math\.max\(animBounce, 0\.24\)", "animBounce"),
]


def write(path, data, mode="w"):
    # in place, never tmp + rename: Quickshell's watcher loses a swapped file
    with open(path, mode, **({} if "b" in mode else {"encoding": "utf-8"})) as f:
        f.write(data)


def lock_files():
    seen, todo = set(), ["lock.qml"]
    while todo:
        name = todo.pop()
        path = os.path.join(D, name)
        if name in seen or not os.path.exists(path):
            continue
        seen.add(name)
        for t in set(re.findall(r"\b([A-Z]\w+)\s*(?:\{|\.)", open(path, encoding="utf-8").read())):
            todo.append(t + ".qml")
    return seen


def screens_targets():
    names = set()
    for f in glob.glob(os.path.join(HERE, "screens", "mod_*.py")):
        names |= set(re.findall(r"""["'](\w+\.qml)["']\s*:""", open(f, encoding="utf-8").read()))
    return names


def ease(text):
    def sub(m):
        expr = m["expr"]
        after = text[m.end():m.end() + 80].lstrip()
        line = text[text.rfind("\n", 0, m.start()) + 1:text.find("\n", m.end() - 1)]
        if "bezierCurve" in line or expr.rstrip().endswith(("?", ":")) or (m["end"].endswith("\n") and after[:1] in ("?", ":")):
            return m[0]
        soft = re.search(r"ColorAnimation|opacity|[Ff]ade|color", line)
        return ("easing.type:" + re.sub(EASE, "Easing.BezierSpline", expr).rstrip()
                + "; easing.bezierCurve: PkMotion." + ("soft" if soft else "curve") + m["end"])
    return PAT.sub(sub, text)


HOVER_FROM = re.compile(r'((?:\w+\.)+)(hover|hoverPill) : "transparent"')
HOVER_DUR = re.compile(r"(Behavior on color \{ ColorAnimation \{ duration: )(?:1[0-9]{2}|2[0-4]0)((?:; easing\.type: Easing\.OutCubic)?)( \} \})")
HOVER_LINE = re.compile(r"^\s*color:.*\.(?:hover|hoverPill)\b.*veil\(0\)\)?\s*(?://.*)?$")


def hover(text):
    """One hover timing everywhere (ui/PkMotion.hover): a wash fades from its own rgb at alpha 0 (not from
    "transparent", which blends through dark grey and trails the text), on the same 120 ms linear
    ColorAnimation as the text / icon colour; a hover wash with no Behavior of its own gets one."""
    text = HOVER_FROM.sub(lambda m: m[0].replace('"transparent"', m[1] + "veil(0)"), text)
    text = HOVER_DUR.sub(r"\1PkMotion.hover\3", text)
    L = text.split("\n")
    out = []
    for i, l in enumerate(L):
        out.append(l)
        nxt = L[i + 1].lstrip()[:1] if i + 1 < len(L) else ""
        if HOVER_LINE.match(l) and nxt not in ("?", ":") and "Behavior on color" not in "\n".join(L[max(0, i - 4):i + 5]):
            out.append(re.match(r"\s*", l)[0] + "Behavior on color { ColorAnimation { duration: PkMotion.hover } }")
    return "\n".join(out)


def main():
    for src in glob.glob(os.path.join(HERE, "..", "ui", "shaders", "*.qsb")):
        data = open(src, "rb").read()
        dst = os.path.join(D, os.path.basename(src))
        if not os.path.exists(dst) or open(dst, "rb").read() != data:
            write(dst, data, "wb")
    if not os.path.exists(os.path.join(D, "PkMotion.qml")):
        print("motion-patch: PkMotion.qml not there yet (portal-patch copies it)")
        return
    skip = lock_files() | {"PkMotion.qml"}
    waiting = screens_targets()
    changed = 0
    for path in glob.glob(os.path.join(D, "*.qml")):
        if os.path.basename(path) in skip:
            continue
        cur = open(path, encoding="utf-8").read()
        # screens-patch anchors on the original lines: never get there before it
        if os.path.basename(path) in waiting and "panacea-local screens patch" not in cur:
            continue
        out = ease(hover(cur))
        if os.path.basename(path) == "shell.qml":
            for pat, rep in SHELL:
                out = re.sub(pat, rep, out)
        if out != cur:
            if "panacea-local motion" not in out:
                out = TAG + out
            write(path, out)
            changed += 1
    if changed:
        print(f"motion-patch: {changed} files")


main()
