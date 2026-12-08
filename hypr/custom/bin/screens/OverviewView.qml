pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland

// panacea-local screens patch: overview (build 9) - the Super+Tab desktops overview, option A
// (~/.cache/panacea-design/overview/out/sheet-A.png) on the blurred, dimmed desktop (the backdrop
// is drawn by shell.qml, portal-patch v122). Replaces Panacea's OverviewView.qml (same sys API:
// overviewToplevels, wsId, gotoWorkspace, closeOverview).
//
// - Windows to scale and centred: Hyprland's monitor width / height are physical pixels, the
//   clients' at / size logical; the monitor is divided by its scale, every desktop uses ONE scale,
//   and each desktop's windows are centred in its card as a group.
// - Cards: borderless G2 (PkSquircle r = island r), windows clipped concentric (PkSquircleClip
//   r = card r - inset, at least that far in), live ScreencopyView frames.
// - Selected (keyboard) = a 2 px white ring 5 px outside the card (PkFocusRing); hover is its
//   own state (hoveredWs: a wash + 1.015 scale) and never moves the keyboard selection.
// - Under each card: the desktop's number (white on the current desktop, bold when selected)
//   and its apps' own icons (desktop entries; the Fluent app glyph, filled, when there is none).
// - Key caps row: ← → Choose, ⏎ Open, 1–9 Jump, esc Close. Empty desktops are shown, as before.
FocusScope {
    id: view
    property var sys
    readonly property var t: sys.pk

    // without focus: true the keys stay with the window's root and Enter went nowhere
    focus: true

    // the keyboard selection, by desktop number (the list arrives async and is empty on frame one)
    property int currentWs: 0
    // the pointer's card: its own state, never the selection
    property int hoveredWs: -1
    readonly property int current: {
        for (var i = 0; i < wsList.length; i++)
            if (wsList[i].id === view.currentWs) return i;
        return 0;
    }

    readonly property var mon: Compositor.isNiri ? Compositor.focusedMonitor : Hyprland.focusedMonitor
    // logical size: Hyprland's monitor width / height are physical pixels (niri's are logical already)
    readonly property real monScale: mon && mon.scale !== undefined && mon.scale > 0 ? mon.scale : 1
    readonly property real monW: mon && mon.width > 0 ? mon.width / monScale : (view.width > 0 ? view.width : 1920)
    readonly property real monH: mon && mon.height > 0 ? mon.height / monScale : (view.height > 0 ? view.height : 1080)

    // desktops by number; empty ones too (people go to them as often as to busy ones)
    readonly property var wsList: {
        var out = [];
        if (Compositor.isNiri) return Compositor.workspaces;
        var all = Hyprland.workspaces ? Hyprland.workspaces.values : [];
        for (var i = 0; i < all.length; i++) {
            var w = all[i];
            if (!w || w.id < 0) continue;      // special workspaces are not shown
            out.push(w);
        }
        out.sort(function (a, b) { return a.id - b.id; });
        return out;
    }

    Component.onCompleted: {
        if (Compositor.isNiri) {
            Compositor.refresh();
        } else {
            Hyprland.refreshWorkspaces();
            Hyprland.refreshToplevels();
        }
        // the desktop it was opened from: the pill listens to Hyprland all the time
        view.currentWs = view.sys.wsId;
        view.forceActiveFocus();
    }
    FocusGrabber { target: view }

    // ------------------------------------------------------------------ keys
    function move(d) {
        if (wsList.length === 0) return;
        var i = Math.max(0, Math.min(wsList.length - 1, view.current + d));
        view.currentWs = wsList[i].id;
    }
    Keys.onLeftPressed:  view.move(-1)
    Keys.onRightPressed: view.move(1)
    Keys.onUpPressed:    view.move(-view.columns)
    Keys.onDownPressed:  view.move(view.columns)
    Keys.onEscapePressed: view.sys.closeOverview()
    Keys.onReturnPressed: view.pick(view.current)
    Keys.onEnterPressed:  view.pick(view.current)
    Keys.onSpacePressed:  view.pick(view.current)
    Keys.onTabPressed:    view.move(1)
    Keys.onBacktabPressed: view.move(-1)
    Keys.onPressed: event => {
        // a digit jumps straight to that desktop
        if (event.key >= Qt.Key_1 && event.key <= Qt.Key_9) {
            var n = event.key - Qt.Key_0;
            for (var i = 0; i < view.wsList.length; i++) {
                if (view.wsList[i].id !== n) continue;
                view.pick(i);
                event.accepted = true;
                return;
            }
        }
    }

    // no transition of our own: the overlay goes and Hyprland's own workspace animation runs
    function pick(i) {
        if (i < 0 || i >= wsList.length) return;
        view.currentWs = wsList[i].id;
        view.sys.gotoWorkspace(wsList[i].id);
        view.sys.closeOverview();
    }

    // the app's own icon: its desktop entry's icon, else an icon named like its class; "" = none
    property var iconCache: ({})
    function appIcon(cls) {
        var k = String(cls || "");
        if (!k) return "";
        if (view.iconCache[k] !== undefined) return view.iconCache[k];
        var e = DesktopEntries.heuristicLookup(k);
        var p = "";
        if (e && e.icon) p = String(Quickshell.iconPath(e.icon, true) || "");
        if (!p) p = String(Quickshell.iconPath(k, true) || "") || String(Quickshell.iconPath(k.toLowerCase(), true) || "");
        view.iconCache[k] = p;
        return p;
    }

    // ---------------------------------------------------------------- layout
    // up to 3 columns; the cards fit both ways; an unfilled last row is centred
    readonly property int columns: Math.min(3, Math.max(1, wsList.length))
    readonly property int rows: Math.max(1, Math.ceil(wsList.length / columns))
    readonly property real sideM: 96         // left / right
    readonly property real topM: 72
    readonly property real keysH: 100        // the key caps row's band at the bottom
    readonly property real gapX: 36
    readonly property real gapY: 30
    readonly property real labelH: 46        // the label row under each card
    readonly property real cardR: t.rIsland
    readonly property real edge: t.inset     // windows stay at least this far inside the card
    readonly property real winR: t.concentric(cardR, edge)
    readonly property real cardW: Math.max(80, Math.min(
        (view.width - 2 * sideM - (columns - 1) * gapX) / columns,
        ((view.height - topM - keysH - (rows - 1) * gapY) / rows - labelH) * (monW / monH)))
    readonly property real cardH: cardW * (monH / monW)
    readonly property real cellH: cardH + labelH
    readonly property real blockH: rows * cellH + (rows - 1) * gapY
    readonly property real blockY: topM + Math.max(0, (view.height - topM - keysH - blockH) / 2)
    // one scale for every desktop: the logical monitor into the card's inner box
    readonly property real winScale: Math.min((cardW - 2 * edge) / monW, (cardH - 2 * edge) / monH)

    MouseArea {
        anchors.fill: parent
        onClicked: view.sys.closeOverview()
    }

    Repeater {
        model: view.wsList

        Item {
            id: cell
            required property int index
            required property var modelData

            readonly property int wsId: cell.modelData.id
            readonly property bool picked: view.current === cell.index
            readonly property bool hovered: view.hoveredWs === cell.wsId
            readonly property bool live: view.sys.wsId === cell.wsId
            readonly property int row: Math.floor(cell.index / view.columns)
            readonly property int col: cell.index % view.columns
            readonly property int inRow: Math.min(view.columns, view.wsList.length - cell.row * view.columns)

            // this desktop's windows and their bounding box (logical px)
            readonly property var wins: {
                var out = [], all = view.sys.overviewToplevels || [];
                for (var i = 0; i < all.length; i++) if (all[i] && all[i].geo && all[i].geo.ws === cell.wsId) out.push(all[i]);
                return out;
            }
            readonly property var box: {
                if (!cell.wins.length) return { x: 0, y: 0, w: 0, h: 0 };
                var x0 = 1e9, y0 = 1e9, x1 = -1e9, y1 = -1e9;
                for (var i = 0; i < cell.wins.length; i++) {
                    var g = cell.wins[i].geo;
                    x0 = Math.min(x0, g.x); y0 = Math.min(y0, g.y);
                    x1 = Math.max(x1, g.x + g.w); y1 = Math.max(y1, g.y + g.h);
                }
                return { x: x0, y: y0, w: x1 - x0, h: y1 - y0 };
            }
            // the apps once each, in the order their windows come
            readonly property var apps: {
                var seen = {}, out = [];
                for (var i = 0; i < cell.wins.length; i++) {
                    var c = String(cell.wins[i].geo.cls || "");
                    if (!c || seen[c]) continue;
                    seen[c] = true; out.push(c);
                }
                return out;
            }

            x: (view.width - (cell.inRow * view.cardW + (cell.inRow - 1) * view.gapX)) / 2 + cell.col * (view.cardW + view.gapX)
            y: view.blockY + cell.row * (view.cellH + view.gapY)
            width: view.cardW
            height: view.cellH

            Item {
                id: card
                width: view.cardW
                height: view.cardH
                scale: cell.hovered ? 1.015 : 1
                Behavior on scale { NumberAnimation { duration: view.t.dFast; easing.type: Easing.OutCubic } }

                PkSquircle {
                    anchors.fill: parent
                    radius: view.cardR
                    smoothing: view.t.smooth
                    color: cell.hovered ? view.t.surfaceHover : view.t.surface
                    Behavior on color { ColorAnimation { duration: view.t.dFast } }
                }

                // the windows, one scale, the group centred in the card
                Repeater {
                    model: cell.wins

                    Item {
                        id: win
                        required property var modelData
                        readonly property var geo: modelData.geo
                        readonly property real s: view.winScale
                        readonly property real gx: (view.cardW - cell.box.w * s) / 2
                        readonly property real gy: (view.cardH - cell.box.h * s) / 2
                        // 2 px off every side: the gaps stay visible at this size
                        x: gx + (win.geo.x - cell.box.x) * s + 2
                        y: gy + (win.geo.y - cell.box.y) * s + 2
                        width: Math.max(4, win.geo.w * s - 4)
                        height: Math.max(4, win.geo.h * s - 4)

                        readonly property real r: Math.min(view.winR, Math.min(width, height) / 2)
                        PkSquircle { anchors.fill: parent; radius: win.r; smoothing: view.t.smooth; color: view.t.surface }
                        // the window's live frame. Its own hidden layer, drawn through the mask (as the
                        // backdrop is): inside a hidden wrapper it had content but never painted.
                        ScreencopyView {
                            id: frame
                            anchors.fill: parent
                            captureSource: win.modelData.wayland
                            live: true
                            paintCursor: false
                            visible: false
                            layer.enabled: true
                            layer.smooth: true
                        }
                        PkSquircle { id: winMask; anchors.fill: parent; radius: win.r; smoothing: view.t.smooth; color: "#ffffff"; visible: false; layer.enabled: true }
                        MultiEffect {
                            anchors.fill: parent
                            source: frame
                            visible: frame.hasContent
                            autoPaddingEnabled: false
                            maskEnabled: true
                            maskSource: winMask
                            maskThresholdMin: 0.5
                            maskSpreadAtMin: 1.0
                        }
                        // no frame yet: the app's class as text
                        Text {
                            anchors.centerIn: parent
                            visible: !frame.hasContent
                            text: String(win.geo.cls || "")
                            color: view.t.muted
                            elide: Text.ElideRight
                            width: parent.width - 12
                            horizontalAlignment: Text.AlignHCenter
                            font { family: view.t.font; pixelSize: view.t.tCaption }
                        }
                    }
                }

                Text {
                    anchors.centerIn: parent
                    visible: cell.wins.length === 0
                    text: view.sys.tr("No windows")
                    color: view.t.faint
                    font { family: view.t.font; pixelSize: view.t.tLabel }
                }

                PkFocusRing {
                    sys: view.sys
                    anchors.fill: parent
                    radius: view.cardR
                    shown: cell.picked
                }
            }

            // the label row: the number (white on the current desktop, bold when selected) + the apps
            Row {
                id: label
                anchors.horizontalCenter: parent.horizontalCenter
                y: view.cardH + 14
                height: 20
                spacing: 10
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: cell.modelData.name !== undefined && String(cell.modelData.name) !== "" ? String(cell.modelData.name) : String(cell.wsId)
                    color: cell.live ? view.t.fg : view.t.soft
                    font { family: view.t.font; pixelSize: view.t.tBody; weight: cell.picked ? Font.Bold : Font.Normal }
                }
                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6
                    Repeater {
                        model: cell.apps.slice(0, 6)
                        Item {
                            id: app
                            required property var modelData
                            readonly property string src: view.appIcon(app.modelData)
                            width: 18; height: 18
                            Image {
                                anchors.fill: parent
                                visible: app.src !== ""
                                source: app.src === "" ? "" : /^(image|file|qrc):/.test(app.src) ? app.src : "file://" + app.src
                                sourceSize: Qt.size(36, 36)
                                fillMode: Image.PreserveAspectFit
                                asynchronous: true
                                smooth: true; mipmap: true
                                opacity: cell.picked || cell.hovered ? 1 : 0.85
                            }
                            // no icon: the Fluent app glyph, filled (a status icon: nothing to click)
                            PkIcon {
                                anchors.centerIn: parent
                                visible: app.src === ""
                                sys: view.sys
                                name: "app-window"
                                size: 16
                                filled: true
                                color: cell.picked ? view.t.fg : view.t.soft
                            }
                        }
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: cell.apps.length > 6
                        text: "+" + (cell.apps.length - 6)
                        color: view.t.muted
                        font { family: view.t.font; pixelSize: view.t.tLabel }
                    }
                }
            }

            MouseArea {
                width: view.cardW
                height: view.cardH + 40
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onEntered: view.hoveredWs = cell.wsId
                onExited: if (view.hoveredWs === cell.wsId) view.hoveredWs = -1
                onClicked: view.pick(cell.index)
            }
        }
    }

    // the keys
    Row {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 58 - 11
        spacing: 24
        PkKeyCap { sys: view.sys; text: "← →"; label: view.sys.tr("Choose") }
        PkKeyCap { sys: view.sys; text: "↵"; label: view.sys.tr("Open") }
        PkKeyCap { sys: view.sys; text: "1–9"; label: view.sys.tr("Jump") }
        PkKeyCap { sys: view.sys; text: "esc"; label: view.sys.tr("Close") }
    }
}
