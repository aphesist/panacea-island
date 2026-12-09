import QtQuick

// Panacea kit - a chip (30 high, the card-action height; icon 14): a filter or tag, bare (no capsule at rest, BUILD-SPEC): selected = white bold
// text and a filled icon, no pill; hover = the wash (a pill), white text, a heavier icon.
Item {
    id: ch
    property var sys
    readonly property var t: sys.pk
    property string text: ""
    property string icon: ""
    property bool selected: false
    signal clicked()
    implicitHeight: 30; implicitWidth: chRow.implicitWidth + 12
    PkHoverWash { sys: ch.sys; radius: height / 2; hovered: ma.containsMouse; pressed: ma.pressed }
    Row {
        id: chRow; anchors.centerIn: parent; spacing: 6
        PkIcon { sys: ch.sys; visible: ch.icon !== ""; name: ch.icon; size: 14; filled: ch.selected; active: ma.containsMouse
                 color: ch.selected || ma.containsMouse ? ch.t.fg : ch.t.soft; anchors.verticalCenter: parent.verticalCenter }
        PkText { sys: ch.sys; role: "label"; text: ch.text; anchors.verticalCenter: parent.verticalCenter
                 font.weight: ch.selected ? Font.Bold : Font.Normal
                 color: ch.selected || ma.containsMouse ? ch.t.fg : ch.t.muted }
    }
    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ch.clicked() }
}
