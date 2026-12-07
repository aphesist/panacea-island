import QtQuick

// A bare kit button for the island's mpv bar: an icon (or a short label like "1.5×"), grey at
// rest; under the pointer the hover wash, white ink and a heavier outline.
Item {
    id: b
    property var sys
    readonly property var t: sys.pk
    property string name: ""
    property string label: ""
    property bool filled: false
    property int size: t.iSm
    property color tint: ma.containsMouse ? t.fg : t.soft
    signal clicked()
    width: label !== "" ? Math.max(40, lab.implicitWidth + 16) : 32
    height: 32
    PkHoverWash { sys: b.sys; radius: b.t.rControl; hovered: ma.containsMouse; pressed: ma.pressed }   // BUILD-SPEC "HOVER vs SELECTED"
    PkIcon { visible: b.label === ""; sys: b.sys; anchors.centerIn: parent; name: b.name; filled: b.filled; active: ma.containsMouse; size: b.size; color: b.tint
             scale: ma.pressed ? 0.97 : 1 }
    Text {
        id: lab; visible: b.label !== ""; anchors.centerIn: parent; text: b.label; color: b.tint
        font { family: b.t.font; pixelSize: b.t.tLabel; weight: Font.DemiBold }
    }
    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: b.clicked() }
}
