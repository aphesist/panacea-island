import QtQuick

// Panacea kit - a search pill: magnifier, the field, a clear button once there's text.
// Side rule: spans to the 12 inset; magnifier in the icon column (24), text on the text column (56).
Rectangle {
    id: se
    property var sys
    readonly property var t: sys.pk
    property alias text: input.text
    property alias input: input
    property string placeholder: "Search"
    property bool tinted: false   // Settings: focus ring + selection take the system accent
    signal accepted()
    implicitHeight: 34; implicitWidth: 240
    radius: height / 2
    color: t.bg   // the composer's look everywhere (owner 2026-12-07): black + a hairline, lighter with focus
    border.width: input.activeFocus && tinted && t.levelIndex >= 1 ? 2 : 1
    border.color: input.activeFocus ? (tinted ? t.accentSubtle : t.veil(0.22)) : t.stroke
    Behavior on color { ColorAnimation { duration: se.t.dFast } }
    PkIcon { id: sIcon; sys: se.sys; x: se.t.side; anchors.verticalCenter: parent.verticalCenter; name: "magnifying-glass"; size: 16
             color: input.activeFocus ? se.t.fg : se.t.muted }
    TextInput {
        id: input
        x: se.t.side + se.t.rowText; width: parent.width - x - 34; anchors.verticalCenter: parent.verticalCenter
        color: se.t.fg; selectionColor: se.tinted ? se.t.selectionAccent : se.t.selection; selectedTextColor: se.t.fg
        selectByMouse: true; clip: true
        font { family: se.t.font; pixelSize: se.t.tLabel + 1 }
        onAccepted: se.accepted()
        PkText { sys: se.sys; visible: !input.text && !input.preeditText; text: se.placeholder; color: se.t.faint
                 font.pixelSize: se.t.tLabel + 1; anchors.verticalCenter: parent.verticalCenter }
    }
    PkIconButton { sys: se.sys; visible: input.text !== ""; icon: "x"; size: 13
                   anchors.right: parent.right; anchors.rightMargin: 3; anchors.verticalCenter: parent.verticalCenter
                   onClicked: { input.text = ""; input.forceActiveFocus(); } }
}
