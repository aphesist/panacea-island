import QtQuick

// Panacea kit - a page header: back caret (sub-pages), a big title with an optional line
// under it, and whatever goes on the right (a switch, icon buttons, a Save button).
// Side rule: the back caret or `icon` on the lead axis (centre 28 from the island side), the title on
// the text column (56) after one, else on 20; the trailing control ends at w - 20, all on the
// title line. The subtitle sits under the title.
Item {
    id: hd
    property var sys
    readonly property var t: sys.pk
    property string title: ""
    property string sub: ""
    property bool back: false
    property string icon: ""          // a leading icon in the icon column (Bluetooth, Wi-Fi...)
    property bool iconFilled: true
    property bool dirty: false        // a white dot after the title (unsaved)
    default property alias actions: act.data
    signal backClicked()
    implicitWidth: 400; implicitHeight: sub !== "" ? 40 : 32
    readonly property real titleMid: tcol.y + ttl.height / 2      // the title line: icon, caret and actions centre on it
    PkIconButton { id: bk; sys: hd.sys; visible: hd.back; icon: "caret-left"; size: hd.t.iMd; x: hd.t.side - 7
                   y: hd.titleMid - height / 2; onClicked: hd.backClicked() }
    PkIcon { sys: hd.sys; visible: hd.icon !== "" && !hd.back; name: hd.icon; filled: hd.iconFilled; size: hd.t.iMd; color: hd.t.fg
             x: hd.t.side; y: hd.titleMid - height / 2 }
    Column {
        id: tcol
        x: hd.back || hd.icon !== "" ? hd.t.side + hd.t.rowText : hd.t.side; width: parent.width - x - act.width - hd.t.side - 10
        anchors.verticalCenter: parent.verticalCenter; spacing: 2
        Row {
            spacing: 8; width: parent.width
            PkText { id: ttl; sys: hd.sys; role: "title"; text: hd.title; width: Math.min(implicitWidth, parent.width - 16)
                     font.pixelSize: hd.sub !== "" ? 16 : hd.t.tTitle }
            Rectangle { visible: hd.dirty; width: 7; height: 7; radius: 3.5; color: hd.t.fg; anchors.verticalCenter: parent.verticalCenter }
        }
        PkText { sys: hd.sys; role: "sub"; visible: hd.sub !== ""; width: parent.width; text: hd.sub }
    }
    // the trailing control ends on w - 20; an icon button pads its glyph by 7 (its hover wash), so
    // its glyph, not its wash, lands there; a white main-action pill sits concentric in the corner (SYSTEM.md 3.1)
    readonly property real trailPad: {
        for (var i = act.children.length - 1; i >= 0; i--) { var c = act.children[i];
            if (!c.visible) continue;
            if (c.dot !== undefined && c.selected !== undefined) return 7;
            if (c.kind === "primary") return t.side;
            return 0; }
        return 0;
    }
    Row { id: act; anchors.right: parent.right; anchors.rightMargin: hd.t.side - hd.trailPad; spacing: 10
          y: hd.sub !== "" ? hd.titleMid - height / 2 : (hd.height - height) / 2 }
}
