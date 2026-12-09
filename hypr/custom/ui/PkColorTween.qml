import QtQuick
import "PkOklab.js" as Ok

// Panacea kit - a colour that eases to its new value through OKLab: set `to`, read `shown`.
Item {
    id: ct
    property color to: "#6C63FF"
    property int duration: 280
    property bool live: true      // false until the saved value has loaded: `to` then snaps instead of easing from the default
    property color shown: to
    property color from: to
    property real k: 1
    onToChanged: { if (duration <= 0 || !live) { shown = to; return; } from = shown; k = 0; go.restart(); }
    onKChanged: { var r = Ok.blend(from, to, k); shown = Qt.rgba(r[0], r[1], r[2], 1); }
    NumberAnimation { id: go; target: ct; property: "k"; from: 0; to: 1; duration: ct.duration; easing.type: Easing.OutCubic }
}
