import QtQuick

// A collapsed-island status line in the compact-pill grammar (SYSTEM.md 2.1; Bluetooth, Wi-Fi): fills the pill,
// a Filled icon (20) in the 22 slot centred on the cap (x = h / 2), the name (12 Bold) on x = h / 2 + 19 (38), then 6,
// the detail (12 soft: "Connected"), and a trailing child (a PkRing 26, centred on W - h / 2, d = (h - 26) / 2 from
// the end). `bad` turns icon and detail red. natW = the pill's own width (240..440): the island follows it.
Item {
    property var sys
    readonly property var t: sys.pk
    id: line
    property string icon: ""
    property bool iconFilled: true
    property bool bad: false
    property string caption: ""          // the detail: "Connected", "Low battery", "Disconnected"
    property string name: ""
    property bool trailOn: false         // a trailing control shows (the ring)
    default property alias trailing: tail.data
    readonly property real h: sys.pillH
    readonly property real slot: 22
    readonly property real labelX: t.pillPad(h, slot) + slot + 8
    readonly property real natW: Math.min(440, Math.max(240, Math.ceil(labelX + nm.implicitWidth + 6 + cp.implicitWidth + 12
                                                                      + (trailOn ? 26 + (h - 26) / 2 : t.s4))))
    anchors.fill: parent
    opacity: visible ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: line.t.dFast } }
    PkIcon { sys: line.sys; x: line.t.pillPad(line.h, line.slot) + (line.slot - size) / 2; anchors.verticalCenter: parent.verticalCenter
             name: line.icon; filled: line.iconFilled; size: line.t.iMd; color: line.bad ? line.t.accentText : line.t.fg }
    Text { id: nm; x: line.labelX; anchors.verticalCenter: parent.verticalCenter
           width: Math.min(implicitWidth, 220); elide: Text.ElideRight; text: line.name; color: line.t.fg
           font { family: line.t.font; pixelSize: line.t.tLabel; weight: Font.Bold } }
    Text { id: cp; x: nm.x + nm.width + 6; anchors.verticalCenter: parent.verticalCenter
           width: Math.max(0, Math.min(implicitWidth, line.width - x - 12 - (line.trailOn ? 26 + (line.h - 26) / 2 : line.t.s4)))
           elide: Text.ElideRight; text: line.caption; color: line.bad ? line.t.accentText : line.t.soft
           font { family: line.t.font; pixelSize: line.t.tLabel } }
    Item { id: tail; width: 26; height: 26; anchors.verticalCenter: parent.verticalCenter
           x: line.width - (line.h - 26) / 2 - 26; visible: line.trailOn }
}
