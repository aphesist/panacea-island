import QtQuick

// Panacea kit - a group: a caption, then one card holding rows (PkRow) or anything else,
// inset 6 so the rows' corners run parallel to the card's (rows: rNested(rSurface) = rControl).
// note: a quiet line under it. G2 corners (PkSquircle). Side rule: the card reaches the 10 inset,
// caption and note sit on the content edge (20 from the island side); rows inside keep the page's
// icon / text columns (the inner column tells them it is 6 in: pkShift).
Column {
    id: sc
    property var sys
    readonly property var t: sys.pk
    property string title: ""
    property string note: ""
    default property alias content: inner.data
    spacing: 8
    PkText { sys: sc.sys; role: "caption"; visible: sc.title !== ""; x: sc.t.side; text: sc.title }
    PkSquircle {
        // no visible rows = no card (an empty card drew a 12 px grey bar: the vault's "Nothing new
        // in the browsers", build 10)
        visible: inner.implicitHeight > 0
        width: sc.width; height: inner.implicitHeight + 2 * sc.t.rowInset
        radius: sc.t.rSurface; color: sc.t.surface
        Column { id: inner; x: sc.t.rowInset; y: sc.t.rowInset; width: parent.width - 2 * sc.t.rowInset; property real pkShift: sc.t.rowInset }
    }
    PkText { sys: sc.sys; role: "sub"; visible: sc.note !== ""; x: sc.t.side; width: sc.width - 2 * sc.t.side; text: sc.note; wrapMode: Text.Wrap }
}
