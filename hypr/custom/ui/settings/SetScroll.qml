import QtQuick
import QtQuick.Controls

// panacea-config settings kit: written by portal-patch.py over Panacea's own file (the original
// is kept as <name>.pristine). Same API as the original, drawn with the Pk kit (ui/DESIGN.md).
// Overlay scrollbar (macOS): a 3 px thread, short, shown only while scrolling / hovered / dragged and
// gone when idle. It is a child of the Flickable, so it lives inside the PkScrollFade layer and is blurred
// and dissolved by the same top / bottom ramps as the content (it sits clear of the very ends).
ScrollBar {
    id: sb
    property var sys
    readonly property var t: sys.pk
    policy: ScrollBar.AsNeeded
    minimumSize: 0.06
    padding: 0
    topPadding: 10; bottomPadding: 10
    implicitWidth: 3
    width: hovered || pressed ? 5 : 3
    Behavior on width { NumberAnimation { duration: sb.t.dFast; easing.type: Easing.OutCubic } }
    contentItem: Rectangle {
        implicitWidth: 3
        radius: width / 2
        color: sb.pressed ? sb.t.soft : sb.hovered ? sb.t.faint : Qt.rgba(1, 1, 1, 0.22)
        opacity: sb.size < 1 && (sb.active || sb.hovered || sb.pressed) ? 1 : 0
        Behavior on color { ColorAnimation { duration: sb.t.dFast } }
        Behavior on opacity { NumberAnimation { duration: sb.active ? sb.t.dFast : 420 } }
    }
    background: Item {}
}
