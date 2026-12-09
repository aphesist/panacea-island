import QtQuick
import Quickshell
import Quickshell.Io

// Panacea kit - dominant colour from album art (SYSTEM.md section 10 O3): saturation-weighted
// 12-bin hue histogram lifted for WCAG contrast on black, extracted via album-color.py (works
// reliably on both local file:// and remote https:// art without Qt6 Canvas getImageData bugs).
Item {
    id: ac
    property var sys
    property string source: ""
    readonly property color fallback: !sys || !sys.pk ? "#ffffff"
        : (sys.pk.levelIndex === 0 ? sys.pk.fg : sys.pk.accentSubtle)
    property color extracted: fallback
    property bool hasExtracted: false
    property color color: hasExtracted && (!sys || !sys.pk || sys.pk.levelIndex > 0) ? extracted : fallback
    Behavior on color { ColorAnimation { duration: ac.sys && ac.sys.pk && !ac.sys.pk.still ? 280 : 0 } }

    width: 1; height: 1; visible: false
    property string _loaded: ""
    property var _cache: ({})
    readonly property string _script: Quickshell.env("HOME") + "/.config/hypr/custom/bin/album-color.py"

    function _load(raw) {
        var s = String(raw || "").trim();
        if (!s) {
            _loaded = "";
            hasExtracted = false;
            extracted = fallback;
            return;
        }
        if (s === _loaded && hasExtracted) return;
        _loaded = s;
        if (_cache[s]) {
            extracted = Qt.color(_cache[s]);
            hasExtracted = true;
            return;
        }
        extractor.pendingUrl = s;
        extractor.command = ["python3", _script, s];
        extractor.running = false;
        extractor.running = true;
    }

    Component.onCompleted: if (source) _load(source)
    onSourceChanged: _load(source)

    Process {
        id: extractor
        property string pendingUrl: ""
        stdout: StdioCollector {
            onStreamFinished: {
                var hex = String(text || "").trim();
                if (hex.length === 7 && hex.charAt(0) === "#") {
                    var c = ac._cache;
                    c[extractor.pendingUrl] = hex;
                    ac._cache = c;
                    if (extractor.pendingUrl === ac._loaded) {
                        ac.extracted = Qt.color(hex);
                        ac.hasExtracted = true;
                    }
                } else if (extractor.pendingUrl === ac._loaded) {
                    ac.hasExtracted = false;
                }
            }
        }
    }
}
