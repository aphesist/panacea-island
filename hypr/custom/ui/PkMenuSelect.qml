import QtQuick

// Panacea kit - a choice as a macOS pop-up button (ui/DESIGN.md "Choices"): the value as plain
// text + an up/down chevron; a click (or Space / Enter / ↑↓ when focused) opens a raised menu
// over the button, the current item lying on the button, a check on it. Keys in the menu:
// ↑↓, Enter, Esc, type-ahead. The menu (PkMenuPanel) is drawn in the window's own scene (no
// separate window), kept inside `bounds` (default: the island, the outermost clipping ancestor)
// and snapped concentric into the island's corner when it opens near one.
// Drop-in for the old PkSegmented: options ["All", "Errors"] or [{ id, text }], value, picked(id).
// actions: extra rows under a divider ([{ id, text }], e.g. "Choose folder…") -> action(id).
// label: an optional muted word before the value ("Sort  Date").
Item {
    id: sel
    property var sys
    readonly property var t: sys.pk
    property var options: []
    property string value: ""
    property var actions: []
    property string label: ""
    property bool bold: true            // the value in DemiBold (a tab title, a setting's value)
    property int fontSize: t.tLabel
    property Item bounds: null
    readonly property bool open: menu.shown
    signal picked(string id)
    signal action(string id)

    function idOf(o) { return typeof o === "string" ? o : String(o.id !== undefined ? o.id : o.text); }
    function textOf(o) { return typeof o === "string" ? o : String(o.text !== undefined ? o.text : o.id); }
    readonly property int curIndex: {
        for (var i = 0; i < options.length; i++) if (idOf(options[i]) === value) return i;
        return -1;
    }
    readonly property string curText: curIndex >= 0 ? textOf(options[curIndex]) : value

    implicitHeight: 30
    implicitWidth: (label !== "" ? lblText.implicitWidth + 4 : 0) + valText.implicitWidth + 4 + chev.width + 16
    activeFocusOnTab: true

    function popup() {
        if (menu.shown) return;
        menu.openAt(sel, btnRow.x + valText.x, sel.height / 2, Math.max(0, sel.curIndex));
    }
    function dismiss() { menu.dismiss(true); }
    function choose(i) {
        var n = sel.options.length;
        if (i < n) { var id = sel.idOf(sel.options[i]); if (id !== sel.value) sel.picked(id); }
        else if (i - n - 1 >= 0 && i - n - 1 < sel.actions.length) sel.action(sel.idOf(sel.actions[i - n - 1]));
    }
    Keys.onPressed: e => {
        if (e.key === Qt.Key_Space || e.key === Qt.Key_Return || e.key === Qt.Key_Enter
            || e.key === Qt.Key_Up || e.key === Qt.Key_Down) { sel.popup(); e.accepted = true; }
    }
    onVisibleChanged: if (!visible) dismiss()
    Component.onDestruction: menu.shown = false

    // ---- the button: value + chevrons; hover / focus = the wash (a pill), white ink and heavier
    // chevrons (BUILD-SPEC "HOVER vs SELECTED"); open = white ink, no wash; a press adds nothing
    PkHoverWash { sys: sel.sys; radius: height / 2; hovered: (btnMa.containsMouse || sel.activeFocus) && !menu.shown }
    Row {
        id: btnRow
        x: 8; anchors.verticalCenter: parent.verticalCenter
        spacing: 4
        Text {
            id: lblText
            visible: sel.label !== ""
            anchors.verticalCenter: parent.verticalCenter
            text: sel.label + " "; color: sel.t.muted
            font { family: sel.t.font; pixelSize: sel.fontSize }
        }
        Text {
            id: valText
            anchors.verticalCenter: parent.verticalCenter
            text: sel.curText; color: sel.t.fg
            elide: Text.ElideRight
            width: Math.min(implicitWidth, Math.max(20, sel.width - 16 - 4 - chev.width - (sel.label !== "" ? lblText.implicitWidth + 4 : 0)))
            font { family: sel.t.font; pixelSize: sel.fontSize; weight: sel.bold ? Font.DemiBold : Font.Normal }
        }
        PkIcon { id: chev; sys: sel.sys; anchors.verticalCenter: parent.verticalCenter
                 name: "caret-up-down"; size: 12; active: btnMa.containsMouse || menu.shown || sel.activeFocus
                 color: btnMa.containsMouse || menu.shown || sel.activeFocus ? sel.t.fg : sel.t.muted }
    }
    MouseArea {
        id: btnMa
        anchors.fill: parent
        hoverEnabled: true; cursorShape: Qt.PointingHandCursor
        onClicked: menu.shown ? sel.dismiss() : sel.popup()
    }

    // ---- the menu: the shared pop-up surface (PkMenuPanel: raised, G2, rows on its 12 padding, the
    // thick check + bold on the current item, the hover pill only under the pointer; placed over the
    // button with the current row on it, inside the island, snapped into its corner when near one)
    PkMenuPanel {
        id: menu
        parent: sel.Window.window ? sel.Window.window.contentItem : sel
        sys: sel.sys; host: sel; bounds: sel.bounds
        lead: 22; rowH: 30
        minWidth: sel.width + 2 * 22
        items: {
            var a = [];
            for (var i = 0; i < sel.options.length; i++) a.push({ id: sel.idOf(sel.options[i]), text: sel.textOf(sel.options[i]), checked: i === sel.curIndex });
            if (sel.actions.length > 0) {
                a.push({ separator: true });
                for (var j = 0; j < sel.actions.length; j++) a.push({ id: sel.idOf(sel.actions[j]), text: sel.textOf(sel.actions[j]) });
            }
            return a;
        }
        onChosen: (i, id) => sel.choose(i)
    }
}
