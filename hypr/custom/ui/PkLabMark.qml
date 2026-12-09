import QtQuick
import QtQuick.Shapes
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

    // Settings > AI "Panacea orb for every model": every lab shows the generic orb (SYSTEM.md 10)
    readonly property bool orbOnly: !!(sys && sys.pk && sys.pk.prefs && sys.pk.prefs.adapter.aiOrbOnly)
    readonly property string kind: orbOnly ? "other" : ({ claude: "claude", anthropic: "claude", grok: "grok", xai: "grok", gemini: "gemini", google: "gemini",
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
        if (kind === "other" && aiOrbLoader.item) aiOrbLoader.item.step(dt);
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

    // ================================================================= gemini (2025 spark: single-pass PkGemini.frag, zero FBOs)
    readonly property real gs: Math.round(size * 0.83)
    readonly property real gemPad: Math.max(14, Math.round(gs * 0.9))
    Loader {
        active: lm.kind === "gemini"
        anchors.centerIn: parent; width: lm.gs + 2 * lm.gemPad; height: lm.gs + 2 * lm.gemPad
        sourceComponent: ShaderEffect {
            anchors.fill: parent
            opacity: lm.dimOp
            property real ww: lm.ww
            property real swT: lm.swT
            property real angle: lm.angle * Math.PI / 180
            property real sc: lm.sc
            property real breath: lm.breath
            property real gemPulse: lm.gemPulse
            property real gs: lm.gs
            property real pad: lm.gemPad
            fragmentShader: Qt.resolvedUrl("PkGemini.frag.qsb")
        }
    }

    // ================================================================= generic / Panacea AI / OpenRouter (stippled liquid orb)
    Loader {
        id: aiOrbLoader
        active: lm.kind === "other"
        anchors.centerIn: parent
        sourceComponent: PkAiOrb {
            sys: lm.sys
            size: lm.size
            state: lm.state
            bgc: lm.bgc
            alive: lm.alive
            manual: lm.manual
        }
    }
}
