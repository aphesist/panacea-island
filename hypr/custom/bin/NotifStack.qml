import QtQuick
import QtQuick.Effects

// The notification stack's back layers (BUILD-SPEC "Notifications", design A, /tmp/pk/brands2
// stack.png): the same black card behind the island's toast card, scaled 0.94 / 0.88, peeking 8 / 7 px
// under it, its corners scaled with it. They recede by opacity only (black at 66 % / 36 %), so they
// fade toward whatever is behind the island: no grey, no bevel, no shadow. The second layer is masked
// by the first, so the alphas never pile up. At most two layers, whatever the count (the count lives
// in the card's text). Sits under the capsule (declared before it), follows its morphing geometry.
Item {
    id: st
    property var sys
    property Item card                  // the capsule
    property int count: 0               // notifications waiting behind the shown one
    property bool shown: false
    readonly property int layers: shown ? Math.min(2, count) : 0
    readonly property real r: card ? card.bottomLeftRadius : 0
    // layer geometry, in the stack's own coordinates (the stack covers the card + both peeks)
    readonly property real w1: card ? card.width * 0.94 : 0
    readonly property real h1: card ? card.height * 0.94 : 0
    readonly property real w2: card ? card.width * 0.88 : 0
    readonly property real h2: card ? card.height * 0.88 : 0
    x: card ? card.x : 0
    y: card ? card.y : 0
    width: card ? card.width : 0
    height: card ? card.height + 15 : 0
    visible: o1.value > 0.01
    opacity: card ? card.opacity : 1
    // each layer fades in / out on its own (a short tween: not a shape change)
    QtObject { id: o1; property real value: st.layers >= 1 ? 1 : 0; Behavior on value { NumberAnimation { duration: st.sys ? st.sys.pk.dBase : 200 } } }
    QtObject { id: o2; property real value: st.layers >= 2 ? 1 : 0; Behavior on value { NumberAnimation { duration: st.sys ? st.sys.pk.dBase : 200 } } }

    // layer 2, masked by layer 1 (inverted): only what layer 1 doesn't cover shows
    Item {
        id: l2src
        anchors.fill: parent
        visible: false
        layer.enabled: st.layers >= 1 || o2.value > 0.01   // ready before the effect shows (no empty mask frame)
        PkSquircle {
            x: (st.width - st.w2) / 2; y: st.card ? st.card.height + 15 - st.h2 : 0
            width: st.w2; height: st.h2
            smoothing: 0.6
            topLeftRadius: st.r * 0.88; topRightRadius: st.r * 0.88
            bottomLeftRadius: st.r * 0.88; bottomRightRadius: st.r * 0.88
            color: "#000000"
        }
    }
    Item {
        id: l1mask
        anchors.fill: parent
        visible: false
        layer.enabled: st.layers >= 1 || o2.value > 0.01   // ready before the effect shows (no empty mask frame)
        PkSquircle {
            x: (st.width - st.w1) / 2; y: st.card ? st.card.height + 8 - st.h1 : 0
            width: st.w1; height: st.h1
            smoothing: 0.6
            topLeftRadius: st.r * 0.94; topRightRadius: st.r * 0.94
            bottomLeftRadius: st.r * 0.94; bottomRightRadius: st.r * 0.94
            color: "#ffffff"
        }
    }
    Loader {   // made only while layer 2 shows, after its sources are layered (no empty-texture frame)
        anchors.fill: parent
        active: o2.value > 0.01 && st.layers >= 1
        sourceComponent: Component {
            MultiEffect {
                source: l2src
                maskEnabled: true
                maskSource: l1mask
                maskInverted: true
                maskThresholdMin: 0.5
                maskSpreadAtMin: 1.0
                opacity: 0.36 * o2.value
            }
        }
    }
    // layer 1
    PkSquircle {
        x: (st.width - st.w1) / 2; y: st.card ? st.card.height + 8 - st.h1 : 0
        width: st.w1; height: st.h1
        smoothing: 0.6
        topLeftRadius: st.r * 0.94; topRightRadius: st.r * 0.94
        bottomLeftRadius: st.r * 0.94; bottomRightRadius: st.r * 0.94
        color: "#000000"
        opacity: 0.66 * o1.value
    }
}
