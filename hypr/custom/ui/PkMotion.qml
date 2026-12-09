pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Panacea kit - the one motion setting. Apple's three springs (SwiftUI .smooth / .snappy / .bouncy:
// 0.5 s perceptual duration, bounce 0 / 0.15 / 0.3). The choice lives in panacea/custom/motion.json
// (kept across Panacea updates; hypr/custom/animations.lua reads it for windows).
//   shapes:      PkMorph { ms: PkMotion.ms; bounce: PkMotion.bounce }   (sys.animMs / sys.animBounce)
//   animations:  easing.type: Easing.BezierSpline; easing.bezierCurve: PkMotion.curve
//                (PkMotion.soft for colour and opacity: never overshoots)
Singleton {
    id: m
    property string preset: "snappy"
    readonly property real bounce: preset === "bouncy" ? 0.3 : preset === "snappy" ? 0.15 : 0
    readonly property int hover: 120                    // THE hover timing: wash, text colour, icon colour, all linear, in and out (= PkTheme.dFast)
    readonly property int ms: 625                       // settle time of the 0.5 s spring
    readonly property var curve: spring(bounce)
    readonly property var soft: spring(0)
    readonly property int swap: 260                    // a tab / page swap (SYSTEM.md 4.1): the 0.25 s critically damped spring settles in ~0.26 s; play it with `swapCurve`
    readonly property var swapCurve: soft

    // the spring's response as a Bezier spline (10 cubic pieces, exact slopes); t = 1 is the settle time
    function spring(b) {
        var w = 2 * Math.PI * 1.25, z = 1 - b, wd = w * Math.sqrt(Math.max(0, 1 - z * z));
        function x(t) { return z < 1 ? 1 - Math.exp(-z * w * t) * (Math.cos(wd * t) + z * w / wd * Math.sin(wd * t))
                                     : 1 - (1 + w * t) * Math.exp(-w * t); }
        function v(t) { return z < 1 ? Math.exp(-z * w * t) * w * w / wd * Math.sin(wd * t)
                                     : w * w * t * Math.exp(-w * t); }
        var n = 10, h = 1 / n, o = [];
        for (var i = 0; i < n; i++) {
            var a = i * h, e = (i + 1) * h, last = i === n - 1;
            var x1 = last ? 1 : x(e), v1 = last ? 0 : v(e);
            o.push(a + h / 3, x(a) + v(a) * h / 3, e - h / 3, x1 - v1 * h / 3, last ? 1 : e, x1);
        }
        return o;
    }
    function set(p) {
        m.preset = p;
        Quickshell.execDetached(["sh", "-c",
            "mkdir -p \"$HOME/.config/panacea/custom\" && printf '{\"preset\":\"%s\"}\\n' \"$1\" > \"$HOME/.config/panacea/custom/motion.json\" && hyprctl reload >/dev/null", "sh", p]);
    }
    FileView {
        path: Quickshell.env("HOME") + "/.config/panacea/custom/motion.json"
        watchChanges: true; printErrors: false
        onFileChanged: reload()
        onLoaded: { try { m.preset = JSON.parse(text()).preset || "snappy"; } catch (e) {} }
    }
}
