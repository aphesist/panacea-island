import QtQuick

// Panacea kit - a text button: a label (and optional icon), no fill at rest: under the pointer the
// hover wash (a pill), white ink and a heavier icon (BUILD-SPEC "HOVER vs SELECTED"); pressed it dims. The secondary action next to the one white primary (PkButton), or an
// action inside a surface where a pill would be a pill-in-a-pill. The icon follows the X rule:
// outline at rest, filled / thickened on hover.
Item {
    id: tb
    property var sys
    readonly property var t: sys.pk
    property string text: ""
    property string icon: ""
    property bool danger: false        // red ink: only to confirm something destructive
    property color washTone: t.hover   // the hover wash; on a raised surface (a menu, a floating bar) use t.hoverPill
    signal clicked()
    implicitHeight: 30
    implicitWidth: tbRow.implicitWidth + 16
    opacity: enabled ? 1 : 0.4
    readonly property color ink: danger ? t.accentText : ma.containsMouse ? t.fg : t.soft
    PkHoverWash { sys: tb.sys; radius: height / 2; tone: tb.washTone; hovered: ma.containsMouse && tb.enabled }
    Row {
        id: tbRow
        anchors.centerIn: parent; spacing: 6
        PkIcon { sys: tb.sys; visible: tb.icon !== ""; name: tb.icon; size: 16; active: ma.containsMouse
                 color: tb.ink; anchors.verticalCenter: parent.verticalCenter }
        Text { visible: tb.text !== ""; text: tb.text; color: tb.ink; anchors.verticalCenter: parent.verticalCenter
               font { family: tb.t.font; pixelSize: tb.t.tLabel; weight: Font.DemiBold }
               Behavior on color { ColorAnimation { duration: tb.t.dFast } } }
    }
    MouseArea { id: ma; anchors.fill: parent; enabled: tb.enabled; hoverEnabled: true
                cursorShape: Qt.PointingHandCursor; onClicked: tb.clicked() }
}
