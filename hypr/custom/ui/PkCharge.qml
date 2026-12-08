// panacea-local motion v1
import QtQuick

// Panacea kit - the charging light behind the charger toast (ui/shaders/PkCharge.frag): liquid light
// fills the pill up to the battery level, with a bright swaying front, slow ribbons inside and one flash
// running ahead as it arrives. Green while charging, the red accent when the battery is low.
Item {
    id: c
    property bool on: false
    property bool low: false
    property real level: 0                    // 0..1, the battery
    property bool still: false
    property real rTL: 0
    property real rTR: 0
    property real rBL: 0
    property real rBR: 0
    property bool closed: false
    property color deepC: "#04703a"          // the liquid (green; the system accent passes its own)
    property color brightC: "#38f27e"

    property real fill: 0
    property real time: 0
    readonly property real target: Math.max(0.07, Math.min(1, level))
    visible: opacity > 0.01
    opacity: on ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: c.on ? 180 : 320 } }
    onOnChanged: if (on) { time = 0; if (still) fill = target; else rise.restart(); }
    NumberAnimation { id: rise; target: c; property: "fill"; from: 0; to: c.target; duration: 1250; easing.type: Easing.BezierSpline; easing.bezierCurve: PkMotion.curve }
    FrameAnimation { running: c.visible && !c.still; onTriggered: c.time += Math.min(frameTime, 0.05) }

    Loader {
        anchors.fill: parent
        active: c.visible
        sourceComponent: ShaderEffect {
            property real time: c.time
            property real level: c.fill
            property real flare: 0
            property real closed: c.closed ? 1 : 0
            property size size: Qt.size(width, height)
            property vector4d rad: Qt.vector4d(c.rTL, c.rTR, c.rBR, c.rBL)
            property color deep: c.low ? "#5c0a0e" : c.deepC
            property color bright: c.low ? "#ff3b44" : c.brightC
            fragmentShader: Qt.resolvedUrl("PkCharge.frag.qsb")
        }
    }
}
