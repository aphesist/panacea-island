import QtQuick

// Panacea kit - one row of a pop-up menu (PkMenuPanel: PkMenuSelect, PkMenu). The row sits 6 px
// inside the menu with r16 (concentric(22, 6)), its content 4 px further in: 10 from the panel edge. `hot` (the pointer, or the keys) = the hover pill (`hoverPill`: `hover` doesn't read on
// the raised grey) and white text; the current item (`checked`) = the thick check and bold text,
// no pill (BUILD-SPEC "HOVER vs SELECTED", "POP-UP MENUS"); a press adds nothing; the rest soft.
// lead: the check column (PkMenuSelect: 22; 0 = none). icon: an optional Fluent icon in front of
// the text (interactive: outline at rest, heavier on hover). danger: red text and icon.
// hint: a faint trailing text (a shortcut). enabled: false = faint, no hover.
Item {
    id: mr
    property var sys
    readonly property var t: sys.pk
    property string text: ""
    property string icon: ""
    property string hint: ""
    property bool checked: false
    property bool hot: false
    property bool danger: false
    property bool iconCol: icon !== ""                 // keep the icon column (other rows have icons)
    property int lead: 22
    readonly property int edge: 4                     // content lands on 10 from the panel edge: the panel's 6 pad + 4 (SYSTEM.md 3.6)
    readonly property int textX: edge + lead + (iconCol ? 16 + 10 : 0)
    signal clicked()
    signal hovered()
    PkHoverWash { sys: mr.sys; radius: mr.t.concentric(mr.t.rSurface, mr.t.rowInset); tone: mr.t.hoverPill; hovered: mr.hot && mr.enabled }
    PkIcon { sys: mr.sys; visible: mr.checked && mr.lead > 0; x: mr.edge - 1; anchors.verticalCenter: parent.verticalCenter
             name: "check"; size: 16; active: true; color: mr.t.fg }
    PkIcon {
        sys: mr.sys; visible: mr.icon !== ""; x: mr.edge + mr.lead; anchors.verticalCenter: parent.verticalCenter
        name: mr.icon; size: 16; active: mr.hot && mr.enabled
        color: !mr.enabled ? mr.t.faint : mr.danger ? mr.t.accentText : mr.hot || mr.checked ? mr.t.fg : mr.t.soft
    }
    Text {
        x: mr.textX; width: parent.width - mr.textX - mr.edge - (hintText.visible ? hintText.implicitWidth + 12 : 0)
        anchors.verticalCenter: parent.verticalCenter
        text: mr.text; elide: Text.ElideRight
        color: !mr.enabled ? mr.t.faint : mr.danger ? mr.t.accentText : mr.checked || mr.hot ? mr.t.fg : mr.t.soft
        font { family: mr.t.font; pixelSize: mr.t.tLabel; weight: mr.checked ? Font.Bold : Font.Normal }
        Behavior on color { ColorAnimation { duration: mr.t.dFast } }
    }
    Text {
        id: hintText
        visible: mr.hint !== ""
        anchors.right: parent.right; anchors.rightMargin: mr.edge; anchors.verticalCenter: parent.verticalCenter
        text: mr.hint; color: mr.t.faint
        font { family: mr.t.font; pixelSize: mr.t.tCaption }
    }
    MouseArea {
        id: rowMa
        anchors.fill: parent
        enabled: mr.enabled
        hoverEnabled: true; cursorShape: Qt.PointingHandCursor
        onContainsMouseChanged: if (containsMouse) mr.hovered()
        onClicked: mr.clicked()
    }
}
