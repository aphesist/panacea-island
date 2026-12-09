import QtQuick

// Panacea kit - stippled liquid AI sphere (PkAiOrb.frag, single-pass 120 Hz GPU shader).
// Works at every scale: 20-22 px (pills, thought bubbles, approval cards), 36 px (notifications),
// 72-96 px (Settings > AI hero visualizer and empty AI chat screen).
// Follows the system's accent colour and Colour level (pure white in Monochrome; OKLab-blended
// user accent in Subtle/Full), and adapts cleanly to light/white approval cards via `bgc`.
//   state: idle | thinking | working | speaking | needs | asking | done | error
Item {
    id: orb
    property var sys: null
    readonly property var pk: sys ? sys.pk : null
    property string state: "idle"
    property real size: 96
    property color bgc: "#000000"
    property bool alive: true
    property bool manual: false
    property bool interactive: false
    property bool forceMono: false
    property color accentOverride: "transparent"
    signal clicked()

    implicitWidth: size
    implicitHeight: size
    width: size
    height: size

    readonly property bool isStill: pk ? pk.still : false
    readonly property bool isBusy: state === "thinking" || state === "working" || state === "speaking"
    readonly property bool isNeeds: state === "needs" || state === "asking"
    readonly property bool isError: state === "error"
    readonly property bool onLight: bgc.a > 0.5 && (0.2126 * bgc.r + 0.7152 * bgc.g + 0.0722 * bgc.b) > 0.55

    // Adaptive halftone grid density: fine & sculptural at 168 px hero, bold & legible at 22 px pill
    readonly property real gridN: Math.max(8.5, Math.min(28.0, 6.2 + size * 0.132))
    readonly property real pad: 2

    // ---- System accent & Monochrome palette (OKLab smooth via PkTheme)
    readonly property real blendSub: forceMono ? 0 : (accentOverride.a > 0.01 ? 1 : (pk ? pk.blendSub : 1))
    readonly property color baseAcc: accentOverride.a > 0.01 ? accentOverride : (pk ? pk.sysAccent : Qt.color("#6C63FF"))

    function mixCol(a, b, k) {
        if (pk && typeof pk.mixc === "function") return pk.mixc(a, b, k);
        var ca = Qt.color(a), cb = Qt.color(b);
        return Qt.rgba(ca.r + (cb.r - ca.r) * k, ca.g + (cb.g - ca.g) * k, ca.b + (cb.b - ca.b) * k, 1);
    }
    function hueShift(c, dHue, targetL) {
        var q = Qt.color(c);
        var h = q.hslHue < 0 ? 0 : q.hslHue;
        var s = Math.max(0.62, Math.min(0.95, q.hslSaturation));
        return Qt.hsla((h + dHue + 1) % 1, s, targetL, 1);
    }

    readonly property color cCore: onLight
        ? mixCol("#0b0b0d", Qt.darker(baseAcc, 1.9), blendSub)
        : mixCol("#ffffff", mixCol("#ffffff", hueShift(baseAcc, 0.03, 0.86), 0.38), blendSub)
    readonly property color cMid: onLight
        ? mixCol("#26262c", Qt.darker(baseAcc, 1.2), blendSub)
        : mixCol("#e4e4ea", baseAcc, blendSub)
    readonly property color cDeep: onLight
        ? mixCol("#74747e", hueShift(baseAcc, -0.07, 0.44), blendSub)
        : mixCol("#565662", Qt.darker(baseAcc, 2.3), blendSub)
    readonly property color cAlt: onLight
        ? mixCol("#42424a", hueShift(baseAcc, 0.08, 0.36), blendSub)
        : mixCol("#c8c8d4", hueShift(baseAcc, -0.09, 0.68), blendSub)

    // ---- Multi-mood choreographed animation engine (zero sharp cuts)
    property real animT: 0.8
    property real moodClock: 0
    property real busyW: isBusy ? 1 : 0
    property real needsW: isNeeds ? 1 : 0
    property real errW: isError ? 1 : 0
    property real doneT: -1
    property real w0: 1     // Drift (classic stippled liquid swirl)
    property real w1: 0     // Ripple (concentric breathing rings)
    property real w2: 0     // Tide (luminous diagonal crest)
    property real w3: 0     // Orbit (twin perspective energy lobes)
    property real tiltX: 0
    property real tiltY: 0
    property real targetTiltX: 0
    property real targetTiltY: 0

    onStateChanged: {
        if (state === "done") doneT = 0;
        if (isBusy) moodClock = Math.max(moodClock, 0);
    }

    readonly property real donePop: doneT >= 0 ? Math.sin(Math.PI * Math.min(1, doneT / 0.78)) : 0

    function step(dt) {
        if (dt <= 0) return;
        var kState = Math.min(1, dt / 0.32);
        busyW += ((isBusy ? 1 : 0) - busyW) * kState;
        needsW += ((isNeeds ? 1 : 0) - needsW) * kState;
        errW += ((isError ? 1 : 0) - errW) * kState;

        if (doneT >= 0) {
            doneT += dt;
            if (doneT > 0.78) doneT = -1;
        }

        // Smooth speed modulation without phase discontinuities
        var rate = 0.82 + 0.92 * busyW + 0.32 * needsW - 0.35 * errW;
        animT += dt * rate;
        moodClock += dt * (isBusy ? 1.0 : 0.48);

        // Select target mood channel smoothly:
        //   idle:    cycles Drift -> Ripple -> Tide -> gentle Orbit (~7.5 s each)
        //   busy:    cycles Orbit -> Vortex Drift -> Sonar Ripple (~3.4 s each)
        //   needs:   Drift + Ripple beacon
        //   error:   calm Drift
        var t0 = 0, t1 = 0, t2 = 0, t3 = 0;
        if (isError) {
            t0 = 0.75; t1 = 0.25;
        } else if (isNeeds) {
            t0 = 0.45; t1 = 0.55;
        } else if (isBusy) {
            var bIdx = Math.floor(moodClock / 3.4) % 3;
            if (bIdx === 0) t3 = 1;
            else if (bIdx === 1) t0 = 1;
            else t1 = 1;
        } else {
            var iIdx = Math.floor(moodClock / 3.8) % 4;
            if (iIdx === 0) t0 = 1;
            else if (iIdx === 1) t1 = 1;
            else if (iIdx === 2) t2 = 1;
            else { t3 = 0.65; t0 = 0.35; }
        }

        var kMood = Math.min(1, dt / 0.65);
        w0 += (t0 - w0) * kMood;
        w1 += (t1 - w1) * kMood;
        w2 += (t2 - w2) * kMood;
        w3 += (t3 - w3) * kMood;

        var kTilt = Math.min(1, dt / 0.18);
        tiltX += (targetTiltX - tiltX) * kTilt;
        tiltY += (targetTiltY - tiltY) * kTilt;
    }

    FrameAnimation {
        running: !orb.manual && orb.alive && orb.visible && !orb.isStill
        onTriggered: orb.step(Math.min(frameTime, 0.08))
    }

    ShaderEffect {
        anchors.centerIn: parent
        width: orb.size + 2 * orb.pad
        height: orb.size + 2 * orb.pad
        property real t: orb.animT
        property real orbSize: orb.size
        property real pad: orb.pad
        property real gridN: orb.gridN
        property real busy: orb.busyW
        property real needs: orb.needsW
        property real donePop: orb.donePop
        property real errW: orb.errW
        property real onLight: orb.onLight ? 1 : 0
        property real mono: 1 - orb.blendSub
        property vector2d tilt: Qt.vector2d(orb.tiltX, orb.tiltY)
        property vector4d moodW: Qt.vector4d(orb.w0, orb.w1, orb.w2, orb.w3)
        property color cCore: orb.cCore
        property color cMid: orb.cMid
        property color cDeep: orb.cDeep
        property color cAlt: orb.cAlt
        fragmentShader: Qt.resolvedUrl("PkAiOrb.frag.qsb")
    }

    MouseArea {
        anchors.fill: parent
        visible: orb.interactive
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onPositionChanged: m => {
            orb.targetTiltX = Math.max(-1, Math.min(1, (m.x / Math.max(1, width) - 0.5) * 2));
            orb.targetTiltY = Math.max(-1, Math.min(1, (m.y / Math.max(1, height) - 0.5) * 2));
        }
        onExited: { orb.targetTiltX = 0; orb.targetTiltY = 0; }
        onClicked: orb.clicked()
    }
}
