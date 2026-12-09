import QtQuick

// Panacea kit - a row in a card: title (and a sub line) on the left; on the right a quiet
// value, a caret when it opens something, or any control (children). An optional leading
// icon for lists of things (devices, files), not for settings. hot (selected): bold title and a
// filled white icon, never a wash behind the row; hover: the wash, a heavier outline icon and a
// white title (BUILD-SPEC "HOVER vs SELECTED").
// Side rule (SYSTEM.md 1.3): flush in a page it spans to the 10 inset (the wash's edge,
// corner rSurface) with the icon on the lead axis (centre 28) and the text column at 56 from the island side; in a
// PkSection card (6 px in, corner concentric(22, 6) = 16) the same columns, so rows line up across a page.
// G2 corners (PkSquircle).
PkSquircle {
    id: rw
    property var sys
    readonly property var t: sys.pk
    property string icon: ""
    property url image: ""            // an app icon instead of a Phosphor icon
    property bool iconFilled: false
    property string title: ""
    property string sub: ""
    property string value: ""
    property bool caret: false
    property bool interactive: caret
    property bool hot: false
    property bool danger: false
    property bool dim: false
    default property alias trailing: trail.data
    signal clicked()
    // how far this row's parent already sits inside the surface it belongs to (PkSection's card: 6)
    // (looked up a few levels: a Repeater's or ListView's rows sit in its content item)
    readonly property real shift: {
        for (var p = parent, i = 0; p && i < 4; p = p.parent, i++) if (p.pkShift !== undefined) return p.pkShift;
        return 0;
    }
    readonly property real leadX: t.side - shift              // icon column (and the right margin)
    readonly property real textX: leadX + t.rowText           // text column
    width: parent ? parent.width : 300
    implicitHeight: sub !== "" ? t.rowH2 : t.rowH
    radius: shift > 0 ? t.concentric(t.rSurface, shift) : t.rSurface
    ready: interactive
    color: interactive && ma.containsMouse ? t.hover : Qt.rgba(t.hover.r, t.hover.g, t.hover.b, 0)   // no press colour; fades from the same rgb
    Behavior on color { ColorAnimation { duration: rw.t.dFast } }
    readonly property bool lit: hot || (interactive && ma.containsMouse)
    MouseArea { id: ma; anchors.fill: parent; enabled: rw.interactive; hoverEnabled: rw.interactive
                cursorShape: rw.interactive ? Qt.PointingHandCursor : Qt.ArrowCursor; onClicked: rw.clicked() }
    Image { visible: rw.image != ""; x: rw.leadX - 2; anchors.verticalCenter: parent.verticalCenter; width: 24; height: 24
            source: rw.image; sourceSize: Qt.size(48, 48); smooth: true; asynchronous: true }
    PkIcon { id: lead; sys: rw.sys; visible: rw.icon !== "" && rw.image == ""; x: rw.leadX; anchors.verticalCenter: parent.verticalCenter
             name: rw.icon; filled: rw.iconFilled || rw.hot; active: rw.interactive && ma.containsMouse; size: rw.t.iMd
             color: rw.iconFilled || rw.lit ? rw.t.fg : rw.t.soft }
    Column {
        x: rw.icon !== "" || rw.image != "" ? rw.textX : rw.leadX; width: parent.width - x - right.width - rw.leadX - 10
        anchors.verticalCenter: parent.verticalCenter; spacing: 2
        PkText { sys: rw.sys; width: parent.width; text: rw.title; font.weight: rw.hot ? Font.Bold : Font.Normal
                 color: rw.danger ? rw.t.accentText : rw.dim && !rw.lit ? rw.t.muted : rw.t.fg }
        PkText { sys: rw.sys; role: "sub"; visible: rw.sub !== ""; width: parent.width; text: rw.sub }
    }
    Row {
        id: right
        anchors.right: parent.right; anchors.rightMargin: rw.leadX; anchors.verticalCenter: parent.verticalCenter
        spacing: 10
        PkText { sys: rw.sys; role: "sub"; visible: rw.value !== ""; text: rw.value; anchors.verticalCenter: parent.verticalCenter }
        Row { id: trail; spacing: 10; anchors.verticalCenter: parent.verticalCenter }
        PkIcon { sys: rw.sys; visible: rw.caret; name: "caret-right"; size: 14; anchors.verticalCenter: parent.verticalCenter
                 color: ma.containsMouse ? rw.t.fg : rw.t.muted }
    }
}
