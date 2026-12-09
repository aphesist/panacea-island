import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes

// panacea-island settings: a row of colour swatches, SYSTEM.md 10 round 4: the first is the custom hue (a
// conic swatch that opens the hue picker), then a hue gradient of vivid colours (no labels; the chosen name
// is shown by the caller). value: hex of the saved colour; picked(hex) when one is chosen. `dim`: opacity of
// the discs (the highlight row shows them as the translucent colour it paints with).
Item {
    id: sw
    property var sys
    readonly property var t: sys.pk
    property string value: "#6C63FF"
    property string key: "accentColor"     // the pref this row writes
    property real dim: 1
    // red / orange / green are nudged off the semantic colours (recording red, privacy gold, camera green)
    readonly property var hues: ["#FF4D3D", "#FF8420", "#FFD60A", "#3FD97F", "#40C8E0", "#0A84FF", "#6C63FF", "#BF5AF2", "#FF375F"]
    readonly property var names: ["Red", "Orange", "Yellow", "Green", "Teal", "Blue", "Iris", "Violet", "Pink"]
    readonly property int index: { for (var i = 0; i < hues.length; i++) if (hues[i].toLowerCase() === String(value).toLowerCase()) return i; return -1; }
    readonly property string name: index < 0 ? "Custom" : names[index]
    property bool picking: false
    implicitHeight: 40
    Layout.fillWidth: true
    function save(hex) { t.setPref(key, hex); }
    function colourAt(h, s) { return Qt.hsla(h, s, 0.64, 1); }
    function hex(c) { function p(v) { var x = Math.round(v * 255).toString(16); return x.length < 2 ? "0" + x : x; } return ("#" + p(c.r) + p(c.g) + p(c.b)).toUpperCase(); }

    component Ring: Rectangle { x: -4; y: -4; width: 40; height: 40; radius: 20; color: "transparent"; border.width: 2; border.color: sw.t.fg }
    Row {
        y: 4; spacing: 20
        Item {   // custom hue
            id: custom
            width: 32; height: 32; scale: cma.pressed ? 0.94 : 1
            Behavior on scale { NumberAnimation { duration: sw.t.dFast } }
            Shape {
                anchors.fill: parent; layer.enabled: true; layer.samples: 4; opacity: sw.dim
                ShapePath {
                    strokeColor: "transparent"
                    fillGradient: ConicalGradient {
                        centerX: 16; centerY: 16; angle: 0
                        GradientStop { position: 0.00; color: "#FF453A" } GradientStop { position: 0.17; color: "#FFD60A" } GradientStop { position: 0.33; color: "#30D158" }
                        GradientStop { position: 0.50; color: "#40C8E0" } GradientStop { position: 0.67; color: "#0A84FF" } GradientStop { position: 0.83; color: "#BF5AF2" } GradientStop { position: 1.0; color: "#FF453A" }
                    }
                    PathAngleArc { centerX: 16; centerY: 16; radiusX: 16; radiusY: 16; startAngle: 0; sweepAngle: 360 }
                }
            }
            Ring { visible: sw.index < 0 || sw.picking }
            MouseArea { id: cma; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: sw.picking = !sw.picking }
        }
        Repeater {
            model: sw.hues
            delegate: Item {
                id: dot
                required property int index
                required property string modelData
                width: 32; height: 32; scale: dma.pressed ? 0.94 : 1
                Behavior on scale { NumberAnimation { duration: sw.t.dFast } }
                Rectangle { anchors.fill: parent; radius: 16; color: dot.modelData; opacity: sw.dim }
                Ring { visible: dot.index === sw.index && !sw.picking }
                PkIcon { visible: dot.index === sw.index; sys: sw.sys; x: 8; y: 8; name: "check"; filled: true; size: 16; color: "#ffffff" }
                MouseArea { id: dma; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { sw.picking = false; sw.save(dot.modelData); } }
            }
        }
    }

    // a click anywhere outside the popover (and off the custom swatch, which toggles it) closes it; a passive
    // handler on the window's root, so swatches below still get their click
    TapHandler {
        parent: sw.Window.window ? sw.Window.window.contentItem : null
        enabled: sw.picking
        grabPermissions: PointerHandler.ApprovesTakeOverByAnything
        onTapped: p => {
            var g = p.scenePosition;
            if (!pop.contains(pop.mapFromItem(null, g.x, g.y)) && !custom.contains(custom.mapFromItem(null, g.x, g.y))) sw.picking = false;
        }
    }

    // the hue picker popover: raised, one inset in from the swatch it opens from (R22 = rSurface)
    PkSquircle {
        id: pop
        visible: opacity > 0.01; opacity: sw.picking ? 1 : 0; z: 20
        Behavior on opacity { NumberAnimation { duration: sw.t.dFast } }
        x: -4; y: 40 + 6; width: 244; height: 96; radius: sw.t.rSurface
        color: sw.t.raised; outlined: true
        property real hue: 0.7
        property real sat: 1
        function open() { var c = Qt.color(sw.value); hue = c.hslHue < 0 ? 0 : c.hslHue; sat = Math.max(0.4, c.hslSaturation); }
        readonly property color cur: sw.colourAt(hue, sat)
        Connections { target: sw; function onPickingChanged() { if (sw.picking) pop.open(); } }
        Text { x: 14; y: 12; text: "Custom hue"; color: sw.t.fg; font { family: sw.t.font; pixelSize: 12; weight: Font.Bold } }
        Text { x: 244 - 14 - implicitWidth; y: 12; text: sw.hex(pop.cur); color: sw.t.muted; font { family: sw.t.font; pixelSize: 11; features: { "tnum": 1 } } }
        Rectangle {
            x: 14; y: 40; width: 216; height: 16; radius: 8
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.00; color: "#FF453A" } GradientStop { position: 0.17; color: "#FFD60A" } GradientStop { position: 0.33; color: "#30D158" }
                GradientStop { position: 0.50; color: "#40C8E0" } GradientStop { position: 0.67; color: "#0A84FF" } GradientStop { position: 0.83; color: "#BF5AF2" } GradientStop { position: 1.0; color: "#FF375F" }
            }
        }
        Rectangle { x: 14 + 216 * pop.hue - 11; y: 37; width: 22; height: 22; radius: 11; color: sw.colourAt(pop.hue, 1); border.width: 3; border.color: sw.t.fg }
        Rectangle { x: 14; y: 70; width: 216; height: 6; radius: 3; color: sw.t.track
            Rectangle { width: 216 * (pop.sat - 0.4) / 0.6; height: 6; radius: 3; color: pop.cur } }
        Rectangle { x: 14 + 216 * (pop.sat - 0.4) / 0.6 - 7; y: 66; width: 14; height: 14; radius: 7; color: sw.t.fg }
        MouseArea {
            x: 0; y: 30; width: parent.width; height: 36; preventStealing: true
            function at(m) { pop.hue = Math.max(0, Math.min(0.9999, (m.x - 14) / 216)); sw.t.prefs.adapter[sw.key] = sw.hex(pop.cur); }
            onPressed: m => at(m)
            onPositionChanged: m => { if (pressed) at(m); }
            onReleased: sw.save(sw.hex(pop.cur))
        }
        MouseArea {
            x: 0; y: 62; width: parent.width; height: 28; preventStealing: true
            function at(m) { pop.sat = 0.4 + 0.6 * Math.max(0, Math.min(1, (m.x - 14) / 216)); sw.t.prefs.adapter[sw.key] = sw.hex(pop.cur); }
            onPressed: m => at(m)
            onPositionChanged: m => { if (pressed) at(m); }
            onReleased: sw.save(sw.hex(pop.cur))
        }
    }
}
