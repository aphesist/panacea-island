// panacea-local motion v1
import QtQuick

// Panacea kit - a tall slider (volume, brightness): the white fill rises with the value. The fill
// is a full-size copy of the track's rounded shape seen through a straight clip at the fill line,
// so it follows the walls at every level. The icon and
// the value are drawn twice, white over the track and black inside the fill, so they invert
// exactly where the fill's edge crosses them, like a difference blend. Drag, click or scroll.
// iconClicked: e.g. mute.
Item {
    id: vs
    property var sys
    readonly property var t: sys.pk
    property string icon: ""
    property real value: 0.5          // 0..1
    property bool showValue: true
    signal moved(real value)
    signal iconClicked()
    implicitWidth: 64; implicitHeight: 180
    function setFrom(y) { vs.moved(Math.max(0, Math.min(1, 1 - y / height))); }

    // the fill's height, eased when the value changes from outside (not while dragging)
    property real level: Math.max(0, Math.min(1, value))
    Behavior on level { enabled: !ma.pressed; NumberAnimation { duration: vs.t.dFast; easing.type: Easing.BezierSpline; easing.bezierCurve: PkMotion.curve } }
    readonly property real fillH: height * level

    PkSquircle {
        anchors.fill: parent; radius: vs.t.rSurface; color: vs.t.surface
    }
    PkSliderInk { slider: vs; color: vs.t.fg; subColor: vs.t.soft }
    // below the fill line: the white track shape and the same ink in black
    Item {
        anchors.bottom: parent.bottom
        width: parent.width; height: vs.fillH
        clip: true
        PkSquircle { y: -(vs.height - parent.height); width: vs.width; height: vs.height; radius: vs.t.rSurface; color: vs.t.accentFullOn }
        PkSliderInk { slider: vs; y: -(vs.height - parent.height); color: vs.t.accentFullInk; subColor: vs.t.accentFullInk }
    }

    MouseArea {
        id: ma
        anchors.fill: parent; cursorShape: Qt.PointingHandCursor; preventStealing: true
        onPressed: m => vs.setFrom(m.y)
        onPositionChanged: m => { if (pressed) vs.setFrom(m.y); }
        property int acc: 0   // a wheel notch = 1%; a touchpad's small deltas add up to 1% every 12
        onWheel: w => {
            var d = w.angleDelta.y, k = 0;
            if (Math.abs(d) >= 120) { k = Math.round(d / 120); acc = 0; }
            else { acc += d; k = (acc / 12) | 0; acc -= k * 12; }
            if (k) vs.moved(Math.max(0, Math.min(1, (Math.round(vs.value * 100) + k) / 100)));
        }
    }
    // the icon's own hit area (mute, night light)
    MouseArea {
        width: 44; height: 44
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom; anchors.bottomMargin: 5
        cursorShape: Qt.PointingHandCursor
        onClicked: vs.iconClicked()
    }
}
