import QtQuick
import Quickshell
import Quickshell.Io

// Panacea kit - the centred cards (Settings, Files, Task Manager, Media) move and resize like windows:
// Super + drag moves, Super + right drag or a plain drag on an edge or corner resizes, Super + double
// click puts it back. Kept per page in panacea/custom/cards.json. While the pointer is on a card,
// hypr/custom/island-cards.lua lends the island Hyprland's own Super + drag.
Item {
    id: cf
    property var sys
    anchors.fill: parent
    z: 1000
    visible: sys.settingsMode
    enabled: visible

    readonly property bool holding: visible && (hover.hovered || sys.cardDragging)
    onHoldingChanged: Quickshell.execDetached(["hyprctl", "eval", "if panaceaCards then panaceaCards.hold(" + holding + ") end"])
    // on the card itself: a hover handler on this top layer would swallow every hover beneath it
    HoverHandler { id: hover; parent: cf.parent; enabled: cf.visible }

    FileView {
        id: store
        path: Quickshell.env("HOME") + "/.config/panacea/custom/cards.json"
        printErrors: false
        onLoaded: { try { cf.sys.cardGeo = JSON.parse(text()); } catch (e) {} }
    }
    Component.onCompleted: Quickshell.execDetached(["hyprctl", "eval", "if panaceaCards then panaceaCards.hold(false) end"])

    // ---- one drag: where it began (screen coordinates) and the card as it was
    property var edge: null          // { l, r, t, b } or { move: true }
    property real sx: 0
    property real sy: 0
    property var base: ({})
    property real baseW: 0
    property real baseH: 0
    function begin(area, m, e) {
        var p = area.mapToItem(null, m.x, m.y);
        sx = p.x; sy = p.y; edge = e;
        base = Object.assign({}, sys.cardNow); baseW = sys.settingsW; baseH = cf.parent.height;
        sys.cardDragging = true;
    }
    function drag(area, m) {
        if (!edge) return;
        var p = area.mapToItem(null, m.x, m.y), X = p.x - sx, Y = p.y - sy;
        var sw = sys.width, sh = sys.height;
        var g = Object.assign({}, base);
        if (edge.move) {
            var mx = (sw - baseW) / 2 - 8, my = (sh - baseH) / 2 - 8;
            g.dx = Math.round(Math.max(-mx, Math.min(mx, base.dx + X)));
            g.dy = Math.round(Math.max(-my, Math.min(my, base.dy + Y)));
        } else {
            if (edge.l || edge.r) {
                var w = Math.max(720, Math.min(sw - 40, baseW + (edge.r ? X : -X)));
                var dw = Math.round((w - baseW) / 2) * 2;
                g.dw = base.dw + dw; g.dx = Math.round(base.dx + (edge.r ? dw : -dw) / 2);   // the other edge stays put
            }
            if ((edge.t || edge.b) && sys.page !== "media") {
                var h = Math.max(480, Math.min(sh - 32, baseH + (edge.b ? Y : -Y)));
                var dh = Math.round((h - baseH) / 2) * 2;
                g.dh = base.dh + dh; g.dy = Math.round(base.dy + (edge.b ? dh : -dh) / 2);
            }
        }
        put(g);
    }
    function put(g) { var all = Object.assign({}, sys.cardGeo); all[sys.page] = g; sys.cardGeo = all; }
    function end() { if (!edge) return; edge = null; sys.cardDragging = false; store.setText(JSON.stringify(sys.cardGeo)); }

    // Super + drag: move (left), resize from the nearest corner (right). Handlers, not a MouseArea:
    // a full size MouseArea would take every cursor shape beneath it.
    function corner(p) { return { l: p.x < width / 2, r: p.x >= width / 2, t: p.y < height / 2, b: p.y >= height / 2 }; }
    function follow(x, y) {   // like begin/drag, from a handler's scene positions
        var p = { x: x, y: y };
        drag({ mapToItem: function () { return p; } }, p);
    }
    component SuperDrag: DragHandler {
        property bool move: false
        target: null
        acceptedModifiers: Qt.MetaModifier
        grabPermissions: PointerHandler.CanTakeOverFromAnything
        onActiveChanged: {
            if (!active) { cf.end(); return; }
            var p = centroid.scenePressPosition;
            cf.begin({ mapToItem: function () { return p; } }, p, move ? { move: true } : cf.corner(cf.mapFromItem(null, p.x, p.y)));
        }
        onCentroidChanged: if (active) cf.follow(centroid.scenePosition.x, centroid.scenePosition.y)
    }
    SuperDrag { acceptedButtons: Qt.LeftButton; move: true }
    SuperDrag { acceptedButtons: Qt.RightButton }
    TapHandler {
        acceptedModifiers: Qt.MetaModifier
        onDoubleTapped: { cf.end(); cf.put({ dx: 0, dy: 0, dw: 0, dh: 0 }); store.setText(JSON.stringify(cf.sys.cardGeo)); }
    }

    function shapeFor(e) {
        if (!e) return Qt.ArrowCursor;
        if (e.move) return Qt.ClosedHandCursor;
        if ((e.l || e.r) && (e.t || e.b)) return (e.l && e.t) || (e.r && e.b) ? Qt.SizeFDiagCursor : Qt.SizeBDiagCursor;
        return e.l || e.r ? Qt.SizeHorCursor : Qt.SizeVerCursor;
    }
    component Grip: MouseArea {
        id: grip
        property var e: ({})
        preventStealing: true
        cursorShape: cf.shapeFor(e)
        onPressed: m => cf.begin(grip, m, e)
        onPositionChanged: m => cf.drag(grip, m)
        onReleased: cf.end()
        onCanceled: cf.end()
    }
    // edge zones (inside: the card clips, so nothing outside it can be grabbed)
    readonly property int o: 0
    readonly property int g: 12
    readonly property int c: 24
    Grip { x: -cf.o; y: cf.c - cf.o; width: cf.g; height: parent.height - 2 * (cf.c - cf.o); e: ({ l: true }) }
    Grip { x: parent.width + cf.o - cf.g; y: cf.c - cf.o; width: cf.g; height: parent.height - 2 * (cf.c - cf.o); e: ({ r: true }) }
    Grip { x: cf.c - cf.o; y: -cf.o; width: parent.width - 2 * (cf.c - cf.o); height: cf.g; e: ({ t: true }) }
    Grip { x: cf.c - cf.o; y: parent.height + cf.o - cf.g; width: parent.width - 2 * (cf.c - cf.o); height: cf.g; e: ({ b: true }) }
    Grip { x: -cf.o; y: -cf.o; width: cf.c; height: cf.c; e: ({ l: true, t: true }) }
    Grip { x: parent.width + cf.o - cf.c; y: -cf.o; width: cf.c; height: cf.c; e: ({ r: true, t: true }) }
    Grip { x: -cf.o; y: parent.height + cf.o - cf.c; width: cf.c; height: cf.c; e: ({ l: true, b: true }) }
    Grip { x: parent.width + cf.o - cf.c; y: parent.height + cf.o - cf.c; width: cf.c; height: cf.c; e: ({ r: true, b: true }) }
    MouseArea {   // while a drag lasts, its cursor holds wherever the pointer gets to
        anchors.fill: parent
        anchors.margins: -600
        visible: cf.edge !== null
        acceptedButtons: Qt.NoButton
        cursorShape: cf.shapeFor(cf.edge)
    }
}
