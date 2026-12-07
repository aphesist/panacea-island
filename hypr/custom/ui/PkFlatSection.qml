import QtQuick

// Panacea kit - a flat group: a caption, then rows straight on black (no card). For pages that
// are content on black (Files, Task manager, lists); PkSection is the carded version for
// settings-like groups. Rows (PkRow) keep their own r8 hover. note: a quiet line under it.
Column {
    id: fs
    property var sys
    readonly property var t: sys.pk
    property string title: ""
    property string note: ""
    default property alias content: inner.data
    spacing: 4
    PkText { sys: fs.sys; role: "caption"; visible: fs.title !== ""; x: fs.t.side; text: fs.title }
    Column { id: inner; width: fs.width }
    PkText { sys: fs.sys; role: "sub"; visible: fs.note !== ""; x: fs.t.side; width: fs.width - 2 * fs.t.side; text: fs.note; wrapMode: Text.Wrap }
}
