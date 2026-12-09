import QtQuick

// written by portal-patch.py (panacea-island) - the island's activity glow.
//
// A real light on the island's exact outline while something works (ui/shaders/PkGlow.frag): a hot rim,
// a halo and a bloom, up to four colours flowing round it, a comet that gathers speed and slows, and
// two slow currents so no part of the edge is ever still. It opens from the bottom centre and, on an
// island attached to the top edge, dies into the screen. White for the system, Claude's oranges, a
// site's own logo colours, or whatever an app asks for (`panacea-glow`).
Item {
    id: glow
    property bool active: false
    property var colors: ["#ffffff"]          // 1 to 4
    property string style: "standard"         // kept for old settings; there is one motion now
    property int lap: 1800                    // ms for the comet to cross
    property real intensity: 0.7              // 0..1
    property bool still: false                // reduce motion: a steady lit edge
    property bool paused: false               // tests: hold time where it is
    // the island, in the parent's coordinates
    property real cx: 0
    property real cy: 0
    property real cw: 0
    property real ch: 0
    property real rTL: 0
    property real rTR: 0
    property real rBL: 0
    property real rBR: 0
    property bool attached: true              // grows from the top edge, with flares
    property real flare: 0
    property real smoothing: 0.6

    readonly property real pad: 18
    x: cx - pad; y: cy - pad
    width: cw + 2 * pad; height: ch + 2 * pad

    // new colours ease in while lit; while hidden they just jump
    function pick(i) { return colors.length ? colors[Math.min(i, colors.length - 1)] : "white"; }
    property color c0: pick(0)
    property color c1: pick(1)
    property color c2: pick(2)
    property color c3: pick(3)
    Behavior on c0 { enabled: glow.visible; ColorAnimation { duration: 600; easing.type: Easing.InOutCubic } }
    Behavior on c1 { enabled: glow.visible; ColorAnimation { duration: 600; easing.type: Easing.InOutCubic } }
    Behavior on c2 { enabled: glow.visible; ColorAnimation { duration: 600; easing.type: Easing.InOutCubic } }
    Behavior on c3 { enabled: glow.visible; ColorAnimation { duration: 600; easing.type: Easing.InOutCubic } }

    opacity: active ? 1 : 0
    visible: opacity > 0.01
    Behavior on opacity { NumberAnimation { duration: glow.active ? 220 : 800; easing.type: Easing.InOutSine } }

    property real time: 0
    property real grow: 1
    onActiveChanged: if (active && !still) { if (opacity < 0.05) { time = 0; opening.restart(); } }
    NumberAnimation { id: opening; target: glow; property: "grow"; from: 0.05; to: 1; duration: 900; easing.type: Easing.InOutCubic }
    FrameAnimation { running: glow.visible && !glow.still && !glow.paused; onTriggered: glow.time += Math.min(frameTime, 0.05) }

    // Analytic G2 squircle + flare SDF in PkGlow.frag: zero JS path/matrix allocations per morph frame
    Loader {
        anchors.fill: parent
        active: glow.visible
        sourceComponent: ShaderEffect {
            property real time: glow.still ? 0.9 : glow.time
            property real lap: glow.lap / 1000 * 1.35
            property real intensity: glow.intensity
            property real grow: glow.still ? 1 : glow.grow
            property real flare: glow.attached ? glow.flare : 0
            property real closed: glow.attached ? 0 : 1
            property real count: Math.max(1, Math.min(4, glow.colors.length))
            property size size: Qt.size(width, height)
            property vector4d box: Qt.vector4d(glow.pad, glow.pad, glow.pad + glow.cw, glow.pad + glow.ch)
            property vector4d radii: Qt.vector4d(glow.rTL, glow.rTR, glow.rBR, glow.rBL)
            property real smoothing: glow.smoothing
            property color c0: glow.c0
            property color c1: glow.c1
            property color c2: glow.c2
            property color c3: glow.c3
            fragmentShader: Qt.resolvedUrl("PkGlow.frag.qsb")
        }
    }
}
