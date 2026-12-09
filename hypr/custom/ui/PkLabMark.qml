import QtQuick
import QtQuick.Shapes
import QtQuick.Effects
import "PkModel.js" as Model

// Panacea kit - the mark of an AI lab's agent in its own state, in the island's slots (22 pill / 36 card).
//   PkLabMark { sys: root; lab: "grok"; state: "working"; size: 22 }
// lab:   claude (PkCritter, unchanged) | grok (BotOrb: body is the opposite of `bgc`, eyes are that surface) | gemini | openai |
//        copilot | anything else (a neutral grey dot). Model.lab() names ("google", "xai", "anthropic") work too.
// state: idle | thinking | working | speaking | done | error | needs
// The grey marks (openai, copilot) are the approved animated previews: flat soft white at rest, a grey base with a white sheen
// sweeping over it and the mark's own motion while it works, one small pop when done. Gemini is the official 2025 spark: its
// blurred colour blobs (#FFE432 #FC413D #00B95C #3186FF #FBBC04 #749BFF #FFEE48, read from Google's SVG) inside the 4-point star.
// Idle is the logo exactly; while it works the blobs drift and the colour field sways inside the mask, with a quarter turn and a
// breath: THAT MOTION IS A BEST GUESS (Google publishes no spec). error / needs on the grey marks and Gemini are guesses too
// (error: dimmed; needs: a slow pulse).
// Time-driven by its own FrameAnimation while something moves (nothing runs when idle, except Copilot's blink); `manual: true`
// hands the clock to the caller (step(dt)), for frame-exact previews.
Item {
    id: lm
    property var sys: null
    property string lab: "claude"
    property string state: "idle"
    property real size: 22
    property var store: sys ? sys.orbs : null          // the Grok orb's frames (OrbStore)
    property var clock: sys ? sys.clock : null
    property color bgc: "#000000"                       // the surface behind (Copilot's lids; Grok's body is its opposite)
    // a light card (the white approval card): black body, eyes in the card's own white. A dark card: the light body, dark eyes.
    readonly property bool grokOnLight: bgc.a > 0.5 && (0.2126 * bgc.r + 0.7152 * bgc.g + 0.0722 * bgc.b) > 0.55
    readonly property color grokBody: grokOnLight ? "#0a0a0a" : "#e8e8e8"
    readonly property color grokEyes: grokOnLight ? bgc : "#141418"
    property bool manual: false
    property bool alive: true                           // false: everything still
    width: size; height: size

    readonly property string kind: ({ claude: "claude", anthropic: "claude", grok: "grok", xai: "grok", gemini: "gemini", google: "gemini",
                                      openai: "openai", chatgpt: "openai", gpt: "openai", copilot: "copilot" })[String(lab).toLowerCase()] || "other"
    readonly property bool big: size >= 30
    readonly property bool busy: state === "thinking" || state === "working" || state === "speaking"
    readonly property bool greyKind: kind === "openai" || kind === "copilot"
    readonly property bool usesClock: greyKind || kind === "gemini"

    // ---- the clock-driven marks' state (openai / copilot / gemini)
    property real tm: 0
    property real ww: 0            // working weight 0..1
    property real pp: 0            // turn progress in steps: runs while busy, then finishes the step it is in
    property real swT: 0           // sheen / drift time (runs while ww > 0)
    property real doneT: -1        // the done pop, 0..0.7 s
    onStateChanged: if (state === "done") doneT = 0
    readonly property real period: kind === "gemini" ? 2.1 : 3.2
    function sm(x) { x = Math.max(0, Math.min(1, x)); return x * x * (3 - 2 * x); }
    function q(x) { x = Math.max(0, Math.min(1, x)); return x * x * x * (x * (x * 6 - 15) + 10); }
    function gemEase(x) { x = Math.max(0, Math.min(1, x)); return x < 0.5 ? 8 * x * x * x * x : 1 - 8 * Math.pow(1 - x, 4); }
    function gemSwing(x, s) {
        x = Math.max(0, Math.min(1, x));
        var c2 = (s === undefined ? 0.9 : s) * 1.525;
        return x < 0.5
            ? (Math.pow(2 * x, 2) * ((c2 + 1) * 2 * x - c2)) / 2
            : (Math.pow(2 * x - 2, 2) * ((c2 + 1) * (2 * x - 2) + c2) + 2) / 2;
    }
    function gemAngleAt(p) {
        var idx = Math.floor(p), b = ((idx % 4) + 4) % 4, f = p - idx;
        if (b === 0) return 180 * gemSwing(Math.min(1, f / 0.72), 0.85);
        if (b === 1) return 180 + 360 * gemEase(Math.min(1, f / 0.78));
        if (b === 2) {
            if (f < 0.34) return 540 + 90 * gemSwing(f / 0.34, 0.75);
            if (f < 0.46) return 630;
            return 630 + 90 * gemSwing(Math.min(1, (f - 0.46) / 0.36), 0.75);
        }
        return 720 - 360 * gemSwing(Math.max(0, Math.min(1, (f - 0.06) / 0.76)), 0.7);
    }
    function gemSpinAt(p) {
        var idx = Math.floor(p), b = ((idx % 4) + 4) % 4, f = p - idx;
        if (b === 0) return f < 0.72 ? Math.sin(Math.PI * f / 0.72) : 0;
        if (b === 1) return f < 0.78 ? Math.sin(Math.PI * f / 0.78) : 0;
        if (b === 2) {
            if (f < 0.34) return Math.sin(Math.PI * f / 0.34);
            if (f >= 0.46 && f < 0.82) return Math.sin(Math.PI * (f - 0.46) / 0.36);
            return 0;
        }
        return (f > 0.06 && f < 0.82) ? Math.sin(Math.PI * (f - 0.06) / 0.76) : 0;
    }
    function step(dt) {
        tm += dt;
        ww += ((busy ? 1 : 0) - ww) * Math.min(1, dt / (busy ? 0.2 : 0.25));
        if (ww < 0.0005 && !busy) ww = 0;
        if (busy) pp += dt / period; else if (pp < Math.ceil(pp - 1e-9)) pp = Math.min(pp + dt / period, Math.ceil(pp - 1e-9));
        if (ww > 0.001) swT += dt;
        if (doneT >= 0) { doneT += dt; if (doneT > 0.7) doneT = -1; }
    }
    readonly property bool moving: alive && usesClock && (busy || ww > 0.001 || doneT >= 0 || state === "needs" || kind === "copilot" || pp < Math.ceil(pp - 1e-9))
    FrameAnimation { running: !lm.manual && lm.moving && lm.visible; onTriggered: lm.step(Math.min(frameTime, 0.1)) }

    readonly property real tick: doneT >= 0 ? Math.sin(Math.PI * doneT / 0.7) : 0
    readonly property real fl: pp - Math.floor(pp)
    readonly property real gemPulse: kind === "gemini" ? gemSpinAt(pp) : 0
    readonly property real angle: kind === "gemini" ? gemAngleAt(pp) : 60 * (Math.floor(pp) + q(fl))
    readonly property real breath: 0.5 + 0.5 * Math.sin(2 * Math.PI * swT / (kind === "gemini" ? 2.1 : 3.2) - 1.57)
    readonly property real sc: (kind === "gemini" ? (1 - 0.04 * ww * breath + 0.075 * ww * gemPulse) : (1 - 0.06 * ww * breath)) * (1 + 0.08 * tick)
    readonly property real dimOp: state === "error" ? 0.45 : state === "needs" ? 0.6 + 0.4 * (0.5 + 0.5 * Math.sin(2 * Math.PI * tm / 2.4)) : 1

    // ================================================================= claude
    Loader { active: lm.kind === "claude"; anchors.centerIn: parent; opacity: lm.state === "error" ? 0.45 : 1
        sourceComponent: PkCritter { px: lm.big ? 3 : lm.size >= 16 ? 2 : 1
            wave: lm.alive && lm.busy; armUp: lm.state === "needs" } }

    // ================================================================= grok
    Loader { id: ownStore; active: lm.kind === "grok" && !lm.store; source: "OrbStore.qml" }
    Loader { active: lm.kind === "grok"; anchors.centerIn: parent
        sourceComponent: BotOrb { store: lm.store || ownStore.item; clock: lm.clock; botId: "labmark"; shape: "circle"; color: lm.grokBody; eyeColor: lm.grokEyes
            instantBot: true; size: lm.big ? 38 : lm.size + 2; alive: lm.alive ? 1 : 0; live: true; grammar: true; reaction: lm.state } }

    // ================================================================= the grey marks (openai, copilot)
    readonly property var gm: Model.markOf(kind === "openai" ? "openai" : "copilot")
    readonly property real gsz: Math.round(size * 0.83)           // 18 in a pill, 30 in a card
    readonly property real vb: gm ? gm.vb : 24
    readonly property real sweepP: kind === "openai" ? 2.8 : 2.2
    readonly property real sw: (swT / sweepP) % 1
    readonly property real cx: (-0.55 + 2.1 * q(sw)) * vb
    readonly property color baseC: { var k = ww; return Qt.rgba(0.84 - 0.26 * k, 0.84 - 0.26 * k, 0.84 - 0.26 * k, 1); }
    readonly property real bob: kind === "copilot" ? -0.35 * ww * Math.sin(2 * Math.PI * swT / 1.6) : 0
    readonly property real bper: ww > 0.5 ? 3.1 : 4.6
    readonly property real blink: { var p = (tm + 0.7) % bper; return p < 0.16 ? Math.sin(Math.PI * p / 0.16) : 0; }
    LinearGradient { id: sheen
        x1: lm.cx - 0.36 * lm.vb; y1: lm.kind === "copilot" ? lm.vb / 2 : lm.cx - 0.36 * lm.vb
        x2: lm.cx + 0.36 * lm.vb; y2: lm.kind === "copilot" ? lm.vb / 2 : lm.cx + 0.36 * lm.vb
        GradientStop { position: 0; color: lm.baseC }
        GradientStop { position: 0.5; color: Qt.rgba(1, 1, 1, 1) }
        GradientStop { position: 1; color: lm.baseC } }
    Item { id: greyBody; visible: lm.greyKind; opacity: lm.dimOp
        anchors.centerIn: parent; width: lm.gsz; height: lm.gsz; y: lm.bob
        transform: [ Rotation { origin.x: greyBody.width / 2; origin.y: greyBody.height / 2; angle: lm.kind === "copilot" ? 0 : lm.angle },
                     Scale { origin.x: greyBody.width / 2; origin.y: greyBody.height / 2; xScale: lm.sc; yScale: lm.sc } ]
        Shape {
            width: lm.vb; height: width; scale: lm.gsz / width; transformOrigin: Item.TopLeft
            preferredRendererType: Shape.CurveRenderer
            ShapePath { strokeWidth: -1; strokeColor: "transparent"; fillRule: ShapePath.WindingFill
                fillColor: lm.ww > 0.001 ? "white" : Qt.rgba(0.84, 0.84, 0.84, 1)
                fillGradient: lm.ww > 0.001 ? sheen : null
                PathSvg { path: lm.gm ? lm.gm.d : "" } }
        }
        Rectangle { visible: lm.kind === "copilot" && lm.blink > 0.01; color: lm.bgc          // the visor's eyes close
            x: 8.4 * lm.gsz / 24; width: 2.2 * lm.gsz / 24; y: 14.1 * lm.gsz / 24; height: 4.3 * lm.gsz / 24 * lm.blink }
        Rectangle { visible: lm.kind === "copilot" && lm.blink > 0.01; color: lm.bgc
            x: 13.4 * lm.gsz / 24; width: 2.2 * lm.gsz / 24; y: 14.1 * lm.gsz / 24; height: 4.3 * lm.gsz / 24 * lm.blink }
    }

    // ================================================================= gemini (the 2025 spark: blurred colour blobs in the star)
    // each blob: centre, semi-axes of the blurred extent, rotation, and the radial alpha profile (a Gaussian-blurred disc of the
    // blob's own size and blur, read from the SVG's feGaussianBlur values); stops at 0, 1/8 ... 1 of the extent. Order = paint order.
    readonly property var blobs: [
        { c: "#FFE432", x: -0.2, y: 34.8, ax: 24.5, ay: 20.7, r: -70, a: [1, 1, 1.0, 0.998, 0.954, 0.709, 0.279, 0.042, 0.0] },
        { c: "#FC413D", x: 27.4, y: 2.6, ax: 52.7, ay: 51.6, r: -90, a: [0.717, 0.665, 0.526, 0.347, 0.187, 0.081, 0.027, 0.007, 0.0] },
        { c: "#00B95C", x: 19.0, y: 57.4, ax: 57.5, ay: 44.3, r: 87, a: [0.911, 0.868, 0.735, 0.526, 0.301, 0.131, 0.042, 0.01, 0.0] },
        { c: "#00B95C", x: 19.0, y: 57.4, ax: 57.5, ay: 44.3, r: 87, a: [0.911, 0.868, 0.735, 0.526, 0.301, 0.131, 0.042, 0.01, 0.0] },
        { c: "#00B95C", x: 20.0, y: 56.2, ax: 50.7, ay: 46.1, r: 59, a: [0.859, 0.81, 0.668, 0.463, 0.258, 0.112, 0.036, 0.009, 0.0] },
        { c: "#3186FF", x: 67.4, y: 25.3, ax: 45.6, ay: 44.2, r: 0, a: [0.827, 0.776, 0.632, 0.432, 0.238, 0.103, 0.034, 0.008, 0.0] },
        { c: "#FBBC04", x: 0.5, y: 23.1, ax: 47.5, ay: 44.9, r: -53, a: [0.956, 0.925, 0.814, 0.611, 0.364, 0.162, 0.051, 0.011, 0.0] },
        { c: "#3186FF", x: 47.5, y: 32.8, ax: 47.2, ay: 43.5, r: 35, a: [0.99, 0.975, 0.908, 0.74, 0.477, 0.221, 0.069, 0.014, 0.0] },
        { c: "#749BFF", x: 41.7, y: 7.4, ax: 43.3, ay: 22.8, r: -36, a: [0.773, 0.72, 0.577, 0.387, 0.21, 0.09, 0.03, 0.008, 0.0] },
        { c: "#FC413D", x: 19.9, y: 3.4, ax: 48.9, ay: 30.4, r: -43, a: [0.999, 0.996, 0.972, 0.871, 0.631, 0.319, 0.101, 0.018, 0.0] },
        { c: "#FFEE48", x: 13.6, y: 46.8, ax: 41.7, ay: 24.2, r: 36, a: [0.709, 0.657, 0.518, 0.342, 0.184, 0.079, 0.027, 0.007, 0.0] }
    ]
    readonly property real gs: Math.round(size * 0.83)
    readonly property real gemPad: Math.max(14, Math.round(gs * 0.9))
    // Load Gemini's MultiEffect only once kind === "gemini" so its source/mask layers are enabled from birth;
    // toggling layer.enabled false -> true after MultiEffect initializes leaves the effect blank.
    Loader {
        active: lm.kind === "gemini"
        anchors.centerIn: parent; width: lm.gs; height: lm.gs
        sourceComponent: Item {
            width: lm.gs; height: lm.gs
            Item { id: gemMask; visible: false; width: lm.gs; height: lm.gs; layer.enabled: true; layer.smooth: true; layer.samples: 4
                Shape { width: 65; height: 65; scale: lm.gs / 65; transformOrigin: Item.TopLeft; preferredRendererType: Shape.CurveRenderer
                    ShapePath { strokeWidth: -1; strokeColor: "transparent"; fillColor: "white"
                        PathSvg { path: "M32.447 0c.68 0 1.273.465 1.439 1.125a38.904 38.904 0 001.999 5.905c2.152 5 5.105 9.376 8.854 13.125 3.751 3.75 8.126 6.703 13.125 8.855a38.98 38.98 0 005.906 1.999c.66.166 1.124.758 1.124 1.438 0 .68-.464 1.273-1.125 1.439a38.902 38.902 0 00-5.905 1.999c-5 2.152-9.375 5.105-13.125 8.854-3.749 3.751-6.702 8.126-8.854 13.125a38.973 38.973 0 00-2 5.906 1.485 1.485 0 01-1.438 1.124c-.68 0-1.272-.464-1.438-1.125a38.913 38.913 0 00-2-5.905c-2.151-5-5.103-9.375-8.854-13.125-3.75-3.749-8.125-6.702-13.125-8.854a38.973 38.973 0 00-5.905-2A1.485 1.485 0 010 32.448c0-.68.465-1.272 1.125-1.438a38.903 38.903 0 005.905-2c5-2.151 9.376-5.104 13.125-8.854 3.75-3.749 6.703-8.125 8.855-13.125a38.972 38.972 0 001.999-5.905A1.485 1.485 0 0132.447 0z" } } } }
            Item { id: gemSrc; visible: false; width: lm.gs; height: lm.gs; layer.enabled: true; layer.smooth: true
                Item { width: 65; height: 65; scale: lm.gs / 65; transformOrigin: Item.TopLeft
                    Item { id: field; width: 65; height: 65
                        transform: Rotation { origin.x: 32.5; origin.y: 32.5; angle: lm.ww * 22 * Math.sin(0.65 * lm.swT) }
                        Repeater { model: lm.blobs
                            Item { id: bl; required property var modelData; required property int index
                                readonly property real ph: index * 1.7
                                x: modelData.x + lm.ww * 5.5 * Math.sin(0.72 * lm.swT + ph)
                                y: modelData.y + lm.ww * 5.5 * Math.cos(0.54 * lm.swT + ph * 1.3)
                                rotation: modelData.r
                                Shape { x: -50; y: -50; width: 100; height: 100
                                    transform: Scale { origin.x: 50; origin.y: 50; xScale: bl.modelData.ax / 50; yScale: bl.modelData.ay / 50 }
                                    ShapePath { strokeWidth: -1; strokeColor: "transparent"
                                        fillGradient: RadialGradient {
                                            centerX: 50; centerY: 50; focalX: 50; focalY: 50; centerRadius: 50; focalRadius: 0
                                            GradientStop { position: 0; color: Qt.alpha(bl.modelData.c, bl.modelData.a[0]) }
                                            GradientStop { position: 0.125; color: Qt.alpha(bl.modelData.c, bl.modelData.a[1]) }
                                            GradientStop { position: 0.25; color: Qt.alpha(bl.modelData.c, bl.modelData.a[2]) }
                                            GradientStop { position: 0.375; color: Qt.alpha(bl.modelData.c, bl.modelData.a[3]) }
                                            GradientStop { position: 0.5; color: Qt.alpha(bl.modelData.c, bl.modelData.a[4]) }
                                            GradientStop { position: 0.625; color: Qt.alpha(bl.modelData.c, bl.modelData.a[5]) }
                                            GradientStop { position: 0.75; color: Qt.alpha(bl.modelData.c, bl.modelData.a[6]) }
                                            GradientStop { position: 0.875; color: Qt.alpha(bl.modelData.c, bl.modelData.a[7]) }
                                            GradientStop { position: 1; color: Qt.alpha(bl.modelData.c, bl.modelData.a[8]) } }
                                        PathMove { x: 0; y: 0 } PathLine { x: 100; y: 0 } PathLine { x: 100; y: 100 } PathLine { x: 0; y: 100 } } } } } } } }
            Item { id: gemAuraSrc; visible: false; width: lm.gs + 2 * lm.gemPad; height: lm.gs + 2 * lm.gemPad
                layer.enabled: true; layer.smooth: true
                MultiEffect { anchors.centerIn: parent; width: lm.gs; height: lm.gs; source: gemSrc
                    maskEnabled: true; maskSource: gemMask; maskThresholdMin: 0.5; maskSpreadAtMin: 1.0 } }
            Item { anchors.fill: parent
                transform: Rotation { origin.x: lm.gs / 2; origin.y: lm.gs / 2; angle: lm.angle }
                scale: lm.sc
                MultiEffect { visible: lm.ww > 0.001
                    anchors.centerIn: parent; width: lm.gs + 2 * lm.gemPad; height: lm.gs + 2 * lm.gemPad
                    scale: 1.18 + 0.08 * lm.gemPulse
                    source: gemAuraSrc; blurEnabled: true; blur: 0.85; blurMax: Math.round(lm.gs * 1.15); brightness: 0.3; saturation: 0.35
                    opacity: lm.ww * lm.dimOp * (0.52 + 0.20 * lm.breath + 0.28 * lm.gemPulse) }
                MultiEffect { visible: lm.ww > 0.001
                    anchors.centerIn: parent; width: lm.gs + 2 * lm.gemPad; height: lm.gs + 2 * lm.gemPad
                    scale: 1.08
                    source: gemAuraSrc; blurEnabled: true; blur: 0.45; blurMax: Math.round(lm.gs * 0.55); brightness: 0.32; saturation: 0.25
                    opacity: lm.ww * lm.dimOp * (0.62 + 0.22 * lm.breath + 0.16 * lm.gemPulse) }
                MultiEffect { opacity: lm.dimOp
                    anchors.fill: parent; source: gemSrc
                    maskEnabled: true; maskSource: gemMask; maskThresholdMin: 0.5; maskSpreadAtMin: 1.0 } }
        }
    }

    // ================================================================= unknown labs
    Rectangle { visible: lm.kind === "other"; anchors.centerIn: parent; width: Math.round(lm.size * 0.36); height: width; radius: width / 2
        color: "#8a8a8a"; opacity: lm.state === "error" ? 0.45 : 1 }
}
