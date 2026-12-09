// panacea-local motion v1
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import QtQuick.Controls
import Quickshell
import Quickshell.Io

// written by portal-patch.py (panacea-config) - Zen's address bar, in the island.
// Talks to Zen through the "Panacea for Zen" add-on (panacea-zen CLI -> native host
// socket): your tabs, bookmarks, history and search suggestions as you type; Enter opens
// in the current tab, Alt/Ctrl+Enter (or middle click) in a new one, a tab row switches to
// that tab. Plain code, no AI. Opened by `qs ipc call pill zen` / `zenNew`.
// @tags (v94, chip v100): "@youtube cat videos" searches that site; the tag becomes a chip. Tab completes a
// tag, Backspace on an empty field takes the chip off, "@+ name https://site/search?q=%s" adds one.
// The list: scripts/custom/zen-tags.json (watched: edits apply at once).
FocusScope {
    id: view
    property var sys
    implicitHeight: col.implicitHeight
    focus: true

    // corners from the kit (DESIGN.md, "Corners and insets"): the field and the rows sit one inset
    // (12) inside the island, so their radius is rSurface (26 - 12 = 14), G2
    readonly property real boxR: sys.pk.rSurface
    readonly property real rInner: sys.pk.rControl
    readonly property string cli: Quickshell.env("HOME") + "/.local/bin/panacea-zen"
    readonly property string focusZen: "hyprctl dispatch 'hl.dsp.focus({ window = \"class:^(zen)$\" })' >/dev/null 2>&1"
    readonly property int maxRows: 8

    property bool newTab: !!sys.zenNewTab
    // Claude mode (the logo at the right of the field; Ctrl+Shift toggles it, Ctrl+Shift+T in
    // Zen opens the search with it on): Enter hands the address or search to the island chat
    // instead of opening it, so Claude opens it and takes your instructions
    property bool claude: false
    FileView { id: claudeFlag; path: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/panacea-zen-claude"
               blockLoading: true; printErrors: false }
    Component.onCompleted: {
        fetchTagIcons("");   // any tag added by hand since: its icon
        var t = Number(String(claudeFlag.text() || "").trim());
        if (t && Math.abs(Date.now() - t) < 3000) view.claude = true;   // written by panacea-dock.uc.js just now
        suggestTimer.start();
    }
    function toggleClaude() { view.claude = !view.claude; if (view.claude) claudeSpin.restart(); }
    function sendClaude(target, isSearch) {
        sys.chatDraft = (isSearch ? "Search in Zen: " : "Open in Zen: ") + target + "\n";
        sys.chatAskSend = false;
        sys.chatAskRev++;
        sys.page = "chat"; sys.expanded = true; sys.holdOpen = true;
    }
    property string query: ""
    property string asked: ""          // the query the shown results belong to
    property var items: []
    property int index: 0
    property bool connected: true
    property string currentUrl: ""
    property bool edited: false        // the field still shows the current address, untouched
    property bool picked: false        // a row was chosen with the arrows or the mouse

    function goBack() { return false; }

    // ---------------------------------------------------------------- @tags
    readonly property string tagsPath: Quickshell.env("HOME") + "/.config/panacea/scripts/custom/zen-tags.json"
    property var tags: []
    property string tagsHelp: ""
    property var activeTag: null
    Timer { id: iconLater; property string name: ""; interval: 400; onTriggered: view.fetchTagIcons(name) }
    FileView {
        id: tagsFile
        path: view.tagsPath
        watchChanges: true
        onFileChanged: reload()
        onLoaded: view.parseTags(text())
    }
    // the sites' real icons (scripts/custom/zen-tag-icons.py fetches them)
    readonly property string tagIconDir: Quickshell.env("HOME") + "/.local/share/panacea-island/zen-tag-icons"
    property var tagIconIndex: ({})
    property int tagIconStamp: 0
    FileView {
        path: view.tagIconDir + "/index.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: { try { view.tagIconIndex = JSON.parse(text()) || {}; view.tagIconStamp++; } catch (e) {} }
    }
    function fetchTagIcons(name) {
        Quickshell.execDetached(["python3", "-I", Quickshell.env("HOME") + "/.config/panacea/scripts/custom/zen-tag-icons.py"].concat(name ? ["--tag", name] : []));
    }
    function parseTags(t) {
        try {
            var d = JSON.parse(t);
            view.tagsHelp = d._help || "";
            view.tags = (Array.isArray(d) ? d : (d.tags || [])).filter(x => x && x.tag && (x.url || x.home));
        } catch (e) {}
    }
    function tagNames(t) { return [t.tag].concat(t.aliases || []).map(n => String(n).toLowerCase()); }
    function findTag(name) {
        name = String(name).toLowerCase();
        for (var i = 0; i < tags.length; i++) if (tagNames(tags[i]).indexOf(name) >= 0) return tags[i];
        return null;
    }
    function matchTags(pre) {
        pre = String(pre).toLowerCase();
        var exact = [], starts = [], has = [];
        for (var i = 0; i < tags.length; i++) {
            var t = tags[i], ns = tagNames(t);
            if (ns.indexOf(pre) >= 0) exact.push(t);
            else if (ns.some(n => n.startsWith(pre))) starts.push(t);
            else if (pre && (ns.some(n => n.indexOf(pre) >= 0) || String(t.name || "").toLowerCase().indexOf(pre) >= 0)) has.push(t);
        }
        return exact.concat(starts, has);
    }
    // "@yo" while no chip: the tag being typed ("" right after @), else null
    readonly property var tagTyping: { var m = !activeTag ? query.match(/^@([^\s+]*)$/) : null; return m ? m[1] : null; }
    readonly property var tagAdd: { var m = !activeTag ? query.match(/^@\+\s*(\S*)\s*(\S*)/) : null; return m ? { name: m[1], url: m[2] } : null; }
    function setTag(t, rest) {
        view.activeTag = t;
        view.edited = true;
        input.text = rest || "";
        view.query = input.text;
        input.cursorPosition = input.text.length;
    }
    function dropTag() {
        var t = view.activeTag;
        if (!t) return;
        view.activeTag = null;
        input.text = "@" + t.tag;
        view.query = input.text;
        input.cursorPosition = input.text.length;
    }
    function tagUrl(t, s) {
        if (!s) return t.home || String(t.url).replace(/%s/g, "");
        if (String(t.url).indexOf("%s") < 0) return t.url;
        return String(t.url).replace(/%s/g, encodeURIComponent(s));
    }
    function hostOf(u) { var m = String(u || "").match(/^https?:\/\/([^\/:?#]+)/); return m ? m[1] : ""; }
    function addTag(name, url) {
        name = String(name).replace(/^@/, "").toLowerCase();
        if (!name || !/^https?:\/\/[^\s]+$/.test(url)) return null;
        var m = url.match(/^(https?:\/\/[^\/?#]+)/);
        var t = { tag: name, name: name.charAt(0).toUpperCase() + name.slice(1), aliases: [], icon: "", url: url, home: m ? m[1] : url };
        var list = view.tags.filter(x => x.tag !== name).concat([t]);
        view.tags = list;
        tagsFile.setText(JSON.stringify({ _help: view.tagsHelp, tags: list }, null, 2) + "\n");
        iconLater.name = name; iconLater.restart();   // after the file is written
        return t;
    }

    // ---------------------------------------------------------------- talking to Zen
    Process {
        id: pCurrent
        command: [view.cli, "current"]
        running: !view.newTab
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var d = JSON.parse(text);
                    if (d.error) { view.connected = false; return; }
                    view.currentUrl = d.url || "";
                    if (!view.edited && view.currentUrl && !/^about:/.test(view.currentUrl)) {
                        input.text = view.currentUrl;
                        input.selectAll();
                        view.edited = false;
                    }
                } catch (e) {}
            }
        }
    }
    Process {
        id: pSuggest
        property string q: ""
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var d = JSON.parse(text);
                    if (d.error) { view.connected = false; view.items = []; }
                    else { view.connected = true; view.items = d.items || []; view.asked = pSuggest.q; }
                } catch (e) {}
                if (pSuggest.q !== view.suggestText()) suggestTimer.restart();   // typed meanwhile
            }
        }
    }
    function suggestText() { return view.edited ? view.query.trim() : ""; }
    Timer {
        id: suggestTimer
        interval: 70
        onTriggered: {
            if (pSuggest.running) return;   // its finish handler re-asks
            pSuggest.q = view.suggestText();
            pSuggest.command = [view.cli, "suggest", pSuggest.q];
            pSuggest.running = true;
        }
    }

    onQueryChanged: {
        index = 0; picked = false;
        if (!activeTag) {   // "@youtube " (typed or pasted): the tag turns into a chip
            var m = query.match(/^@(\S+)\s([\s\S]*)$/), t = m ? findTag(m[1]) : null;
            if (t) { setTag(t, m[2]); return; }
        }
        suggestTimer.restart();
    }
    onItemsChanged: if (rows && index >= rows.length) index = Math.max(0, rows.length - 1)

    // what the list shows: the add-on's rows, or a single "open Zen" row when it isn't there
    readonly property var rows: {
        if (tagAdd) return [{ type: "tagadd", name: tagAdd.name, url: tagAdd.url }];
        if (activeTag) {
            var s = query.trim(), r = [{ type: "tagsearch", text: s, tag: activeTag }];
            if (s && asked === s)
                for (var i = 0; i < items.length && r.length < maxRows; i++)
                    if (items[i].type === "suggestion" && items[i].text && items[i].text !== s)
                        r.push({ type: "tagsearch", text: items[i].text, tag: activeTag });
            return r;
        }
        if (tagTyping !== null) {
            var ts = matchTags(tagTyping).slice(0, maxRows).map(t => ({ type: "tag", tag: t }));
            if (ts.length) return ts;
        }
        if (!connected) {
            var t = query.trim();
            return [{ type: "launch", title: t ? "Open in Zen: " + t : "Open Zen", text: t }];
        }
        return items;
    }

    // ---------------------------------------------------------------- actions
    function run(cmd) {
        Quickshell.execDetached(["sh", "-c", cmd + " >/dev/null 2>&1; " + view.focusZen]);
    }
    function launch(forceNew) {
        var it = rows[index];
        var nt = view.newTab || !!forceNew;
        var typed = query.trim();
        var q = function (s) { return "'" + String(s).replace(/'/g, "'\\''") + "'"; };
        if (it && it.type === "tag") { setTag(it.tag, ""); return; }
        if (it && it.type === "tagadd") { var nt2 = addTag(it.name, it.url); if (nt2) setTag(nt2, ""); return; }
        if (it && it.type === "tagsearch") {
            var u = tagUrl(it.tag, it.text);
            if (view.claude) { view.sendClaude(u, false); return; }
            run(view.cli + " open " + q(u) + (nt ? " --new" : ""));
            sys.collapse();
            return;
        }
        if (!it && !typed) return;
        var stale = view.edited && view.asked !== view.suggestText();   // suggestions are for older text (fast Enter)
        if (!it || (!view.edited && !view.picked && typed) || (stale && !view.picked)) it = { type: "url", url: typed };   // Enter on the untouched address: reload it
        if (view.claude) {
            var tgt = it.type === "launch" ? (it.text || typed) : (it.url || it.text || typed);
            if (tgt) view.sendClaude(tgt, it.type === "search" || it.type === "suggestion");
            return;
        }
        if (it.type === "launch") {
            Quickshell.execDetached(["sh", "-c", "zen-browser \"$@\" >/dev/null 2>&1 &", "_"].concat(it.text ? [it.text] : []));
        } else if (it.type === "tab") {
            run(view.cli + " switch " + Number(it.tabId));
        } else {
            var target = it.url || it.text || typed;
            run(view.cli + " open " + q(target) + (nt ? " --new" : ""));
        }
        sys.collapse();
    }
    function move(d) {
        if (!rows.length) return;
        view.picked = true;
        index = Math.max(0, Math.min(rows.length - 1, index + d));
        if (index <= 0) list.positionViewAtBeginning(); else list.positionViewAtIndex(index, ListView.Contain);
    }

    function glyphFor(t) {
        switch (t) {
        case "tab":        return String.fromCodePoint(0xF04E9);   // md-tab
        case "bookmark":   return String.fromCodePoint(0xF04CE);   // md-star
        case "history":    return String.fromCodePoint(0xF02DA);   // md-history
        case "url":        return String.fromCodePoint(0xF059F);   // md-web
        case "launch":     return String.fromCodePoint(0xF059F);
        }
        return String.fromCodePoint(0xF0349);                      // md-magnify
    }
    function iconFor(it) {
        if (!it.url || !/^https?:/.test(it.url)) return "";
        var h = it.host || "";
        if (!h) { var m = String(it.url).match(/^https?:\/\/([^\/:?#]+)/); h = m ? m[1] : ""; }
        var f = (view.sys.zenIcons || {})[h];
        return f ? "file://" + f : "";
    }
    function titleFor(it) {
        if (it.type === "tag") return "@" + it.tag.tag;
        if (it.type === "tagsearch") return it.text || ("Open " + it.tag.name);
        if (it.type === "tagadd") return it.name ? "Add the tag @" + it.name.replace(/^@/, "").toLowerCase() : "Add a tag";
        if (it.type === "search") return it.text;
        if (it.type === "suggestion") return it.text;
        return it.title || it.url || "";
    }
    function subFor(it) {
        switch (it.type) {
        case "tag":        return it.tag.name + ((it.tag.aliases || []).length ? " · also @" + it.tag.aliases.join(", @") : "");
        case "tagsearch":  return it.text ? "Search " + it.tag.name : hostOf(it.tag.home || it.tag.url);
        case "tagadd":     return /^https?:\/\//.test(it.url) ? "Searches " + it.url : "@+ name https://site/search?q=%s   (%s = what you type)";
        case "search":     return "Search" + (it.engine ? " with " + it.engine : "");
        case "suggestion": return it.engine ? it.engine + " suggestion" : "Suggestion";
        case "tab":        return "Switch to tab · " + (it.host || "");
        case "bookmark":   return "Bookmark · " + (it.host || it.url || "");
        case "history":    return it.host || it.url || "";
        case "url":        return "Go to " + (it.host || it.url || "");
        case "launch":     return "Zen isn't running";
        }
        return "";
    }

    FocusGrabber { target: input }

    ColumnLayout {
        id: col
        width: parent.width
        spacing: 8

        // ------------------------------------------------------------ the field
        PkSquircle {
            Layout.fillWidth: true
            Layout.preferredHeight: 42
            radius: view.boxR
            outerInset: view.sys.pk.inset   // the parallel of the island's corner
            color: view.sys.pk.veil(0.08)
            Behavior on color { ColorAnimation { duration: PkMotion.hover } }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: view.sys.pk.side   // side rule: 24 from the island side
                anchors.rightMargin: view.sys.pk.side
                spacing: 10

                Text {
                    visible: !view.activeTag
                    text: String.fromCodePoint(0xF059F)
                    color: view.sys.colMuted
                    font { family: view.sys.fontFam; pixelSize: 15 }
                }
                Rectangle {   // the @tag chip
                    id: chip
                    visible: !!view.activeTag
                    Layout.leftMargin: -6
                    Layout.preferredHeight: 26
                    Layout.preferredWidth: chipRow.implicitWidth + 18
                    radius: 13
                    // grey veil, washed with the logo's own colour (zen-tag-icons index "color"); plain grey for black/white logos (v100)
                    readonly property string logoHex: {
                        var t = view.activeTag, e = t ? (view.tagIconIndex || {})[String(t.tag).toLowerCase()] : null;
                        return e && e.color ? e.color : "";
                    }
                    readonly property color logo: {
                        if (!logoHex) return "transparent";
                        var c = Qt.color(logoHex);
                        return c.hslLightness < 0.45 ? Qt.hsla(c.hslHue, c.hslSaturation, 0.55, 1) : c;
                    }
                    color: chipMa.containsMouse ? view.sys.pk.controlHover : view.sys.pk.control
                    Rectangle {
                        anchors.fill: parent
                        radius: parent.radius
                        visible: chip.logoHex !== ""
                        color: Qt.rgba(chip.logo.r, chip.logo.g, chip.logo.b, chipMa.containsMouse ? 0.30 : 0.22)
                    }
                    Row {
                        id: chipRow
                        anchors.centerIn: parent
                        spacing: 6
                        ZenTagIcon { sys: view.sys; dir: view.tagIconDir; index: view.tagIconIndex; stamp: view.tagIconStamp; tag: view.activeTag; size: 16; anchors.verticalCenter: parent.verticalCenter }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: view.activeTag ? view.activeTag.name : ""
                            color: view.sys.colFg
                            font { family: view.sys.fontFam; pixelSize: 12; bold: true }
                        }
                    }
                    MouseArea {
                        id: chipMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { view.dropTag(); input.forceActiveFocus(); }
                    }
                }
                TextField {
                    id: input
                    focus: true
                    Layout.fillWidth: true
                    placeholderText: view.claude ? "Send to AI: search or address" : view.activeTag ? "Search " + view.activeTag.name : view.newTab ? "New tab: search or address" : "Search or address  ·  @ for a site"
                    color: view.sys.colFg
                    placeholderTextColor: view.sys.colMuted
                    selectionColor: view.sys.pk.selectionAccent
                    selectedTextColor: view.sys.colFg
                    font { family: view.sys.fontFam; pixelSize: 13 }
                    background: null
                    onTextEdited: { view.edited = true; view.query = text; }
                    onTextChanged: if (!view.edited) view.query = text

                    Keys.onDownPressed: view.move(1)
                    Keys.onUpPressed: view.move(-1)
                    Keys.onTabPressed: {
                        var r = view.rows[view.index];
                        if (r && r.type === "tag") view.setTag(r.tag, "");
                        else view.move(1);
                    }
                    Keys.onBacktabPressed: view.move(-1)
                    Keys.onEscapePressed: view.sys.collapse()
                    // Ctrl+Shift on its own (either order) toggles Claude mode, on release, so
                    // Ctrl+Shift+arrows (select by word) and the like don't
                    property bool chord: false
                    Keys.onReleased: event => {
                        if (input.chord && (event.key === Qt.Key_Shift || event.key === Qt.Key_Control)) {
                            input.chord = false;
                            view.toggleClaude();
                        }
                    }
                    Keys.onPressed: event => {
                        if ((event.key === Qt.Key_Shift && (event.modifiers & Qt.ControlModifier))
                            || (event.key === Qt.Key_Control && (event.modifiers & Qt.ShiftModifier))) {
                            input.chord = true;
                            return;
                        }
                        input.chord = false;
                        if (event.key === Qt.Key_Backspace && view.activeTag && input.cursorPosition === 0 && !input.selectedText) {
                            view.dropTag();
                            event.accepted = true;
                            return;
                        }
                        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                            view.launch(event.modifiers & (Qt.AltModifier | Qt.ControlModifier));
                            event.accepted = true;
                        }
                    }
                }
                Item {
                    // Claude mode: dim off, orange on (spins once when turned on); click toggles
                    Layout.preferredWidth: 24
                    Layout.preferredHeight: 24
                    Shape {
                        id: claudeLogo
                        anchors.centerIn: parent
                        width: 16; height: 16
                        antialiasing: true
                        preferredRendererType: Shape.CurveRenderer
                        RotationAnimation on rotation { id: claudeSpin; running: false; from: 0; to: 360; duration: 650; easing.type: Easing.BezierSpline; easing.bezierCurve: PkMotion.curve }
                        ShapePath {
                            scale: Qt.size(16 / 24, 16 / 24)
                            strokeWidth: -1
                            strokeColor: "transparent"
                            fillColor: view.claude ? "#d97757" : (claudeMa.containsMouse ? view.sys.pk.muted : view.sys.pk.faint)
                            Behavior on fillColor { ColorAnimation { duration: 200 } }
                            PathSvg { path: "m4.7144 15.9555 4.7174-2.6471.079-.2307-.079-.1275h-.2307l-.7893-.0486-2.6956-.0729-2.3375-.0971-2.2646-.1214-.5707-.1215-.5343-.7042.0546-.3522.4797-.3218.686.0608 1.5179.1032 2.2767.1578 1.6514.0972 2.4468.255h.3886l.0546-.1579-.1336-.0971-.1032-.0972L6.973 9.8356l-2.55-1.6879-1.3356-.9714-.7225-.4918-.3643-.4614-.1578-1.0078.6557-.7225.8803.0607.2246.0607.8925.686 1.9064 1.4754 2.4893 1.8336.3643.3035.1457-.1032.0182-.0728-.164-.2733-1.3539-2.4467-1.445-2.4893-.6435-1.032-.17-.6194c-.0607-.255-.1032-.4674-.1032-.7285L6.287.1335 6.6997 0l.9957.1336.419.3642.6192 1.4147 1.0018 2.2282 1.5543 3.0296.4553.8985.2429.8318.091.255h.1579v-.1457l.1275-1.706.2368-2.0947.2307-2.6957.0789-.7589.3764-.9107.7468-.4918.5828.2793.4797.686-.0668.4433-.2853 1.8517-.5586 2.9021-.3643 1.9429h.2125l.2429-.2429.9835-1.3053 1.6514-2.0643.7286-.8196.85-.9046.5464-.4311h1.0321l.759 1.1293-.34 1.1657-1.0625 1.3478-.8804 1.1414-1.2628 1.7-.7893 1.36.0729.1093.1882-.0183 2.8535-.607 1.5421-.2794 1.8396-.3157.8318.3886.091.3946-.3278.8075-1.967.4857-2.3072.4614-3.4364.8136-.0425.0304.0486.0607 1.5482.1457.6618.0364h1.621l3.0175.2247.7892.522.4736.6376-.079.4857-1.2142.6193-1.6393-.3886-3.825-.9107-1.3113-.3279h-.1822v.1093l1.0929 1.0686 2.0035 1.8092 2.5075 2.3314.1275.5768-.3218.4554-.34-.0486-2.2039-1.6575-.85-.7468-1.9246-1.621h-.1275v.17l.4432.6496 2.3436 3.5214.1214 1.0807-.17.3521-.6071.2125-.6679-.1214-1.3721-1.9246L14.38 17.959l-1.1414-1.9428-.1397.079-.674 7.2552-.3156.3703-.7286.2793-.6071-.4614-.3218-.7468.3218-1.4753.3886-1.9246.3157-1.53.2853-1.9004.17-.6314-.0121-.0425-.1397.0182-1.4328 1.9672-2.1796 2.9446-1.7243 1.8456-.4128.164-.7164-.3704.0667-.6618.4008-.5889 2.386-3.0357 1.4389-1.882.929-1.0868-.0062-.1579h-.0546l-6.3385 4.1164-1.1293.1457-.4857-.4554.0608-.7467.2307-.2429 1.9064-1.3114Z" }
                        }
                    }
                    MouseArea {
                        id: claudeMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { view.toggleClaude(); input.forceActiveFocus(); }
                    }
                }
            }
        }

        // ------------------------------------------------------------ results
        ListView {
            id: list
            layer.enabled: list.contentHeight > list.height + 1   // the kit's scroll fade (build 10)
            layer.effect: PkScrollFade { flick: list }
            Layout.topMargin: -8               // the rows run up to the box above and down to the island's edge
            Layout.bottomMargin: -view.sys.pk.inset
            header: Item { width: 1; height: 8 }
            footer: Item { width: 1; height: view.sys.pk.inset }
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(view.rows.length, view.maxRows) * 46 + 8 + view.sys.pk.inset
            visible: view.rows.length > 0
            clip: true
            model: view.rows
            currentIndex: view.index
            boundsBehavior: Flickable.DragAndOvershootBounds
            PkRubber {}
            spacing: 2

            delegate: PkSquircle {
                id: row
                required property var modelData
                required property int index
                width: list.width
                height: 44
                radius: view.boxR
                color: index === view.index || rowMa.containsMouse ? view.sys.pk.hover : view.sys.pk.veil(0)   // hover wash (BUILD-SPEC "HOVER vs SELECTED"): the keyboard row reads as hovered
                Behavior on color { ColorAnimation { duration: PkMotion.hover } }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: view.sys.pk.side   // icon column at 24, text column at 56
                    anchors.rightMargin: view.sys.pk.side
                    spacing: view.sys.pk.rowText - 18

                    Item {
                        Layout.preferredWidth: 18
                        Layout.preferredHeight: 18
                        // the site's icon (panacea-dock.uc.js caches them), else a glyph
                        ZenTagIcon {
                            sys: view.sys
                            dir: view.tagIconDir; index: view.tagIconIndex; stamp: view.tagIconStamp
                            anchors.centerIn: parent
                            visible: !!row.modelData.tag
                            tag: row.modelData.tag || null
                            size: 16
                        }
                        Image {
                            id: fav
                            anchors.centerIn: parent
                            width: 16; height: 16
                            sourceSize: Qt.size(32, 32)
                            smooth: true
                            source: view.iconFor(row.modelData)
                            visible: status === Image.Ready
                        }
                        Text {
                            anchors.centerIn: parent
                            visible: !fav.visible && !row.modelData.tag
                            text: view.glyphFor(row.modelData.type)
                            color: row.modelData.type === "tab" ? view.sys.colFg : view.sys.colMuted
                            font { family: view.sys.fontFam; pixelSize: 15 }
                        }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0
                        Text {
                            Layout.fillWidth: true
                            text: view.titleFor(row.modelData)
                            color: view.sys.colFg
                            elide: Text.ElideRight
                            textFormat: Text.PlainText
                            font { family: view.sys.fontFam; pixelSize: 13; bold: row.index === view.index }
                        }
                        Text {
                            Layout.fillWidth: true
                            visible: text.length > 0
                            text: view.subFor(row.modelData)
                            color: view.sys.colMuted
                            elide: Text.ElideRight
                            textFormat: Text.PlainText
                            font { family: view.sys.fontFam; pixelSize: 10 }
                        }
                    }
                    Text {
                        visible: row.index === view.index
                        text: row.modelData.type === "tag" ? "tab " + String.fromCodePoint(0xF0312) : "󰌑"
                        color: view.sys.colMuted
                        font { family: view.sys.fontFam; pixelSize: 12 }
                    }
                }

                MouseArea {
                    id: rowMa
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                    cursorShape: Qt.PointingHandCursor
                    onEntered: { view.index = row.index; view.picked = true; }
                    onClicked: mouse => view.launch(mouse.button === Qt.MiddleButton)
                }
            }
        }
    }
}
