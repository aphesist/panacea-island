// panacea-local motion v1
import QtQuick

// build 7 (Task manager B): PkLoadBar, a load column = a 5 px bar + the number, ending on the cell's right
// edge minus 8. The bar's white brightens with load (faint when idle, full white near 100 %).
Item {
    id: bar
    property var sys
    readonly property var t: sys.pk
    property real level: 0          // 0..1
    property string text: ""
    property color ink: t.fg
    implicitHeight: 20
    height: 20
    readonly property real lv: Math.max(0, Math.min(1, level))
    Rectangle {
        id: track
        anchors.verticalCenter: parent.verticalCenter
        width: Math.max(24, bar.width - 76 - 8); height: 5; radius: 2.5
        color: bar.t.track
        Rectangle {
            width: bar.lv > 0.002 ? Math.max(height, parent.width * bar.lv) : 0; height: parent.height; radius: 2.5
            color: Qt.rgba(1, 1, 1, 0.35 + 0.65 * Math.min(1, bar.lv * 2.5))
            Behavior on width { NumberAnimation { duration: bar.t.dBase; easing.type: Easing.BezierSpline; easing.bezierCurve: PkMotion.curve } }
        }
    }
    Text {
        anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter
        text: bar.text; color: bar.ink
        font { pixelSize: 11; family: bar.sys.fontFam }
    }
}
