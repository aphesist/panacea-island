import QtQuick
import QtQuick.Shapes
import "PkSquircle.js" as Sq

// Panacea kit - a rounded surface with continuous (G2) corners: a drop-in for a filled
// `Rectangle { radius }` (same radius / topLeftRadius.. / color properties; children go inside).
// The corner is the clothoid corner at smoothing 0.6 (DESIGN.md, "Corners"), drawn by the curve
// renderer (analytic anti-aliasing). The outline is rebuilt only when the size, a radius or the
// smoothing changes, so a static card costs one path; a morphing shape (the island) rebuilds it
// every frame, about 70 points.
// Short sides: corners give up their smoothing first, then their radius, so r = height / 2
// everywhere is an exact capsule.
// inset: draw the shape shrunk by this much on every side (a parallel surface inside a parent
// that shares its geometry).
// outerInset: concentric with a container: the corners are the exact parallel curve `outerInset` px
// inside a G2 corner of radius `radius + outerInset` (a box 12 px inside the island: radius 14,
// outerInset 12), so the gap to the container stays the same all round the corner.
// outlined: a hairline along the outline (`strokeColor`, default the theme's `stroke`, width
// `strokeWidth`, drawn just inside the edge: its centre line is the fill's edge offset by half the
// width, so it lies exactly on the fill's own curve) - the Grok-like surface: black fill + hairline, on trial
// in the Claude composer (chat-ui.json composerStyle). To clip content to the shape use PkSquircleClip.
Item {
    id: sq
    property color color: "transparent"
    property real radius: 0
    property real topLeftRadius: radius
    property real topRightRadius: radius
    property real bottomLeftRadius: radius
    property real bottomRightRadius: radius
    property real smoothing: 0.6
    property real inset: 0
    property bool outlined: false
    property color strokeColor: Qt.rgba(1, 1, 1, 0.14)   // = PkTheme.stroke (the kit has no sys here)
    property real strokeWidth: 1
    property real outerInset: 0
    // ready: keep the fill's geometry built while transparent (a hover wash): the Shape is then always
    // visible but drawn at opacity 0 (the scene graph skips it), so the first frame of a fade-in does
    // not wait for the path to be built. Static transparent surfaces leave it off and cost nothing.
    property bool ready: false
    // gpu: draw the fill with the analytic G2 SDF fragment shader (PkSquircleFill.frag.qsb) instead
    // of rebuilding a 70-point PathPolyline + CurveRenderer triangulation on CPU every morph frame.
    property bool gpu: false
    readonly property bool _gpu: sq.gpu && !sq.outlined && sq.outerInset <= 0
    // Skip path generation while transparent or GPU-rendered (do not gate on sq.visible: parent offscreen masks like PsScreen set visible: false on their wrapper)
    readonly property bool _drawn: !sq._gpu && (sq.ready || sq.color.a > 0.002)
    readonly property var outline: !_drawn ? []
        : outerInset > 0
            ? Sq.offsetPath(width, height, topLeftRadius, topRightRadius, bottomRightRadius, bottomLeftRadius, smoothing, outerInset, inset)
            : Sq.path(width, height, topLeftRadius, topRightRadius, bottomRightRadius, bottomLeftRadius, smoothing, inset)
    // the Shape is a child, not the root: a Shape sets its own implicit size from its path, which
    // would override the implicitWidth/Height a user of this drop-in gives it
    Loader {
        anchors.fill: parent
        active: !sq._gpu
        sourceComponent: Component {
            Shape {
                visible: sq.ready || sq.color.a > 0.002   // a transparent surface draws nothing (and, unless `ready`, is not built)
                opacity: sq.color.a > 0.002 ? 1 : 0
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    fillColor: sq.color
                    strokeColor: "transparent"
                    strokeWidth: -1
                    PathPolyline { path: sq.outline }
                }
            }
        }
    }
    Loader {
        anchors.fill: parent
        active: sq._gpu
        sourceComponent: Component {
            ShaderEffect {
                visible: sq.ready || sq.color.a > 0.002
                opacity: sq.color.a > 0.002 ? 1 : 0
                property size size: Qt.size(width, height)
                property vector4d radii: Qt.vector4d(sq.topLeftRadius, sq.topRightRadius, sq.bottomRightRadius, sq.bottomLeftRadius)
                property color fillColor: sq.color
                property real smoothing: sq.smoothing
                property real inset: sq.inset
                fragmentShader: Qt.resolvedUrl("PkSquircleFill.frag.qsb")
            }
        }
    }
    Loader {
        anchors.fill: parent
        active: sq.outlined
        sourceComponent: Component {
            Shape {
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    fillColor: "transparent"
                    strokeColor: sq.strokeColor
                    strokeWidth: sq.strokeWidth
                    joinStyle: ShapePath.RoundJoin
                    PathPolyline { path: Sq.offsetPath(sq.width, sq.height, sq.topLeftRadius, sq.topRightRadius,
                                                       sq.bottomRightRadius, sq.bottomLeftRadius, sq.smoothing,
                                                       sq.outerInset, sq.inset + sq.strokeWidth / 2) }
                }
            }
        }
    }
}
