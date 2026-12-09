pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Io

// panacea-island settings: Shortcuts. Every key the compositor listens to, in plain words, grouped; a row is the
// action and its key caps. Click a row to change it: the caps give way to "Press the new shortcut" (Esc cancels);
// if the combination is taken, the row says by what and offers Replace. A customised row shows a small accent
// reset arrow (back to its factory key); "Reset all" appears once anything differs and resets only those rows.
//
// Persistence is the island's own: a row is one or more ids; each id is the config key bind_<id> (settings.json),
// sys.applyBinds() saves it and scripts/genbinds.sh rebuilds ~/.config/hypr/lua/binds_data.lua (which
// hypr/lua/keybindings.lua reads; "" = off) and runs `hyprctl reload`; the shell replays monitors and input after
// the reload (configreloaded). While a row listens, Hyprland sits in the empty "capture" submap (scripts/capture.sh)
// so the keys reach this page without triggering anything.
// `fx` (design harness only) pins states: query, states {rowId: "listen"|"conflict"}, clash {rowId: label}, plan {rowId: combo}.
ColumnLayout {
    id: page
    property var sys
    readonly property var t: sys.pk
    Layout.fillWidth: true
    spacing: 22
    readonly property var fx: (sys.fixture && sys.fixture.keys) ? sys.fixture.keys : ({})

    property string query: fx.query || ""
    property int rev: 0                      // bumped on every change so the rows re-read the config
    property string editId: ""               // the row being edited
    property string editState: ""            // listen | conflict
    property var plan: ({})                  // conflict: config id -> combo to write on Replace
    property var clashIds: []                // config ids that currently hold what the plan wants
    property string clash: ""                // label of the action that has it
    property string preview: ""              // what is held right now, while listening

    // ---- the rows. ids: the config ids (first = the one shown first; the rest are alternatives).
    // pat: modifier-only editing of a set of keys (keys = the hyprland key of each id, disp = caps shown).
    // mouse / wheel: the listening capsule takes a click / a scroll. solo: a lone modifier key is allowed (Right Ctrl).
    readonly property var groups: [
        { title: "Windows", rows: [
            { id: "closeWindow", label: "Close window", ids: ["closeWindow"] },
            { id: "floatToggle", label: "Float or tile the window", ids: ["floatToggle"] },
            { id: "floatCenter", label: "Float and centre", ids: ["floatCenter"] },
            { id: "fullscreen", label: "Fullscreen", ids: ["fullscreen"] },
            { id: "toggleSplit", label: "Flip the split direction", ids: ["toggleSplit"] },
            { id: "focus", label: "Focus the neighbour", ids: ["focusLeft", "focusRight", "focusUp", "focusDown"], keys: ["left", "right", "up", "down"], disp: ["←", "↑", "↓", "→"] },
            { id: "move", label: "Move the window", ids: ["moveLeft", "moveRight", "moveUp", "moveDown"], keys: ["left", "right", "up", "down"], disp: ["←", "↑", "↓", "→"] },
            { id: "resize", label: "Resize the window", ids: ["resizeLeft", "resizeRight", "resizeUp", "resizeDown"], keys: ["left", "right", "up", "down"], disp: ["←", "↑", "↓", "→"] },
            { id: "dragWindow", label: "Drag the window with the mouse", ids: ["dragWindow"], mouse: true },
            { id: "resizeWindowMouse", label: "Resize the window with the mouse", ids: ["resizeWindowMouse"], mouse: true },
            { id: "closeMouse", label: "Close the window with the mouse", ids: ["closeMouse"], mouse: true } ] },
        { title: "Workspaces", rows: [
            { id: "workspace", label: "Go to workspace", ids: ["workspace1", "workspace2", "workspace3", "workspace4", "workspace5", "workspace6", "workspace7", "workspace8", "workspace9", "workspace10"],
              keys: ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"], disp: ["1…0"] },
            { id: "moveWorkspace", label: "Send the window to workspace", ids: ["moveWorkspace1", "moveWorkspace2", "moveWorkspace3", "moveWorkspace4", "moveWorkspace5", "moveWorkspace6", "moveWorkspace7", "moveWorkspace8", "moveWorkspace9", "moveWorkspace10"],
              keys: ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"], disp: ["1…0"] },
            { id: "workspaceNext", label: "Next workspace", ids: ["workspaceNext"], wheel: true },
            { id: "workspacePrevious", label: "Previous workspace", ids: ["workspacePrevious"], wheel: true },
            { id: "emptyWorkspace", label: "Go to an empty workspace", ids: ["emptyWorkspace"] },
            { id: "specialWorkspace", label: "Scratchpad", ids: ["specialWorkspace"] },
            { id: "packWorkspaces", label: "Tidy up the workspaces", ids: ["packWorkspaces"] } ] },
        { title: "Island", rows: [
            { id: "pillLauncher", label: "Launcher", ids: ["pillLauncher"] },
            { id: "launchpad", label: "Launchpad", ids: ["launchpad"] },
            { id: "overview", label: "Overview", ids: ["overview"] },
            { id: "pillControls", label: "Controls", ids: ["pillControls"] },
            { id: "pillSettings", label: "Settings", ids: ["pillSettings"] },
            { id: "pillShortcuts", label: "Shortcuts", ids: ["pillShortcuts"] },
            { id: "pillClip", label: "Clipboard", ids: ["pillClip"] },
            { id: "pillNotif", label: "Notifications", ids: ["pillNotif"] },
            { id: "pillWifi", label: "Wi-Fi", ids: ["pillWifi"] },
            { id: "pillBt", label: "Bluetooth", ids: ["pillBt"] },
            { id: "pillVault", label: "Passwords", ids: ["pillVault"] },
            { id: "pillPower", label: "Power menu", ids: ["pillPower"] },
            { id: "tasks", label: "Task manager", ids: ["tasks"] },
            { id: "zenTab", label: "Browser tab", ids: ["zenTab"] } ] },
        { title: "Apps", rows: [
            { id: "terminal", label: "Terminal", ids: ["terminal", "terminalAlt"] },
            { id: "browser", label: "Browser", ids: ["browser"] },
            { id: "fileManager", label: "Files", ids: ["fileManager"] },
            { id: "fileManagerTui", label: "Files in the terminal", ids: ["fileManagerTui"] },
            { id: "notes", label: "Notes", ids: ["notes"] },
            { id: "claudeChat", label: "AI", ids: ["claudeChat"] },
            { id: "askClaude", label: "Ask AI about this", ids: ["askClaude"] } ] },
        { title: "Screenshots & recording", rows: [
            { id: "screenshot", label: "Screenshot", ids: ["screenshot"] },
            { id: "quietShot", label: "Screenshot without taking focus", ids: ["quietShot"] },
            { id: "pillRecord", label: "Screen recording", ids: ["pillRecord"] } ] },
        { title: "System", rows: [
            { id: "lockScreen", label: "Lock the screen", ids: ["lockScreen"] },
            { id: "screenOff", label: "Turn the screen off", ids: ["screenOff"] },
            { id: "themeSwitch", label: "Switch theme", ids: ["themeSwitch"] },
            { id: "voxDictate", label: "Dictate (hold to talk)", ids: ["voxDictate"], solo: true },
            { id: "exitHypr", label: "Log out", ids: ["exitHypr"] } ] },
        { title: "Media", rows: [
            { id: "volumeUp", label: "Volume up", ids: ["volumeUp"] },
            { id: "volumeDown", label: "Volume down", ids: ["volumeDown"] },
            { id: "volumeMute", label: "Mute", ids: ["volumeMute"] },
            { id: "micMute", label: "Mute the microphone", ids: ["micMute"] },
            { id: "brightnessUp", label: "Brightness up", ids: ["brightnessUp"] },
            { id: "brightnessDown", label: "Brightness down", ids: ["brightnessDown"] },
            { id: "mediaPlay", label: "Play or pause", ids: ["mediaPlay", "mediaPause"] },
            { id: "mediaNext", label: "Next track", ids: ["mediaNext", "mediaNextAlt"] },
            { id: "mediaPrevious", label: "Previous track", ids: ["mediaPrevious", "mediaPreviousAlt"] } ] }
    ]

    // ---- config <-> text
    function def(id) { var d = sys.defaultBinds ? sys.defaultBinds[id] : undefined; return d === undefined || d === null ? "" : String(d); }
    function cur(id) { rev; var v = sys.cfg ? sys.cfg["bind_" + id] : undefined; return v === undefined || v === null ? def(id) : String(v); }
    function parse(c) {
        var p = String(c).split("+").map(s => s.trim()).filter(s => s.length);
        var mods = [], key = "";
        for (var s of p) { var u = s.toUpperCase(); if (["SUPER", "CTRL", "ALT", "SHIFT"].indexOf(u) >= 0) mods.push(u); else key = s; }
        return { mods: mods, key: key };
    }
    function sig(c) {
        if (!c.length) return "";
        var o = parse(c);
        var k = o.key.toLowerCase();
        if (k === "code:108") k = "alt_r";
        var order = ["SUPER", "CTRL", "ALT", "SHIFT"];
        return order.filter(m => o.mods.indexOf(m) >= 0).join("+").toLowerCase() + "+" + k;
    }
    readonly property var keyNames: ({
        "slash": "/", "backslash": "\\", "comma": ",", "period": ".", "semicolon": ";", "apostrophe": "'", "grave": "`", "minus": "−", "equal": "=",
        "bracketleft": "[", "bracketright": "]", "space": "Space", "return": "Enter", "delete": "Delete", "backspace": "Backspace", "escape": "Esc",
        "left": "←", "right": "→", "up": "↑", "down": "↓", "page_up": "PgUp", "page_down": "PgDn",
        "xf86audioraisevolume": "Vol+", "xf86audiolowervolume": "Vol−", "xf86audiomute": "Mute", "xf86audiomicmute": "Mic",
        "xf86monbrightnessup": "Bright+", "xf86monbrightnessdown": "Bright−", "xf86audioplay": "Play", "xf86audiopause": "Pause",
        "xf86audionext": "Next", "xf86audioprev": "Prev", "control_r": "Right-Ctrl", "control_l": "Left-Ctrl", "alt_r": "Right-Alt", "alt_l": "Left-Alt",
        "shift_r": "Right-Shift", "shift_l": "Left-Shift", "super_r": "Right-Super", "super_l": "Left-Super", "code:108": "Right-Alt",
        "mouse:272": "Left-click", "mouse:273": "Right-click", "mouse:274": "Middle-click", "mouse:275": "Side-button", "mouse:276": "Extra-button",
        "mouse:277": "Forward-button", "mouse:278": "Back-button", "mouse_down": "Scroll↓", "mouse_up": "Scroll↑"
    })
    readonly property var modNames: ({ "SUPER": "Super", "CTRL": "Ctrl", "ALT": "Alt", "SHIFT": "Shift" })
    function capKey(k) {
        var n = keyNames[k.toLowerCase()];
        if (n !== undefined) return n;
        return k.length === 1 ? k.toUpperCase() : k.charAt(0).toUpperCase() + k.slice(1);
    }
    function capsOf(c) {
        var o = parse(c), out = o.mods.map(m => modNames[m]);
        if (o.key.length) out.push(capKey(o.key));
        return out;
    }
    // the caps of a row, as alternatives; get(id) reads the current config or a plan
    function rowCaps(r, get) {
        if (r.keys) {
            var c0 = get(r.ids[0]);
            if (!c0.length) return [];
            return [parse(c0).mods.map(m => modNames[m]).concat(r.disp)];
        }
        return r.ids.map(i => get(i)).filter(c => c.length).map(c => capsOf(c));
    }
    function comboOfMods(mods, key) { return mods.concat(key.length ? [key] : []).join(" + "); }

    function show(r) {
        if (!query.length) return true;
        var q = query.toLowerCase();
        return r.label.toLowerCase().indexOf(q) >= 0 || rowCaps(r, cur).some(a => a.join(" ").toLowerCase().indexOf(q) >= 0);
    }
    function find(id) { for (var g of groups) for (var r of g.rows) if (r.id === id) return r; return null; }
    function isMod(r) { return r.ids.some(i => sig(cur(i)) !== sig(def(i))); }
    function stateOf(id) { return fx.states && fx.states[id] ? fx.states[id] : (editId === id ? editState : ""); }
    function planOf(r) {
        if (fx.plan && fx.plan[r.id]) { var o = {}; o[r.ids[0]] = fx.plan[r.id]; return o; }
        return plan;
    }
    function clashOf(id) { return fx.clash && fx.clash[id] ? fx.clash[id] : clash; }
    readonly property int changed: { rev; var n = 0; for (var g of groups) for (var r of g.rows) if (isMod(r)) n++; return n; }

    // ---- writing: set the config keys, then one applyBinds (save + binds_data.lua + hyprctl reload)
    function write(map) {
        if (!sys.cfg) return;
        for (var id in map) sys.cfg["bind_" + id] = map[id];
        rev++;
        if (sys.applyBinds) sys.applyBinds();
    }
    // what a row's new combos are: the first id takes the combo, the alternatives go off; a pattern gets every key
    function planFor(r, combo) {
        var m = {};
        if (r.keys) { var mods = parse(combo).mods; for (var i = 0; i < r.ids.length; i++) m[r.ids[i]] = comboOfMods(mods, r.keys[i]); }
        else { for (var j = 0; j < r.ids.length; j++) m[r.ids[j]] = j === 0 ? combo : ""; }
        return m;
    }
    // who already has the planned combos (config ids outside the row)
    function collisions(r, m) {
        var want = {}; for (var id in m) if (m[id].length) want[sig(m[id])] = true;
        var hit = [], label = "";
        for (var g of groups) for (var o of g.rows) {
            if (o.id === r.id) continue;
            for (var oid of o.ids) { var c = cur(oid); if (c.length && want[sig(c)]) { hit.push(oid); if (!label.length) label = o.label; } }
        }
        return { ids: hit, label: label };
    }
    function startEdit(id) { cancel(); editId = id; editState = "listen"; plan = ({}); preview = ""; heldReset(); grab.forceActiveFocus(); grabKeys(true); lt.restart(); }
    function cancel() { var was = editId.length > 0; editId = ""; editState = ""; plan = ({}); clashIds = []; clash = ""; preview = ""; heldReset(); lt.stop(); if (was) grabKeys(false); }
    function apply(r, m) {
        var c = collisions(r, m);
        if (c.ids.length) { plan = m; clashIds = c.ids; clash = c.label; editState = "conflict"; grabKeys(false); lt.stop(); return; }
        write(m); cancel();
    }
    function replace(r) {
        var m = Object.assign({}, plan);
        for (var id of clashIds) m[id] = "";
        write(m); cancel();
    }
    function resetRow(r) {
        cancel();
        var m = {}; for (var id of r.ids) m[id] = def(id);
        editId = r.id;
        apply(r, m);
    }
    function resetAll() {
        var m = {};
        var all = [];
        for (var g of groups) for (var r of g.rows) for (var id of r.ids) { all.push(id); if (sig(cur(id)) !== sig(def(id))) m[id] = def(id); }
        // never hand one key to two actions: a default that would land on a key another action ends up with stays as it is
        for (var again = true; again; ) {
            again = false;
            for (var k in m) {
                var want = sig(m[k]);
                if (want === sig("") || !all.some(function (o) { return o !== k && sig(o in m ? m[o] : cur(o)) === want; })) continue;
                delete m[k]; again = true;
            }
        }
        cancel();
        if (Object.keys(m).length) write(m);
    }

    // ---- listening: Hyprland sits in the empty capture submap so nothing fires; Esc / 10 s hand it back
    Process { id: pCapture }
    function grabKeys(on) {
        if (!sys.scriptDir || sys.scriptDir === "/nonexistent") return;
        pCapture.running = false;
        pCapture.command = ["sh", "-c", sys.scriptDir + "/capture.sh " + (on ? "on" : "off")];
        pCapture.running = true;
    }
    Timer { id: lt; interval: 10000; onTriggered: page.cancel() }
    Connections { target: page.sys; ignoreUnknownSignals: true
                  function onCancelCaptureRequested() { if (page.editState === "listen") page.cancel(); } }
    Component.onDestruction: if (page.editState === "listen") page.grabKeys(false)

    property bool hMeta: false; property bool hCtrl: false; property bool hAlt: false; property bool hShift: false
    property string soloName: ""             // a lone modifier key pressed (Right-Ctrl), until another key joins it
    property var accMods: []                 // pattern rows: the modifiers seen so far
    function heldReset() { hMeta = false; hCtrl = false; hAlt = false; hShift = false; soloName = ""; accMods = []; }
    function heldMods() {
        var m = []; if (hMeta) m.push("SUPER"); if (hCtrl) m.push("CTRL"); if (hAlt) m.push("ALT"); if (hShift) m.push("SHIFT"); return m;
    }
    function showPreview(mods) { preview = mods.map(m => modNames[m]).join(" + "); }
    readonly property var modKeys: [Qt.Key_Shift, Qt.Key_Control, Qt.Key_Alt, Qt.Key_AltGr, Qt.Key_Meta, Qt.Key_Super_L, Qt.Key_Super_R, Qt.Key_CapsLock]
    function soloOf(e) {
        var sc = e.nativeScanCode;
        var m = { 37: "Control_L", 105: "Control_R", 50: "Shift_L", 62: "Shift_R", 64: "Alt_L", 108: "Alt_R", 133: "Super_L", 134: "Super_R" };
        return m[sc] || "";
    }
    // a key's name in hyprland terms (empty = not bindable)
    function keyName(k) {
        if (k >= Qt.Key_A && k <= Qt.Key_Z) return String.fromCharCode(k);
        if (k >= Qt.Key_0 && k <= Qt.Key_9) return String.fromCharCode(k);
        if (k >= Qt.Key_F1 && k <= Qt.Key_F12) return "F" + (k - Qt.Key_F1 + 1);
        var m = {};
        m[Qt.Key_Space] = "Space"; m[Qt.Key_Return] = "Return"; m[Qt.Key_Enter] = "Return"; m[Qt.Key_Tab] = "Tab";
        m[Qt.Key_Left] = "left"; m[Qt.Key_Right] = "right"; m[Qt.Key_Up] = "up"; m[Qt.Key_Down] = "down";
        m[Qt.Key_Comma] = "comma"; m[Qt.Key_Period] = "period"; m[Qt.Key_Slash] = "slash"; m[Qt.Key_Minus] = "minus"; m[Qt.Key_Equal] = "equal";
        m[Qt.Key_BracketLeft] = "bracketleft"; m[Qt.Key_BracketRight] = "bracketright"; m[Qt.Key_Semicolon] = "semicolon";
        m[Qt.Key_Apostrophe] = "apostrophe"; m[Qt.Key_Backslash] = "backslash"; m[Qt.Key_QuoteLeft] = "grave";
        m[Qt.Key_Delete] = "delete"; m[Qt.Key_Insert] = "insert"; m[Qt.Key_Home] = "home"; m[Qt.Key_End] = "end";
        m[Qt.Key_PageUp] = "Page_Up"; m[Qt.Key_PageDown] = "Page_Down"; m[Qt.Key_Backspace] = "BackSpace";
        m[Qt.Key_Print] = "Print"; m[Qt.Key_Pause] = "Pause"; m[Qt.Key_Menu] = "Menu";
        m[Qt.Key_VolumeUp] = "XF86AudioRaiseVolume"; m[Qt.Key_VolumeDown] = "XF86AudioLowerVolume"; m[Qt.Key_VolumeMute] = "XF86AudioMute";
        m[Qt.Key_MicMute] = "XF86AudioMicMute"; m[Qt.Key_MonBrightnessUp] = "XF86MonBrightnessUp"; m[Qt.Key_MonBrightnessDown] = "XF86MonBrightnessDown";
        m[Qt.Key_MediaPlay] = "XF86AudioPlay"; m[Qt.Key_MediaTogglePlayPause] = "XF86AudioPlay"; m[Qt.Key_MediaPause] = "XF86AudioPause";
        m[Qt.Key_MediaNext] = "XF86AudioNext"; m[Qt.Key_MediaPrevious] = "XF86AudioPrev";
        return m[k] || "";
    }
    // a key that is fine on its own (no modifier needed)
    function bareOk(n) { return /^F\d+$/.test(n) || n.indexOf("XF86") === 0 || ["Print", "Pause", "Menu"].indexOf(n) >= 0; }
    function onPress(e) {
        if (editState !== "listen") return;
        var r = find(editId); if (!r) return;
        lt.restart();
        if (e.key === Qt.Key_Escape && !(e.modifiers & ~Qt.KeypadModifier)) { cancel(); return; }
        if (modKeys.indexOf(e.key) >= 0) {
            hMeta = hMeta || e.key === Qt.Key_Meta || e.key === Qt.Key_Super_L || e.key === Qt.Key_Super_R;
            hCtrl = hCtrl || e.key === Qt.Key_Control; hAlt = hAlt || e.key === Qt.Key_Alt || e.key === Qt.Key_AltGr; hShift = hShift || e.key === Qt.Key_Shift;
            soloName = (heldMods().length === 1 && !accMods.length) ? soloOf(e) : "";
            var hm = heldMods(); accMods = accMods.concat(hm.filter(m => accMods.indexOf(m) < 0));
            showPreview(hm);
            return;
        }
        soloName = "";
        var hms = heldMods();
        if (e.modifiers & Qt.MetaModifier && hms.indexOf("SUPER") < 0) hms.push("SUPER");
        if (e.modifiers & Qt.ControlModifier && hms.indexOf("CTRL") < 0) hms.push("CTRL");
        if (e.modifiers & Qt.AltModifier && hms.indexOf("ALT") < 0) hms.push("ALT");
        if (e.modifiers & Qt.ShiftModifier && hms.indexOf("SHIFT") < 0) hms.push("SHIFT");
        var order = ["SUPER", "CTRL", "ALT", "SHIFT"]; hms = order.filter(m => hms.indexOf(m) >= 0);
        if (r.keys) { if (hms.length) done(r, hms, ""); return; }              // pattern: the modifiers are the shortcut
        if (r.mouse || r.wheel) return;
        var n = keyName(e.key);
        if (!n.length) return;
        if (!hms.length && !bareOk(n)) return;
        done(r, hms, n);
    }
    function onRelease(e) {
        if (editState !== "listen") return;
        var r = find(editId); if (!r) return;
        var was = heldMods().length;
        if (e.key === Qt.Key_Meta || e.key === Qt.Key_Super_L || e.key === Qt.Key_Super_R) hMeta = false;
        if (e.key === Qt.Key_Control) hCtrl = false;
        if (e.key === Qt.Key_Alt || e.key === Qt.Key_AltGr) hAlt = false;
        if (e.key === Qt.Key_Shift) hShift = false;
        showPreview(heldMods());
        if (was && !heldMods().length) {
            if (r.solo && soloName.length) { var s = soloName; soloName = ""; done(r, [], s); }
            else if (r.keys && accMods.length) { var order = ["SUPER", "CTRL", "ALT", "SHIFT"]; done(r, order.filter(m => accMods.indexOf(m) >= 0), ""); }
        }
    }
    function onMouse(r, combo) { if (editState === "listen" && combo.length) done(r, parse(combo).mods, parse(combo).key); }
    function done(r, mods, key) { apply(r, planFor(r, comboOfMods(mods, key))); }
    Item { id: grab; width: 0; height: 0; focus: page.editId.length > 0
           Keys.onPressed: e => { page.onPress(e); e.accepted = true; }
           Keys.onReleased: e => { page.onRelease(e); e.accepted = true; } }

    component Label: Text { color: page.t.muted; font { family: page.t.font; pixelSize: page.t.tCaption } }

    // ---- the row
    component KRow: Item {
        id: r
        required property var row
        readonly property string st: page.stateOf(row.id)
        readonly property var caps: { page.rev; return st === "conflict" ? page.rowCaps(row, id => (page.planOf(row)[id] || "")) : page.rowCaps(row, page.cur); }
        readonly property bool mod: { page.rev; return page.isMod(row); }
        visible: page.show(row)
        Layout.fillWidth: true
        implicitHeight: visible ? (st === "conflict" ? 42 + 50 : 42) : 0
        Behavior on implicitHeight { NumberAnimation { duration: page.t.dBase; easing.type: Easing.OutCubic } }
        // the hover wash: 6 in from the group edge, concentric (22 - 6 = 16)
        PkSquircle { x: -8; y: 1; width: parent.width + 16; height: 40; radius: page.t.rSurface - 6
                     color: ma.containsMouse && r.st === "" ? page.t.hover : "transparent"
                     Behavior on color { ColorAnimation { duration: page.t.dFast } } }
        MouseArea { id: ma; x: -8; width: parent.width + 16; height: 42; hoverEnabled: true; enabled: r.st === ""
                    cursorShape: Qt.PointingHandCursor; onClicked: page.startEdit(r.row.id) }
        Text { x: 0; y: (42 - implicitHeight) / 2; width: parent.width - capsRow.width - 80; elide: Text.ElideRight
               text: r.row.label; color: page.t.fg
               font { family: page.t.font; pixelSize: page.t.tBody; weight: r.st !== "" ? Font.DemiBold : Font.Normal } }
        // key caps (alternatives joined by "or")
        Row {
            id: capsRow
            visible: r.st !== "listen"
            anchors.right: parent.right; y: 10; spacing: 10
            Repeater {
                model: r.caps
                delegate: Row {
                    id: alt
                    required property var modelData
                    required property int index
                    spacing: 4
                    Text { visible: alt.index > 0; anchors.verticalCenter: parent.verticalCenter; text: "or"; color: page.t.faint
                           font { family: page.t.font; pixelSize: page.t.tCaption } }
                    Repeater { model: alt.modelData; PkKeyCap { required property string modelData; sys: page.sys; text: modelData } }
                }
            }
            Text { visible: r.caps.length === 0; anchors.verticalCenter: parent.verticalCenter; text: "Not set"; color: page.t.faint
                   font { family: page.t.font; pixelSize: page.t.tLabel } }
        }
        // reset to the factory key: a small accent arrow, only on a customised row
        Item {
            visible: r.mod && r.st === ""
            x: capsRow.x - 30; y: 10; width: 24; height: 22
            PkIcon { sys: page.sys; anchors.centerIn: parent; name: "arrow-clockwise"; size: 14; active: rma.containsMouse
                     color: rma.containsMouse ? page.t.fg : page.t.accentSubtle }
            MouseArea { id: rma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: page.resetRow(r.row) }
        }
        // listening: a hairline capsule in the accent, and Cancel
        Row {
            visible: r.st === "listen"
            anchors.right: parent.right; y: 6; spacing: 4
            PkSquircle {
                id: cap
                width: 214; height: 30; radius: 15; color: "transparent"
                outlined: true; strokeWidth: 1.5; strokeColor: page.t.accentSubtle
                SequentialAnimation on opacity { running: r.st === "listen" && !page.sys.noMotion; loops: Animation.Infinite
                    NumberAnimation { to: 0.55; duration: 900; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 1; duration: 900; easing.type: Easing.InOutSine } }
                Text { anchors.centerIn: parent
                       text: page.preview.length ? page.preview + " …"
                           : r.row.keys ? "Press the new modifier keys"
                           : (r.row.mouse || r.row.wheel) ? "Click or scroll here" : "Press the new shortcut"
                       color: page.t.soft; font { family: page.t.font; pixelSize: page.t.tLabel } }
                MouseArea {
                    anchors.fill: parent; enabled: r.st === "listen" && !!(r.row.mouse || r.row.wheel)
                    acceptedButtons: r.row.mouse ? Qt.AllButtons : Qt.NoButton
                    onPressed: m => {
                        var b = { 1: "mouse:272", 2: "mouse:273", 4: "mouse:274", 8: "mouse:278", 16: "mouse:277" }[m.button];
                        if (!b) return;
                        var mods = []; if (m.modifiers & Qt.MetaModifier) mods.push("SUPER"); if (m.modifiers & Qt.ControlModifier) mods.push("CTRL");
                        if (m.modifiers & Qt.AltModifier) mods.push("ALT"); if (m.modifiers & Qt.ShiftModifier) mods.push("SHIFT");
                        page.onMouse(r.row, page.comboOfMods(mods, b));
                    }
                    onWheel: w => {
                        if (!r.row.wheel || w.angleDelta.y === 0) return;
                        var mods = []; if (w.modifiers & Qt.MetaModifier) mods.push("SUPER"); if (w.modifiers & Qt.ControlModifier) mods.push("CTRL");
                        if (w.modifiers & Qt.AltModifier) mods.push("ALT"); if (w.modifiers & Qt.ShiftModifier) mods.push("SHIFT");
                        page.onMouse(r.row, page.comboOfMods(mods, w.angleDelta.y < 0 ? "mouse_down" : "mouse_up"));
                    }
                }
            }
            PkTextButton { sys: page.sys; text: "Cancel"; onClicked: page.cancel() }
        }
        // conflict: who has it, and the way out
        Item {
            visible: r.st === "conflict"
            x: 0; y: 44; width: parent.width; height: 44
            PkIcon { sys: page.sys; x: 0; y: 4; name: "warning"; filled: true; size: 16; color: page.t.accentText }
            Column {
                x: 26; y: 0; spacing: 2; width: parent.width - 26 - 190
                Text { width: parent.width; elide: Text.ElideRight; color: page.t.soft
                       text: "Already used by " + page.clashOf(r.row.id); font { family: page.t.font; pixelSize: page.t.tLabel } }
                Label { text: "Replace takes it from there; that action will be unassigned." }
            }
            Row {
                anchors.right: parent.right; y: 0; spacing: 4
                PkTextButton { sys: page.sys; text: "Cancel"; onClicked: page.cancel() }
                PkButton { sys: page.sys; small: true; kind: "primary"; text: "Replace"; onClicked: page.replace(r.row) }
            }
        }
    }

    // ---- the page
    RowLayout {
        Layout.fillWidth: true
        spacing: 8
        PkSearch { id: search; sys: page.sys; tinted: true; Layout.fillWidth: true; placeholder: "Search shortcuts"
                   Component.onCompleted: text = page.query; onTextChanged: page.query = text }
        PkTextButton { sys: page.sys; visible: page.changed > 0; icon: "arrow-clockwise"; text: "Reset all"; onClicked: page.resetAll() }
    }
    Label { Layout.leftMargin: 16; Layout.topMargin: -12; text: page.changed > 0 ? "Click a shortcut to change it.  " + page.changed + " changed from the defaults." : "Click a shortcut to change it." }

    Repeater {
        model: page.groups
        delegate: PsGroup {
            id: grp
            required property var modelData
            sys: page.sys
            title: modelData.title
            spacing2: 0
            visible: modelData.rows.some(r => page.show(r))
            Repeater { model: grp.modelData.rows; delegate: KRow { required property var modelData; row: modelData } }
        }
    }
    Text { Layout.alignment: Qt.AlignHCenter; Layout.topMargin: 30; visible: page.query.length > 0 && !page.groups.some(g => g.rows.some(r => page.show(r)))
           text: "No shortcut matches “" + page.query + "”"; color: page.t.muted; font { family: page.t.font; pixelSize: page.t.tBody } }
}
