import QtQuick

// written by portal-patch.py (panacea-island): an error in the island chat. The lab's STATIC logo, a title, one plain
// sentence, a fix and an alternative. Same card as the approved errors.png (Claude's critter is for approval cards only).
PkSquircle {
    id: ec
    property var sys
    readonly property var t: sys.pk
    property string lab: "claude"
    property string title: ""
    property string body: ""
    property string fix: ""
    property string fixIcon: ""
    property string alt: ""
    signal fixClicked()
    signal altClicked()
    color: "#000"; outlined: true; strokeColor: t.stroke; radius: t.rSurface
    implicitHeight: bodyT.implicitHeight + 100
    AiLogo { labId: ec.lab; size: 30; x: 16; y: 16 }
    Row { x: 64; y: 16; spacing: 8
        Rectangle { width: 7; height: 7; radius: 3.5; color: ec.t.accent; anchors.verticalCenter: parent.verticalCenter }
        Text { text: ec.title; color: ec.t.fg; font { family: ec.t.font; pixelSize: 15; weight: Font.DemiBold } } }
    Text { id: bodyT; x: 64; y: 40; width: parent.width - 80; text: ec.body; color: ec.t.muted; wrapMode: Text.WordWrap
           font { family: ec.t.font; pixelSize: 12 } }
    Row { x: 64; y: parent.height - 14 - 34; spacing: 4
        PkButton { sys: ec.sys; text: ec.fix; icon: ec.fixIcon; kind: "primary"; onClicked: ec.fixClicked() }
        PkTextButton { sys: ec.sys; anchors.verticalCenter: parent.verticalCenter; visible: ec.alt !== ""; text: ec.alt; onClicked: ec.altClicked() } }
}
