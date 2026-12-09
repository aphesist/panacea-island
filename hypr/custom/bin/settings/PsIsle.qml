import QtQuick
import QtQuick.Shapes

// panacea-island settings: the island itself, in miniature, in whichever style is on. Centred at the top
// of its parent (a PsScreen); `w`, `h` are its size, `drop` pushes it up off the screen (auto-hide).
// Defaults are the live island's (SYSTEM.md 2): notch h 38 with 12 shoulders, floating h 40 (`floatH`) at `floatGap` 10.
Item {
    id: is
    property var sys
    property bool floating: sys.cfg.islandStyle === "floating"
    property real w: 190
    property real h: floating ? 40 : 38
    property real gap: floating ? 10 : 0
    property real round: floating ? h / 2 : Math.min(18, h * 0.55)
    property real flare: floating ? 0 : 12
    property real drop: 0
    property bool animate: true                     // false: the owner drives w / h (a preview with its own motion)
    property color body: "black"
    default property alias content: inner.data
    Behavior on w { enabled: is.animate; NumberAnimation { duration: 420; easing.type: Easing.OutBack; easing.overshoot: 0.9 } }
    Behavior on h { enabled: is.animate; NumberAnimation { duration: 420; easing.type: Easing.OutBack; easing.overshoot: 0.9 } }
    Behavior on gap { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }
    x: (parent.width - w) / 2
    y: gap - drop
    width: w; height: h
    PkSquircle {   // the island's own corner shape, so the glow sits exactly on it
        anchors.fill: parent; color: is.body; smoothing: 0.6
        topLeftRadius: is.floating ? is.round : 0; topRightRadius: is.floating ? is.round : 0
        bottomLeftRadius: is.round; bottomRightRadius: is.round
    }
    Repeater {   // the notch's concave shoulders
        model: is.flare > 0 ? 2 : 0
        Shape {
            id: fl
            required property int index
            x: index === 0 ? -is.flare : is.width
            width: is.flare; height: is.flare
            preferredRendererType: Shape.CurveRenderer
            transform: Scale { origin.x: is.flare / 2; xScale: fl.index === 0 ? 1 : -1 }
            ShapePath {
                fillColor: is.body; strokeWidth: -1; strokeColor: "transparent"
                startX: 0; startY: 0
                PathLine { x: is.flare; y: 0 }
                PathLine { x: is.flare; y: is.flare }
                PathArc { x: 0; y: 0; radiusX: is.flare; radiusY: is.flare; direction: PathArc.Counterclockwise }
            }
        }
    }
    Item { id: inner; anchors.fill: parent; clip: true }
}
