import QtQuick
import QtQuick.Effects

// Panacea kit - the scroll fade: a list's content fades out over `len` px at an edge, only where
// there is more to scroll to (top once scrolled down, bottom while more is below). A real alpha
// mask, so it works on black, on a raised menu and on a card alike. Used as the Flickable's own
// layer effect, so the layer exists only while the list can scroll (zero cost otherwise):
//
//   ListView {            // or Flickable / GridView
//       id: list
//       layer.enabled: list.contentHeight > list.height + 1
//       layer.effect: PkScrollFade { flick: list }
//   }
//
// The layer clips like `clip: true` (it is the Flickable's own size). horizontal: true fades the
// left / right edges instead (a sideways strip). Kit files declare no inline components.
Item {
    id: sf
    property var source                 // set by the layer
    property Item flick: null
    property real len: 20               // the fade, 16-24 px
    property bool horizontal: false
    property int ms: 160                // the fade's own tween when an edge is reached / left

    readonly property real pos: !flick ? 0 : horizontal ? flick.contentX - flick.originX : flick.contentY - flick.originY
    readonly property real span: !flick ? 0 : horizontal ? flick.contentWidth - flick.width : flick.contentHeight - flick.height
    property real headA: pos > 1 ? 1 : 0                 // fade at the top / left
    property real tailA: pos < span - 1 ? 1 : 0          // fade at the bottom / right
    Behavior on headA { NumberAnimation { duration: sf.ms; easing.type: Easing.OutCubic } }
    Behavior on tailA { NumberAnimation { duration: sf.ms; easing.type: Easing.OutCubic } }

    readonly property real ext: Math.max(1, horizontal ? width : height)
    readonly property real p1: Math.min(0.5, len / ext)

    Rectangle {
        id: mask
        anchors.fill: parent
        visible: false
        layer.enabled: true
        gradient: Gradient {
            orientation: sf.horizontal ? Gradient.Horizontal : Gradient.Vertical
            GradientStop { position: 0;          color: Qt.rgba(1, 1, 1, 1 - sf.headA) }
            GradientStop { position: sf.p1;      color: "#ffffff" }
            GradientStop { position: 1 - sf.p1;  color: "#ffffff" }
            GradientStop { position: 1;          color: Qt.rgba(1, 1, 1, 1 - sf.tailA) }
        }
    }
    MultiEffect {
        anchors.fill: parent
        source: sf.source
        maskEnabled: true
        maskSource: mask
        maskThresholdMin: 0.5            // with spread 1: alpha = smoothstep(0, 1, mask)
        maskSpreadAtMin: 1.0
    }
}
