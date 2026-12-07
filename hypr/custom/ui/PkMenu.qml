import QtQuick

// Panacea kit - a context (right-click) menu: the shared pop-up surface (PkMenuPanel: raised, G2,
// rows on the 12 padding, hover pill only under the pointer, current = thick check + bold) opened
// at a point, kept inside the island and snapped concentric into its corner when it opens near
// one (BUILD-SPEC "POP-UP MENUS").
// Use: PkMenu { id: ctx; sys: ...; items: [{ id: "open", text: "Open", icon: "open" },
//                                          { separator: true }, { id: "trash", text: "Move to Trash", danger: true }]
//               onTriggered: id => ... }
//      ... onClicked: mouse => ctx.popup(this, mouse.x, mouse.y)
// items: { id, text, icon, checked, danger, enabled, hint } or { separator: true }.
Item {
    id: pm
    property var sys
    property var items: []
    property Item bounds: null
    property int lead: 0                 // a check column (for menus with a current item)
    property int rowH: 32
    property real minWidth: 180
    readonly property bool open: panel.shown
    signal triggered(string id)
    signal closed()                      // went away without a choice
    width: 0; height: 0

    function popup(item, x, y) { panel.openAt(item || pm.parent, x, y, -1); }
    function dismiss() { panel.dismiss(true); }

    onVisibleChanged: if (!visible) dismiss()
    Component.onDestruction: panel.shown = false

    PkMenuPanel {
        id: panel
        parent: pm.Window.window ? pm.Window.window.contentItem : pm
        sys: pm.sys; host: pm; bounds: pm.bounds
        items: pm.items; lead: pm.lead; rowH: pm.rowH; minWidth: pm.minWidth
        typeAhead: true
        onChosen: (i, id) => pm.triggered(id)
        onClosed: pm.closed()
    }
}
