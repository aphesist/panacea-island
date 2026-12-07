import QtQuick
import QtQuick.Effects

// Panacea kit - clips its children to a PkSquircle outline (album art, thumbnails, video, a
// surface whose content reaches its edge). One offscreen pass each: use it only where content
// would otherwise show past the corner; a plain surface is just a PkSquircle.
// active: false shows the children unclipped (no offscreen pass).
Item {
    id: cl
    property real radius: 0
    property real topLeftRadius: radius
    property real topRightRadius: radius
    property real bottomLeftRadius: radius
    property real bottomRightRadius: radius
    property real smoothing: 0.6
    property real outerInset: 0   // concentric: see PkSquircle
    property bool active: true
    default property alias content: body.data
    Item {
        id: body
        anchors.fill: parent
        visible: !cl.active
        layer.enabled: cl.active
    }
    PkSquircle {
        id: mask
        anchors.fill: parent
        visible: false
        layer.enabled: cl.active
        color: "#ffffff"
        radius: cl.radius
        topLeftRadius: cl.topLeftRadius; topRightRadius: cl.topRightRadius
        bottomLeftRadius: cl.bottomLeftRadius; bottomRightRadius: cl.bottomRightRadius
        smoothing: cl.smoothing
        outerInset: cl.outerInset
    }
    MultiEffect {
        anchors.fill: parent
        visible: cl.active
        source: body
        maskEnabled: true
        maskSource: mask
        maskThresholdMin: 0.5
        maskSpreadAtMin: 1.0
    }
}
