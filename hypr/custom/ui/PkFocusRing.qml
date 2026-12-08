// panacea-local motion v1
import QtQuick
import QtQuick.Shapes
import "PkSquircle.js" as Sq

// Panacea kit - the selection / keyboard focus ring (the Super+Tab overview's chosen desktop, the
// Keys window...): a `lineWidth` stroke (2, `fg`) on the exact G2 parallel curve `gap` px (5) OUTSIDE
// the target's outline, so it never shrinks or covers what it marks (macOS focus ring). Fill the target
// (anchors.fill: target) and give it the target's `radius`; it draws outside its own bounds.
// shown: fades in / out (dFast). A colour-class change, not a morph: no size animation of its own;
// put it inside the target if the target scales.
Item {
    id: fr
    property var sys
    readonly property var t: sys.pk
    property real radius: t.rSurface
    property real gap: 5
    property real lineWidth: 2
    property color color: t.fg
    property bool shown: true
    opacity: shown ? 1 : 0
    visible: opacity > 0.01
    Behavior on opacity { NumberAnimation { duration: fr.t.dFast; easing.type: Easing.BezierSpline; easing.bezierCurve: PkMotion.soft } }
    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: "transparent"
            strokeColor: fr.color
            strokeWidth: fr.lineWidth
            joinStyle: ShapePath.RoundJoin
            // offset < 0: outwards; the stroke's centre line sits gap + half the width out
            PathPolyline { path: Sq.offsetPath(fr.width, fr.height, fr.radius, fr.radius, fr.radius, fr.radius,
                                               fr.t.smooth, 0, -(fr.gap + fr.lineWidth / 2)) }
        }
    }
}
