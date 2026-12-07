import QtQuick

// build 7 (screens-patch): one microphone in the recording page's pick-list: the chosen one bold
// with the thick check, the wash on hover.
Item {
    id: mr
    property var sys
    readonly property var t: sys.pk
    property string device: ""
    property string label: ""
    readonly property bool chosen: sys.cfg.recMicDevice === device
    height: 32
    PkHoverWash { sys: mr.sys; anchors.fill: parent; radius: mr.t.rControl; tone: mr.t.hoverPill; hovered: mma.containsMouse }   // build 8: the hover pill reads on black
    PkIcon { sys: mr.sys; visible: mr.chosen; name: "check"; size: 16; color: mr.t.fg
             x: mr.t.side + 2; anchors.verticalCenter: parent.verticalCenter }
    Text {
        x: mr.t.side + 28; width: parent.width - x - mr.t.side; anchors.verticalCenter: parent.verticalCenter
        text: mr.label; elide: Text.ElideRight
        color: mr.chosen || mma.containsMouse ? mr.t.fg : mr.t.soft
        font { family: mr.t.font; pixelSize: mr.t.tLabel; weight: mr.chosen ? Font.Bold : Font.Normal }
    }
    MouseArea { id: mma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                onClicked: { mr.sys.cfg.recMicDevice = mr.device; mr.sys.saveCfgNow(); } }
}
