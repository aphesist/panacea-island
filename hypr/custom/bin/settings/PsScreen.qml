import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import QtCore

// panacea-island settings: a miniature of the top of your screen - the wallpaper, dimmed, in a rounded
// frame. Whatever goes inside is drawn on it.
Item {
    id: sc
    property var sys
    readonly property var t: sys.pk
    property real dim: 0.35
    property real blur: 0
    property real round: t.rControl
    default property alias content: stage.data
    Layout.fillWidth: true
    implicitHeight: 190
    // masked by a layer on a visible item (a hidden-source clip would tell the glow inside it that it
    // can't be seen)
    Item {
        anchors.fill: parent
        layer.enabled: true
        layer.smooth: true
        layer.effect: MultiEffect { maskEnabled: true; maskSource: mask; maskThresholdMin: 0.5; maskSpreadAtMin: 1.0 }
        Rectangle { anchors.fill: parent; color: "#15191c" }
        Image {
            id: wall
            anchors.fill: parent
            source: sc.sys.currentWallThumb ? "file://" + sc.sys.currentWallThumb
                    : StandardPaths.writableLocation(StandardPaths.PicturesLocation) + "/Wallpapers/wallpaper.png"
            sourceSize.width: 900
            fillMode: Image.PreserveAspectCrop; asynchronous: true
            visible: sc.blur <= 0
        }
        MultiEffect { anchors.fill: parent; visible: sc.blur > 0; source: wall; blurEnabled: true; blurMax: 40; blur: sc.blur; autoPaddingEnabled: false }
        Rectangle { anchors.fill: parent; color: "black"; opacity: sc.dim }
        PkSquircle { anchors.fill: parent; radius: sc.round; outlined: true; strokeColor: sc.t.stroke }
        Item { id: stage; anchors.fill: parent }
    }
    Item { id: mask; anchors.fill: parent; visible: false; layer.enabled: true; layer.smooth: true
           PkSquircle { anchors.fill: parent; radius: sc.round; color: "white" } }
}
