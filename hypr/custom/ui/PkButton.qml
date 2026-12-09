import QtQuick

// Panacea kit - a pill button. primary: white (the one main action on a screen);
// secondary: a grey veil; ghost: bare text, the hover wash + white under the pointer; danger: red (confirming something
// destructive). Optional icon (Fluent name). Height ladder (SYSTEM.md 3.1): 34 standalone, small 30 (in a card), pill 26 (inside a
// compact pill, h - 12). Side padding 14, icon 16 (14 when small / pill) + 6 gap.
Rectangle {
    id: b
    property var sys
    readonly property var t: sys.pk
    property string text: ""
    property string icon: ""
    property url image: ""            // an image instead of an icon (e.g. the Claude logo)
    property string kind: "secondary"
    property bool small: false
    property bool pill: false         // inside a compact pill (38): 26 high, concentric at d 6
    property bool enabled: true
    signal clicked()
    implicitHeight: pill ? 26 : small ? 30 : 34
    implicitWidth: row.implicitWidth + 28
    radius: height / 2
    opacity: enabled ? 1 : 0.4
    readonly property color ink: kind === "primary" ? t.onInk : kind === "ghost" && !ma.containsMouse ? t.soft : t.fg
    // no press colour (no grey flash, owner build 5): a press only shrinks it a touch
    color: kind === "primary" ? (ma.containsMouse ? Qt.darker(t.on, 1.05) : t.on)
         : kind === "danger" ? (ma.containsMouse ? Qt.lighter(t.accent, 1.1) : t.accent)
         : kind === "ghost" ? (ma.containsMouse ? t.hover : Qt.rgba(t.hover.r, t.hover.g, t.hover.b, 0))
         : (ma.containsMouse ? t.controlHover : t.control)
    scale: ma.pressed ? 0.97 : 1
    Behavior on scale { NumberAnimation { duration: b.t.dFast } }
    Behavior on color { ColorAnimation { duration: b.t.dFast } }
    Row {
        id: row
        anchors.centerIn: parent; spacing: 6
        PkIcon { sys: b.sys; visible: b.icon !== "" && b.image == ""; name: b.icon; filled: true
                 size: b.small || b.pill ? b.t.iXs : b.t.iSm; color: b.ink; anchors.verticalCenter: parent.verticalCenter }
        Image { visible: b.image != ""; source: b.image; width: b.small || b.pill ? b.t.iXs : b.t.iSm; height: width
                sourceSize: Qt.size(60, 60); smooth: true; mipmap: true; anchors.verticalCenter: parent.verticalCenter }
        PkText { sys: b.sys; visible: b.text !== ""; text: b.text; color: b.ink; anchors.verticalCenter: parent.verticalCenter
                 font.pixelSize: b.t.tLabel; font.weight: Font.DemiBold }
    }
    MouseArea { id: ma; anchors.fill: parent; enabled: b.enabled; hoverEnabled: true
                cursorShape: Qt.PointingHandCursor; onClicked: b.clicked() }
}
