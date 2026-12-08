// panacea-local motion v1
import QtQuick

// Panacea kit - the scroll fade, as glass: near an edge with more beyond it the content softens into a
// blur and then dissolves (ui/shaders/PkEdgeBlur.frag, a progressive gaussian in two passes; only the edge band costs anything), over `len` px. Works on black,
// on a raised menu and on a card alike. Used as the Flickable's own layer effect, so the layer exists
// only while the list can scroll (zero cost otherwise):
//
//   ListView {            // or Flickable / GridView
//       id: list
//       layer.enabled: list.contentHeight > list.height + 1
//       layer.effect: PkScrollFade { flick: list }
//   }
//
// The layer clips like `clip: true` (it is the Flickable's own size). horizontal: true fades the
// left / right edges instead (a sideways strip). headLen: a thread that runs under its own header
// (the chats) blurs hard behind it and thins out to nothing above it. Kit files declare no inline components.
Item {
    id: sf
    property var source                 // set by the layer
    property Item flick: null
    property real len: 36               // how far the glass reaches in
    property real blur: 9               // px of blur at the very edge
    property real headLen: 0            // > 0: the thread runs under a header this tall (frosted, then gone)
    property bool horizontal: false
    property int ms: 160                // the fade's own tween when an edge is reached / left

    readonly property real pos: !flick ? 0 : horizontal ? flick.contentX - flick.originX : flick.contentY - flick.originY
    readonly property real span: !flick ? 0 : horizontal ? flick.contentWidth - flick.width : flick.contentHeight - flick.height
    property real headA: pos > 1 ? 1 : 0                 // fade at the top / left
    property real tailA: pos < span - 1 ? 1 : 0          // fade at the bottom / right
    Behavior on headA { NumberAnimation { duration: sf.ms; easing.type: Easing.BezierSpline; easing.bezierCurve: PkMotion.curve } }
    Behavior on tailA { NumberAnimation { duration: sf.ms; easing.type: Easing.BezierSpline; easing.bezierCurve: PkMotion.curve } }

    // sampled between pixels: without this the blur steps and shimmers while it scrolls
    Binding { target: sf.flick; property: "layer.smooth"; value: true; when: sf.flick !== null }

    ShaderEffect {            // pass 1: along x, into its own layer
        id: passX
        anchors.fill: parent
        visible: false
        layer.enabled: true
        layer.smooth: true
        property var source: sf.source
        property real len: sf.len
        property real blur: sf.blur
        property real headLen: sf.headLen
        property real headA: sf.headA
        property real tailA: sf.tailA
        property real horizontal: sf.horizontal ? 1 : 0
        property real second: 0
        property size size: Qt.size(width, height)
        fragmentShader: Qt.resolvedUrl("PkEdgeBlur.frag.qsb")
    }
    ShaderEffect {            // pass 2: along y, and the dissolve
        anchors.fill: parent
        property var source: passX
        property real len: sf.len
        property real blur: sf.blur
        property real headLen: sf.headLen
        property real headA: sf.headA
        property real tailA: sf.tailA
        property real horizontal: sf.horizontal ? 1 : 0
        property real second: 1
        property size size: Qt.size(width, height)
        fragmentShader: Qt.resolvedUrl("PkEdgeBlur.frag.qsb")
    }
}
