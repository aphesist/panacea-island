import QtQuick

// Panacea kit - a text field: a pill like PkSearch without the glass. `password` hides the text.
// Side rule: it spans to the 12 inset; its text starts on the content edge (12 in = 24 from the island).
Rectangle {
    id: fd
    property var sys
    readonly property var t: sys.pk
    property alias text: input.text
    property alias input: input
    property string placeholder: ""
    property bool password: false
    property bool tinted: false   // Settings: focus ring + selection take the system accent
    signal accepted()
    implicitHeight: 38; implicitWidth: 240
    radius: height / 2
    color: t.bg   // the composer's look everywhere (owner 2026-12-07): black + a hairline, lighter with focus
    border.width: input.activeFocus && tinted && t.levelIndex >= 1 ? 2 : 1
    border.color: input.activeFocus ? (tinted ? t.accentSubtle : t.veil(0.22)) : t.stroke
    Behavior on color { ColorAnimation { duration: fd.t.dFast } }
    function focusIn() { input.forceActiveFocus(); }
    TextInput {
        id: input
        x: fd.t.side; width: parent.width - 2 * fd.t.side; anchors.verticalCenter: parent.verticalCenter
        color: fd.t.fg; selectionColor: fd.tinted ? fd.t.selectionAccent : fd.t.selection; selectedTextColor: fd.t.fg
        selectByMouse: true; clip: true
        echoMode: fd.password ? TextInput.Password : TextInput.Normal
        passwordCharacter: "•"
        font { family: fd.t.font; pixelSize: fd.t.tBody }
        onAccepted: fd.accepted()
        PkText { sys: fd.sys; visible: !input.text && !input.preeditText; text: fd.placeholder; color: fd.t.faint
                 anchors.verticalCenter: parent.verticalCenter }
    }
}
