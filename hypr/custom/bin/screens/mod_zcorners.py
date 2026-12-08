# screens-patch module (runs last): every surface Panacea's own views draw as a circular-arc
# `Rectangle { radius }` becomes the kit's PkSquircle (Figma 60 % corners, ui/DESIGN.md "Corners").
# Not touched: pills and circles (radius >= half the height), small radii (< 8), blocks with a
# gradient. A `border` becomes `outlined` (hairline inside the edge). Only the type name, the border
# lines and the app-icon radii change; the rest of each block is left as it is. Idempotent: a
# converted block no longer says Rectangle. The edit is a function over the patched file (the REGEX
# stage), so no anchor text of any other patch is matched or changed.
import hashlib
import re

TOKENS = re.compile(r"\b(rSurface|rControl|rSmall|rIsland|rNested|concentric|rInner|boxR)\b")
ICON = re.compile(r"\bradius:\s*(?:width|tile\.v\.iconSize)\s*\*\s*0\.(?:2[3-9]|3)\b")   # an app-icon tile / plate
SUBS = [(re.compile(r"\bBehavior on border\.color\b"), "Behavior on strokeColor"),
        (re.compile(r"\bBehavior on border\.width\b"), "Behavior on strokeWidth"),
        (re.compile(r"\bborder\.color:"), "outlined: true; strokeColor:"),
        (re.compile(r"\bborder\.width:"), "strokeWidth:"),
        (re.compile(r"\bradius:\s*tile\.v\.iconSize\s*\*\s*0\.\d+"), "radius: tile.v.iconSize * 0.2237"),
        (re.compile(r"\bradius:\s*width\s*\*\s*0\.(?:2[3-9]|3)\b"), "radius: width * 0.2237")]
OPEN = re.compile(r"\bRectangle\s*\{")


def _skip_string(s, i):
    q = s[i]; i += 1
    while i < len(s) and s[i] != q:
        i += 2 if s[i] == "\\" else 1
    return i + 1


def _close(s, i):
    """index of the } matching the { at s[i]; also the depth-0 spans of the block's body."""
    depth, spans, start, n = 0, [], i + 1, len(s)
    while i < n:
        c = s[i]
        if c in "\"'":
            i = _skip_string(s, i); continue
        if c == "/" and s.startswith("//", i):
            i = s.find("\n", i); i = n if i < 0 else i; continue
        if c == "{":
            if depth == 1: spans.append((start, i))
            depth += 1
        elif c == "}":
            depth -= 1
            if depth == 1: start = i + 1
            if depth == 0:
                spans.append((start, i)); return i, spans
        i += 1
    return -1, []


def _num(v):
    m = re.match(r"^-?\d+(?:\.\d+)?$", v.strip())
    return float(m.group(0)) if m else None


def convert(text):
    edits = []   # (start, end, replacement) on the original text; blocks nest, their depth-0 spans never overlap
    for m in OPEN.finditer(text):
        end, spans = _close(text, m.end() - 1)
        if end < 0: continue
        body = "\n".join(text[a:b] for a, b in spans)
        body = re.sub(r"//[^\n]*", "", body)
        r = re.search(r"(?:^|[\s;])radius:\s*([^\n;]*)", body)
        if not r or re.search(r"(?:^|[\s;])gradient:", body): continue
        rv = r.group(1).strip()
        hv = re.search(r"(?:^|[\s;])(?:Layout\.preferredHeight|height):\s*([^\n;]*)", body)
        h = _num(hv.group(1)) if hv else None
        rn = _num(rv)
        fill = bool(re.search(r"anchors\.fill:|Layout\.fillWidth:", body))
        if ICON.match("radius: " + rv):
            ok = True
        elif TOKENS.search(rv):
            ok = not re.match(r"^(?:parent\.)?height\s*/\s*2", rv)
        elif rn is not None:
            ok = rn >= 8 and ((h is not None and 2 * rn < h - 0.5)
                              or (h is None and (fill or (hv and "width" not in hv.group(1)))))
        else:
            ok = False
        if not ok: continue
        if re.search(r"\bborder\b(?!\.(?:color|width)\b)", body): continue   # border {}, border.pixelAligned...
        hasbc = re.search(r"(?:^|[\s;])border\.color:", body)
        hasbw = re.search(r"(?:^|[\s;])border\.width:", body)
        if hasbw and not hasbc: continue
        edits.append((m.start(), m.end(), "PkSquircle {"))
        for a, b in spans:
            for pat, rep in SUBS:
                for k in pat.finditer(text, a, b):
                    edits.append((k.start(), k.end(), rep))
    out, pos = [], 0
    for a, b, r in sorted(edits):
        out.append(text[pos:a]); out.append(r); pos = b
    out.append(text[pos:])
    return "".join(out), sum(1 for e in edits if e[2] == "PkSquircle {")


class _Fn:   # a stable repr: screens-patch hashes repr(data) into its tag, a bare function's holds its address
    def __call__(self, m):
        return convert(m.group(0))[0]

    def __repr__(self):
        return "zcorners:" + hashlib.sha1(open(__file__, "rb").read()).hexdigest()[:12]


_fn = _Fn()


_ALL = r"(?s)\A.*\Z"
# Panacea's views this patcher owns; ChatView / PanaceaClaude* (chat-patch), shell.qml / SettingsView (portal-patch),
# AuthView, VpnView and the Set*.qml pages (their own patchers) get theirs in those patchers.
VIEWS = ("FilesView.qml", "LaunchpadView.qml", "AgentsView.qml", "AudioView.qml", "BatteryDetails.qml", "CalendarView.qml",
         "ClipboardView.qml", "ControlsView.qml", "LauncherView.qml", "MediaView.qml", "NotificationsView.qml",
         "QuickFileView.qml", "VaultSaveView.qml", "VaultView.qml", "WallpapersView.qml", "WeatherDetailsView.qml",
         "WhatsNewView.qml", "WidgetsView.qml")
REGEX = {f: [(_ALL, _fn, 1)] for f in VIEWS}
