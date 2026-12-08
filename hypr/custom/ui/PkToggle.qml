import QtQuick

// Panacea kit - a switch that answers like a soft thing (kabarza's "elastic toggles"): pressing leans the
// knob toward where it will go; released, it flies on a spring, longer the faster it moves (two round ends
// and a bar, never a scaled circle) and a little flatter, overshoots once and rounds off as it lands.
// White with a black knob when on; black with a hairline and a grey knob when off. Drag works too.
Item {
    id: tg
    property var sys
    readonly property var t: sys.pk
    property bool on: false
    property bool enabled: true
    property bool tinted: false   // Settings: the on fill takes the system accent (Subtle and Full)
    signal toggled(bool on)
    implicitWidth: 46; implicitHeight: 28
    opacity: enabled ? 1 : 0.4

    readonly property color onFill: tinted ? t.accentOn : t.on
    readonly property real pad: 3
    readonly property real d: height - 2 * pad                 // the knob at rest
    readonly property real travel: width - 2 * pad - d
    readonly property real target: on ? 1 : 0
    property real p: 0                                          // where the knob is, 0..1 (overshoots a little)
    property real v: 0                                          // and how fast, per second
    property real press: 0                                      // 0..1 while held
    Behavior on press { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
    Component.onCompleted: p = target
    onTargetChanged: { if (tg.sys.noMotion) { p = target; v = 0; } else fly.start(); }

    FrameAnimation {
        id: fly
        onTriggered: {
            var dt = Math.min(frameTime, 1 / 30), n = 4, h = dt / n;
            for (var i = 0; i < n; i++) { tg.v += (380 * (tg.target - tg.p) - 23 * tg.v) * h; tg.p += tg.v * h; }
            if (Math.abs(tg.target - tg.p) < 0.002 && Math.abs(tg.v) < 0.03) { tg.p = tg.target; tg.v = 0; stop(); }
        }
    }

    readonly property real dk: d - 2 * (1 - Math.max(0, Math.min(1, p)))   // optical: light-on-dark reads bigger, so the off knob is 2 px smaller and grows with the slide
    readonly property real speed: Math.min(1, Math.abs(v) / 9)
    readonly property real stretch: d * (0.55 * speed + 0.28 * press)

    Rectangle {
        anchors.fill: parent; radius: height / 2
        color: tg.on ? tg.onFill : tg.t.veil(0.1)
        border.width: tg.on ? 1 : 0; border.color: tg.onFill
        Behavior on color { ColorAnimation { duration: 220 } }
    }
    Rectangle {
        id: knob
        width: tg.dk + tg.stretch
        height: tg.dk * (1 - 0.2 * tg.speed)
        radius: height / 2
        y: (tg.height - height) / 2
        // the front end leads: the extra length trails behind the way it's going; held, it grows toward the middle
        readonly property real trail: tg.v > 0.05 ? 0.75 : tg.v < -0.05 ? 0.25 : (tg.on ? 1 : 0)
        x: Math.max(1, Math.min(tg.width - 1 - width, tg.pad + (tg.d - tg.dk) / 2 + tg.p * tg.travel - tg.stretch * trail))
        color: tg.on ? (tg.tinted ? tg.t.accentKnob : tg.t.onInk) : tg.t.veil(0.5)
        Behavior on color { ColorAnimation { duration: 220 } }
    }
    MouseArea {
        anchors.fill: parent; anchors.margins: -7
        enabled: tg.enabled
        cursorShape: Qt.PointingHandCursor
        preventStealing: true
        property real from: 0
        property bool dragged: false
        onPressed: m => { from = m.x; dragged = false; tg.press = 1; }
        onPositionChanged: m => {
            if (!pressed || Math.abs(m.x - from) < 8) return;
            dragged = true;
            var want = m.x > from;
            if (want !== tg.on) { from = m.x; tg.toggled(want); }
        }
        onReleased: m => { tg.press = 0; if (!dragged && contains(Qt.point(m.x, m.y))) tg.toggled(!tg.on); }
        onCanceled: tg.press = 0
    }
}
