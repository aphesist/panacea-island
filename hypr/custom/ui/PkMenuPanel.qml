// panacea-local motion v1
import QtQuick

// Panacea kit - the pop-up menu surface every menu shares (PkMenuSelect, PkMenu; DESIGN.md
// "Choices", BUILD-SPEC "POP-UP MENUS"): `raised`, G2 (PkSquircle), rows (PkMenuRow) 6 in with r16
// and their content on 10 from the panel edge (6 pad + 4 row edge); the current item = thick check + bold, the hover pill
// only under the pointer (or the keys), a press adds nothing. Drawn in the window's own scene:
// the consumer sets `parent` to the window's contentItem and `host` to itself.
//
// Placement (place / openAt), once for every menu: inside the island (`bounds`, default the
// outermost clipping ancestor of `host`: the island), 12 (inset) from its edges. A menu that
// would open near one of the island's corners snaps into it: 12 from both edges, its radius the
// island's corner radius - 12 (14) on the parallel curve (outerInset), so it is concentric with
// the island's corner. Elsewhere r = rSurface (island r - inset).
//
// items: [{ id, text, icon, checked, danger, enabled, hint, separator }]; chosen(index, id);
// closed() when it goes away without a choice (Esc, a press outside).
PkSquircle {
    id: menu
    property var sys
    readonly property var t: sys.pk
    property Item host: null
    property Item bounds: null
    property var items: []
    property int lead: 0                 // the check column (PkMenuSelect: 22)
    property int rowH: 30
    property real minWidth: 0
    property bool shown: false
    property int hot: -1                 // -1: nothing hot until the pointer or a key says so
    property bool cornered: false        // snapped into an island corner
    property real cornerR: t.rIsland
    property bool typeAhead: true
    readonly property int pad: t.rowInset
    readonly property int sepH: 9
    readonly property int textX: 4 + lead + (anyIcon ? 26 : 0)   // a row's text, from the row's x
    readonly property bool anyIcon: { for (var i = 0; i < items.length; i++) if (items[i] && items[i].icon) return true; return false; }
    readonly property int nAll: items.length
    signal chosen(int index, string id)
    signal closed()
    signal backed()                 // Esc while escapeBack: the menu stays, the caller steps back
    property bool escapeBack: false // a row with stay keeps the menu open (a lab opening its models)

    function idOf(o) { return typeof o === "string" ? o : String(o.id !== undefined ? o.id : o.text); }
    function textOf(o) { return typeof o === "string" ? o : String(o.text !== undefined ? o.text : o.id); }
    function isSep(i) { var o = items[i]; return !!(o && typeof o === "object" && o.separator); }
    function usable(i) { var o = items[i]; return !!o && !isSep(i) && !(typeof o === "object" && o.enabled === false); }
    function rowTop(i) { var y = 0; for (var k = 0; k < i && k < items.length; k++) y += isSep(k) ? sepH : rowH; return y; }

    radius: cornered ? t.concentric(cornerR, t.inset) : t.rSurface
    outerInset: cornered && Math.abs(cornerR - t.rIsland) < 0.5 ? t.inset : 0
    smoothing: t.smooth
    color: t.raised
    z: 9999
    width: Math.max(minWidth, measure.implicitWidth + textX + (anyHint ? 60 : 0) + 18 + 2 * pad)
    height: menuCol.implicitHeight + 2 * pad
    readonly property bool anyHint: { for (var i = 0; i < items.length; i++) if (items[i] && items[i].hint) return true; return false; }
    visible: opacity > 0.01
    opacity: shown ? 1 : 0
    scale: shown ? 1 : 0.97
    Behavior on opacity { NumberAnimation { duration: menu.shown ? 120 : 90; easing.type: Easing.BezierSpline; easing.bezierCurve: PkMotion.soft } }
    Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.BezierSpline; easing.bezierCurve: PkMotion.curve } }

    function islandOf() {
        var b = null;
        for (var p = host ? host.parent : null; p; p = p.parent) if (p.clip && p !== menu.parent) b = p;
        return b;
    }
    // mx, my: where the menu would like its top-left (in menu.parent's coordinates)
    function place(mx, my) {
        var root = menu.parent; if (!root) return;
        var b = menu.bounds || islandOf() || root;
        var tl = b.mapToItem(root, 0, 0);
        var ins = t.inset;
        var L = Math.max(0, tl.x) + ins, T = Math.max(0, tl.y) + ins;
        var R = Math.min(root.width, tl.x + b.width) - ins, B = Math.min(root.height, tl.y + b.height) - ins;
        var x = Math.max(L, Math.min(mx, R - menu.width));
        var y = Math.max(T, Math.min(my, B - menu.height));
        // near a corner (both edges within one inset + a bit): snap into it, concentric
        var near = 18;
        var dl = x - L, dr = R - (x + menu.width), dt = y - T, db = B - (y + menu.height);
        var nx = Math.min(dl, dr) < near, ny = Math.min(dt, db) < near;
        menu.cornered = nx && ny;
        if (menu.cornered) {
            var left = dl <= dr, top = dt <= db;
            x = left ? L : R - menu.width;
            y = top ? T : B - menu.height;
            var cr = top ? (left ? b.topLeftRadius : b.topRightRadius) : (left ? b.bottomLeftRadius : b.bottomRightRadius);
            if (cr === undefined || cr < 0 || isNaN(cr)) cr = b.radius !== undefined && b.radius > 0 ? b.radius : t.rIsland;
            menu.cornerR = cr > 0 ? cr : t.rIsland;
            menu.transformOrigin = top ? (left ? Item.TopLeft : Item.TopRight) : (left ? Item.BottomLeft : Item.BottomRight);
        } else {
            menu.transformOrigin = Item.Top;
        }
        menu.x = Math.round(x); menu.y = Math.round(y);
    }
    // open at a point of `item`: alignIndex < 0 = the menu's top-left there (a context menu);
    // else row alignIndex lies on the point (x = its text's left, y = its centre line: a pop-up button)
    property var lastAt: null
    property Item prevFocus: null        // focus goes back there when the menu closes
    onShownChanged: if (!shown && activeFocus && prevFocus) prevFocus.forceActiveFocus()
    function openAt(item, px, py, alignIndex) {
        var root = menu.parent; if (!root) return;
        var p = item.mapToItem(root, px, py);
        menu.lastAt = { x: p.x, y: p.y, i: alignIndex };
        menu.prevFocus = menu.Window.activeFocusItem;
        menu.hot = -1;
        menu.typed = "";
        menu.reposition();
        menu.shown = true;
        menu.forceActiveFocus();
    }
    function reposition() {
        var a = menu.lastAt; if (!a) return;
        if (a.i >= 0) menu.place(a.x - pad - textX, a.y - pad - rowTop(a.i) - rowH / 2);
        else menu.place(a.x, a.y);
    }
    function dismiss(quiet) {
        if (!menu.shown) return;
        menu.shown = false;
        if (!quiet) menu.closed();
    }
    function choose(i) {
        if (!usable(i)) return;
        var o = items[i], id = idOf(o);
        if (!(o && o.stay)) menu.shown = false;   // stay: the row opens another list, the menu stays up
        menu.chosen(i, id);
    }
    function step(d) {
        if (nAll === 0) return;
        var i = hot;
        if (i < 0) { i = -1; for (var c = 0; c < nAll; c++) if (items[c] && items[c].checked) i = c; if (i >= 0) { hot = i; return; } i = d > 0 ? -1 : nAll; }
        for (var n = 0; n < nAll; n++) { i = (i + d + nAll) % nAll; if (usable(i)) { hot = i; return; } }
    }
    onWidthChanged: if (shown) reposition()
    onHeightChanged: if (shown) reposition()

    property string typed: ""
    Timer { id: typeReset; interval: 800; onTriggered: menu.typed = "" }
    Keys.onPressed: e => {
        if (e.key === Qt.Key_Escape) { if (menu.escapeBack) menu.backed(); else menu.dismiss(); e.accepted = true; }
        else if (e.key === Qt.Key_Down) { menu.step(1); e.accepted = true; }
        else if (e.key === Qt.Key_Up) { menu.step(-1); e.accepted = true; }
        else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space) {
            if (menu.hot >= 0) menu.choose(menu.hot); else menu.dismiss();
            e.accepted = true;
        }
        else if (menu.typeAhead && e.text && e.text.length === 1 && e.text > " ") {
            menu.typed += e.text.toLowerCase(); typeReset.restart();
            for (var k = 0; k < menu.nAll; k++)
                if (menu.usable(k) && menu.textOf(menu.items[k]).toLowerCase().indexOf(menu.typed) === 0) { menu.hot = k; break; }
            e.accepted = true;
        }
    }

    // a press anywhere else in the window only closes it (macOS)
    MouseArea {
        parent: menu.parent
        anchors.fill: parent
        z: 9998
        visible: menu.shown
        acceptedButtons: Qt.AllButtons
        onPressed: e => { e.accepted = true; menu.dismiss(); }
        onWheel: e => { e.accepted = true; }
    }
    MouseArea {
        anchors.fill: parent; acceptedButtons: Qt.AllButtons
        hoverEnabled: true
        onExited: menu.hot = -1
        onWheel: e => { e.accepted = true; }
    }
    Column {   // the widest row's text (the menu fits it)
        id: measure
        visible: false
        Repeater {
            model: menu.items
            delegate: Text { required property var modelData; text: menu.textOf(modelData)
                             font { family: menu.t.font; pixelSize: menu.t.tLabel; weight: Font.Bold } }
        }
    }
    Column {
        id: menuCol
        x: menu.pad; y: menu.pad
        width: menu.width - 2 * menu.pad
        Repeater {
            model: menu.items.length
            delegate: Item {
                id: slot
                required property int index
                readonly property var o: menu.items[index]
                readonly property bool sep: menu.isSep(index)
                width: menuCol.width; height: sep ? menu.sepH : menu.rowH
                Rectangle { visible: slot.sep; x: 6; width: parent.width - 12; height: 1
                            anchors.verticalCenter: parent.verticalCenter; color: menu.t.divider }
                PkMenuRow {
                    visible: !slot.sep
                    anchors.fill: parent
                    sys: menu.sys; lead: menu.lead
                    text: slot.sep ? "" : menu.textOf(slot.o)
                    icon: !slot.sep && typeof slot.o === "object" && slot.o.icon ? String(slot.o.icon) : ""
                    iconCol: menu.anyIcon
                    hint: !slot.sep && typeof slot.o === "object" && slot.o.hint ? String(slot.o.hint) : ""
                    checked: !slot.sep && typeof slot.o === "object" && !!slot.o.checked
                    danger: !slot.sep && typeof slot.o === "object" && !!slot.o.danger
                    enabled: menu.usable(slot.index)
                    hot: slot.index === menu.hot
                    onHovered: menu.hot = slot.index
                    onClicked: menu.choose(slot.index)
                }
            }
        }
    }
}
