import QtQuick

// Panacea kit - a choice you can see (ui/DESIGN.md "Choices", macOS Appearance): one preview per
// option with its label under it; the chosen one at full strength, its label white and bold with a
// filled check. Idle 55 %, hover 80 %, pressed .97. Arrow keys move the choice when focused.
// options: [{ id, text, and one of:
//   source  an image (thumbnail, 88 x 56, r8),
//   swatch  a colour: a small window mock in it (ink: the colour of its two text lines; stroke: true
//           adds the hairline outline, for a black-on-black surface; backdrop: an image under a
//           translucent swatch, e.g. glass over the wallpaper),
//   icon    a glyph form: outline muted -> filled white (small sets, no thumbnail) }]
// value, picked(id).
Row {
    id: pc
    property var sys
    readonly property var t: sys.pk
    property var options: []
    property string value: ""
    property int thumbW: 88
    property int thumbH: 56
    signal picked(string id)
    spacing: 14
    activeFocusOnTab: true
    function idOf(o) { return typeof o === "string" ? o : String(o.id !== undefined ? o.id : o.text); }
    readonly property int curIndex: {
        for (var i = 0; i < options.length; i++) if (idOf(options[i]) === value) return i;
        return -1;
    }
    Keys.onPressed: e => {
        var n = pc.options.length; if (!n) return;
        if (e.key === Qt.Key_Right || e.key === Qt.Key_Down) { pc.picked(pc.idOf(pc.options[(Math.max(0, pc.curIndex) + 1) % n])); e.accepted = true; }
        else if (e.key === Qt.Key_Left || e.key === Qt.Key_Up) { pc.picked(pc.idOf(pc.options[(Math.max(0, pc.curIndex) - 1 + n) % n])); e.accepted = true; }
    }
    Repeater {
        model: pc.options
        delegate: Item {
            id: opt
            required property var modelData
            required property int index
            readonly property bool on: index === pc.curIndex
            readonly property bool glyph: !!modelData.icon && !modelData.source && !modelData.swatch
            width: Math.max(glyph ? 56 : pc.thumbW, cap.implicitWidth + 8)
            height: (glyph ? 30 : pc.thumbH) + 8 + cap.height
            Item {
                id: pic
                width: opt.glyph ? 30 : pc.thumbW; height: opt.glyph ? 30 : pc.thumbH
                anchors.horizontalCenter: parent.horizontalCenter
                opacity: opt.on ? 1 : optMa.containsMouse ? 0.8 : 0.55
                scale: optMa.pressed ? 0.97 : 1
                Behavior on opacity { NumberAnimation { duration: pc.t.dFast } }
                Behavior on scale { NumberAnimation { duration: pc.t.dFast } }
                PkIcon { visible: opt.glyph; anchors.centerIn: parent; sys: pc.sys; name: opt.modelData.icon || ""
                         size: pc.t.iLg; filled: opt.on; active: optMa.containsMouse; color: opt.on ? pc.t.fg : pc.t.soft }
                PkSquircleClip {   // backdrop: an image under a (translucent) swatch, e.g. glass over the wallpaper
                    visible: !!opt.modelData.source || !!opt.modelData.backdrop
                    anchors.fill: parent; radius: pc.t.rControl
                    Image { anchors.fill: parent; source: opt.modelData.source || opt.modelData.backdrop || ""; fillMode: Image.PreserveAspectCrop
                            asynchronous: true; sourceSize: Qt.size(pc.thumbW * 2, pc.thumbH * 2) }
                }
                PkSquircle {   // a window mock in the swatch colour: a bar of ink and two lines
                    visible: !!opt.modelData.swatch
                    anchors.fill: parent; radius: pc.t.rControl; smoothing: pc.t.smooth
                    color: opt.modelData.swatch || "transparent"
                    outlined: !!opt.modelData.stroke; strokeColor: pc.t.stroke
                    readonly property color ink: opt.modelData.ink || pc.t.fg
                    Rectangle { x: 10; y: 12; width: parent.width * 0.5; height: 5; radius: 2.5; color: parent.ink; opacity: 0.9 }
                    Rectangle { x: 10; y: 23; width: parent.width * 0.7; height: 4; radius: 2; color: parent.ink; opacity: 0.45 }
                    Rectangle { x: 10; y: 32; width: parent.width * 0.4; height: 4; radius: 2; color: parent.ink; opacity: 0.45 }
                }
            }
            Row {
                id: cap
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: pic.bottom; anchors.topMargin: 8
                spacing: 5
                PkIcon { visible: opt.on; sys: pc.sys; anchors.verticalCenter: parent.verticalCenter
                         name: "check-circle"; size: 14; filled: true; color: pc.t.fg }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: opt.modelData.text || ""
                    color: opt.on ? pc.t.fg : optMa.containsMouse ? pc.t.soft : pc.t.muted
                    font { family: pc.t.font; pixelSize: pc.t.tLabel; weight: opt.on ? Font.DemiBold : Font.Normal }
                    Behavior on color { ColorAnimation { duration: pc.t.dFast } }
                }
            }
            MouseArea {
                id: optMa
                anchors.fill: parent
                hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                onClicked: { pc.forceActiveFocus(); if (!opt.on) pc.picked(pc.idOf(opt.modelData)); }
            }
        }
    }
}
