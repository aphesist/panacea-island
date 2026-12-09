#!/usr/bin/env python3
"""One file picker for Panacea, inside the island: the chat's paperclip and
other apps' Open/Save dialogs (via panacea-portal.py) morph the island into
its file manager in picker mode, instead of a window Hyprland tiles behind it.

Patches shell.qml (picker state, an IPC entry point, the files page) and
FilesView.qml (a "cancelled" signal). All-or-nothing and idempotent; keeps
*.pristine copies so a newer patch version upgrades cleanly. If Panacea moved
any anchor, nothing is changed and apps keep the GTK dialog (the backend falls
back on its own). Re-run by panacea-portal-patch.path after Panacea updates.
"""
import os, sys

D = os.path.expanduser("~/.config/panacea")
VERSION = "v152"
TAG_PREFIX = "// panacea-local portal patch "
TAG = TAG_PREFIX + VERSION

def _zc(text):
    """every plain rounded surface becomes a PkSquircle (screens/mod_zcorners.py, ui/DESIGN.md "Corners")."""
    import importlib.util as _u
    _p = os.path.join(os.path.dirname(os.path.abspath(__file__)), "screens", "mod_zcorners.py")
    _s = _u.spec_from_file_location("mod_zcorners", _p); _m = _u.module_from_spec(_s); _s.loader.exec_module(_m)
    return _m.convert(text)[0]


SHELL = [
    ("    signal chatFilesPicked(var paths)\n",
     "    signal chatFilesPicked(var paths)\n"
     "    " + TAG + r""": one file picker, inside the island.
    // The chat's paperclip and other apps' Open/Save dialogs (panacea-portal.py)
    // morph the island into its file manager instead of opening a window that
    // Hyprland would tile behind the island.
    property var islandPick: null          // {kind: "chat"|"portal", multiple, directory, save, name, folder, accept, id}
    property var pendingChatAttach: []     // ChatView's attachments while the picker is up
    property string chatDraft: ""          // ...and its unsent text
    readonly property string portalScript: Quickshell.env("HOME") + "/.config/hypr/custom/bin/panacea-portal.py"
    Process { id: portalReplyProc }
    function startIslandPick(spec) {
        if (root.islandPick) root.endIslandPick(false, [], true);
        pageResetTimer.stop();
        root.islandPick = spec;
        root.page = "files"; root.expanded = true; root.holdOpen = true;
    }
    // quiet: the island was dismissed, so don't reopen the chat
    function endIslandPick(ok, paths, quiet) {
        var p = root.islandPick; if (!p) return;
        root.islandPick = null;
        if (p.kind === "chat") {
            if (ok) root.pendingChatAttach = (root.pendingChatAttach || []).concat(paths || []);
            if (!quiet) { root.page = "chat"; root.expanded = true; root.holdOpen = true; }
        } else {
            portalReplyProc.command = ["python3", "-I", root.portalScript, "--reply", String(p.id),
                                       JSON.stringify({ ok: ok, paths: paths || [] })];
            portalReplyProc.running = true;
            if (!quiet) root.collapse();
        }
    }
    Connections {
        target: root
        function onChatFilePickerOpenChanged() {
            if (!root.chatFilePickerOpen) return;
            root.chatFilePickerOpen = false;
            root.startIslandPick({ kind: "chat", multiple: true, accept: "Attach" });
        }
        function onPageChanged() { if (root.islandPick && root.page !== "files") root.endIslandPick(false, [], true); }
        function onExpandedChanged() { if (!root.expanded && root.islandPick) root.endIslandPick(false, [], true); }
    }
"""),
    ('        function chat(): void { root.page = "chat"; root.expanded = true; root.holdOpen = true; }\n',
     '        function chat(): void { root.page = "chat"; root.expanded = true; root.holdOpen = true; }\n'
     "        function pickFile(spec: string): void {   " + TAG + "\n"
     "            var s; try { s = JSON.parse(spec); } catch (e) { return; }\n"
     "            s.kind = \"portal\";\n"
     "            root.startIslandPick(s);\n"
     "        }\n"),
    # the approval toast's green check / red cross circles -> flat Deny / Allow pills
    ("""                        width: 30; height: 30; radius: 15
                        color: modelData.action === "panacea-allow" ? "#305f46" : "#643f45"
                        Text { anchors.centerIn: parent; text: modelData.label; color: modelData.action === "panacea-allow" ? "#9be0b1" : "#f0b3b6"; font { pixelSize: 17; bold: true } }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.replyAgentApproval(modelData.action) }
""", """                        // """ + TAG + """: the kit's buttons (Allow = primary, Deny = secondary), like the chat's approval card
                        width: 76; height: apBtn.height; color: "transparent"
                        PkButton { id: apBtn; sys: root; small: true; width: parent.width
                                   kind: modelData.action === "panacea-allow" ? "primary" : "secondary"
                                   text: kind === "primary" ? "Allow" : "Deny"
                                   onClicked: root.replyAgentApproval(modelData.action) }
"""),
    # The toast's icon. Claude's approval cards get the pixel Claude from the
    # chat instead: no tile behind it, bigger, and animated (it waves for your
    # attention). Taller approval cards also centre the icon vertically.
    ("""                Layout.preferredWidth: 34
                Layout.preferredHeight: 34
                Layout.alignment: Qt.AlignTop
                radius: 10
                color: root.notifUrgent ? Qt.rgba(1, 0.27, 0.27, 0.18)
                                        : Qt.rgba(1, 1, 1, 0.08)
""", """                // """ + TAG + """
                readonly property bool claude: root.notifApp === "Panacea Claude"
                Layout.preferredWidth: claude ? 44 : 34
                Layout.preferredHeight: claude ? 40 : 34
                Layout.alignment: root.approvalToast ? Qt.AlignVCenter : Qt.AlignTop
                radius: 10
                color: claude ? "transparent"
                     : root.notifUrgent ? Qt.rgba(1, 0.27, 0.27, 0.18)
                                        : Qt.rgba(1, 1, 1, 0.08)
"""),
    ("""                    visible: source != "" && status === Image.Ready
""", """                    visible: source != "" && status === Image.Ready && !parent.claude
"""),
    ("""                    visible: !toastIcon.visible
""", """                    visible: !toastIcon.visible && !parent.claude
"""),
    ("""                    font { family: root.fontFam; pixelSize: root.iconSize - 1 }
                }
            }
""", """                    font { family: root.fontFam; pixelSize: root.iconSize - 1 }
                }
                // the pixel Claude, asking for you: arms wave in turn, feet tap, it blinks
                Item {
                    id: toastCritter
                    visible: parent.claude
                    anchors.centerIn: parent
                    readonly property int px: 4
                    property int frame: 0          // 0 left arm up, 1 rest, 2 right arm up, 3 rest
                    property bool blink: false
                    readonly property var frames: [
                        ["..XXXXXXX..", "XXXXXXXXX..", "XXXEXXXEX..", "..XXXXXXXXX", "..XXXXXXXXX", "..XXXXXXX..", "..X.X.X.X.."],   // left arm up
                        ["..XXXXXXX..", "..XXXXXXX..", "..XEXXXEX..", "XXXXXXXXXXX", "XXXXXXXXXXX", "..XXXXXXX..", ".X.X.X.X..."],   // rest
                        ["..XXXXXXX..", "..XXXXXXXXX", "..XEXXXEXXX", "XXXXXXXXX..", "XXXXXXXXX..", "..XXXXXXX..", "..X.X.X.X.."],   // right arm up
                        ["..XXXXXXX..", "..XXXXXXX..", "..XEXXXEX..", "XXXXXXXXXXX", "XXXXXXXXXXX", "..XXXXXXX..", ".X.X.X.X..."]]   // rest
                    readonly property var rows: frames[frame]
                    width: 11 * px; height: 7 * px
                    Timer { interval: 260; repeat: true; running: toastCritter.visible
                            onTriggered: toastCritter.frame = (toastCritter.frame + 1) % 4 }
                    Timer { interval: 2600; repeat: true; running: toastCritter.visible
                            onTriggered: { toastCritter.blink = true; critterUnblink.restart(); } }
                    Timer { id: critterUnblink; interval: 150; onTriggered: toastCritter.blink = false }
                    Grid {
                        columns: 11
                        y: toastCritter.frame % 2 === 0 ? -2 : 0     // a little hop on each wave
                        Behavior on y { NumberAnimation { duration: 120; easing.type: Easing.OutQuad } }
                        Repeater {
                            model: 77
                            Rectangle {
                                required property int index
                                readonly property string ch: toastCritter.rows[Math.floor(index / 11)].charAt(index % 11)
                                width: toastCritter.px; height: toastCritter.px
                                color: ch === "." ? "transparent"
                                     : ch === "E" && !toastCritter.blink ? "#141414" : "#d97757"
                            }
                        }
                    }
                }
            }
"""),
    # the island's chat tab is Claude's: "Claude" and its logo
    ('{page:"chat", title:root.tr("Чат"), icon:0xF0181}', '{page:"chat", title:"AI", icon:0xF0181}, {page:"zentab", title:"Zen", icon:0xF059F}'),
    ("""IslandTabIcon { anchors.verticalCenter: parent.verticalCenter; width: 19; height: 19; kind: modelData.page === "main" ? "home" : "chat"; tint: root.page === modelData.page ? root.colFg : root.colMuted }""", """IslandTabIcon { anchors.verticalCenter: parent.verticalCenter; width: 19; height: 19; kind: modelData.page === "main" ? "home" : "chat"; tint: root.page === modelData.page ? root.colFg : root.colMuted
                                        visible: modelData.page === "chat" && tabClaudeLogo.status !== Image.Ready }
                        // """ + TAG + """: Home is the filled house, like the Zen-only bar's strip
                        Text { visible: modelData.page === "main"; anchors.verticalCenter: parent.verticalCenter
                               width: 19; horizontalAlignment: Text.AlignHCenter
                               text: String.fromCodePoint(0xF02DC); color: root.page === modelData.page ? root.colFg : root.colMuted
                               font { family: root.fontFam; pixelSize: 18 } }
                        // """ + TAG + """: the chat tab is Claude's (panacea-claude-bridge): its logo, white like the rest
                        Image { id: tabClaudeLogo; visible: modelData.page === "chat" && status === Image.Ready
                                anchors.verticalCenter: parent.verticalCenter; width: 17; height: 17
                                sourceSize: Qt.size(68, 68); fillMode: Image.PreserveAspectFit; smooth: true; mipmap: true
                                source: "file://" + Quickshell.env("HOME") + "/.config/panacea-claude/claude-logo.svg"
                                opacity: root.page === modelData.page ? 1 : 0.55 }
                        // """ + TAG + """: the Zen tab: Zen's circles, white
                        Image { visible: modelData.page === "zentab" && status === Image.Ready
                                anchors.verticalCenter: parent.verticalCenter; width: 17; height: 17
                                sourceSize: Qt.size(68, 68); fillMode: Image.PreserveAspectFit; smooth: true; mipmap: true
                                source: Qt.resolvedUrl("zen-logo.svg")
                                opacity: root.page === modelData.page ? 1 : 0.55 }"""),
    # tab switches ease instead of jumping: the active tab widens while its fill fades in,
    # the old one narrows and fades, the label fades (content stays put: the icon keeps
    # the same inset either way, so nothing slides under it)
    ("""                    width: root.page === modelData.page ? tabText.implicitWidth + 48 : 40
                    height: 34; radius: 17
                    color: root.page === modelData.page ? Qt.rgba(1,1,1,0.12) : "transparent"
                    Row {
                        anchors.centerIn: parent; spacing: 8""", """                    width: root.page === modelData.page ? tabText.implicitWidth + 48 : 40
                    height: 34; radius: 17; clip: true   // """ + TAG + """: animated tabs
                    color: root.page === modelData.page ? root.pk.selected : root.pk.veil(0)   // v107: the kit's selected
                    Behavior on width { enabled: !root.noMotion; NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
                    Behavior on color { ColorAnimation { duration: 240; easing.type: Easing.OutCubic } }
                    Row {
                        anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter
                        anchors.leftMargin: (40 - (children.length ? children[0].width : 19)) / 2 + (modelData.page === "main" ? 0 : 1)
                        spacing: 8"""),
    ("visible: root.page === modelData.page; text: modelData.title;",
     "opacity: root.page === modelData.page ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }\n                               text: modelData.title;"),
    # the page itself slides in from the side of the tab you picked, fading in
    ("            onLoaded: if (item) item.forceActiveFocus()\n",
     """            onLoaded: { if (item) item.forceActiveFocus(); pageEnter(); }   """ + TAG + """: page slide
            readonly property var tabRank: ({ main: 0, chat: 1, zentab: 2, discord: 3, vpn: 4 })
            property string lastTabPage: ""
            onActiveChanged: if (!active) lastTabPage = ""
            transform: Translate { id: pageSlide }
            NumberAnimation { id: pageSlideAnim; target: pageSlide; property: "x"; to: 0; duration: 300; easing.type: Easing.OutCubic }
            NumberAnimation { id: pageFadeAnim; property: "opacity"; from: 0; to: 1; duration: 240; easing.type: Easing.OutCubic }
            function pageEnter() {
                var r = tabRank[root.page], q = tabRank[lastTabPage];
                if (item && r !== undefined && q !== undefined && r !== q && !root.noMotion) {
                    pageSlide.x = (r > q ? 1 : -1) * 24; pageSlideAnim.restart();
                    item.opacity = 0; pageFadeAnim.target = item; pageFadeAnim.restart();
                }
                lastTabPage = r !== undefined ? root.page : "";
            }
"""),
    # Mullvad: its own page (MullvadView.qml, from vpn-patch.py), no notification after
    # every toggle (the island shows the state), the country button opens the page
    # (right-click toggles), and the button shows the Mullvad exit country
    ('    property string vpnCountryName: ""\n',
     '    property string vpnCountryName: ""\n'
     '    readonly property bool vpnIsMullvad: /mullvad/i.test(cfg.vpnPreferredClient || "")   ' + TAG + ': Mullvad page\n'
     '    property bool zenNewTab: false   // the Zen search page opens a new tab\n'
     '    property bool vpnClassic: false   // "Change VPN client" shows Panacea\'s own page\n'
     '    Connections { target: root; function onPageChanged() { if (root.page !== "vpn") root.vpnClassic = false; } }\n'),
    ('            if (d.clientState) { root.vpnClientState = d.clientState; root.vpnConnected = d.clientState === "connected"; }\n            else if (!root.cfg.vpnPreferredClient)',
     '            if (d.clientState) { root.vpnClientState = d.clientState; root.vpnConnected = d.clientState === "connected"; }\n'
     '            if (d.countryCode) { root.vpnCountry = d.countryCode; root.vpnCountryName = d.country || ""; }\n'
     '            else if (root.vpnIsMullvad && d.clientState === "disconnected" && root.vpnCountry !== "--" && !vpnGeo.running && !vpnGeoDelay.running) vpnGeoDelay.restart();\n'
     '            if (d.clientState) {}\n            else if (!root.cfg.vpnPreferredClient)'),
    ('                root.announceVpnChange(d.action || root.vpnQuickAction);\n',
     '                if (root.vpnIsMullvad) root.refreshVpnStatus(); else root.announceVpnChange(d.action || root.vpnQuickAction);\n'),
    ('if (mouse.button === Qt.RightButton || (!root.cfg.vpnPreferred && !root.cfg.vpnPreferredClient)) { root.page = "vpn"; root.holdOpen = true; }\n                    else root.togglePreferredVpn();',
     'if (root.vpnIsMullvad ? mouse.button !== Qt.RightButton : (mouse.button === Qt.RightButton || (!root.cfg.vpnPreferred && !root.cfg.vpnPreferredClient))) { root.page = "vpn"; root.holdOpen = true; }\n                    else root.togglePreferredVpn();'),
    ('        Component { id: vpnComp; VpnView { sys: root } }\n',
     '        Component { id: vpnComp; Loader {\n'
     '            function goBack() { return !!(item && typeof item.goBack === "function" && item.goBack()); }\n'
     '            onLoaded: item.forceActiveFocus()\n'
     '            sourceComponent: root.vpnIsMullvad && !root.vpnClassic && Qt.resolvedUrl("MullvadView.qml") ? mullvadPage : classicVpnPage } }\n'
     '        Component { id: mullvadPage; MullvadView { sys: root } }\n'
     '        Component { id: classicVpnPage; VpnView { sys: root } }\n'),
    # the task manager (TasksView.qml): a large centred page like the explorer, opened by
    # `qs ipc call pill tasks` (Super+Shift+Esc)
    ('                     || page === "files" || page === "media")',
     '                     || page === "files" || page === "media" || page === "tasks")   ' + TAG + ': task manager'),
    ('        var want = page === "files" ? Math.round((screen ? screen.width : 1920) * 0.78)\n',
     '        var want = page === "tasks" ? Math.round((screen ? screen.width : 1920) * 0.66)   ' + TAG + '\n'
     '                 : page === "files" ? Math.round((screen ? screen.width : 1920) * 0.78)\n'),
    ('                           : root.page === "files"    ? filesComp\n',
     '                           : root.page === "tasks"    ? tasksComp   ' + TAG + '\n'
     '                           : root.page === "zen"      ? zenComp   ' + TAG + ': Zen search\n'
     '                           : root.page === "zentab"   ? zenTabComp   ' + TAG + ': the Zen tab\n'
     '                           : root.page === "files"    ? filesComp\n'),
    ('        Component { id: chatComp; ChatView { sys: root } }\n',
     '        Component { id: chatComp; ChatView { sys: root } }\n'
     '        Component { id: tasksComp; TasksView { sys: root } }   ' + TAG + '\n'
     '        Component { id: zenComp; ZenSearchView { sys: root } }   ' + TAG + ': Zen search\n'
     '        Component { id: zenTabComp; ZenTabView { sys: root } }   ' + TAG + ': the Zen tab\n'),
    ('        function files(): void { root.togglePage("files"); }\n',
     '        function files(): void { root.togglePage("files"); }\n'
     '        function tasks(): void { root.togglePage("tasks"); }   ' + TAG + ': task manager\n'
     '        // ' + TAG + ': Zen\'s address bar in the island (Panacea for Zen add-on): current tab / new tab\n'
     '        function zen(): void { root.zenNewTab = false; root.togglePage("zen"); }\n'
     '        function zenNew(): void { root.zenNewTab = true; root.togglePage("zen"); }\n'),
    # ---- the activity glow (IslandGlow.qml): settings, sources, the layer, the IPC calls
    ('            property int    animBounce: 79     // перелёт осциллятора, %\n',
     '            property int    animBounce: 79     // перелёт осциллятора, %\n'
     '            // ' + TAG + ': activity glow along the island edge\n'
     '            property bool   glowEnabled: true\n'
     '            property bool   glowClaude: true\n'
     '            property bool   glowVpn: true\n'
     '            property bool   glowAgents: true\n'
     '            property string glowStyle: "standard"\n'
     '            property int    glowLap: 1800\n'
     '            property int    glowIntensity: 70\n'
     '            property bool   cameraDotEnabled: false\n'
     '            property string cameraDotColor: "#30D158"\n'
     '            property string shareGlowColor: ""\n'),
    ('reduceMotion: false, animMove: 230, animFade: 200, animHover: 150, animBounce: 0,',
     'reduceMotion: false, animMove: 230, animFade: 200, animHover: 150, animBounce: 0,\n'
     '        glowEnabled: true, glowClaude: true, glowVpn: true, glowAgents: true, glowStyle: "standard", glowLap: 1800, glowIntensity: 70,\n'
     '        cameraDotEnabled: false, cameraDotColor: "#30D158", shareGlowColor: "",'),
    ('    property string vpnQuickAction: ""\n',
     '    property string vpnQuickAction: ""\n'
     '    // ' + TAG + ': who lights the island edge right now. Sources, strongest first:\n'
     '    // agents that asked (glow IPC / panacea-glow), Claude while it works, the VPN while it connects.\n'
     '    property var glowExternal: ({})      // id -> { colors: [...], at: ms, until: ms }\n'
     '    property bool claudeWorking: false\n'
     '    property string claudeLab: ""         // the lab that is answering (live.json): the edge glows in ITS colours, never Claude\'s orange for another model\n'
     '    readonly property var claudeGlowColors: ["#f4b28f", "#d97757", "#a8492a"]\n'
     '    readonly property var labGlowColors: ({ gemini: ["#fc413d", "#fbbc04", "#00b95c", "#3186ff"] })\n'
     '    FileView { id: glowClaudeFile; path: Quickshell.env("HOME") + "/.cache/panacea-claude/live.json"; printErrors: false; watchChanges: true; onFileChanged: reload()\n'
     '        onLoaded: { try { var cj = JSON.parse(text()); root.claudeWorking = !!cj.busy; root.claudeLab = String(cj.lab || ""); } catch (e) {} } }\n'
     '    Timer { interval: root.claudeWorking ? 600 : 1500; repeat: true; triggeredOnStart: true; running: root.cfg.glowEnabled && root.cfg.glowClaude\n'
     '            onTriggered: glowClaudeFile.reload(); onRunningChanged: if (!running) root.claudeWorking = false }\n'
     '    Timer { interval: 5000; repeat: true; running: Object.keys(root.glowExternal).length > 0\n'
     '            onTriggered: { var now = Date.now(), e = {}, changed = false;\n'
     '                           for (var k in root.glowExternal) { if (root.glowExternal[k].until > now) e[k] = root.glowExternal[k]; else changed = true; }\n'
     '                           if (changed) root.glowExternal = e; } }\n'
     '    readonly property var glowNow: {\n'
     '        if (!cfg.glowEnabled) return null;\n'
     '        if (cfg.glowAgents) {\n'
     '            var best = null;\n'
     '            for (var k in glowExternal) if (!best || glowExternal[k].at > best.at) best = glowExternal[k];\n'
     '            if (best) return best.colors;\n'
     '        }\n'
     '        // the Panacea orb (Settings > AI "orb for every model", or a lab without its own mark) glows in the accent, like the orb itself\n'
     '        if (cfg.glowClaude && claudeWorking && (pk.prefs.adapter.aiOrbOnly || ["", "claude", "grok", "gemini", "openai", "copilot"].indexOf(claudeLab) < 0)) return pk.aiGlowColors;\n'
     '        if (cfg.glowClaude && claudeWorking) return (claudeLab === "" || claudeLab === "claude") ? claudeGlowColors : (labGlowColors[claudeLab] || ["#ffffff", "#e8e8e8", "#bdbdbd"]);\n'
     '        if (cfg.glowVpn && vpnBusy) return ["#ffffff", "#e8e8e8", "#bdbdbd"];\n'
     '        return null;\n'
     '    }\n'
     '    property var glowLast: ["#ffffff"]   // keeps its colour while it fades out\n'
     '    onGlowNowChanged: if (glowNow) glowLast = glowNow\n'
     '    function glowStart(id, colors, ttl) {\n'
     '        var list = String(colors || "").split(/[ ,]+/).filter(function (c) { return /^#?[0-9a-fA-F]{6}$/.test(c); })\n'
     '                       .map(function (c) { return c.charAt(0) === "#" ? c : "#" + c; }).slice(0, 4);\n'
     '        if (!list.length) list = ["#ffffff"];\n'
     '        var e = Object.assign({}, glowExternal);\n'
     '        e[String(id || "agent")] = { colors: list, at: Date.now(), until: Date.now() + Math.max(5, ttl || 900) * 1000 };\n'
     '        glowExternal = e;\n'
     '    }\n'
     '    function glowStop(id) { var e = Object.assign({}, glowExternal); delete e[String(id)]; glowExternal = e; }\n'),
    # the glow sits on the island's outline (not inside it): beside the flare corners, above the island
    ('        opacity: root.cornersOn ? 1 : 0\n        Behavior on opacity { NumberAnimation { duration: root.animFast } }\n    }\n}\n',
     '        opacity: root.cornersOn ? 1 : 0\n        Behavior on opacity { NumberAnimation { duration: root.animFast } }\n    }\n\n'
     '    // ' + TAG + ': monitor-border share glow, persistent floating side marks (SYSTEM.md 6 & 10), and edge glow\n'
     '    ShareBorderGlow { id: shareGlow; sys: root; z: 980 }\n'
     '    IslandSideMarks { id: sideMarks; sys: root; capsule: capsule; z: 990 }\n'
     '    IslandGlow {\n'
     '        z: 1000; enabled: false\n'
     '        active: root.glowNow !== null && !root.wallsOpen && capsule.visible\n'
     '        colors: root.glowNow || root.glowLast\n'
     '        style: ({ loop: "standard", sweep: "standard", bounce: "pingpong" })[root.cfg.glowStyle] || root.cfg.glowStyle\n'
     '        lap: root.cfg.glowLap; intensity: root.cfg.glowIntensity / 100\n'
     '        still: root.noMotion\n'
     '        cx: capsule.x + root.dragDX; cy: capsule.y + root.dragDY; cw: capsule.width; ch: capsule.height\n'
     '        rTL: capsule.topLeftRadius; rTR: capsule.topRightRadius\n'
     '        rBL: capsule.bottomLeftRadius; rBR: capsule.bottomRightRadius\n'
     '        attached: root.pillAtTop && !root.pillSide && root.cornersOn && !root.settingsMode\n'
     '        flare: root.cornerR\n'
     '    }\n}\n'),
    ('                anchors.fill: parent; anchors.margins: -3; visible: root.vpnBusy\n',
     '                anchors.fill: parent; anchors.margins: -3; visible: root.vpnBusy && !root.cfg.pkHome && !(root.cfg.glowEnabled && root.cfg.glowVpn)   ' + TAG + ': the glow shows it (v59: not on the kit Home)\n'),
    ('        function files(): void { root.togglePage("files"); }\n',
     '        function files(): void { root.togglePage("files"); }\n'
     '        // ' + TAG + ': light the island edge for an agent: glow <id> "<#hex,#hex,#hex>", glowStop <id>\n'
     '        function glow(id: string, colors: string): void { root.glowStart(id, colors, 900); }\n'
     '        function glowStop(id: string): void { root.glowStop(id); }\n'
     '        function vpn(): void { root.togglePage("vpn"); }   // the VPN / Mullvad page\n'),
    # the old windowed chat picker is never opened any more
    ("    active: root.chatFilePickerOpen\n    FloatingWindow {\n    id: chatPickerWindow\n",
     "    active: false   " + TAG + ": replaced by the island picker\n    FloatingWindow {\n    id: chatPickerWindow\n"),
    ("        Component { id: filesComp;    FilesView { sys: root } }\n",
     "        Component { id: filesComp;    Item {   " + TAG + r"""
            id: filesWrap
            readonly property var pick: root.islandPick
            readonly property bool saving: !!(pick && pick.save)
            readonly property bool folders: !!(pick && pick.directory)
            implicitHeight: filesInner.implicitHeight + (pick ? pickBar.height + 12 : 0)
            function accept() {
                if (filesWrap.saving) {
                    var n = nameField.text.trim(); if (!n) return;
                    root.endIslandPick(true, [(filesInner.dir === "/" ? "" : filesInner.dir) + "/" + n]);
                } else if (filesWrap.folders) {
                    root.endIslandPick(true, filesInner.selectedCount > 0 ? filesInner.selectedPaths : [filesInner.dir]);
                } else if (filesInner.selectedCount > 0) {
                    root.endIslandPick(true, filesInner.selectedPaths);
                }
            }
            readonly property bool canAccept: filesWrap.saving ? nameField.text.trim().length > 0
                                             : (filesWrap.folders || filesInner.selectedCount > 0)
            FilesView {
                id: filesInner
                anchors { left: parent.left; right: parent.right; top: parent.top }
                sys: root
                pickerMode: filesWrap.pick !== null
                dir: filesWrap.pick ? String(filesWrap.pick.folder || "") : ""
                onFilePicked: path => {
                    if (filesWrap.saving) nameField.text = path.split("/").pop();
                    else if (!filesWrap.folders) root.endIslandPick(true, [path]);
                }
                onPickCancelled: root.endIslandPick(false, [])
            }
            RowLayout {
                id: pickBar
                visible: filesWrap.pick !== null
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: 34; spacing: 10
                Rectangle {
                    visible: filesWrap.saving
                    Layout.fillWidth: true; Layout.preferredHeight: 34
                    radius: 17; color: Qt.rgba(1, 1, 1, 0.06); border.color: root.colLine; border.width: 1
                    TextInput {
                        id: nameField
                        anchors { fill: parent; leftMargin: 16; rightMargin: 16 }
                        verticalAlignment: TextInput.AlignVCenter
                        text: filesWrap.pick ? String(filesWrap.pick.name || "") : ""
                        color: root.colFg; selectionColor: Qt.rgba(1, 1, 1, 0.25); clip: true
                        font { family: root.fontFam; pixelSize: 13 }
                        Keys.onReturnPressed: filesWrap.accept()
                        Keys.onEscapePressed: root.endIslandPick(false, [])
                    }
                }
                Item { visible: !filesWrap.saving; Layout.fillWidth: true }
                Repeater {
                    model: [{ text: root.tr("Отмена"), accept: false },
                            { text: String((filesWrap.pick && filesWrap.pick.accept) || "") ||
                                    (filesWrap.saving ? "Save" : filesWrap.folders ? "Use this folder" : "Open"), accept: true }]
                    delegate: Rectangle {
                        required property var modelData
                        Layout.preferredWidth: Math.max(112, label.implicitWidth + 36); Layout.preferredHeight: 34
                        radius: 17
                        color: modelData.accept ? root.colFg : Qt.rgba(1, 1, 1, 0.09)
                        opacity: modelData.accept && !filesWrap.canAccept ? 0.4 : 1
                        Text { id: label; anchors.centerIn: parent; text: modelData.text
                               color: modelData.accept ? root.colBg : root.colFg; font.family: root.fontFam }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            enabled: !modelData.accept || filesWrap.canAccept
                            onClicked: modelData.accept ? filesWrap.accept() : root.endIslandPick(false, [])
                        }
                    }
                }
            }
        } }
"""),
]


# ---- Claude tools (v13, v14: auto-start, v16: where its window opens): settings for the browser (Claudezilla) and "Ask Claude about this",
# two configurable shortcuts, and the IPC call the hotkey uses (scripts/custom/ask_claude.sh).
# The Settings > Claude page and the Keys rows come from claude-tools-patch.py.
SHELL += [
    ('            property string bind_pillVault: "SUPER + SHIFT + P"\n',
     '            property string bind_pillVault: "SUPER + SHIFT + P"\n'
     '            // ' + TAG + ': Claude tools (read by bridge.py, ask_claude.sh, hypr/custom/keybindings.lua)\n'
     '            property string bind_claudeChat: "SUPER + C"\n'
     '            property string bind_askClaude: "SUPER + SHIFT + C"\n'
     '            property bool   claudeBrowser: true\n'
     '            property string claudeBrowserAsk: "actions"   // actions | all | none\n'
     '            property bool   claudeBrowserAutostart: true   // start Claude\'s Zen (claude-zen-sandbox) when needed\n'
     '            property string claudeBrowserPlace: "desktop"  // desktop (workspace 10) | hidden | current\n'
     '            property string claudeBrowserMode: "space"     // space (a Space in your own Zen) | profile (claude-zen-sandbox)\n'
     '            property string askSource: "auto"             // auto | region | selection\n'
     '            property string askThen: "wait"               // wait | explain\n'),
    ('        pillVault:      "SUPER + SHIFT + P",\n',
     '        pillVault:      "SUPER + SHIFT + P",\n'
     '        claudeChat:     "SUPER + C",            ' + TAG + '\n'
     '        askClaude:      "SUPER + SHIFT + C",\n'),
    ('        clock12: false, clockSeconds: false, clockWeekday: true,\n',
     '        claudeBrowser: true, claudeBrowserAsk: "actions", claudeBrowserAutostart: true, claudeBrowserPlace: "desktop", claudeBrowserMode: "space", askSource: "auto", askThen: "wait",   ' + TAG + '\n'
     '        clock12: false, clockSeconds: false, clockWeekday: true,\n'),
    ('    property string chatDraft: ""          // ...and its unsent text\n',
     '    property string chatDraft: ""          // ...and its unsent text\n'
     '    property bool chatAskSend: false       // "Ask Claude about this": send it right away\n'
     '    property int chatAskRev: 0             // bumped per request, so an open chat takes it too\n'),
    ('        function chat(): void { root.page = "chat"; root.expanded = true; root.holdOpen = true; }\n',
     '        function chat(): void { root.page = "chat"; root.expanded = true; root.holdOpen = true; }\n'
     '        // ' + TAG + ': "Ask Claude about this": {"files": [...], "draft": "...", "send": bool}\n'
     '        function askAbout(spec: string): void {\n'
     '            var s; try { s = JSON.parse(spec); } catch (e) { return; }\n'
     '            if (root.islandPick) root.endIslandPick(false, [], true);\n'
     '            root.pendingChatAttach = (root.pendingChatAttach || []).concat(s.files || []);\n'
     '            if (s.draft) root.chatDraft = String(s.draft);\n'
     '            root.chatAskSend = !!s.send;\n'
     '            root.chatAskRev++;\n'
     '            root.page = "chat"; root.expanded = true; root.holdOpen = true;\n'
     '        }\n'),
]


# ---- Zen-only mode (v19): Zen alone on the island's screen (floating windows aside) turns
# the collapsed island into Zen's address bar (ZenBar.qml), opening the search in place, and
# tells Zen to hide its dock ($XDG_RUNTIME_DIR/panacea-zen-solo, read by panacea-dock.uc.js,
# which also sends Zen's address-bar keys here: `ipc call pill zenBar` / `zenBarNew`).
SHELL += [
    ('(root.page === "main" || root.page === "chat" || root.page === "vpn")',
     '(root.page === "main" || root.page === "chat" || root.page === "zentab" || root.page === "vpn")', "all"),
    ('    property bool zenNewTab: false   // the Zen search page opens a new tab\n',
     '    property bool zenNewTab: false   // the Zen search page opens a new tab\n'
     '    // ' + TAG + r''': Zen-only mode
    property bool zenSolo: false
    readonly property int zenBarW: Math.round(Math.min((screen ? screen.width : 1920) * 0.4, 720) / 2) * 2
    readonly property bool zenBarShown: zenSolo && !expanded && !settingsMode && !pillSide && !pillHidden && !wallsOpen
        && !toastActive && !osdActive && !btToastActive && !wifiToastActive && !acToastActive
        && !recPickActive && !voxActive && !fileOverIsland
    property var zenTab: ({})              // Zen's active tab {url, title, host} (panacea-dock.uc.js)
    function zenOpenIsland(pg) { pageResetTimer.stop(); page = pg || "main"; expanded = true; holdOpen = pg === "chat"; }
    function zenOpenSearch(nt) { zenNewTab = !!nt; pageResetTimer.stop(); page = "zen"; expanded = true; holdOpen = true; }
    Process {
        id: zenSoloProc
        property bool again: false
        command: ["sh", "-c", "hyprctl -j clients; echo; echo @@; hyprctl -j monitors"]
        stdout: StdioCollector { onStreamFinished: root.zenSoloParse(text) }
        onExited: if (again) { again = false; running = true; }
    }
    function zenSoloCheck() { if (zenSoloProc.running) zenSoloProc.again = true; else zenSoloProc.running = true; }
    function zenSoloParse(text) {
        var parts = text.split("\n@@\n"), cl, mons;
        try { cl = JSON.parse(parts[0]); mons = JSON.parse(parts[1]); } catch (e) { return; }
        var name = root.screen ? root.screen.name : "", mon = null, i;
        for (i = 0; i < mons.length; i++) if (mons[i].name === name) mon = mons[i];
        for (i = 0; !mon && i < mons.length; i++) if (mons[i].focused) mon = mons[i];
        var solo = false, running = false;
        for (i = 0; i < cl.length; i++) if (cl[i]["class"] === "zen") running = true;
        root.zenRunning = running;
        if (root.zenMode === "island") {
            // island mode (Zen pref panacea.zen.urlbar = "island"): the bar shows whenever Zen
            // is the focused window on this screen, tiled or floating, alone or not - and on the
            // desktop you're looking at: an empty desktop leaves Zen "last focused", not focused (v51)
            var onWs = mon && mon.activeWorkspace && !(mon.specialWorkspace && mon.specialWorkspace.id);
            for (i = 0; onWs && i < cl.length; i++) {
                var f = cl[i];
                if (f["class"] === "zen" && f.focusHistoryID === 0 && f.mapped && !f.hidden && f.monitor === mon.id
                    && f.workspace && f.workspace.id === mon.activeWorkspace.id) solo = true;
            }
        } else if (mon && mon.activeWorkspace && !(mon.specialWorkspace && mon.specialWorkspace.id)) {
            var n = 0, zen = false;
            for (i = 0; i < cl.length; i++) {
                var c = cl[i];
                if (!c.mapped || c.hidden || c.floating || !c.workspace || c.workspace.id !== mon.activeWorkspace.id) continue;
                n++; zen = c["class"] === "zen";
            }
            solo = n === 1 && zen;
        }
        if (solo && !root.zenSolo) { zenTabFile.reload(); zenIconsFile.reload(); }
        root.zenSolo = solo;
    }
    Timer { id: zenSoloDebounce; interval: 40; onTriggered: root.zenSoloCheck() }
    Connections {
        target: Hyprland
        function onRawEvent(ev) {
            if (/^(openwindow|closewindow|movewindow|changefloatingmode|workspace|focusedmon|activespecial|moveworkspace|minimized)/.test(ev.name)
                || (root.zenMode === "island" && /^activewindow$/.test(ev.name)))
                zenSoloDebounce.restart();
        }
    }
    // Zen hides its dock while this says 1; the pid (this shell) lets it ignore a stale file
    Process {
        id: zenSoloWriter
        property bool again: false
        onExited: if (again) { again = false; root.zenSoloWrite(); }
    }
    function zenSoloWrite() {   // the command is set here: a binding would still hold the old value
        if (zenSoloWriter.running) { zenSoloWriter.again = true; return; }
        zenSoloWriter.command = ["sh", "-c", 'printf "%s %s\\n" "$1" "$PPID" > "$XDG_RUNTIME_DIR/panacea-zen-solo"', "_", root.zenSolo ? "1" : "0"];
        zenSoloWriter.running = true;
    }
    onZenSoloChanged: zenSoloWrite()
    // Zen's address-bar mode, from panacea-dock.uc.js: "dock" (the island is the bar only
    // while Zen is alone) or "island" (the island is the bar whenever Zen has focus)
    property string zenMode: "dock"
    onZenModeChanged: zenSoloCheck()
    FileView {
        id: zenModeFile
        path: Quickshell.env("XDG_RUNTIME_DIR") + "/panacea-zen-mode"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root.zenMode = String(text() || "").trim() === "island" ? "island" : "dock"
    }
    Timer { interval: 400; running: true; onTriggered: { root.zenSoloWrite(); root.zenSoloCheck(); } }
    FileView {
        id: zenTabFile
        path: Quickshell.env("XDG_RUNTIME_DIR") + "/panacea-zen-tab.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: { try { root.zenTab = JSON.parse(text()) || ({}); } catch (e) {} }
    }
    // the Zen tab (ZenTabView.qml): pinned and recent tabs, and commands back to Zen
    property bool zenRunning: false
    property var zenTabs: ({})
    FileView {
        id: zenTabsFile
        path: Quickshell.env("XDG_RUNTIME_DIR") + "/panacea-zen-tabs.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: { try { root.zenTabs = JSON.parse(text()) || ({}); } catch (e) {} }
    }
    Connections { target: root; function onPageChanged() { if (root.page === "zentab") zenTabsFile.reload(); } }
    readonly property string zenFocusCmd: "hyprctl dispatch 'hl.dsp.focus({ window = \"class:^(zen)$\" })' >/dev/null 2>&1"
    function zenCmd(cmd, arg) {   // panacea-dock.uc.js picks it up; a switch brings Zen forward
        Quickshell.execDetached(["sh", "-c", 'printf "%s\\n" "$1" > "$XDG_RUNTIME_DIR/panacea-zen-cmd"' + (cmd === "select" ? "; " + zenFocusCmd : ""),
                                 "_", arg ? cmd + " " + arg : cmd]);
        if (cmd === "select") collapse();
    }
    function zenLaunch(args) { Quickshell.execDetached(["zen-browser"].concat(args || [])); collapse(); }
    function zenOpenApp() {
        if (zenRunning) Quickshell.execDetached(["sh", "-c", zenFocusCmd]); else Quickshell.execDetached(["zen-browser"]);
        collapse();
    }
    property var zenIcons: ({})            // site icons {host: file} (panacea-dock.uc.js)
    FileView {
        id: zenIconsFile
        path: Quickshell.env("XDG_RUNTIME_DIR") + "/panacea-zen-icons/index.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: { try { root.zenIcons = JSON.parse(text()) || ({}); } catch (e) {} }
    }
'''),
    # the bar replaces the clock row, the mascot and the hover-to-open
    ('                : root.pillSide  ? capsule.evenUp(Math.max(vertCapsule.implicitHeight + 30,\n',
     '                : root.zenBarShown ? capsule.evenUp(zenBarItem.implicitWidth)   ' + TAG + ': Zen-only mode\n'
     '                : root.pillSide  ? capsule.evenUp(Math.max(vertCapsule.implicitHeight + 30,\n'),
    ('                ? toastCapsule.implicitHeight + 24 : root.pillH\n',
     '                ? toastCapsule.implicitHeight + 24 : root.zenBarShown ? zenBarItem.implicitHeight : root.pillH   ' + TAG + '\n'),
    # the search opened from the bar keeps the bar's width
    ('             : (root.expanded && !root.cfg.pillKeepVisible) ? root.panelW\n',
     '             : (root.expanded && !root.cfg.pillKeepVisible) ? (root.zenSolo && root.page === "zen" ? root.zenBarW : root.panelW)   ' + TAG + '\n'),
    ('            width: (root.settingsMode ? root.settingsW : root.panelW) - 30\n',
     '            width: (root.settingsMode ? root.settingsW : root.zenSolo && root.page === "zen" ? root.zenBarW : root.panelW) - 30   ' + TAG + '\n'),
    ('                     && !root.osdActive && !root.toastActive\n            opacity: root.pillSide ? 0 : (visible ? 1 : 0)\n',
     '                     && !root.osdActive && !root.toastActive && !root.zenBarShown   ' + TAG + '\n            opacity: root.pillSide ? 0 : (visible ? 1 : 0)\n'),
    ('        Mascot { id: mascot; sys: root; anchors.centerIn: parent; z: 10; visible: active && !root.pillSide }\n',
     '        Mascot { id: mascot; sys: root; anchors.centerIn: parent; z: 10; visible: active && !root.pillSide && !root.zenBarShown }   ' + TAG + '\n'),
    ('if (root.toastActive || root.btToastActive || root.wifiToastActive || root.acToastActive || root.recPickActive || root.voxActive) return;',
     'if (root.toastActive || root.btToastActive || root.wifiToastActive || root.acToastActive || root.recPickActive || root.voxActive || root.zenBarShown) return;   ' + TAG),
    ('                     && !root.osdActive && !root.btToastActive && !root.wifiToastActive && !root.acToastActive && !root.recPickActive && !root.voxActive\n            cursorShape: Qt.PointingHandCursor\n            onClicked: capsule.openPanel()\n',
     '                     && !root.osdActive && !root.btToastActive && !root.wifiToastActive && !root.acToastActive && !root.recPickActive && !root.voxActive\n'
     '                     && !root.zenBarShown   ' + TAG + '\n'
     '            cursorShape: Qt.PointingHandCursor\n            onClicked: capsule.openPanel()\n'),
    ('        // ---- свёрнутое: голосовой ввод',
     '        // ' + TAG + ': Zen-only mode, the address bar\n'
     '        ZenBar {\n'
     '            id: zenBarItem\n'
     '            // laid out on the island\'s animated shape, never on its own target size, so nothing\n'
     '            // in it is ever cut by a corner while the island morphs (DESIGN.md, "Morphing")\n'
     '            anchors.top: parent.top\n'
     '            anchors.horizontalCenter: parent.horizontalCenter\n'
     '            width: parent.width\n'
     '            height: parent.height\n'
     '            z: 120\n'
     '            sys: root\n'
     '            visible: opacity > 0.01\n'
     '            // gone in the very frame the island opens (its tabs never meet the island\'s own),\n'
     '            // back only once the island has shrunk to it. Driven by hand: a Behavior would read\n'
     '            // its timings before they switch and linger.\n'
     '            opacity: 0\n'
     '            Component.onCompleted: opacity = root.zenBarShown ? 1 : 0\n'
     '            Connections {\n'
     '                target: root\n'
     '                function onZenBarShownChanged() {\n'
     '                    if (root.zenBarShown) zenBarIn.restart();\n'
     '                    else { zenBarIn.stop(); zenBarItem.opacity = 0; }\n'
     '                }\n'
     '            }\n'
     '            SequentialAnimation {\n'
     '                id: zenBarIn\n'
     '                PauseAnimation { duration: Math.round(root.animMs * 0.55) }\n'
     '                NumberAnimation { target: zenBarItem; property: "opacity"; to: 1; duration: root.animFast; easing.type: Easing.OutCubic }\n'
     '            }\n'
     '        }\n\n'
     '        // ' + TAG + ': a sideways touchpad swipe on the open island changes tab (one per swipe;\n'
     '        // fingers left = the next tab, like a carousel following them). Only sideways scrolls\n'
     '        // are taken; everything else (clicks, vertical scrolling) passes through.\n'
     '        MouseArea {\n'
     '            id: tabSwipe\n'
     '            parent: (root.cfg.pillKeepVisible && root.expanded && !root.settingsMode) ? detachedPanel : capsule\n'
     '            anchors.fill: parent\n'
     '            z: 498\n'
     '            acceptedButtons: Qt.NoButton\n'
     '            readonly property var order: ["main", "chat", "zentab"].concat(root.discordTabShown ? ["discord"] : []).concat(["vpn"])   // v65: Discord while shown\n'
     '            enabled: root.expanded && !root.settingsMode && order.indexOf(root.page) >= 0\n'
     '            property real acc: 0\n'
     '            property bool spent: false\n'
     '            Timer { id: swipeQuiet; interval: 260; onTriggered: { tabSwipe.acc = 0; tabSwipe.spent = false; } }\n'
     '            onWheel: wheel => {\n'
     '                if (root.swipeYield) { wheel.accepted = false; return; }   // v59: a carousel under the pointer takes them\n'
     '                var dx = wheel.pixelDelta.x !== 0 ? wheel.pixelDelta.x : wheel.angleDelta.x / 4;\n'
     '                var dy = wheel.pixelDelta.y !== 0 ? wheel.pixelDelta.y : wheel.angleDelta.y / 4;\n'
     '                if (Math.abs(dx) <= Math.abs(dy) && !spent && Math.abs(acc) < 4) { wheel.accepted = false; return; }\n'
     '                swipeQuiet.restart();\n'
     '                if (spent) return;\n'
     '                acc += dx;\n'
     '                if (Math.abs(acc) < 70) return;\n'
     '                var i = order.indexOf(root.page) + (acc < 0 ? 1 : -1);\n'
     '                spent = true;\n'
     '                if (i < 0 || i >= order.length || !root.pageEnabled(order[i])) return;\n'
     '                root.page = order[i];\n'
     '                root.holdOpen = order[i] === "chat" || order[i] === "vpn";\n'
     '            }\n'
     '        }\n\n'
     '        // ---- свёрнутое: голосовой ввод'),
    # Zen's address-bar keys (Ctrl+L, Ctrl+K, Ctrl+T...) while its dock is hidden
    ('        function zenNew(): void { root.zenNewTab = true; root.togglePage("zen"); }\n',
     '        function zenNew(): void { root.zenNewTab = true; root.togglePage("zen"); }\n'
     '        function zenBar(): void { root.zenOpenSearch(false); }      ' + TAG + ': Zen-only mode\n'
     '        function zenBarNew(): void { root.zenOpenSearch(true); }\n'),
    # the island's own tabs (and the VPN button) fade in a beat after it starts opening, so
    # from the Zen bar one strip hands over to the other instead of both showing at once
    ('            z: 65\n            spacing: 6\n',
     '            z: 65\n            spacing: 6\n'
     '            opacity: 0   ' + TAG + ': tabs fade in after the bar, hide at once\n'
     '            Component.onCompleted: opacity = root.expanded ? 1 : 0\n'
     '            Connections {\n'
     '                target: root\n'
     '                function onExpandedChanged() {\n'
     '                    if (root.expanded) { islandTabs.opacity = 0; tabsIn.restart(); }\n'
     '                    else { tabsIn.stop(); islandTabs.opacity = 0; }\n'
     '                }\n'
     '            }\n'
     '            SequentialAnimation {\n'
     '                id: tabsIn\n'
     '                PauseAnimation { duration: root.zenSolo ? Math.round(root.animMs * 0.2) : 0 }\n'
     '                NumberAnimation { target: islandTabs; property: "opacity"; to: 1; duration: root.animFast; easing.type: Easing.OutCubic }\n'
     '            }\n'),
    ('            z: 65; width: 34; height: 34; radius: 17\n',
     '            z: 65; width: 34; height: 34; radius: 17\n'
     '            opacity: islandTabs.opacity   ' + TAG + '\n'),
]

FILES = [
    ("    signal filePicked(string path)\n",
     "    signal filePicked(string path)\n"
     "    signal pickCancelled()   " + TAG + "\n"),
    ("        if (view.pickerMode) view.sys.chatFilePickerOpen = false;\n",
     "        if (view.pickerMode) { view.sys.chatFilePickerOpen = false; view.pickCancelled(); }   " + TAG + "\n"),
]


MOTION = [
    ("""    SetCard {
        sys: page.sys

        SetToggle {
            sys: page.sys
            label: page.sys.tr("Уменьшить анимацию")""", """    // """ + TAG + """: the activity glow along the island's edge (IslandGlow.qml)
    SetCard {
        sys: page.sys

        SetToggle {
            sys: page.sys
            label: "Activity glow"
            sub: "A light runs along the island's edge while something works, even when the island is closed."
            on: page.sys.cfg.glowEnabled
            onToggled: value => { page.sys.cfg.glowEnabled = value; page.sys.saveCfg(); }
        }
        SetToggle {
            sys: page.sys
            visible: page.sys.cfg.glowEnabled
            label: "AI"
            sub: "Orange while the AI works in the island."
            on: page.sys.cfg.glowClaude
            onToggled: value => { page.sys.cfg.glowClaude = value; page.sys.saveCfg(); }
        }
        SetToggle {
            sys: page.sys
            visible: page.sys.cfg.glowEnabled
            label: "VPN"
            sub: "White while the VPN connects or disconnects, instead of the spinner."
            on: page.sys.cfg.glowVpn
            onToggled: value => { page.sys.cfg.glowVpn = value; page.sys.saveCfg(); }
        }
        SetToggle {
            sys: page.sys
            visible: page.sys.cfg.glowEnabled
            label: "Apps and agents"
            sub: "In their own colours, for anything that asks (panacea-glow)."
            on: page.sys.cfg.glowAgents
            onToggled: value => { page.sys.cfg.glowAgents = value; page.sys.saveCfg(); }
        }
        SetSlider {
            sys: page.sys
            visible: page.sys.cfg.glowEnabled
            label: "Speed"
            from: 700; to: 4000; step: 100
            value: page.sys.cfg.glowLap
            suffix: "ms"
            onMoved: v => { page.sys.cfg.glowLap = v; page.sys.saveCfg(); }
        }
        SetSlider {
            sys: page.sys
            visible: page.sys.cfg.glowEnabled
            label: "Intensity"
            from: 20; to: 100; step: 5
            value: page.sys.cfg.glowIntensity
            suffix: "%"
            onMoved: v => { page.sys.cfg.glowIntensity = v; page.sys.saveCfg(); }
        }
    }

    SetCard {
        sys: page.sys

        SetToggle {
            sys: page.sys
            label: page.sys.tr("Уменьшить анимацию")"""),
    ('        SetButton {\n            sys: page.sys\n            text: page.detailsOpen ? page.sys.tr("Скрыть подробности") : page.sys.tr("Подробные настройки")\n            onClicked: page.detailsOpen = !page.detailsOpen\n        }\n\n        // Ползунки при выключенном движении не прячем, а гасим: иначе\n        // карточка схлопывается и настройки будто исчезают насовсем.\n        SetSlider {\n            sys: page.sys\n            visible: page.detailsOpen\n            enabled: !page.sys.cfg.reduceMotion\n            opacity: enabled ? 1 : 0.4\n            label: page.sys.tr("Движение (размер и положение)")\n            from: 80; to: 900; step: 10\n            value: page.sys.cfg.animMove\n            suffix: "ms"\n            onMoved: v => { page.sys.cfg.animMove = v; page.sys.saveCfg(); }\n        }\n\n        SetSlider {\n            sys: page.sys\n            visible: page.detailsOpen\n            enabled: !page.sys.cfg.reduceMotion\n            opacity: enabled ? 1 : 0.4\n            label: page.sys.tr("Плавное появление и цвет")\n            from: 40; to: 600; step: 10\n            value: page.sys.cfg.animFade\n            suffix: "ms"\n            onMoved: v => { page.sys.cfg.animFade = v; page.sys.saveCfg(); }\n        }\n\n        SetSlider {\n            sys: page.sys\n            visible: page.detailsOpen\n            enabled: !page.sys.cfg.reduceMotion\n            opacity: enabled ? 1 : 0.4\n            label: page.sys.tr("Реакция на наведение")\n            from: 20; to: 400; step: 10\n            value: page.sys.cfg.animHover\n            suffix: "ms"\n            onMoved: v => { page.sys.cfg.animHover = v; page.sys.saveCfg(); }\n        }\n\n        SetSlider {\n            sys: page.sys\n            visible: page.detailsOpen\n            enabled: !page.sys.cfg.reduceMotion\n            opacity: enabled ? 1 : 0.4\n            label: page.sys.tr("Отскок")\n            from: 0; to: 100; step: 1\n            value: page.sys.cfg.animBounce\n            suffix: "%"\n            onMoved: v => { page.sys.cfg.animBounce = v; page.sys.saveCfg(); }\n        }\n\n        Text {\n            Layout.fillWidth: true\n            visible: page.detailsOpen\n            text: page.sys.tr("Bounce — насколько смоделированный осциллятор перелетает цель, прежде чем осесть на ней.")\n            color: page.sys.colMuted\n            wrapMode: Text.WordWrap\n            font { family: page.sys.fontBody; pixelSize: page.sys.fontSize - 4 }\n        }\n',
     """        SetPick {   // """ + TAG + """: Apple's three springs, for the island and the windows (PkMotion.qml)
            sys: page.sys
            enabled: !page.sys.cfg.reduceMotion
            opacity: enabled ? 1 : 0.4
            label: "Motion"
            value: PkMotion.preset
            options: [
                { id: "smooth", text: "Smooth" },
                { id: "snappy", text: "Snappy" },
                { id: "bouncy", text: "Bouncy" }
            ]
            onPicked: id => PkMotion.set(id)
        }
""")
]


# the collapsed island, roomier (Settings > Island): the workspace dots can live in the screen's
# top-left corner instead (same dots, outside the island), the clock then takes the island's left
# edge, and the keyboard layout can leave the island; the mascot keeps the middle to itself
SHELL += [
    ("            property bool   systemLoadOnIsland: false\n",
     "            property bool   systemLoadOnIsland: false\n"
     "            property bool   wsCorner: false     " + TAG + ": workspace dots in the screen's top-left corner\n"
     "            property bool   kbOnIsland: true    " + TAG + ": the keyboard layout on the collapsed island\n"),
    ("            readonly property real armGap: 22\n",
     "            readonly property real armGap: 22\n"
     "            // " + TAG + ": something else sits at the left edge (recording, weather): the clock goes after it\n"
     "            readonly property bool leftBusy: root.weatherReady && root.cfg.weatherOnIsland\n"),
    ("                    Layout.preferredWidth: Math.max(wsRow.implicitWidth, nothingCapsule.wsReserve)\n",
     "                    visible: !root.cfg.wsCorner   " + TAG + ": in the corner instead\n"
     "                    Layout.preferredWidth: Math.max(wsRow.implicitWidth, nothingCapsule.wsReserve)\n"),
    ("                anchors.centerIn: parent\n"
     "                anchors.horizontalCenterOffset: mascot.active ? -80 : 0\n"
     "                Behavior on anchors.horizontalCenterOffset { enabled: !root.expanded && capsule.height <= root.pillH + 2; NumberAnimation { duration: root.animMs; easing.type: Easing.InOutCubic } }\n",
     "                anchors.verticalCenter: parent.verticalCenter\n"
     "                // " + TAG + ": with the workspaces in the corner the clock takes the island's left edge\n"
     "                x: root.cfg.wsCorner ? (nothingCapsule.leftBusy ? nLeft.implicitWidth + 10 : 0)\n"
     "                                     : (parent.width - width) / 2 + (mascot.active ? -80 : 0)\n"
     "                Behavior on x { enabled: !root.expanded && capsule.height <= root.pillH + 2; NumberAnimation { duration: root.animMs; easing.type: Easing.InOutCubic } }\n"),
    ("                    value: root.kbLayout\n",
     "                    visible: root.cfg.kbOnIsland   " + TAG + "\n"
     "                    value: root.kbLayout\n"),
    ("PanelWindow {\n    id: wallFadeWin\n",
     "// " + TAG + ": the workspace dots in the screen's top-left corner (Settings > Island > Workspaces in\n"
     "// the corner): the island's own dots, same look and clicks, level with the island's middle\n"
     "PanelWindow {\n"
     "    id: wsCornerWin\n"
     "    screen: root.screen\n"
     "    anchors { top: true; left: true }\n"
     "    implicitWidth: wsCornerRow.implicitWidth + 2 * wsCornerRow.x\n"
     "    implicitHeight: root.pillH\n"
     "    color: \"transparent\"\n"
     "    exclusionMode: ExclusionMode.Ignore\n"
     "    WlrLayershell.layer: WlrLayer.Top\n"
     "    WlrLayershell.namespace: \"panacea-workspaces\"\n"
     "    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None\n"
     "    visible: root.cfg.wsCorner && root.cfg.pillPos === \"top\" && !root.fullscreenActive && !root.pillHidden\n"
     "    // OLED: the dots fade away 3 s after a workspace change and come back on the next one,\n"
     "    // while the pointer is over the corner, or while the island is open (no still pixels)\n"
     "    property bool wake: true\n"
     "    Timer { id: wsCornerSleep; interval: 3000; running: true; onTriggered: wsCornerWin.wake = false }\n"
     "    function poke() { wsCornerWin.wake = true; wsCornerSleep.restart(); }\n"
     "    Connections { target: root; function onWsIdChanged() { wsCornerWin.poke(); } function onWsListChanged() { wsCornerWin.poke(); } }\n"
     "    HoverHandler { id: wsCornerHover; onHoveredChanged: if (!hovered) wsCornerWin.poke() }\n"
     "    Row {\n"
     "        id: wsCornerRow\n"
     "        x: 22\n"
     "        anchors.verticalCenter: parent.verticalCenter\n"
     "        spacing: 8\n"
     "        opacity: (wsCornerWin.wake || wsCornerHover.hovered || root.expanded) ? 1 : 0\n"
     "        Behavior on opacity { NumberAnimation { duration: 900; easing.type: Easing.InOutSine } }\n"
     "        Repeater {\n"
     "            model: root.wsList\n"
     "            Rectangle {\n"
     "                id: wsDot\n"
     "                required property var modelData\n"
     "                readonly property bool here: modelData === root.wsId\n"
     "                property bool settled: false\n"
     "                Component.onCompleted: settled = true\n"
     "                anchors.verticalCenter: parent.verticalCenter\n"
     "                width: here ? 17 : 6\n"
     "                height: 6\n"
     "                radius: 3\n"
     "                color: here ? root.pk.accentFull : root.colFg\n"
     "                opacity: here ? 1 : (wsDotMa.containsMouse ? 0.6 : 0.3)\n"
     "                Behavior on width { enabled: wsDot.settled; NumberAnimation { duration: root.animMs; easing.type: Easing.OutCubic } }\n"
     "                Behavior on opacity { enabled: wsDot.settled; NumberAnimation { duration: root.animFast } }\n"
     "                MouseArea {\n"
     "                    id: wsDotMa\n"
     "                    anchors.fill: parent\n"
     "                    anchors.margins: -5\n"
     "                    hoverEnabled: true\n"
     "                    cursorShape: Qt.PointingHandCursor\n"
     "                    onClicked: root.gotoWorkspace(wsDot.modelData)\n"
     "                }\n"
     "            }\n"
     "        }\n"
     "    }\n"
     "}\n\n"
     "PanelWindow {\n    id: wallFadeWin\n"),
    ("                        radius: 3\n"
     "                        color: root.colFg\n"
     "                        opacity: here ? 1 : (wsMa.containsMouse ? 0.6 : 0.3)\n",
     "                        radius: 3\n"
     "                        color: here ? root.pk.accentFull : root.colFg   " + TAG + "\n"
     "                        opacity: here ? 1 : (wsMa.containsMouse ? 0.6 : 0.3)\n"),
]

ISLAND_SETTINGS = [
    ("            on: page.sys.cfg.systemLoadOnIsland\n"
     "            onToggled: value => { page.sys.cfg.systemLoadOnIsland = value; page.sys.saveCfg(); }\n"
     "        }\n",
     "            on: page.sys.cfg.systemLoadOnIsland\n"
     "            onToggled: value => { page.sys.cfg.systemLoadOnIsland = value; page.sys.saveCfg(); }\n"
     "        }\n\n"
     "        // " + TAG + ": a roomier island\n"
     "        SetToggle {\n"
     "            sys: page.sys\n"
     "            label: \"Workspaces in the corner\"\n"
     "            sub: \"The workspace dots sit in the screen's top-left corner instead of the island, and the clock moves to the island's left edge.\"\n"
     "            on: page.sys.cfg.wsCorner\n"
     "            onToggled: value => { page.sys.cfg.wsCorner = value; page.sys.saveCfg(); }\n"
     "        }\n\n"
     "        SetToggle {\n"
     "            sys: page.sys\n"
     "            label: \"Keyboard layout on the island\"\n"
     "            sub: \"Show the current keyboard layout next to Wi-Fi on the collapsed island.\"\n"
     "            on: page.sys.cfg.kbOnIsland\n"
     "            onToggled: value => { page.sys.cfg.kbOnIsland = value; page.sys.saveCfg(); }\n"
     "        }\n"),
]


# every item on the collapsed island can be switched off (Settings > Island > On the island)
SHELL += [
    ("            property bool   kbOnIsland: true    " + TAG + ": the keyboard layout on the collapsed island\n",
     "            property bool   kbOnIsland: true    " + TAG + ": the keyboard layout on the collapsed island\n"
     "            property bool   islClock: true      " + TAG + ": the clock on the collapsed island\n"
     "            property bool   islNet: true        " + TAG + ": Wi-Fi / cable\n"
     "            property bool   islVolume: true     " + TAG + ": volume icon and number\n"
     "            property bool   islBattery: true    " + TAG + ": battery icon and number\n"),
    ("                    visible: root.wiredOn\n                    color: root.colFg\n                }\n                Text {\n                    Layout.alignment: Qt.AlignVCenter\n                    visible: !root.wiredOn\n",
     "                    visible: root.wiredOn && root.cfg.islNet   " + TAG + "\n                    color: root.colFg\n                }\n                Text {\n                    Layout.alignment: Qt.AlignVCenter\n                    visible: !root.wiredOn && root.cfg.islNet   " + TAG + "\n"),
    ("                RowLayout {\n                    spacing: 6\n\n                    Text {\n                        Layout.alignment: Qt.AlignVCenter\n                        text: !root.sinkAudio ?",
     "                RowLayout {\n                    spacing: 6\n                    visible: root.cfg.islVolume   " + TAG + "\n\n                    Text {\n                        Layout.alignment: Qt.AlignVCenter\n                        text: !root.sinkAudio ?"),
    ("                RowLayout {\n                    spacing: 6\n                    visible: root.batteryPresent\n",
     "                RowLayout {\n                    spacing: 6\n                    visible: root.batteryPresent && root.cfg.islBattery   " + TAG + "\n"),
    ("                value: root.timeText\n                size: root.dotHClock\n",
     "                visible: root.cfg.islClock   " + TAG + "\n                value: root.timeText\n                size: root.dotHClock\n"),
]

# ---- Morphing (v34): one spring (PkMorph.qml, integrated per frame) drives the island's width,
# height and all four corners, so the corners match the edges on every frame, a target that
# changes mid-flight bends the motion instead of restarting it, and it moves on every 120 Hz
# frame. What lives inside a morphing shape fades by the room the shape has (DESIGN.md).
SHELL += [
    ("        width: root.settingsMode ? root.settingsW\n",
     "        width: morphW.value   " + TAG + ": morphing (PkMorph)\n"
     "        readonly property real targetW: root.settingsMode ? root.settingsW\n"),
    ("        height: Math.min(targetH, root.height - root.gap * 2)\n",
     "        height: morphH.value   " + TAG + "\n"
     "        readonly property real targetHH: Math.min(targetH, root.height - root.gap * 2)\n"),
    ("        topLeftRadius:     root.pillAtTop || root.pillAtLeft  ? edgeR : freeR\n"
     "        topRightRadius:    root.pillAtTop || root.pillAtRight ? edgeR : freeR\n"
     "        bottomLeftRadius:  root.pillAtBottom || root.pillAtLeft  ? edgeR : freeR\n"
     "        bottomRightRadius: root.pillAtBottom || root.pillAtRight ? edgeR : freeR\n"
     "        Behavior on topLeftRadius  { NumberAnimation { duration: root.animMs; easing.type: Easing.InOutCubic } }\n"
     "        Behavior on topRightRadius { NumberAnimation { duration: root.animMs; easing.type: Easing.InOutCubic } }\n",
     "        topLeftRadius:     morphTL.value   " + TAG + "\n"
     "        topRightRadius:    morphTR.value\n"
     "        bottomLeftRadius:  morphBL.value\n"
     "        bottomRightRadius: morphBR.value\n"
     + '        PkMorph { id: morphW; to: capsule.targetW; ms: root.animMs; bounce: root.animBounce; still: root.noMotion }\n        PkMorph { id: morphH; to: capsule.targetHH; ms: root.animMs; bounce: root.animBounce; still: root.noMotion }\n        PkMorph { id: morphTL; to: root.pillAtTop || root.pillAtLeft ? capsule.edgeR : capsule.freeR; ms: root.animMs; bounce: root.animBounce; still: root.noMotion }\n        PkMorph { id: morphTR; to: root.pillAtTop || root.pillAtRight ? capsule.edgeR : capsule.freeR; ms: root.animMs; bounce: root.animBounce; still: root.noMotion }\n        PkMorph { id: morphBL; to: root.pillAtBottom || root.pillAtLeft ? capsule.edgeR : capsule.freeR; ms: root.animMs; bounce: root.animBounce; still: root.noMotion }\n        PkMorph { id: morphBR; to: root.pillAtBottom || root.pillAtRight ? capsule.edgeR : capsule.freeR; ms: root.animMs; bounce: root.animBounce; still: root.noMotion }\n'),
    ("""        Behavior on width {
            NumberAnimation {
                duration: root.animMs
                easing.type: root.animBounce > 0 ? Easing.OutBack : Easing.InOutCubic
                easing.overshoot: root.easeOvershoot
            }
        }
        Behavior on height {
            NumberAnimation {
                duration: root.morphing ? root.animMs : root.animQuick
                easing.type: root.animBounce > 0 ? Easing.OutBack
                           : root.morphing ? Easing.InOutCubic : Easing.OutCubic
                easing.overshoot: root.easeOvershoot
            }
        }
        Behavior on bottomLeftRadius  { NumberAnimation { duration: root.animMs; easing.type: Easing.InOutCubic } }
        Behavior on bottomRightRadius { NumberAnimation { duration: root.animMs; easing.type: Easing.InOutCubic } }
""", "        // " + TAG + ": width, height and corners morph through PkMorph (above)\n"),
    # the detached panel's height
    ("        height: (root.cfg.pillKeepVisible && !root.settingsMode && (root.expanded || opacity > 0.005))\n",
     "        height: morphDH.value   " + TAG + "\n"
     "        PkMorph { id: morphDH; to: detachedPanel.targetDH; ms: root.animMs; bounce: root.animBounce; still: root.noMotion }\n"
     "        readonly property real targetDH: (root.cfg.pillKeepVisible && !root.settingsMode && (root.expanded || opacity > 0.005))\n"),
    ("        Behavior on height { NumberAnimation { duration: root.animQuick; easing.type: Easing.OutCubic } }\n", ""),
    # the shortcuts window grows out of the island: one spring per edge, the corner derived
    ("""            x: root.keysWindowOpen ? (parent.width - fullW) / 2 : root.pillRectX
            y: root.keysWindowOpen ? (parent.height - fullH) / 2 : root.pillRectY
            width:  root.keysWindowOpen ? fullW : Math.max(8, root.pillRectW)
            height: root.keysWindowOpen ? fullH : Math.max(8, root.pillRectH)
            radius: root.keysWindowOpen ? 26 : Math.min(width, height) / 2

            Behavior on x      { NumberAnimation { duration: root.animMs; easing.type: Easing.OutQuint } }
            Behavior on y      { NumberAnimation { duration: root.animMs; easing.type: Easing.OutQuint } }
            Behavior on width  { NumberAnimation { duration: root.animMs; easing.type: Easing.OutQuint } }
            Behavior on height { NumberAnimation { duration: root.animMs; easing.type: Easing.OutQuint } }
            Behavior on radius { NumberAnimation { duration: root.animMs; easing.type: Easing.OutQuint } }
""",
     "            x: keysX.value   " + TAG + ": PkMorph, the corner derived from the size\n"
     "            y: keysY.value\n"
     "            width: keysW.value\n"
     "            height: keysH.value\n"
     "            radius: Math.min(root.pk.rIsland, Math.min(width, height) / 2)\n"
     "            PkMorph { id: keysX; to: root.keysWindowOpen ? (keysCard.parent.width - keysCard.fullW) / 2 : root.pillRectX; ms: root.animMs; still: root.noMotion }\n"
     "            PkMorph { id: keysY; to: root.keysWindowOpen ? (keysCard.parent.height - keysCard.fullH) / 2 : root.pillRectY; ms: root.animMs; still: root.noMotion }\n"
     "            PkMorph { id: keysW; to: root.keysWindowOpen ? keysCard.fullW : Math.max(8, root.pillRectW); ms: root.animMs; still: root.noMotion }\n"
     "            PkMorph { id: keysH; to: root.keysWindowOpen ? keysCard.fullH : Math.max(8, root.pillRectH); ms: root.animMs; still: root.noMotion }\n"),
    # a page inside the island is laid out at the panel's final width; it shows only as far as
    # the island already has room for it, so no frame shows it cut at the sides
    ("            opacity: root.expanded ? 1 : 0\n"
     "            Behavior on opacity {\n"
     "                NumberAnimation { duration: root.expanded ? root.animFast : 90; easing.type: Easing.OutCubic }\n"
     "            }\n",
     "            opacity: shown * room   " + TAG + ": fades by room\n"
     "            property real shown: root.expanded ? 1 : 0\n"
     "            Behavior on shown {\n"
     "                NumberAnimation { duration: root.expanded ? root.animFast : 90; easing.type: Easing.OutCubic }\n"
     "            }\n"
     "            readonly property real room: parent ? Math.pow(Math.max(0, Math.min(1, (parent.width - width - 4) / 24)), 2) : 0\n"),
]

# ---- The design kit (v36): hypr/custom/ui/Pk*.qml are copied next to shell.qml; the root holds
# the one theme instance every page and Pk component reads (`sys.pk`). See ui/DESIGN.md.
SHELL += [
    ('    property string vpnCountry: "--"\n',
     '    readonly property PkTheme pk: PkTheme { sys: root }   ' + TAG + ': design kit\n'
     '    property string vpnCountry: "--"\n'),
]

# ---- Home (v37): HomeView.qml, built from the kit, takes the pages ControlsView had (main, wifi,
# netmenu, bt, battery, traymenu) while cfg.pkHome is on; the top-right button becomes the gear.
SHELL += [
    ("            property bool   islBattery: true    " + TAG + ": battery icon and number\n",
     "            property bool   islBattery: true    " + TAG + ": battery icon and number\n"
     "            property bool   pkHome: true        " + TAG + ": the kit's Home instead of ControlsView\n"),
    ("        Component { id: controlsComp; ControlsView { sys: root } }\n",
     "        Component { id: controlsComp; Loader {   " + TAG + ": Home from the kit, or the classic panel\n"
     "            function goBack() { return !!(item && typeof item.goBack === \"function\" && item.goBack()); }\n"
     "            onLoaded: item.forceActiveFocus()\n"
     "            sourceComponent: root.cfg.pkHome ? homeComp : classicControlsComp } }\n"
     "        Item {   // " + TAG + ": Home stays built across close and tab switches (zero rebuild hitch)\n"
     "            id: homeKeepHome\n"
     "            visible: false\n"
     "            width: root.panelW - 2 * root.pk.inset; height: 520\n"
     "        }\n"
     "        HomeView {\n"
     "            id: homeKeep\n"
     "            sys: root\n"
     "            parent: homeKeepHome\n"
     "            width: homeKeepHome.width\n"
     "        }\n"
     "        Component {\n"
     "            id: homeComp\n"
     "            FocusScope {\n"
     "                id: homeSlot\n"
     "                implicitHeight: homeKeep.implicitHeight\n"
     "                function goBack() { return typeof homeKeep.goBack === \"function\" ? homeKeep.goBack() : false; }\n"
     "                Component.onCompleted: {\n"
     "                    homeKeep.parent = homeSlot;\n"
     "                    homeKeep.width = Qt.binding(function () { return homeSlot.width; });\n"
     "                    homeKeep.focus = true;\n"
     "                    Qt.callLater(function () { homeKeep.forceActiveFocus(); });\n"
     "                }\n"
     "                Component.onDestruction: {\n"
     "                    homeKeep.parent = homeKeepHome;\n"
     "                    homeKeep.width = Qt.binding(function () { return homeKeepHome.width; });\n"
     "                }\n"
     "            }\n"
     "        }\n"
     "        Component { id: classicControlsComp; ControlsView { sys: root } }\n"),
    ('            Text { anchors.centerIn: parent; text: root.vpnBusy ? "···" : root.vpnCountry; color: root.vpnConnected ? root.colBg : root.colFg; font { family: root.fontBody; pixelSize: 12; bold: true } }\n',
     '            Text { visible: !root.cfg.pkHome; anchors.centerIn: parent; text: root.vpnBusy ? "···" : root.vpnCountry; color: root.vpnConnected ? root.colBg : root.colFg; font { family: root.fontBody; pixelSize: 12; bold: true } }\n'
     '            // ' + TAG + ': with the kit\'s Home the VPN lives in its tile; this is the settings gear\n'
     '            Rectangle { visible: root.cfg.pkHome; anchors.fill: parent; radius: width / 2; z: 2\n'
     '                color: gearMa.containsMouse ? root.pk.hover : "transparent"\n'
     '                PkIcon { sys: root; anchors.centerIn: parent; name: "gear-six"; size: root.pk.iMd; color: gearMa.containsMouse ? root.pk.fg : root.pk.soft }\n'
     '                MouseArea { id: gearMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor\n'
     '                            onClicked: { root.settingsTab = 0; root.togglePage("settings"); } } }\n'
     '            // power, beside the gear on every tab\n'
     '            Rectangle { visible: root.cfg.pkHome; x: -40; width: parent.width; height: parent.height; radius: width / 2; z: 2\n'
     '                color: powerMa.containsMouse ? root.pk.hover : "transparent"\n'
     '                PkIcon { sys: root; anchors.centerIn: parent; name: "power"; size: root.pk.iMd; color: powerMa.containsMouse ? root.pk.fg : root.pk.soft }\n'
     '                MouseArea { id: powerMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor\n'
     '                            onClicked: root.togglePage("power") } }\n'
     '            // notifications: a bell, with a red dot while any are waiting\n'
     '            Rectangle { visible: root.cfg.pkHome && root.cfg.featNotifications; x: -80; width: parent.width; height: parent.height; radius: width / 2; z: 2\n'
     '                readonly property bool waiting: root.notifications && root.notifications.count > 0\n'
     '                color: bellMa.containsMouse || root.page === "notif" ? root.pk.hover : "transparent"\n'
     '                PkIcon { sys: root; anchors.centerIn: parent; name: root.dnd ? "bell-slash" : "bell"; size: root.pk.iMd; filled: root.page === "notif"\n'
     '                         color: bellMa.containsMouse || root.page === "notif" ? root.pk.fg : root.pk.soft }\n'
     '                Rectangle { visible: parent.waiting; x: parent.width / 2 + 3; y: 7; width: 8; height: 8; radius: 4\n'
     '                            color: root.pk.accent; border.width: 2; border.color: "#000000" }\n'
     '                MouseArea { id: bellMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor\n'
     '                            onClicked: root.togglePage("notif") } }\n'),
]

# ---- System screens (v38): island pages built from the kit. Each is a page name, a component
# and an IPC call (`qs -p ~/.config/panacea ipc call pill <name>`).
SCREENS = [("updates", "UpdatesView"), ("logs", "LogsView"), ("screen", "ScreenView"), ("editor", "EditorView"), ("startup", "StartupView"), ("calc", "CalcView"), ("discord", "DiscordView"), ("bots", "BotsPage"), ("spotify", "SpotifyView")]
SHELL += [
    ('                           : root.page === "agents"   ? agentsComp\n',
     ''.join('                           : root.page === "%s" ? %sComp   ' % (n, n) + TAG + '\n' for n, _ in SCREENS)
     + '                           : root.page === "agents"   ? agentsComp\n'),
    ('        Component { id: controlsComp; Loader {',
     ''.join('        Component { id: %sComp; %s { sys: root } }   ' % (n, v) + TAG + '\n' for n, v in SCREENS)
     + '        Component { id: controlsComp; Loader {'),
    ('        function settings(): void { root.settingsTab = 0; root.togglePage("settings"); }\n',
     '        function settings(): void { root.settingsTab = 0; root.togglePage("settings"); }\n'
     + ''.join('        function %s(): void { root.togglePage("%s"); }   ' % (n, n) + TAG + '\n' for n, _ in SCREENS)
     # v52: open the island on Home without toggling (4-finger swipe down; `close` is the swipe up)
     + '        function open(): void { if (!root.expanded) root.togglePage("main"); }   ' + TAG + '\n'),
]

# ---- Status toasts (v53): the collapsed island's Bluetooth / Wi-Fi / charger toasts come from
# IslandToasts.qml (kit icons and type, white state, red only for trouble); Panacea's capsules
# with nerd-font glyphs and icons in circles stay in the file but never show. The approval
# toast's countdown uses the kit's track and white.
SHELL += [
    ("visible: root.btToastActive && !root.recPickActive && !root.voxActive",
     "visible: false   " + TAG + ": IslandToasts.qml"),
    ("visible: root.wifiToastActive && !root.recPickActive && !root.voxActive",
     "visible: false   " + TAG + ": IslandToasts.qml"),
    ("visible: root.acToastActive && !root.recPickActive && !root.voxActive",
     "visible: false   " + TAG + ": IslandToasts.qml"),
    ('property color tint: root.acToastKind === "lowbatt" ? root.colCrit : root.colOk',
     'property color tint: root.acToastKind === "lowbatt" ? root.pk.accent : root.pk.on   ' + TAG),
    ("        // ---- свёрнутое: выбор экрана для записи",
     "        IslandToasts { sys: root; anchors.fill: parent; z: 110 }   " + TAG + "\n\n"
     "        // ---- свёрнутое: выбор экрана для записи"),
    ("""            color: Qt.rgba(1,1,1,0.12)
            Rectangle { width: parent.width * Math.max(0, Math.min(1, root.approvalToastRemaining / 30000)); height: parent.height; radius: 2; color: root.colFg }""",
     """            color: root.pk.track   """ + TAG + """
            Rectangle { width: parent.width * Math.max(0, Math.min(1, root.approvalToastRemaining / 30000)); height: parent.height; radius: 2; color: root.pk.on }"""),
]

# ---- Dictation (v54): Right Ctrl / the chat's mic -> scripts/custom/vox.sh (Panacea's voxtype.sh
# hands over to it). The island's chat open: the text lands in the chat box (voxChatTextArrived),
# the chat draws the wave; else voxtype types into the focused window and the collapsed island
# is one full-width voice wave (PkVoiceWave) with the red recording dot.
SHELL += [
    ('        function voxListening(): void {\n            root.voxState = "listening";',
     '        function voxListening(target: string): void {   ' + TAG + '\n'
     '            root.voxTo = target === "chat" ? "chat" : "app";\n'
     '            root.voxState = "listening";'),
    ('        function voxDone(): void {\n            root.voxState = "";',
     '        function voxDone(): void {\n            root.voxState = ""; root.voxTo = "";   ' + TAG),
    ('        function voxTranscribing(): void { root.voxState = "transcribing"; }\n',
     '        function voxTranscribing(): void { root.voxState = "transcribing"; }\n'
     '        function voxTarget(): string { return (root.expanded && root.page === "chat") ? "chat" : "app"; }   ' + TAG + '\n'
     '        function voxChatText(text: string): void { root.voxChatTextArrived(text); }   ' + TAG + '\n'),
    ('    readonly property bool voxActive: voxState.length > 0 && !expanded\n',
     '    readonly property bool voxActive: voxState.length > 0 && !expanded && voxTo !== "chat"   ' + TAG + '\n'
     '    property string voxTo: ""          ' + TAG + ': "chat" (into the island chat) | "app" (typed by voxtype)\n'
     '    signal voxChatTextArrived(string text)\n'
     '    Process { id: voxProc }\n'
     '    function voxRun(action, target) {   // the chat\'s mic: toggle / cancel\n'
     '        voxProc.command = [Quickshell.env("HOME") + "/.config/panacea/scripts/custom/vox.sh", action, target || ""];\n'
     '        voxProc.running = false; voxProc.running = true;\n'
     '    }\n'),
    ('        interval: 8000\n        running: root.voxState === "transcribing"',
     '        interval: root.voxTo === "chat" ? 65000 : 8000   ' + TAG + '\n        running: root.voxState === "transcribing"'),
    ('            id: voxCapsule\n            z: 120\n            anchors.centerIn: parent\n            spacing: 10\n            visible: root.voxActive\n',
     '            id: voxCapsule\n            z: 120\n            anchors.centerIn: parent\n            spacing: 10\n            visible: false   ' + TAG + ': the wave below\n'),
    ('                    ? capsule.evenUp(Math.max(voxCapsule.implicitWidth + 40, 240))',
     '                    ? capsule.evenUp(Math.max(340, capsule.collapsedMin))   ' + TAG),
    ('        // ---- свёрнутое: голосовой ввод (voxtype) ------------------------\n',
     '        // ' + TAG + ': dictation, collapsed: the red recording dot, then the voice wave over all the room\n'
     '        Item {\n'
     '            z: 120\n'
     '            anchors.fill: parent; anchors.leftMargin: 18; anchors.rightMargin: 18\n'
     '            visible: root.voxActive\n'
     '            opacity: visible ? 1 : 0\n'
     '            Behavior on opacity { NumberAnimation { duration: root.animFast } }\n'
     '            Rectangle { id: voxDot; anchors.verticalCenter: parent.verticalCenter; width: 7; height: 7; radius: 3.5\n'
     '                        color: root.voxState === "listening" ? root.pk.accent : root.pk.muted }\n'
     '            PkVoiceWave { sys: root; anchors.left: voxDot.right; anchors.leftMargin: 12; anchors.right: parent.right\n'
     '                          anchors.verticalCenter: parent.verticalCenter; height: Math.min(26, parent.height - 12)\n'
     '                          listening: root.voxActive && root.voxState === "listening"\n'
     '                          busy: root.voxActive && root.voxState === "transcribing" }\n'
     '        }\n'
     '        // ---- свёрнутое: голосовой ввод (voxtype) ------------------------\n'),
]
# Panacea's voxtype.sh (the Hyprland bind and the quick-settings button call it) hands every call to ours
VOXSH = [
    ('ipc() { qs -c "$CFG" ipc call pill "$@" >/dev/null 2>&1; }\n',
     'ipc() { qs -c "$CFG" ipc call pill "$@" >/dev/null 2>&1; }\n'
     '[ -x "$CFG/scripts/custom/vox.sh" ] && exec "$CFG/scripts/custom/vox.sh" "$@"   # ' + TAG + '\n'),
]

# ---- RTX indicator (v55): root.rtxAwake from the dGPU's runtime power state in sysfs (polled every
# 2 s; reading it never wakes the GPU). Home shows a graphics-card icon while it's awake, the
# battery page says what keeps it awake (scripts/custom/gpu-users.sh).
SHELL += [
    ('    property string voxState: ""     // "" | "listening" | "transcribing"\n',
     '    property string voxState: ""     // "" | "listening" | "transcribing"\n'
     '    // ' + TAG + ': is the RTX (NVIDIA dGPU) awake? Its PCI address is found once.\n'
     '    property bool rtxAwake: false\n'
     '    property bool swipeYield: false   // v59: true while the pointer is over a carousel (sideways swipes go to it, not the tabs)\n'
     '    // v60: the battery\'s power draw, averaged (time constant 5 min, sampled every 10 s) so the\n'
     '    // time-left estimate doesn\'t jump with every spike; restarts on plugging in / unplugging.\n'
     '    property real battAvgW: 0\n'
     '    property real battAvgT: 0\n'
     '    property bool battAvgChg: false\n'
     '    function battSample() {\n'
     '        var w = Math.abs(root.batteryRate), now = Date.now(), chg = root.batteryCharging || root.acOnline;\n'
     '        if (!(w >= 0.3)) return;\n'
     '        if (root.battAvgT === 0 || chg !== root.battAvgChg || now - root.battAvgT > 120000) root.battAvgW = w;   // fresh start (or after a sleep)\n'
     '        else root.battAvgW += (1 - Math.exp(-(now - root.battAvgT) / 300000)) * (w - root.battAvgW);\n'
     '        root.battAvgT = now; root.battAvgChg = chg;\n'
     '    }\n'
     '    Timer { interval: 10000; repeat: true; running: root.batteryPresent; triggeredOnStart: true; onTriggered: root.battSample() }\n'
     '    Connections { target: root; function onAcOnlineChanged() { root.battAvgT = 0; battRestart.restart(); } }\n'
     '    Timer { id: battRestart; interval: 3000; onTriggered: root.battSample() }   // UPower\'s rate settles a few s after a plug change\n'
     '    property string rtxPath: ""\n'
     '    Process {\n'
     '        running: true\n'
     '        command: ["sh", "-c", "for d in /sys/bus/pci/drivers/nvidia/0000:*; do [ -e \\"$d/power/runtime_status\\" ] && { echo \\"$d/power/runtime_status\\"; break; }; done"]\n'
     '        stdout: SplitParser { onRead: data => root.rtxPath = String(data).trim() }\n'
     '    }\n'
     '    FileView { id: rtxState; path: root.rtxPath; printErrors: false\n'
     '               onLoaded: root.rtxAwake = String(text()).trim() === "active" }\n'
     '    Timer { interval: 2000; repeat: true; triggeredOnStart: true; running: root.rtxPath !== "" && root.expanded; onTriggered: rtxState.reload() }\n'),
]

# ---- RTX sleep (v56): pollers never call nvidia-smi. Each call wakes the RTX from runtime sleep,
# and the island polls sysload.sh every few seconds while open (and the System page while shown),
# so the RTX stayed awake whenever the island was open. NVIDIA load/temperature just isn't shown.
SYSLOAD = [
    ('    if [ -z "$gpu" ] || [ -z "$tgpu" ]; then\n        if command -v nvidia-smi >/dev/null 2>&1; then\n',
     '    # ' + TAG + ': no nvidia-smi from a poller: it wakes the RTX from runtime sleep (battery)\n'
     '    if false; then\n        if command -v nvidia-smi >/dev/null 2>&1; then\n'),
]

# ---- Kit screens (v57): the launcher and the polkit password card drawn with the kit
# (LauncherPage.qml, AuthPage.qml: same API and behaviour as Panacea's LauncherView / AuthView).
SHELL += [
    ('        Component { id: launcherComp; LauncherView { sys: root } }',
     '        Component { id: launcherComp; LauncherPage { sys: root } }   ' + TAG),
    ('        Component { id: authComp;     AuthView { sys: root } }',
     '        Component { id: authComp;     AuthPage { sys: root } }   ' + TAG),
    # v58: the password manager (Proton Pass through vault.sh -> vault-proton.py) and its save card
    ('        Component { id: vaultComp;     VaultView { sys: root } }',
     '        Component { id: vaultComp;     VaultPage { sys: root } }   ' + TAG),
    ('        Component { id: vaultSaveComp; VaultSaveView { sys: root } }',
     '        Component { id: vaultSaveComp; VaultSavePage { sys: root } }   ' + TAG),
]

# ---- Header (v59): with the kit's Home, Panacea's VPN button (white when connected, which showed
# through the gear's veil as a white disc) draws nothing: the gear sits on it like bell and power.
SHELL += [
    ('            color: root.vpnConnected ? root.colFg : (root.page === "vpn" ? Qt.rgba(1,1,1,0.12) : "transparent")\n',
     '            color: root.cfg.pkHome ? "transparent" : root.vpnConnected ? root.colFg : (root.page === "vpn" ? Qt.rgba(1,1,1,0.12) : "transparent")   ' + TAG + '\n'),
]

# ---- Editor (v42): the shell keeps the editor's file and unsaved buffer (EditorView.qml),
# the page is wider than the panel, `ipc call pill edit <path>` opens a file.
SHELL += [
    ("            property bool   pkHome: true        " + TAG + ": the kit's Home instead of ControlsView\n",
     "            property bool   pkHome: true        " + TAG + ": the kit's Home instead of ControlsView\n"
     "            property var    editorRecent: []    " + TAG + ": the editor's recent files\n"),
    ('    readonly property PkTheme pk: PkTheme { sys: root }   ' + TAG + ': design kit\n',
     '    readonly property PkTheme pk: PkTheme { sys: root }   ' + TAG + ': design kit\n'
     '    property string editorPath: ""       // ' + TAG + ': the editor\n'
     '    property string editorBuffer: ""\n'
     '    property bool editorDirty: false\n'
     '    readonly property int editorW: Math.round(Math.min((screen ? screen.width : 1920) * 0.52, 980) / 2) * 2\n'
     '    function editorOpen(p) {\n'
     '        p = String(p || "").replace(/^file:\\/\\//, "");\n'
     '        if (p && p !== editorPath) { editorPath = decodeURIComponent(p); editorBuffer = ""; editorDirty = false; }\n'
     '        pageResetTimer.stop(); page = "editor"; expanded = true; holdOpen = true;\n'
     '    }\n'),
    ('root.zenSolo && root.page === "zen" ? root.zenBarW : root.panelW',
     'root.page === "editor" ? root.editorW : root.zenSolo && root.page === "zen" ? root.zenBarW : root.panelW', "all"),
    ('        function settings(): void { root.settingsTab = 0; root.togglePage("settings"); }\n',
     '        function settings(): void { root.settingsTab = 0; root.togglePage("settings"); }\n'
     '        function edit(path: string): void { root.editorOpen(path); }   ' + TAG + '\n'),
]

# ---- Open with (v44): the AppChooser portal (panacea-portal.py) asks the island which app opens
# a file (AppChooserView.qml). The request waits on the root; leaving the page or folding the
# island answers "cancelled", so the app never hangs.
SHELL += [
    ('    property bool editorDirty: false\n',
     '    property bool editorDirty: false\n'
     '    property var appChoose: null         // ' + TAG + ': {id, choices, type, target, last, app} from the portal\n'
     '    function chooseAppStart(spec) {\n'
     '        if (root.appChoose) root.endAppChoose("");\n'
     '        pageResetTimer.stop(); root.appChoose = spec;\n'
     '        root.page = "openwith"; root.expanded = true; root.holdOpen = true;\n'
     '    }\n'
     '    function endAppChoose(choice) {\n'
     '        var c = root.appChoose; if (!c) return;\n'
     '        root.appChoose = null;\n'
     '        Quickshell.execDetached(["python3", "-I", root.portalScript, "--reply", String(c.id),\n'
     '                                 JSON.stringify({ ok: !!choice, choice: choice || "" })]);\n'
     '        if (root.page === "openwith") root.collapse();\n'
     '    }\n'
     '    Connections {\n'
     '        target: root\n'
     '        function onPageChanged() { if (root.appChoose && root.page !== "openwith") root.endAppChoose(""); }\n'
     '        function onExpandedChanged() { if (!root.expanded && root.appChoose) root.endAppChoose(""); }\n'
     '    }\n'),
    ('                           : root.page === "agents"   ? agentsComp\n',
     '                           : root.page === "openwith" ? openwithComp   ' + TAG + '\n'
     '                           : root.page === "agents"   ? agentsComp\n'),
    ('        Component { id: controlsComp; Loader {',
     '        Component { id: openwithComp; AppChooserView { sys: root } }   ' + TAG + '\n'
     '        Component { id: controlsComp; Loader {'),
    ('        function settings(): void { root.settingsTab = 0; root.togglePage("settings"); }\n',
     '        function settings(): void { root.settingsTab = 0; root.togglePage("settings"); }\n'
     '        function chooseApp(spec: string): void {   ' + TAG + '\n'
     '            var s; try { s = JSON.parse(spec); } catch (e) { return; }\n'
     '            root.chooseAppStart(s);\n'
     '        }\n'),
]

def _toggle(label, sub, key):
    return ("        SetToggle {\n"
            "            sys: page.sys\n"
            "            label: \"" + label + "\"\n"
            "            sub: \"" + sub + "\"\n"
            "            on: page.sys.cfg." + key + "\n"
            "            onToggled: value => { page.sys.cfg." + key + " = value; page.sys.saveCfg(); }\n"
            "        }\n")

ISLAND_SETTINGS += [
    ("            on: page.sys.cfg.kbOnIsland\n"
     "            onToggled: value => { page.sys.cfg.kbOnIsland = value; page.sys.saveCfg(); }\n"
     "        }\n",
     "            on: page.sys.cfg.kbOnIsland\n"
     "            onToggled: value => { page.sys.cfg.kbOnIsland = value; page.sys.saveCfg(); }\n"
     "        }\n\n"
     "        // " + TAG + ": on the island - every item can go\n"
     + _toggle("Clock on the island", "The time on the collapsed island.", "islClock") + "\n"
     + _toggle("Mascot on the island", "The mascot's eyes in the middle of the island.", "mascotEnabled") + "\n"
     + _toggle("Network on the island", "The Wi-Fi or cable icon.", "islNet") + "\n"
     + _toggle("Volume on the island", "The speaker icon and the volume number. Changes still show for a moment.", "islVolume") + "\n"
     + _toggle("Battery on the island", "The battery icon and its percentage.", "islBattery") + "\n"
     + _toggle("New Home", "The redesigned Home, Wi-Fi, Bluetooth and battery pages, and a settings gear at the top right. Off: the classic panel.", "pkHome")),
]


# ---- Tabs everywhere (v45): every page that opens inside the island (not the detached ones:
# settings, files, media, tasks; not the zen bar or prompts) keeps the tabs on top, plus a fourth
# tab naming the page you're on; Home is one click away. pageMaxH: how tall a page may be.
SHELL += [
    ('    function chooseAppStart(spec) {\n',
     '    readonly property bool tabsPage: ["zen", "auth", "quickfile", "vaultsave"].indexOf(page) < 0   // ' + TAG + ': tabs on top\n'
     '    readonly property bool tabsExtra: tabsPage && ["main", "chat", "zentab"].indexOf(page) < 0 && !(page === "discord" && discordTabShown)\n'
     '    readonly property int pageMaxH: cfg.expandedH - (tabsPage ? 75 : 30)\n'
     '    function pageTitle(p) {\n'
     '        return ({ vpn: "VPN", wifi: "Wi-Fi", bt: "Bluetooth", notif: "Notifications", audio: "Sound", power: "Power",\n'
     '                  record: "Record", cal: "Calendar", clip: "Clipboard", vault: "Vault", agents: "Agents", launcher: "Apps",\n'
     '                  updates: "Updates", logs: "Logs", screen: "Screen", editor: "Editor", startup: "Startup",\n'
     '                  openwith: "Open with", netmenu: "Wi-Fi", traymenu: "Tray", battery: "Battery", calc: "Calculator", discord: "Discord" })[p] || (p ? p.charAt(0).toUpperCase() + p.slice(1) : "");\n'
     '    }\n'
     '    function pageIcon(p) {\n'
     '        return ({ vpn: "shield-check", wifi: "wifi-high", bt: "bluetooth", notif: "bell", audio: "speaker-high", power: "power",\n'
     '                  record: "record", cal: "calendar-blank", clip: "clipboard-text", vault: "vault", agents: "robot",\n'
     '                  launcher: "squares-four", updates: "package", logs: "scroll", screen: "selection", editor: "note-pencil",\n'
     '                  startup: "rocket-launch", openwith: "app-window", netmenu: "wifi-high", traymenu: "dots-three", battery: "battery-high", calc: "calculator", discord: "discord-logo" })[p] || "circle";\n'
     '    }\n'
     '    function chooseAppStart(spec) {\n'),
    ('(root.page === "main" || root.page === "chat" || root.page === "zentab" || root.page === "vpn")', 'root.tabsPage', "all"),
    ('            }\n        }\n\n        Rectangle {\n            id: vpnTab\n',
     '            }\n'
     '            Rectangle {   // ' + TAG + ': the page you are on, as a fourth tab\n'
     '                id: pageTab\n'
     '                property string shown: ""\n'
     '                // decided from the new page itself: root.tabsExtra may not have caught up yet when\n'
     '                // this runs, and then the tab kept the previous page\'s name ("Main")\n'
     '                function extra(p) { return ["zen", "auth", "quickfile", "vaultsave", "main", "chat", "zentab"].indexOf(p) < 0 && !(p === "discord" && root.discordTabShown); }\n'
     '                Connections { target: root; function onPageChanged() { if (pageTab.extra(root.page)) pageTab.shown = root.page; } }\n'
     '                Component.onCompleted: if (extra(root.page)) shown = root.page\n'
     '                width: root.tabsExtra ? pageTabRow.implicitWidth + 30 : 0\n'
     '                visible: width > 0.5\n'
     '                height: 34; radius: 17; clip: true\n'
     '                color: root.pk.selected   // v107: the kit\'s selected\n'
     '                Behavior on width { enabled: !root.noMotion; NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }\n'
     '                Row {\n'
     '                    id: pageTabRow; x: 15; anchors.verticalCenter: parent.verticalCenter; spacing: 8\n'
     '                    PkIcon { visible: pageTab.shown !== "bots"; sys: root; anchors.verticalCenter: parent.verticalCenter; name: root.pageIcon(pageTab.shown); size: 17; filled: true; color: root.colFg }\n'
     '                    BotsGlyph { visible: pageTab.shown === "bots"; anchors.verticalCenter: parent.verticalCenter; size: 17; color: root.colFg }   // v92: boopis mark\n'
     '                    Text { anchors.verticalCenter: parent.verticalCenter; text: root.pageTitle(pageTab.shown); color: root.colFg\n'
     '                           font { family: root.fontBody; pixelSize: 12; bold: true } }\n'
     '                }\n'
     '            }\n'
     '        }\n\n        Rectangle {\n            id: vpnTab\n'),
    # the editor's "+": the island's file picker names the new file, then it opens in the editor
    ('        if (p.kind === "chat") {\n',
     '        if (p.kind === "editor") {   // ' + TAG + '\n'
     '            if (ok && paths && paths.length) { Quickshell.execDetached(["touch", String(paths[0])]); root.editorOpen(String(paths[0])); }\n'
     '            else if (!quiet) root.editorOpen("");\n'
     '            return;\n'
     '        }\n'
     '        if (p.kind === "chat") {\n'),
]

# ---- Settings and notifications (v46): the settings frame is SettingsPanel.qml (kit), the Set*
# building blocks are redrawn by ui/settings/Set*.qml (same API; originals kept as .pristine), the
# old author's card and GitHub mentions go, notifications use PkNotifCard (list) and kit type (toast).
SET_KIT = ["SetCard.qml", "SetLabel.qml", "SetHeader.qml", "SetToggle.qml", "SetButton.qml", "SetScroll.qml",
           "SetSelect.qml", "SetSlider.qml", "SetPick.qml"]
SYSTEM = [
    ('    // ------------------------------------------------------------- автор\n    // Ссылка стоит первой и во всю ширину: это лицо страницы, а не сноска.\n    Rectangle {\n        Layout.fillWidth: true\n        implicitHeight: 64\n        radius: 18\n        color: ghMa.containsMouse\n               ? Qt.rgba(page.sys.colFg.r, page.sys.colFg.g, page.sys.colFg.b, 0.10)\n               : Qt.rgba(page.sys.colFg.r, page.sys.colFg.g, page.sys.colFg.b, 0.045)\n        Behavior on color { ColorAnimation { duration: page.sys.animFade } }\n\n        RowLayout {\n            anchors.fill: parent\n            anchors.leftMargin: 18\n            anchors.rightMargin: 18\n            spacing: 14\n\n            Text {\n                text: String.fromCodePoint(0xF02A4)   // логотип GitHub\n                color: page.sys.colFg\n                font { family: page.sys.fontFam; pixelSize: 26 }\n            }\n            ColumnLayout {\n                Layout.fillWidth: true\n                spacing: 1\n                Text {\n                    text: "github.com/EnsixD"\n                    color: page.sys.colFg\n                    font { family: page.sys.fontDisplay; pixelSize: page.sys.fontSize + 1 }\n                }\n                Text {\n                    text: page.sys.tr("Автор оболочки — профиль на GitHub")\n                    color: page.sys.colMuted\n                    font { family: page.sys.fontBody; pixelSize: page.sys.fontSize - 4 }\n                }\n            }\n            Text {\n                text: String.fromCodePoint(0xF0327)   // стрелка наружу\n                color: page.sys.colMuted\n                font { family: page.sys.fontFam; pixelSize: page.sys.fontSize }\n            }\n        }\n\n        MouseArea {\n            id: ghMa\n            anchors.fill: parent\n            hoverEnabled: true\n            cursorShape: Qt.PointingHandCursor\n            onClicked: { pOpen.url = "https://github.com/EnsixD"; pOpen.running = true; }\n        }\n    }\n\n',
     "    // " + TAG + ": no author card - this is a different system now\n\n"),
    ('page.sys.tr("Нет связи с GitHub")', '"Can\'t reach the update server" /* ' + TAG + ' */'),
]
APPEARANCE = [
    ('page.sys.tr("Для этого языка нет перевода интерфейса Panacea. Пока используется английский; запросите перевод через issue на GitHub.")',
     '"There\'s no interface translation for this language yet, so English is used." /* ' + TAG + ' */'),
]
SHELL += [
    ('        Component { id: settingsComp; SettingsView { sys: root; tab: root.settingsTab } }\n',
     '        Component { id: settingsComp; SettingsPanel { sys: root; tab: root.settingsTab } }   // ' + TAG + '\n'),
    ('        Component { id: notifComp;    NotificationsView { sys: root } }\n',
     '        Component { id: notifComp;    NotifListView { sys: root } }   // ' + TAG + '\n'),
    # the toast: kit type and icons
    ("""                radius: 10
                color: claude ? "transparent"
                     : root.notifUrgent ? Qt.rgba(1, 0.27, 0.27, 0.18)
                                        : Qt.rgba(1, 1, 1, 0.08)
""", """                radius: root.pk.rSmall   // """ + TAG + """: kit
                color: claude ? "transparent" : root.pk.veil(0.08)
"""),
    ("""                Text {
                    anchors.centerIn: parent
                    visible: !toastIcon.visible && !parent.claude
                    text: String.fromCodePoint(root.notifUrgent ? 0xF0026 : 0xF009A)
                    color: root.notifUrgent ? root.colCrit : root.colFg
                    font { family: root.fontFam; pixelSize: root.iconSize - 1 }
                }
""", """                PkIcon {
                    sys: root
                    anchors.centerIn: parent
                    visible: !toastIcon.visible && !parent.claude
                    name: root.notifUrgent ? "warning-circle" : "bell"; filled: true; size: 18
                    color: root.notifUrgent ? root.pk.accentText : root.pk.soft
                }
"""),
    ("""                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    Text {
                        Layout.fillWidth: true
                        text: root.notifSummary
                        color: root.colFg
                        elide: Text.ElideRight
                        font { family: root.fontFam; pixelSize: root.fontSize - 1; bold: true }
                    }
                    Text {
                        text: root.notifApp
                        color: root.colMuted
                        font { family: root.fontFam; pixelSize: root.fontSize - 5 }
                    }
                }
""", """                Row {   // """ + TAG + """: "App", a red dot when urgent, then the title (PkNotifCard's order)
                    spacing: 6
                    Rectangle { visible: root.notifUrgent; anchors.verticalCenter: parent.verticalCenter; width: 6; height: 6; radius: 3; color: root.pk.accent }
                    Text { text: root.notifApp || "Notification"; color: root.pk.muted
                           font { family: root.pk.font; pixelSize: root.pk.tCaption; weight: Font.DemiBold } }
                }
                Text {
                    Layout.fillWidth: true
                    text: root.notifSummary
                    color: root.pk.fg
                    elide: Text.ElideRight
                    font { family: root.pk.font; pixelSize: root.pk.tEmph; weight: Font.DemiBold }
                }
"""),
    ("""                    textFormat: Text.StyledText
                    font { family: root.fontFam; pixelSize: root.fontSize - 3 }
""", """                    textFormat: Text.StyledText
                    font { family: root.pk.font; pixelSize: root.pk.tLabel }   // """ + TAG + """
"""),
    ("""            Text {
                visible: !root.approvalToast
                Layout.alignment: Qt.AlignTop
                text: "×"
                color: closeMa.containsMouse ? root.colFg : root.colMuted
                font { family: root.fontFam; pixelSize: root.fontSize + 2 }
                Behavior on color { ColorAnimation { duration: 150 } }
""", """            PkIcon {   // """ + TAG + """
                sys: root
                visible: !root.approvalToast
                Layout.alignment: Qt.AlignTop
                Layout.topMargin: 2
                name: "x"; size: 14
                color: closeMa.containsMouse ? root.pk.fg : root.pk.muted
"""),
]

# ---- Wi-Fi list (v47): a listing still running was never restarted, yet the model was cleared
# first, so the lines it had already printed (the connected network comes first) were lost. Now a
# fresh list replaces the old one only once complete, a second request waits for the running one,
# duplicates merge, and wifiListRev tells views the list changed.
SHELL += [
    ('    readonly property var wifiNetworks: wifiModel\n',
     '    readonly property var wifiNetworks: wifiModel\n'
     '    property int wifiListRev: 0   // ' + TAG + ': bumped after each complete list\n'),
    ("""        stdout: SplitParser {
            onRead: line => {
                var p = line.trim().split("|");
                if (p.length < 5) return;
                wifiModel.append({
                    connected: p[0] === "yes",
                    ssid: p[1],
                    security: p[2],
                    quality: parseInt(p[3]) || 0,
                    known: p[4] === "yes"
                });
            }
        }
        onRunningChanged: if (!running) root.wifiBusy = false
""", """        property var pending: []      // """ + TAG + """: the list being read
        property bool again: false    // asked again while reading: list once more afterwards
        stdout: SplitParser {
            onRead: line => {
                var p = line.trim().split("|");
                if (p.length < 5 || !p[1]) return;
                pWifiList.pending.push({ connected: p[0] === "yes", ssid: p[1], security: p[2],
                                         quality: parseInt(p[3]) || 0, known: p[4] === "yes" });
            }
        }
        onRunningChanged: {
            if (running) return;
            var seen = {}, out = [];
            pWifiList.pending.forEach(n => {
                var o = seen[n.ssid];
                if (!o) { seen[n.ssid] = n; out.push(n); return; }
                o.connected = o.connected || n.connected; o.known = o.known || n.known; o.quality = Math.max(o.quality, n.quality);
            });
            pWifiList.pending = [];
            wifiModel.clear();
            out.forEach(n => wifiModel.append(n));
            root.wifiListRev++;
            if (pWifiList.again) { pWifiList.again = false; pWifiList.running = true; }
            else root.wifiBusy = false;
        }
"""),
    ("""    function refreshWifiList() {
        wifiModel.clear();
        root.wifiBusy = true;
        pWifiList.running = true;
    }
""", """    function refreshWifiList() {   // """ + TAG + """
        root.wifiBusy = true;
        if (pWifiList.running) { pWifiList.again = true; return; }
        pWifiList.pending = [];
        pWifiList.running = true;
    }
"""),
]

# ---- Power modes (v49): beyond TLP (CPU, Samsung firmware profile), Saver drops the OLED to
# 60 Hz and the others restore 120 Hz (scripts/custom/power-mode.sh), on every mode change.
SHELL += [
    ("            property var    editorRecent: []    " + TAG + ": the editor's recent files\n",
     "            property var    editorRecent: []    " + TAG + ": the editor's recent files\n"
     "            property bool   pkSaverHz: true     " + TAG + ": 60 Hz in the Saver power mode\n"),
    ('    property string powerProfile: "balanced"\n',
     '    property string powerProfile: "balanced"\n'
     '    // ' + TAG + ': what a mode does beyond TLP (60 Hz in Saver), scripts/custom/power-mode.sh\n'
     '    onPowerProfileChanged: powerModeApply.restart()\n'
     '    function applyPowerMode() { powerModeApply.restart(); }\n'
     '    Timer { id: powerModeApply; interval: 300\n'
     '            onTriggered: Quickshell.execDetached(["sh", Quickshell.env("HOME") + "/.config/panacea/scripts/custom/power-mode.sh",\n'
     '                                                  root.powerProfile, root.cfg.pkSaverHz ? "1" : "0"]) }\n'),
]

# v56: the System page's GPU temperature never asks nvidia-smi (it wakes the RTX)
SYSTEM += [
    ('"if [ -z \\"$gpu\\" ] && command -v nvidia-smi >/dev/null 2>&1; then " +',
     '"if false && command -v nvidia-smi >/dev/null 2>&1; then " +   // ' + TAG + ': nvidia-smi wakes the RTX'),
]

# ---- Island sizes (v61): the collapsed island's width setting really sets it (Panacea floored it
# at 420 px; the content still keeps its own minimum, nothing is cut), and the Sizes card shows
# without "Detailed settings", with plain labels.
SHELL += [
    ("        readonly property int collapsedMin: Math.max(root.cfg.collapsedW, 420)\n",
     "        readonly property int collapsedMin: root.cfg.collapsedW   " + TAG + ": no 420 px floor\n"),
]
ISLAND_SETTINGS += [
    ("    // ------------------------------------------------------------- размеры\n"
     "    SetCard {\n"
     "        sys: page.sys\n"
     "        visible: page.detailsOpen\n",
     "    // ------------------------------------------------------------- размеры\n"
     "    // " + TAG + ": sizes always shown\n"
     "    SetCard {\n"
     "        sys: page.sys\n"),
    ('        SetLabel { sys: page.sys; text: page.sys.tr("Размеры") }\n', '        SetLabel { sys: page.sys; text: "Island size" }\n'),
    ('            label: page.sys.tr("Высота панели")\n', '            label: "Island height"\n'),
    ('            label: page.sys.tr("Ширина свёрнутого острова")\n'
     '            from: 120; to: 640; step: 4\n',
     '            label: "Collapsed width (grows to fit its content)"\n'
     '            from: 160; to: 640; step: 4\n'),
    ('            label: page.sys.tr("Ширина раскрытого острова")\n', '            label: "Open width"\n'),
    ('            label: page.sys.tr("Высота раскрытого острова")\n', '            label: "Open height"\n'),
]


# ---- Battery charge limit (v63, v86): Settings > System > Battery. samsung-galaxybook exposes
# BAT1/charge_control_end_threshold, but the firmware resets it to 100 on reboot, so bin/charge-limit
# saves the choice and re-applies it (Hyprland start + hypridle after_sleep_cmd).
# system/udev/90-panacea-charge-limit.rules makes it writable for wheel, so no password.
SYSTEM += [
    ("    // ------------------------------------------------------------- машина\n"
     "    SetCard {\n",
     "    // " + TAG + ": battery charge limit\n"
     "    property string chargeFile: \"\"\n"
     "    property string chargeLimit: \"\"\n"
     "    Process {\n"
     "        id: pChargeFind\n"
     "        running: true\n"
     "        command: [\"sh\", \"-c\", \"ls /sys/class/power_supply/BAT*/charge_control_end_threshold 2>/dev/null | head -1\"]\n"
     "        stdout: StdioCollector { onStreamFinished: { page.chargeFile = text.trim(); if (page.chargeFile) pChargeRead.running = true; } }\n"
     "    }\n"
     "    Process {\n"
     "        id: pChargeRead\n"
     "        command: [\"cat\", page.chargeFile]\n"
     "        stdout: StdioCollector { onStreamFinished: page.chargeLimit = text.trim() }\n"
     "    }\n"
     "    Process { id: pChargeSet; onRunningChanged: if (!running) pChargeRead.running = true }\n"
     "    SetCard {\n"
     "        sys: page.sys\n"
     "        visible: page.chargeFile !== \"\"\n"
     "        SetLabel { sys: page.sys; text: \"Battery\" }\n"
     "        SetSelect {\n"
     "            sys: page.sys\n"
     "            label: \"Stop charging at\"\n"
     "            options: [{ id: \"60\", text: \"60%\" }, { id: \"80\", text: \"80%\" }, { id: \"90\", text: \"90%\" }, { id: \"100\", text: \"100%\" }]\n"
     "            value: page.chargeLimit\n"
     "            onPicked: id => {\n"
     "                page.chargeLimit = id;\n"
     "                pChargeSet.command = [Quickshell.env(\"HOME\") + \"/.config/hypr/custom/bin/charge-limit\", \"set\", id];\n"
     "                pChargeSet.running = true;\n"
     "            }\n"
     "        }\n"
     "        Text {\n"
     "            Layout.fillWidth: true\n"
     "            wrapMode: Text.WordWrap\n"
     "            text: \"A lower limit keeps the battery healthy when the laptop stays plugged in. It is applied again after every restart and sleep.\"\n"
     "            color: page.sys.pk.muted\n"
     "            font { family: page.sys.pk.font; pixelSize: page.sys.pk.tCaption }\n"
     "        }\n"
     "    }\n\n"
     "    // ------------------------------------------------------------- машина\n"
     "    SetCard {\n"),
]


# ---- mpv on the island (v64): while an mpv window is focused on the island's screen (not
# fullscreen), the collapsed island is its control bar (MpvBar.qml: idle pill, grows down on hover,
# menus inside). mpv hides its own controls in a window and opens a socket per pid
# (~/.config/mpv/scripts/panacea-island.lua). Found by the same window watch as Zen-only mode.
SHELL += [
    ("    property bool zenSolo: false\n",
     "    property bool zenSolo: false\n"
     "    property int mpvPid: 0              " + TAG + ": the focused mpv window's pid (0: none)\n"
     "    readonly property bool mpvShown: mpvPid > 0 && !expanded && !settingsMode && !pillSide && !pillHidden && !wallsOpen\n"
     "        && !toastActive && !osdActive && !btToastActive && !wifiToastActive && !acToastActive\n"
     "        && !recPickActive && !voxActive && !fileOverIsland\n"),
    ("    readonly property bool zenBarShown: zenSolo && !expanded",
     "    readonly property bool zenBarShown: zenSolo && mpvPid <= 0 && !expanded"),
    ("        root.zenSolo = solo;\n",
     "        root.zenSolo = solo;\n"
     "        // " + TAG + ": mpv focused on this screen's desktop, windowed -> the island drives it\n"
     "        var mpid = 0;\n"
     "        if (mon && mon.activeWorkspace && !(mon.specialWorkspace && mon.specialWorkspace.id))\n"
     "            for (i = 0; i < cl.length; i++) {\n"
     "                var w = cl[i];\n"
     "                if (w[\"class\"] === \"mpv\" && w.focusHistoryID === 0 && w.mapped && !w.hidden && !w.fullscreen\n"
     "                    && w.monitor === mon.id && w.workspace && w.workspace.id === mon.activeWorkspace.id) mpid = w.pid;\n"
     "            }\n"
     "        root.mpvPid = mpid;\n"),
    ('                || (root.zenMode === "island" && /^activewindow$/.test(ev.name)))',
     '                || /^(activewindow|fullscreen)$/.test(ev.name))   ' + TAG),
    ("                : root.zenBarShown ? capsule.evenUp(zenBarItem.implicitWidth)   " + TAG + ": Zen-only mode\n",
     "                : root.mpvShown ? capsule.evenUp(mpvBarItem.implicitWidth)   " + TAG + ": mpv controls\n"
     "                : root.zenBarShown ? capsule.evenUp(zenBarItem.implicitWidth)   " + TAG + ": Zen-only mode\n"),
    ("root.zenBarShown ? zenBarItem.implicitHeight : root.pillH   " + TAG,
     "root.mpvShown ? mpvBarItem.implicitHeight : root.zenBarShown ? zenBarItem.implicitHeight : root.pillH   " + TAG),
    ("                     && !root.osdActive && !root.toastActive && !root.zenBarShown   " + TAG + "\n            opacity: root.pillSide ? 0 : (visible ? 1 : 0)\n",
     "                     && !root.osdActive && !root.toastActive && !root.zenBarShown && !root.mpvShown   " + TAG + "\n            opacity: root.pillSide ? 0 : (visible ? 1 : 0)\n"),
    ("!root.pillSide && !root.zenBarShown }   " + TAG,
     "!root.pillSide && !root.zenBarShown && !root.mpvShown }   " + TAG),
    ("|| root.voxActive || root.zenBarShown) return;   " + TAG,
     "|| root.voxActive || root.zenBarShown || root.mpvShown) return;   " + TAG),
    ("                     && !root.zenBarShown   " + TAG + "\n            cursorShape: Qt.PointingHandCursor\n            onClicked: capsule.openPanel()\n",
     "                     && !root.zenBarShown && !root.mpvShown   " + TAG + "\n            cursorShape: Qt.PointingHandCursor\n            onClicked: capsule.openPanel()\n"),
    ("        // " + TAG + ": Zen-only mode, the address bar\n        ZenBar {\n",
     "        // " + TAG + ": mpv's controls (MpvBar.qml), on the island's animated shape like the Zen bar\n"
     "        MpvBar {\n"
     "            id: mpvBarItem\n"
     "            anchors.top: parent.top\n"
     "            anchors.horizontalCenter: parent.horizontalCenter\n"
     "            width: parent.width\n"
     "            height: parent.height\n"
     "            z: 121\n"
     "            sys: root\n"
     "            pid: root.mpvPid\n"
     "            clip: true\n"
     "            visible: opacity > 0.01\n"
     "            opacity: 0\n"
     "            Component.onCompleted: opacity = root.mpvShown ? 1 : 0\n"
     "            Connections {\n"
     "                target: root\n"
     "                function onMpvShownChanged() {\n"
     "                    if (root.mpvShown) mpvBarIn.restart();\n"
     "                    else { mpvBarIn.stop(); mpvBarItem.opacity = 0; }\n"
     "                }\n"
     "            }\n"
     "            SequentialAnimation {\n"
     "                id: mpvBarIn\n"
     "                NumberAnimation { target: mpvBarItem; property: \"opacity\"; to: 1; duration: root.animFast; easing.type: Easing.OutCubic }\n"
     "            }\n"
     "        }\n\n"
     "        // " + TAG + ": Zen-only mode, the address bar\n        ZenBar {\n"),
]


# ---- Discord on the island (v65): Vesktop's voice call from the island. DiscordVoice.qml runs
# scripts/custom/discord-bridge.mjs (Vesktop's local DevTools port, Vencord's stores) and is the
# shell's `discord`; a Discord tab beside Home/Claude/Zen while in a call (DiscordView.qml); a
# click-through overlay of who's talking in the top-right corner (DiscordOverlay.qml);
# Settings > Discord (SetDiscord.qml). IPC: discord, discordMute, discordDeafen, discordLeave.
SHELL += [
    ("            property bool   islBattery: true    " + TAG + ": battery icon and number\n",
     "            property bool   islBattery: true    " + TAG + ": battery icon and number\n"
     "            property bool   discordEnabled: true       " + TAG + ": Discord (Vesktop) on the island\n"
     "            property string discordTab: \"call\"         // call | open | off\n"
     "            property bool   discordOverlay: true\n"
     "            property string discordOverlayLayout: \"row\"  // row | list\n"
     "            property string discordOverlayMode: \"all\"    // all | speaking\n"
     "            property int    discordOverlaySize: 20\n"
     "            property bool   discordOverlaySelf: true\n"
     "            property bool   discordOverlayDim: true\n"
     "            property bool   discordOverlayFull: false\n"
     "            property string discordRing: \"green\"       // green | white\n"),
    ("    property int mpvPid: 0              " + TAG + ": the focused mpv window's pid (0: none)\n",
     "    property int mpvPid: 0              " + TAG + ": the focused mpv window's pid (0: none)\n"
     "    DiscordVoice { id: discordVoice; sys: root }   " + TAG + ": Discord (Vesktop) voice\n"
     "    readonly property var discord: discordVoice\n"
     "    readonly property bool discordTabShown: cfg.discordEnabled && (cfg.discordTab === \"open\" ? discordVoice.running\n"
     "                                                                   : cfg.discordTab !== \"off\" && discordVoice.inCall)\n"
     "    onDiscordTabShownChanged: if (!discordTabShown && page === \"discord\") page = \"main\"\n"),
    ('{page:"zentab", title:"Zen", icon:0xF059F}]',
     '{page:"zentab", title:"Zen", icon:0xF059F}].concat(root.discordTabShown ? [{page:"discord", title:"Discord", icon:0}] : [])'),
    ("""                                source: Qt.resolvedUrl("zen-logo.svg")
                                opacity: root.page === modelData.page ? 1 : 0.55 }
""", """                                source: Qt.resolvedUrl("zen-logo.svg")
                                opacity: root.page === modelData.page ? 1 : 0.55 }
                        // """ + TAG + """: the Discord tab: its logo; a red dot while you're muted
                        PkIcon { visible: modelData.page === "discord"; sys: root; anchors.verticalCenter: parent.verticalCenter
                                 name: "discord-logo"; size: 18; filled: true
                                 color: root.page === modelData.page ? root.colFg : root.colMuted
                                 Rectangle { visible: root.discord.mute || root.discord.deaf; x: parent.width - 4; y: -2; width: 8; height: 8; radius: 4
                                             color: root.pk.accent; border.width: 2; border.color: "#000000" } }
"""),
    ('        function open(): void { if (!root.expanded) root.togglePage("main"); }   ' + TAG + '\n',
     '        function open(): void { if (!root.expanded) root.togglePage("main"); }   ' + TAG + '\n'
     '        function discordMute(): void { root.discord.toggleMute(); }   ' + TAG + '\n'
     '        function discordDeafen(): void { root.discord.toggleDeaf(); }\n'
     '        function discordLeave(): void { root.discord.disconnect(); }\n'),
    ("PanelWindow {\n    id: wallFadeWin\n",
     "// " + TAG + ": who's in your Discord call, top-right corner (DiscordOverlay.qml)\n"
     "DiscordOverlay { sys: root }\n\n"
     "PanelWindow {\n    id: wallFadeWin\n"),
]

# ---- Bots on the island (v66): boopis bots. BotsLink.qml runs scripts/custom/boopis-bridge.mjs
# (boopis's Hermes gateway: control socket ticket, then its WebSocket) and is the shell's `bots`;
# OrbStore.qml (`orbs`) holds the bot faces (orb2 frames, ~/.local/share/panacea-island/orbs).
# A Bots tab beside Home/Claude/Zen (BotsPage.qml: BotsView, BotChat, BotTeam), the collapsed
# island while a bot works or needs you, growing into its reply / approval card (BotsIsland.qml),
# Settings > Bots (SetBots.qml). IPC: bots, botsNext, botsPrev, botsSay, botsApprove.
def _settings_index(sid):
    try:
        src = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "SettingsPanel.qml"), encoding="utf-8").read()
        sec = src[src.index("sections"):src.index("readonly property var groups")]
        import re
        return re.findall(r'\{ id: "([a-z]+)",\s+title:', sec).index(sid)
    except Exception:
        return 0
SHELL += [
    ("            property string discordRing: \"green\"       // green | white\n",
     "            property string discordRing: \"green\"       // green | white\n"
     "            property bool   botsEnabled: true          " + TAG + ": boopis bots on the island\n"
     "            property string botsTab: \"open\"            // open (while boopis runs) | always | off\n"
     "            property string botsPill: \"busy\"           // busy | needs | off: the collapsed island (never on idle)\n"
     "            property bool   botsCards: true\n"
     "            property bool   botsApprovals: true\n"
     "            property bool   spotifyEnabled: true\n"
     "            property bool   spotifyMiniPlayer: true\n"
     "            property bool   spotifyAlbumAccent: true\n"
     "            property bool   spotifyHoverCard: false\n"
     "            property string spotifyPillStyle: \"popup\"\n"
     "            property bool   spotifyIdleBadge: true\n"),
    ("    onDiscordTabShownChanged: if (!discordTabShown && page === \"discord\") page = \"main\"\n",
     "    onDiscordTabShownChanged: if (!discordTabShown && page === \"discord\") page = \"main\"\n"
     "    BotsLink { id: botsLink; sys: root }   " + TAG + ": boopis bots\n"
     "    OrbStore { id: orbStore }\n"
     "    readonly property var bots: botsLink\n"
     "    readonly property var orbs: orbStore\n"
     "    SpotifyBackend { id: spotifyBe; sys: root }   " + TAG + ": spotify connector\n"
     "    readonly property var spotify: spotifyBe\n"
     "    readonly property bool spotifyTabShown: cfg.spotifyEnabled\n"
     "    onSpotifyTabShownChanged: if (!spotifyTabShown && page === \"spotify\") page = \"main\"\n"
     "    readonly property bool botsTabShown: cfg.botsEnabled && (cfg.botsTab === \"always\" || (cfg.botsTab !== \"off\" && (botsLink.up || botsLink.running)))   // v91: open = the app is open, Local API or not\n"
     "    onBotsTabShownChanged: if (!botsTabShown && page === \"bots\") page = \"main\"\n"
     "    property bool botsCardOpen: false     // BotsIsland holds a card\n"
     "    readonly property bool botsPillShown: cfg.botsEnabled && cfg.botsPill !== \"off\" && botsLink.up\n"
     "        && (botsCardOpen || (cfg.botsPill === \"needs\" ? botsLink.anyNeeds : botsLink.anyBusy))\n"
     "        && mpvPid <= 0 && !zenBarShown && !expanded && !settingsMode && !pillSide && !pillHidden && !wallsOpen\n"
     "        && !toastActive && !osdActive && !btToastActive && !wifiToastActive && !acToastActive\n"
     "        && !recPickActive && !voxActive && !fileOverIsland\n"
     "    property string botsOpenChat: \"\"     // BotsPage opens this bot's chat when it loads\n"
     "    property string botsOpenRoom: \"\"     // BotsPage opens this room (BotTeam) when it loads: a ping card\n"
     "    property bool botsChatOpen: false     // a bot's or a room's chat is on screen: dictation goes into it\n"
     "    property string botsDraft: \"\"        // talk mode on the stage: the dictated text, waiting in the bot's chat box\n"
     "    signal botsStepped(int d)\n"
     "    function botsOpen(id, chat) {\n"
     "        if (id) botsLink.current = id;\n"
     "        botsOpenChat = chat ? id : \"\";\n"
     "        if (page !== \"bots\" || !expanded) togglePage(\"bots\");\n"
     "    }\n"
     "    function botsOpenRoomNow(id) { botsOpenRoom = id; if (page !== \"bots\" || !expanded) togglePage(\"bots\"); else botsRoomAsked(id); }\n"
     "    signal botsRoomAsked(string id)\n"
     "    function openSettingsPage(id) {\n"
     "        settingsTab = ({ bots: " + str(_settings_index("bots")) + ", spotify: " + str(_settings_index("spotify")) + " })[id] || 0;\n"
     "        if (page !== \"settings\" || !expanded) togglePage(\"settings\");\n"
     "    }\n"),
    # the tab: beside Discord's, the current bot's orb as its icon
    ('.concat(root.discordTabShown ? [{page:"discord", title:"Discord", icon:0}] : [])',
     '.concat(root.discordTabShown ? [{page:"discord", title:"Discord", icon:0}] : []).concat(root.botsTabShown ? [{page:"bots", title:"Bots", icon:0}] : []).concat(root.spotifyTabShown ? [{page:"spotify", title:"Spotify", icon:0}] : [])'),
    ("""                                             color: root.pk.accent; border.width: 2; border.color: "#000000" } }
""", """                                             color: root.pk.accent; border.width: 2; border.color: "#000000" } }
                        // """ + TAG + """: the Bots tab: the current bot's orb, still; a red dot when one needs you
                        Item { visible: modelData.page === "bots"; anchors.verticalCenter: parent.verticalCenter; width: 19; height: 19
                               readonly property var b: root.bots.bot(root.bots.current) || (root.bots.bots.length ? root.bots.bots[0] : null)
                               BotOrb { visible: !!parent.b; anchors.centerIn: parent; size: 19; live: false; store: root.orbs   // v93: no grey orb without a bot
                                        opacity: root.page === "bots" ? 1 : 0.6
                                        botId: parent.b ? parent.b.id : ""; shape: parent.b ? parent.b.shape : "circle"
                                        color: parent.b ? parent.b.color : "#a6a6ab"; reaction: "idle" }
                               BotsGlyph { visible: !parent.b; anchors.centerIn: parent; size: 18
                                        color: root.page === "bots" ? root.colFg : root.colMuted }
                               Rectangle { visible: root.bots.anyNeeds; x: parent.width - 5; y: -2; width: 8; height: 8; radius: 4
                                           color: root.pk.accent; border.width: 2; border.color: "#000000" } }
                        PkIcon { visible: modelData.page === "spotify"; sys: root; anchors.verticalCenter: parent.verticalCenter
                                 name: "spotify"; size: 19; filled: root.page === "spotify"; active: tabMa.containsMouse
                                 color: root.page === "spotify" ? root.pk.accentFull : root.colFg }
"""),
    ("readonly property var tabRank: ({ main: 0, chat: 1, zentab: 2, discord: 3, vpn: 4 })",
     "readonly property var tabRank: ({ main: 0, chat: 1, zentab: 2, discord: 3, bots: 3.5, spotify: 3.7, vpn: 4 })"),
    ('.concat(root.discordTabShown ? ["discord"] : []).concat(["vpn"])',
     '.concat(root.discordTabShown ? ["discord"] : []).concat(root.botsTabShown ? ["bots"] : []).concat(root.spotifyTabShown ? ["spotify"] : [])   // v66: exactly the tabs in the bar (VPN is not one)'),
    ('&& !(page === "discord" && discordTabShown)\n',
     '&& !(page === "discord" && discordTabShown) && !(page === "bots" && botsTabShown) && !(page === "spotify" && spotifyTabShown)\n'),
    ('&& !(p === "discord" && root.discordTabShown); }',
     '&& !(p === "discord" && root.discordTabShown) && !(p === "bots" && root.botsTabShown) && !(p === "spotify" && root.spotifyTabShown); }'),
    ('calc: "Calculator", discord: "Discord" })[p]', 'calc: "Calculator", discord: "Discord", bots: "Bots", spotify: "Spotify" })[p]'),
    ('calc: "calculator", discord: "discord-logo" })[p]', 'calc: "calculator", discord: "discord-logo", bots: "robot", spotify: "spotify" })[p]'),
    # dictation: into a bot's chat too, like the Claude chat
    ('function voxTarget(): string { return (root.expanded && root.page === "chat") ? "chat" : "app"; }',
     'function voxTarget(): string { return (root.expanded && (root.page === "chat" || (root.page === "bots" && root.botsTabShown))) ? "chat" : "app"; }   // bots: a chat box, or talk mode on the stage'),
    # IPC
    ("        function discordLeave(): void { root.discord.disconnect(); }\n",
     "        function discordLeave(): void { root.discord.disconnect(); }\n"
     "        function botsNext(): void { if (root.page === \"bots\" && root.expanded) root.botsStepped(1); else root.botsOpen(\"\", false); }   " + TAG + "\n"
     "        function botsPrev(): void { if (root.page === \"bots\" && root.expanded) root.botsStepped(-1); else root.botsOpen(\"\", false); }\n"
     "        function botsSay(text: string): void { if (root.bots.current && text) root.bots.send(root.bots.current, text); }\n"
     "        function botsApprove(choice: string): void { root.bots.approve(choice || \"once\"); }\n"),
    # the collapsed island: BotsIsland in the size chains, the usual pill hidden under it
    ("                : root.mpvShown ? capsule.evenUp(mpvBarItem.implicitWidth)   " + TAG + ": mpv controls\n",
     "                : root.botsPillShown ? capsule.evenUp(botsIslandItem.implicitWidth)   " + TAG + ": bots\n"
     "                : root.mpvShown ? capsule.evenUp(mpvBarItem.implicitWidth)   " + TAG + ": mpv controls\n"),
    ("root.mpvShown ? mpvBarItem.implicitHeight : root.zenBarShown",
     "root.botsPillShown ? botsIslandItem.implicitHeight : root.mpvShown ? mpvBarItem.implicitHeight : root.zenBarShown"),
    ("!root.zenBarShown && !root.mpvShown", "!root.zenBarShown && !root.mpvShown && !root.botsPillShown", "all"),
    ("|| root.zenBarShown || root.mpvShown) return;", "|| root.zenBarShown || root.mpvShown || root.botsPillShown) return;"),
    ("        // " + TAG + ": mpv's controls (MpvBar.qml), on the island's animated shape like the Zen bar\n",
     "        // " + TAG + ": bots (BotsIsland.qml): the pill, growing into a reply / approval card\n"
     "        BotsIsland {\n"
     "            id: botsIslandItem\n"
     "            anchors.top: parent.top\n"
     "            anchors.horizontalCenter: parent.horizontalCenter\n"
     "            width: parent.width\n"
     "            height: parent.height\n"
     "            z: 121\n"
     "            sys: root\n"
     "            clip: true\n"
     "            onCardOpenChanged: root.botsCardOpen = cardOpen\n"
     "            visible: opacity > 0.01\n"
     "            opacity: 0\n"
     "            Component.onCompleted: opacity = root.botsPillShown ? 1 : 0\n"
     "            Connections {\n"
     "                target: root\n"
     "                function onBotsPillShownChanged() {\n"
     "                    if (root.botsPillShown) botsIslandIn.restart();\n"
     "                    else { botsIslandIn.stop(); botsIslandItem.opacity = 0; }\n"
     "                }\n"
     "            }\n"
     "            SequentialAnimation {\n"
     "                id: botsIslandIn\n"
     "                PauseAnimation { duration: Math.round(root.animMs * 0.45) }\n"
     "                NumberAnimation { target: botsIslandItem; property: \"opacity\"; to: 1; duration: root.animFast; easing.type: Easing.OutCubic }\n"
     "            }\n"
     "        }\n\n"
     "        // " + TAG + ": mpv's controls (MpvBar.qml), on the island's animated shape like the Zen bar\n"),
]


# ---- Floating island (v80): Settings > Island > Style: Notch | Dynamic island. The default stays
# "notch" (nothing changes until it's switched). Floating: the island hangs `floatGap` below the edge
# (multiples of 5: whole device pixels at scale 1.6), every corner min(h/2, floatRadius), no flares,
# no outline or shadow (pure black, by choice), its own pill height (floatH, 40). Windows keep their
# 10 px below it: the exclusive zone is pillH + 5 + the gap (this also fixes the base non-notch mode,
# which reserved 43 px however far the island dropped); "Windows leave room" off (pillOverlay) lets
# them run under it. A reach strip from the edge down to the pill hovers and clicks like the pill.
# Dynamic island motion (floatMotion): bounce >= 0.24, the height trails the width (x1.15), a slight
# squash from the width spring's velocity, content blurs and scales in.
# Split (floatSplit): live activities (mpv, MPRIS media, recording, Discord call, bots) belong to the
# left or right half of the screen: by where their window sits on this screen's desktop (floatSides
# "window", from the same hyprctl clients poll as Zen-only mode), else a fixed home (media, mpv,
# recording, call: left - you; bots: right - the agents). With both sides busy the island divides like
# a cell (IslandHalf.qml in each half: islandTwin is born inside the pill's right end, a waist
# (islandNeck) pinches, the halves stretch apart and let go); several activities in one half take turns.
SHELL += [
    ("            property bool   wsCorner: false     " + TAG + ": workspace dots in the screen's top-left corner\n",
     "            property bool   wsCorner: false     " + TAG + ": workspace dots in the screen's top-left corner\n"
     "            property string islandStyle: \"notch\"   " + TAG + ": notch | floating (Dynamic island)\n"
     "            property int    floatGap: 10\n"
     "            property int    floatH: 40\n"
     "            property int    floatRadius: 32\n"
     "            property bool   floatMotion: true\n"
     "            property bool   floatSplit: true\n"
     "            property string floatSides: \"window\"   // window | fixed\n"),
    ("        islandGap: 12, islandRadius: 0,\n",
     "        islandGap: 12, islandRadius: 0,\n"
     "        islandStyle: \"notch\", floatGap: 10, floatH: 40, floatRadius: 32, floatMotion: true, floatSplit: true, floatSides: \"window\",   " + TAG + "\n"),
    ("    readonly property int pillH: cfg.pillH      // высота свёрнутой пилюли\n",
     "    readonly property int pillH: floating ? cfg.floatH : cfg.pillH   " + TAG + ": the floating pill has its own height\n"
     "    // " + TAG + ": the island's style (Settings > Island > Style)\n"
     "    readonly property bool floating: cfg.islandStyle === \"floating\"\n"
     "    readonly property bool notchOn: cfg.notchMode && !floating\n"
     "    readonly property bool floatFx: floating && cfg.floatMotion && !noMotion\n"
     "    readonly property real islBounce: floatFx ? Math.max(animBounce, 0.24) : animBounce\n"
     "    // the split: which half of the screen each live activity belongs to\n"
     "    property var winSide: ({})     // window class / initialClass (lowercase) and \"pid:<n>\" -> left | right, this screen's desktop\n"
     "    readonly property var splitActs: {\n"
     "        var a = [];\n"
     "        if (mpvPid > 0) a.push({ kind: \"mpv\", key: \"pid:\" + mpvPid, home: \"left\" });\n"
     "        else if (mediaActive && player && player.isPlaying)\n"
     "            a.push({ kind: \"media\", key: String(player.desktopEntry || player.identity || \"\").toLowerCase(), home: \"left\" });\n"
     "        if (recActive) a.push({ kind: \"rec\", key: \"\", home: \"left\" });\n"
     "        if (cfg.discordEnabled && discordVoice.inCall) a.push({ kind: \"voice\", key: \"vesktop\", home: \"left\" });\n"
     "        if (cfg.botsEnabled && cfg.botsPill !== \"off\" && botsLink.up && (cfg.botsPill === \"needs\" ? botsLink.anyNeeds : botsLink.anyBusy))\n"
     "            a.push({ kind: \"bots\", key: \"boopis\", home: \"right\" });\n"
     "        return a;\n"
     "    }\n"
     "    function splitSideOf(x) { return (cfg.floatSides !== \"fixed\" && x.key && winSide[x.key]) ? winSide[x.key] : x.home; }\n"
     "    readonly property var splitLeft: splitActs.filter(function (x) { return root.splitSideOf(x) === \"left\"; })\n"
     "    readonly property var splitRight: splitActs.filter(function (x) { return root.splitSideOf(x) === \"right\"; })\n"
     "    readonly property bool splitOn: floating && cfg.floatSplit && !pillSide && splitLeft.length > 0 && splitRight.length > 0\n"
     "        && !expanded && !settingsMode && !pillHidden && !wallsOpen && !zenBarShown && !botsCardOpen\n"
     "        && !toastActive && !osdActive && !btToastActive && !wifiToastActive && !acToastActive\n"
     "        && !recPickActive && !voxActive && !fileOverIsland && !pillDragging\n"
     "    property real twinTargetW: 160\n"),
    ("    readonly property int cornerR: cfg.notchMode ? cfg.notchFlare : 0\n",
     "    // " + TAG + ": the flares belong to the notch; they melt away when the island floats\n"
     "    property real cornerRv: notchOn ? cfg.notchFlare : 0\n"
     "    Behavior on cornerRv { NumberAnimation { duration: root.animMs; easing.type: Easing.InOutCubic } }\n"
     "    readonly property int cornerR: Math.round(cornerRv)\n"),
    ("        readonly property real freeGap: root.cfg.notchMode ? 0 : root.cfg.islandGap\n",
     "        readonly property real freeGap: root.floating ? root.cfg.floatGap : root.cfg.notchMode ? 0 : root.cfg.islandGap   " + TAG + "\n"),
    ("        readonly property real edgeR: (root.settingsMode || !root.cfg.notchMode)\n",
     "        readonly property real floatR: Math.min(targetHH / 2, root.cfg.floatRadius > 0 ? root.cfg.floatRadius : 32)   " + TAG + ": floating: every corner, capped by the height\n"
     "        readonly property real edgeR: root.floating ? floatR : (root.settingsMode || !root.cfg.notchMode)\n"),
    ("        readonly property real freeR: (root.settingsMode || (root.expanded && !root.cfg.pillKeepVisible))\n",
     "        readonly property real freeR: root.floating ? floatR : (root.settingsMode || (root.expanded && !root.cfg.pillKeepVisible))\n"),
    ("                   ? 0 : pillH + gap\n",
     "                   ? 0 : pillH + gap + capsule.freeGap   " + TAG + ": below a floating island too\n"),
    ("PkMorph { id: morphH; to: capsule.targetHH; ms: root.animMs;",
     "PkMorph { id: morphH; to: capsule.targetHH; ms: root.floatFx ? Math.round(root.animMs * 1.15) : root.animMs;"),
    ("bounce: root.animBounce; still: root.noMotion }", "bounce: root.islBounce; still: root.noMotion }", "all"),
    ("        width: morphW.value   " + TAG + ": morphing (PkMorph)\n",
     "        width: morphW.value + 4 * squash   " + TAG + ": morphing (PkMorph); squash: Dynamic island motion\n"
     "        readonly property real squash: root.floatFx ? Math.min(1, Math.abs(morphW.velocity) / 2600) : 0\n"),
    ("        height: morphH.value   " + TAG + "\n",
     "        height: morphH.value - 3 * squash   " + TAG + "\n"),
    ("        anchors.verticalCenter:   root.pillSide ? parent.verticalCenter : undefined\n\n        // у кромки",
     "        anchors.verticalCenter:   root.pillSide ? parent.verticalCenter : undefined\n"
     "        anchors.horizontalCenterOffset: root.pillSide ? 0 : splitShift.value   " + TAG + ": the split re-centres the pair\n\n        // у кромки"),
    ("                : root.botsPillShown ? capsule.evenUp(botsIslandItem.implicitWidth)   " + TAG + ": bots\n",
     "                : root.splitOn ? capsule.evenUp(leftHalf.implicitWidth)   " + TAG + ": the split's left half\n"
     "                : root.botsPillShown ? capsule.evenUp(botsIslandItem.implicitWidth)   " + TAG + ": bots\n"),
    ("? toastCapsule.implicitHeight + 24 : root.botsPillShown ? botsIslandItem.implicitHeight",
     "? toastCapsule.implicitHeight + 24 : root.splitOn ? leftHalf.implicitHeight : root.botsPillShown ? botsIslandItem.implicitHeight"),
    ("        attached: root.pillAtTop && !root.pillSide && root.cornersOn && !root.settingsMode\n",
     "        attached: root.pillAtTop && !root.pillSide && root.cornersOn && !root.settingsMode && root.notchOn   " + TAG + "\n"),
    ("    implicitHeight: root.pillH\n    color: \"transparent\"\n    exclusionMode: ExclusionMode.Ignore\n",
     "    implicitHeight: root.pillH + 2 * (root.floating ? capsule.freeGap : 0)   " + TAG + ": level with a floating pill too\n"
     "    color: \"transparent\"\n    exclusionMode: ExclusionMode.Ignore\n"),
    # hover: the reach strip and the right half count as the island; a split doesn't open on hover
    ("                if (!capsuleHover.hovered || root.launcherOpen",
     "                if (!(capsuleHover.hovered || reachHover.hovered) || root.splitOn || root.launcherOpen"),
    ("                if (capsuleHover.hovered || hoverPadHover.hovered\n",
     "                if (capsuleHover.hovered || reachHover.hovered || twinHover.hovered || hoverPadHover.hovered\n"),
    # input: the strip and the right half are part of the island's region
    ("            item: hoverPad.active ? hoverPad : null\n            intersection: Intersection.Combine\n        }\n",
     "            item: hoverPad.active ? hoverPad : null\n            intersection: Intersection.Combine\n        }\n"
     "        Region { item: reachStrip.active ? reachStrip : null; intersection: Intersection.Combine }   " + TAG + "\n"
     "        Region { item: islandTwin.visible ? islandTwin : null; intersection: Intersection.Combine }\n"
     "        Region { item: sideMarks.rightHit.visible ? sideMarks.rightHit : null; intersection: Intersection.Combine }\n"
     "        Region { item: sideMarks.leftHit.visible ? sideMarks.leftHit : null; intersection: Intersection.Combine }\n"),
    # which side each window is on (this screen's desktop), from the Zen-only poll
    ("        root.mpvPid = mpid;\n",
     "        root.mpvPid = mpid;\n"
     "        // " + TAG + ": the floating island's split: the side of the screen each window sits on (the\n"
     "        // most recently focused window of a class wins)\n"
     "        var sides = {};\n"
     "        if (mon && mon.activeWorkspace) {\n"
     "            var mid = mon.x + mon.width / (mon.scale || 1) / 2;\n"
     "            var onWs = cl.filter(function (c) { return c.mapped && !c.hidden && c.at && c.size && c.workspace\n"
     "                                                       && c.monitor === mon.id && c.workspace.id === mon.activeWorkspace.id; });\n"
     "            onWs.sort(function (a, b) { return (b.focusHistoryID || 0) - (a.focusHistoryID || 0); });\n"
     "            onWs.forEach(function (c) {\n"
     "                var sd = c.at[0] + c.size[0] / 2 < mid ? \"left\" : \"right\";\n"
     "                sides[String(c[\"class\"] || \"\").toLowerCase()] = sd;\n"
     "                sides[String(c.initialClass || \"\").toLowerCase()] = sd;\n"
     "                sides[\"pid:\" + c.pid] = sd;\n"
     "            });\n"
     "        }\n"
     "        if (JSON.stringify(sides) !== JSON.stringify(root.winSide)) root.winSide = sides;\n"),
    # Dynamic island motion: the collapsed views and the open page blur and scale in
    ("            id: nothingCapsule\n",
     "            id: nothingCapsule\n" + "".join(
     "            " + l + "\n" for l in ("scale: root.floatFx ? 0.9 + 0.1 * opacity : 1   " + TAG + ": Dynamic island motion",
                                       "layer.enabled: root.floatFx && opacity > 0.02 && opacity < 0.98",
                                       "layer.effect: MultiEffect { blurEnabled: true; blurMax: 20; blur: 1 - nothingCapsule.opacity }"))),
    ("            id: botsIslandItem\n",
     "            id: botsIslandItem\n" + "".join(
     "            " + l + "\n" for l in ("scale: root.floatFx ? 0.9 + 0.1 * opacity : 1   " + TAG + ": Dynamic island motion",
                                       "layer.enabled: root.floatFx && opacity > 0.02 && opacity < 0.98",
                                       "layer.effect: MultiEffect { blurEnabled: true; blurMax: 20; blur: 1 - botsIslandItem.opacity }"))),
    ("            id: zenBarItem\n",
     "            id: zenBarItem\n" + "".join(
     "            " + l + "\n" for l in ("scale: root.floatFx ? 0.9 + 0.1 * opacity : 1   " + TAG + ": Dynamic island motion",
                                       "layer.enabled: root.floatFx && opacity > 0.02 && opacity < 0.98",
                                       "layer.effect: MultiEffect { blurEnabled: true; blurMax: 20; blur: 1 - zenBarItem.opacity }"))),
    ("            readonly property real room: parent ? Math.pow(Math.max(0, Math.min(1, (parent.width - width - 4) / 24)), 2) : 0\n",
     "            readonly property real room: parent ? Math.pow(Math.max(0, Math.min(1, root.floatFx ? (parent.width - width + 156) / 160   " + TAG + ": floating: the page grows in with the shape\n"
     "                                                                         : (parent.width - width - 4) / 24)), 2) : 0\n"),
    ("                NumberAnimation { duration: root.expanded ? root.animFast : 90; easing.type: Easing.OutCubic }\n",
     "                NumberAnimation { duration: root.expanded ? root.animFast : root.floatFx ? 220 : 90; easing.type: root.floatFx && !root.expanded ? Easing.InOutCubic : Easing.OutCubic }   " + TAG + "\n"),
    ("            id: contentLoader\n",
     "            id: contentLoader\n" + "".join(
     "            " + l + "\n" for l in ("scale: root.floatFx ? 0.92 + 0.08 * opacity : 1   " + TAG + ": Dynamic island motion",
                                       "transformOrigin: Item.Top",
                                       "layer.enabled: root.floatFx && opacity > 0.02 && opacity < 0.98",
                                       "layer.effect: MultiEffect { blurEnabled: true; blurMax: 20; blur: 1 - contentLoader.opacity }"))),
    # the split's right half, the waist between the halves, the reach strip; then the capsule
    ("    Rectangle {\n        id: capsule\n",
     "    // " + TAG + ": the floating island's split (mitosis). The capsule is the left half; islandTwin,\n"
     "    // budding from its right end cap, is the right half. islandNeck is the waist while they're close:\n"
     "    // drawn under both (same black), from the centre of one end cap to the other, its middle\n"
     "    // pinching from full height to nothing as the gap opens (merging runs it backwards).\n"
     "    Shape {\n"
     "        id: islandNeck\n"
     "        readonly property real h: Math.min(capsule.height, islandTwin.height)\n"
     "        readonly property real p: Math.max(0, Math.min(1, (twinGap.value + h) / (h + 6)))   // 0 one piece .. 1 apart\n"
     "        visible: islandTwin.visible && p > 0 && p < 1\n"
     "        preferredRendererType: Shape.CurveRenderer\n"
     "        readonly property real x0: capsule.x + capsule.width - h / 2 + root.dragDX\n"
     "        readonly property real x1: islandTwin.x + h / 2 + root.dragDX\n"
     "        readonly property real xm: (x0 + x1) / 2\n"
     "        readonly property real cy: capsule.y + root.dragDY + h / 2\n"
     "        readonly property real ea: h / 2 * (1 - Math.pow(p, 3))      // where it meets the end caps\n"
     "        readonly property real wh: h / 2 * Math.pow(1 - p, 1.6)       // the waist\n"
     "        ShapePath {\n"
     "            fillColor: root.colBg; strokeColor: \"transparent\"\n"
     "            startX: islandNeck.x0; startY: islandNeck.cy - islandNeck.ea\n"
     "            PathCubic { x: islandNeck.xm; y: islandNeck.cy - islandNeck.wh\n"
     "                        control1X: (islandNeck.x0 + islandNeck.xm) / 2; control1Y: islandNeck.cy - islandNeck.ea\n"
     "                        control2X: (islandNeck.x0 + islandNeck.xm) / 2; control2Y: islandNeck.cy - islandNeck.wh }\n"
     "            PathCubic { x: islandNeck.x1; y: islandNeck.cy - islandNeck.ea\n"
     "                        control1X: (islandNeck.xm + islandNeck.x1) / 2; control1Y: islandNeck.cy - islandNeck.wh\n"
     "                        control2X: (islandNeck.xm + islandNeck.x1) / 2; control2Y: islandNeck.cy - islandNeck.ea }\n"
     "            PathLine { x: islandNeck.x1; y: islandNeck.cy + islandNeck.ea }\n"
     "            PathCubic { x: islandNeck.xm; y: islandNeck.cy + islandNeck.wh\n"
     "                        control1X: (islandNeck.xm + islandNeck.x1) / 2; control1Y: islandNeck.cy + islandNeck.ea\n"
     "                        control2X: (islandNeck.xm + islandNeck.x1) / 2; control2Y: islandNeck.cy + islandNeck.wh }\n"
     "            PathCubic { x: islandNeck.x0; y: islandNeck.cy + islandNeck.ea\n"
     "                        control1X: (islandNeck.x0 + islandNeck.xm) / 2; control1Y: islandNeck.cy + islandNeck.wh\n"
     "                        control2X: (islandNeck.x0 + islandNeck.xm) / 2; control2Y: islandNeck.cy + islandNeck.ea }\n"
     "        }\n"
     "    }\n"
     "    Item {\n"
     "        id: islandTwin\n"
     "        Binding { target: root; property: \"twinTargetW\"; when: root.splitOn; restoreMode: Binding.RestoreNone\n"
     "                  value: capsule.evenUp(Math.max(root.pillH * 2, rightHalf.implicitWidth)) }\n"
     "        PkMorph { id: twinMorphW; to: root.splitOn ? root.twinTargetW : root.pillH; ms: root.animMs; bounce: root.islBounce; still: root.noMotion }\n"
     "        // it buds: a circle exactly over the pill's right end cap (gap -h, width h) grows to its width\n"
     "        // while the gap opens to 8, so the whole move is the pinch, the waist, the stretch, the let-go\n"
     "        PkMorph { id: twinGap; to: root.splitOn ? 8 : -root.pillH; ms: Math.round(root.animMs * 1.3); bounce: root.islBounce; still: root.noMotion }\n"
     "        PkMorph { id: splitShift; to: root.splitOn ? -(root.twinTargetW + 8) / 2 : 0; ms: root.animMs; bounce: root.islBounce; still: root.noMotion }\n"
     "        x: capsule.x + capsule.width + twinGap.value\n"
     "        y: root.pillAtBottom ? capsule.y + capsule.height - height : capsule.y\n"
     "        width: twinMorphW.value\n"
     "        height: root.pillH\n"
     "        visible: root.floating && !root.pillSide && capsule.visible && (root.splitOn || twinGap.value > 0.5 - root.pillH)\n"
     "        transform: Translate { x: root.dragDX; y: root.dragDY }\n"
     "        Rectangle { anchors.fill: parent; radius: height / 2; color: root.colBg }\n"
     "        HoverHandler { id: twinHover; acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad }\n"
     "        IslandHalf {\n"
     "            id: rightHalf\n"
     "            sys: root\n"
     "            acts: root.floating && root.cfg.floatSplit ? root.splitRight : []\n"
     "            live: root.splitOn || islandTwin.visible\n"
     "            width: parent.width; height: parent.height\n"
     "            clip: true\n"
     "            opacity: Math.max(0, Math.min(1, twinGap.value / 8))\n"
     "        }\n"
     "    }\n"
     "    // " + TAG + ": floating: the strip from the screen edge down to the pill hovers and clicks like the\n"
     "    // pill (the notch reaches the edge; this keeps \"throw the pointer at the top\" working)\n"
     "    Item {\n"
     "        id: reachStrip\n"
     "        readonly property bool active: root.floating && !root.pillSide && !root.settingsMode && !root.pillHidden\n"
     "                                       && capsule.visible && capsule.freeGap > 0\n"
     "        visible: active\n"
     "        x: capsule.x + root.dragDX\n"
     "        width: islandTwin.visible ? islandTwin.x + islandTwin.width - capsule.x : capsule.width\n"
     "        y: root.pillAtTop ? 0 : capsule.y + capsule.height + root.dragDY\n"
     "        height: root.pillAtTop ? Math.max(0, capsule.y + root.dragDY) : Math.max(0, parent.height - y)\n"
     "        HoverHandler {\n"
     "            id: reachHover\n"
     "            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad\n"
     "            onHoveredChanged: {\n"
     "                if (hovered) { collapseTimer.stop(); rearmTimer.stop(); if (root.hoverExpandArmed) expandTimer.restart(); }\n"
     "                else if (!capsuleHover.hovered) { expandTimer.stop(); collapseTimer.restart(); rearmTimer.restart(); }\n"
     "            }\n"
     "        }\n"
     "        MouseArea {\n"
     "            anchors.fill: parent\n"
     "            cursorShape: Qt.PointingHandCursor\n"
     "            onClicked: if (!root.expanded && !root.splitOn && !root.mpvShown && !root.zenBarShown && !root.botsPillShown) capsule.openPanel()\n"
     "        }\n"
     "    }\n\n"
     "    Rectangle {\n        id: capsule\n"),
]
# the left half: over the capsule's own content while split (the capsule is that half's shape)
SHELL += [
    ("        // --- курсор отслеживаем поверх всего содержимого\n",
     "        // " + TAG + ": the split's left half, over the island's own content while it's divided\n"
     "        Rectangle {\n"
     "            id: leftCover\n"
     "            anchors.fill: parent\n"
     "            z: 700\n"
     "            color: root.colBg\n"
     "            // its own corners: the capsule clips to a rectangle, so a square cover would square the pill\n"
     "            topLeftRadius: capsule.topLeftRadius; topRightRadius: capsule.topRightRadius\n"
     "            bottomLeftRadius: capsule.bottomLeftRadius; bottomRightRadius: capsule.bottomRightRadius\n"
     "            // comes once the island is nearly pill-sized, so a closing page fades out on its own first\n"
     "            opacity: root.splitOn && capsule.height < root.pillH + 12 ? 1 : 0\n"
     "            visible: opacity > 0.01\n"
     "            Behavior on opacity { NumberAnimation { duration: root.animFast; easing.type: Easing.OutCubic } }\n"
     "            MouseArea { anchors.fill: parent; onClicked: {} }   // the island's own click stays underneath\n"
     "            IslandHalf { id: leftHalf; sys: root; acts: root.floating && root.cfg.floatSplit ? root.splitLeft : []; live: root.splitOn || leftCover.visible; width: parent.width; height: parent.height }\n"
     "        }\n\n"
     "        // --- курсор отслеживаем поверх всего содержимого\n"),
]
ISLAND_SETTINGS += [
    ("    readonly property bool notch: page.sys.cfg.notchMode\n",
     "    readonly property bool floating: page.sys.cfg.islandStyle === \"floating\"   " + TAG + "\n"
     "    readonly property bool notch: page.sys.cfg.notchMode && !floating\n"),
    ("""        SetToggle {
            sys: page.sys
            label: page.sys.tr("Режим выреза")
            sub: page.sys.tr("Остров прилегает к кромке экрана и растекается по ней вогнутыми уголками. Выключить — станет отдельной капсулой с отступом от кромки.")
            on: page.notch
            onToggled: value => { page.sys.cfg.notchMode = value; page.sys.saveCfg(); }
        }
""", """        // """ + TAG + """: the island's style
        SetSelect {
            sys: page.sys
            label: "Style"
            options: [{ id: "notch", text: "Notch" }, { id: "floating", text: "Dynamic island" }]
            value: page.floating ? "floating" : "notch"
            onPicked: id => { page.sys.cfg.islandStyle = id; if (id === "notch") page.sys.cfg.notchMode = true; page.sys.saveCfg(); }
        }
        SetSlider {
            sys: page.sys
            visible: page.floating
            label: "Gap from the top"
            from: 0; to: 30; step: 5
            value: page.sys.cfg.floatGap
            suffix: "px"
            onMoved: v => { page.sys.cfg.floatGap = Math.round(v / 5) * 5; page.sys.saveCfg(); }
        }
        SetSlider {
            sys: page.sys
            visible: page.floating
            label: "Pill height"
            from: 30; to: 60; step: 5
            value: page.sys.cfg.floatH
            suffix: "px"
            onMoved: v => { page.sys.cfg.floatH = Math.round(v / 5) * 5; page.sys.saveCfg(); }
        }
        SetSlider {
            sys: page.sys
            visible: page.floating
            label: "Corner radius when open"
            from: 16; to: 48; step: 1
            value: page.sys.cfg.floatRadius
            suffix: "px"
            onMoved: v => { page.sys.cfg.floatRadius = v; page.sys.saveCfg(); }
        }
""" + _toggle("Dynamic island motion", "A little overshoot, the pill stretching sideways before it drops, content blurring and scaling in.", "floatMotion").replace("        SetToggle {\n", "        SetToggle {\n            visible: page.floating\n", 1) + """
""" + _toggle("Split left and right", "With live activities on both sides of the screen (media, a call or recording on one side, bots on the other) the island divides into two pills.", "floatSplit").replace("        SetToggle {\n", "        SetToggle {\n            visible: page.floating\n", 1) + """
        SetSelect {
            sys: page.sys
            visible: page.floating && page.sys.cfg.floatSplit
            label: "Side of an activity"
            options: [{ id: "window", text: "Its window" }, { id: "fixed", text: "Fixed" }]
            value: page.sys.cfg.floatSides === "fixed" ? "fixed" : "window"
            onPicked: id => { page.sys.cfg.floatSides = id; page.sys.saveCfg(); }
        }
"""),
    ("""            label: page.sys.tr("Режим оверлея (Floating)")
            sub: page.sys.tr("Остров парит поверх окон без резервирования верхней строки: окна приложений не сжимаются и не прыгают при открытии или скрытии.")
            on: page.sys.cfg.pillOverlay
            onToggled: value => { page.sys.cfg.pillOverlay = value; page.sys.saveCfg(); }
""", """            label: "Windows leave room"   // """ + TAG + """
            sub: "Windows start below the collapsed island. Off: they run to the top edge and the island sits over them."
            on: !page.sys.cfg.pillOverlay
            onToggled: value => { page.sys.cfg.pillOverlay = !value; page.sys.saveCfg(); }
"""),
    ("            enabled: !page.notch\n", "            enabled: !page.notch && !page.floating\n", "all"),
]

# "Keep focus" (a tile in Home's quick actions): the island never takes the keyboard, so
# clicking it leaves the window below focused. Typing into the island comes in a later step
# (a Hyprland submap forwarding keys); until then, with this on, the island is mouse-only.
SHELL += [
    ('            property string discordTab: "call"         // call | open | off\n',
     '            property string discordTab: "call"         // call | open | off\n'
     '            property bool   islandKeepFocus: false     ' + TAG + ': the island never takes the keyboard\n'),
    ("    property bool keepAwake: false\n",
     "    property bool keepAwake: false\n"
     "    readonly property bool keepFocus: cfg.islandKeepFocus === true   " + TAG + "\n"
     "    function toggleKeepFocus() { cfg.islandKeepFocus = !cfg.islandKeepFocus; saveCfg(); }\n"),
    ("    WlrLayershell.keyboardFocus: root.holdOpen && !root.chatFilePickerOpen ? WlrKeyboardFocus.Exclusive\n",
     "    WlrLayershell.keyboardFocus: root.holdOpen && !root.chatFilePickerOpen && !root.keepFocus ? WlrKeyboardFocus.Exclusive\n"),
]

# typing into the island with Keep focus on: hold the route key (Left Ctrl by default) and
# type, double-tap it to latch. ~/.config/hypr/custom/island-type.lua forwards the keys;
# ~/.local/lib/panacea-keys/IslandKeys.qml (KeyRelay, keyrelay/ in the repo) types them in.
# Loaded by a Loader from its own folder: if the native module can't load, only this is off.
SHELL += [
    ('            property bool   islandKeepFocus: false     ' + TAG + ': the island never takes the keyboard\n',
     '            property bool   islandKeepFocus: false     ' + TAG + ': the island never takes the keyboard\n'
     '            property string islandTypeKey: "Control_L" ' + TAG + ': hold to type into the island (Keep focus on)\n'),
    ("    WlrLayershell.keyboardFocus: root.holdOpen && !root.chatFilePickerOpen && !root.keepFocus ? WlrKeyboardFocus.Exclusive\n"
     "                                              : WlrKeyboardFocus.None\n",
     "    WlrLayershell.keyboardFocus: root.holdOpen && !root.chatFilePickerOpen && !root.keepFocus ? WlrKeyboardFocus.Exclusive\n"
     "                                              : WlrKeyboardFocus.None\n"
     "    // " + TAG + ": typing into the island while Keep focus is on (IslandKeys.qml)\n"
     "    Loader {\n"
     "        id: islandKeys\n"
     "        active: root.keepFocus\n"
     "        source: \"file://\" + Quickshell.env(\"HOME\") + \"/.local/lib/panacea-keys/IslandKeys.qml\"\n"
     "        onLoaded: { item.sys = root; item.target = capsule; }\n"
     "    }\n"
     "    // while it routes: a small tag hanging under the island (it never covers the chat box)\n"
     "    Rectangle {\n"
     "        id: typeTag\n"
     "        parent: (root.cfg.pillKeepVisible && root.expanded && !root.settingsMode) ? detachedPanel : capsule\n"
     "        readonly property bool on: !!islandKeys.item && islandKeys.item.routing\n"
     "        readonly property bool latched: !!islandKeys.item && islandKeys.item.latched\n"
     "        anchors.horizontalCenter: parent.horizontalCenter\n"
     "        y: parent.height + 8\n"
     "        z: 90; height: 24; radius: 12; width: typeRow.implicitWidth + 20\n"
     "        color: \"#000000\"; border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.16)\n"
     "        opacity: on ? 1 : 0; visible: opacity > 0.01\n"
     "        Behavior on opacity { NumberAnimation { duration: root.noMotion ? 0 : 140 } }\n"
     "        Row {\n"
     "            id: typeRow; anchors.centerIn: parent; spacing: 6\n"
     "            PkIcon { sys: root; anchors.verticalCenter: parent.verticalCenter; name: typeTag.latched ? \"lock-simple\" : \"keyboard\"; size: 13; color: root.colFg }\n"
     "            Text { anchors.verticalCenter: parent.verticalCenter; color: root.colFg\n"
     "                   text: typeTag.latched ? \"Typing in the island · Esc to stop\" : \"Typing in the island\"\n"
     "                   font { family: root.fontBody; pixelSize: 11 } }\n"
     "        }\n"
     "    }\n"),
]
ISLAND_SETTINGS += [
    ("            onToggled: value => { page.sys.cfg.kbOnIsland = value; page.sys.saveCfg(); }\n"
     "        }\n",
     "            onToggled: value => { page.sys.cfg.kbOnIsland = value; page.sys.saveCfg(); }\n"
     "        }\n\n"
     "        // " + TAG + ": with Keep focus on (Home > Quick actions), the key you hold to type into the island\n"
     "        SetPick {\n"
     "            sys: page.sys\n"
     "            label: \"Type into the island (Keep focus on)\"\n"
     "            visibleRows: 4\n"
     "            value: page.sys.cfg.islandTypeKey || \"Control_L\"\n"
     "            options: [\n"
     "                { id: \"Control_L\", text: \"Hold Left Ctrl\" },\n"
     "                { id: \"Control_R\", text: \"Hold Right Ctrl\" },\n"
     "                { id: \"Caps_Lock\", text: \"Hold Caps Lock\" },\n"
     "                { id: \"Menu\",      text: \"Hold the Menu key\" }\n"
     "            ]\n"
     "            onPicked: id => { page.sys.cfg.islandTypeKey = id; page.sys.saveCfg(); }\n"
     "        }\n"),
]

# Keep focus makes the open island an overlay: only the island itself takes the pointer, so
# the app below still scrolls and clicks around it (clicking outside no longer closes it)
SHELL += [
    ("    mask: root.holdOpen && !root.chatFilePickerOpen ? null : capsuleRegion\n",
     "    mask: root.holdOpen && !root.chatFilePickerOpen && !root.keepFocus ? null : capsuleRegion   " + TAG + "\n"),
]

# with Keep focus on, clicking outside no longer closes the island (it's an overlay), so the
# top-right row gets a close button (Ctrl+Esc, the route key plus Esc, closes it too)
SHELL += [
    ('                            onClicked: root.togglePage("notif") } }\n',
     '                            onClicked: root.togglePage("notif") } }\n'
     '            // ' + TAG + ': close, while Keep focus is on\n'
     '            Rectangle { visible: root.cfg.pkHome && root.keepFocus; x: root.cfg.featNotifications ? -120 : -80; width: parent.width; height: parent.height; radius: width / 2; z: 2\n'
     '                color: keepCloseMa.containsMouse ? root.pk.hover : "transparent"\n'
     '                PkIcon { sys: root; anchors.centerIn: parent; name: "x"; size: root.pk.iMd; color: keepCloseMa.containsMouse ? root.pk.fg : root.pk.soft }\n'
     '                MouseArea { id: keepCloseMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor\n'
     '                            onClicked: root.collapse() } }\n'),
]

# Quiet screenshot (Ctrl+Print, ~/.config/panacea/scripts/custom/quiet-shot.sh): the app you're
# in notices nothing. The frozen frame stays on a layer the pointer passes through (so the
# pointer never leaves the app, and nothing takes the keyboard); Hyprland's "shot" submap
# (hypr/custom/quiet-shot.lua) takes the clicks with binds and writes the press point to
# $RUN/panacea-shot-drag; the shell draws the box from there to the live cursor, read from
# Hyprland's socket. The result goes to $RUN/panacea-shot-sel, which the script waits on.
SHELL += [
    ('    property string lastShotPath: ""\n',
     '    property string lastShotPath: ""\n'
     '    // ' + TAG + ': quiet screenshot, the box drawn over the freeze frame\n'
     '    property bool freezeSelecting: false\n'
     '    property bool shotDragging: false\n'
     '    property point shotFrom: Qt.point(0, 0)\n'
     '    property point shotCursor: Qt.point(0, 0)\n'
     '    function shotSelectDone(result) {\n'
     '        if (!root.freezeSelecting) return;\n'
     '        root.freezeSelecting = false; root.shotDragging = false;\n'
     '        Quickshell.execDetached(["sh", "-c", "printf \'%s\\\\n\' \\"$1\\" > \\"$2.tmp\\" && mv \\"$2.tmp\\" \\"$2\\"", "sh", String(result),\n'
     '                                 (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/panacea-shot-sel"]);\n'
     '    }\n'
     '    FileView {\n'
     '        path: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/panacea-shot-drag"\n'
     '        watchChanges: true; printErrors: false\n'
     '        onFileChanged: reload()\n'
     '        onLoaded: {\n'
     '            var p = text().trim().split(/\\s+/);\n'
     '            if (root.freezeSelecting && p.length === 2) {\n'
     '                root.shotFrom = Qt.point(Number(p[0]), Number(p[1])); root.shotCursor = root.shotFrom; root.shotDragging = true;\n'
     '            } else root.shotDragging = false;\n'
     '        }\n'
     '    }\n'
     '    Socket {\n'
     '        id: shotCursorSock\n'
     '        path: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/hypr/" + Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") + "/.socket.sock"\n'
     '        parser: SplitParser { splitMarker: ""; onRead: d => { try { var j = JSON.parse(d); root.shotCursor = Qt.point(j.x, j.y); } catch (e) {} } }\n'
     '        onConnectedChanged: if (connected) { write("j/cursorpos"); flush(); }\n'
     '    }\n'
     '    Timer { interval: 16; repeat: true; running: root.freezeSelecting && root.shotDragging\n'
     '            onTriggered: { shotCursorSock.connected = false; shotCursorSock.connected = true; } }\n'),
    ('        function unfreeze(): void { root.freezeShot = ""; }\n',
     '        function unfreeze(): void { root.freezeShot = ""; root.freezeSelecting = false; root.shotDragging = false; }\n'
     '        function freezeSelect(path: string): void { root.shotDragging = false; root.freezeSelecting = true; root.freezeShot = "file://" + path; }   ' + TAG + '\n'
     '        function shotCancel(): void { root.shotSelectDone("cancel"); }\n'),
    ('            cache: false\n        }\n    }\n}\n',
     '            cache: false\n        }\n'
     '        // ' + TAG + ': the quiet screenshot\'s box (the clicks are Hyprland binds; this layer takes no input)\n'
     '        Item {\n'
     '            id: shotSel\n'
     '            anchors.fill: parent\n'
     '            visible: root.freezeSelecting\n'
     '            readonly property real sx: Math.min(root.shotFrom.x, root.shotCursor.x) - freezeWin.modelData.x\n'
     '            readonly property real sy: Math.min(root.shotFrom.y, root.shotCursor.y) - freezeWin.modelData.y\n'
     '            readonly property real sw: Math.abs(root.shotCursor.x - root.shotFrom.x)\n'
     '            readonly property real sh: Math.abs(root.shotCursor.y - root.shotFrom.y)\n'
     '            readonly property bool box: root.shotDragging && (sw >= 4 || sh >= 4)\n'
     '            readonly property color dim: Qt.rgba(0, 0, 0, 0.38)\n'
     '            Rectangle { visible: !shotSel.box; anchors.fill: parent; color: shotSel.dim }\n'
     '            Rectangle { visible: shotSel.box; x: 0; y: 0; width: parent.width; height: Math.max(0, shotSel.sy); color: shotSel.dim }\n'
     '            Rectangle { visible: shotSel.box; x: 0; y: shotSel.sy + shotSel.sh; width: parent.width; height: Math.max(0, parent.height - y); color: shotSel.dim }\n'
     '            Rectangle { visible: shotSel.box; x: 0; y: shotSel.sy; width: Math.max(0, shotSel.sx); height: shotSel.sh; color: shotSel.dim }\n'
     '            Rectangle { visible: shotSel.box; x: shotSel.sx + shotSel.sw; y: shotSel.sy; width: Math.max(0, parent.width - x); height: shotSel.sh; color: shotSel.dim }\n'
     '            Rectangle { visible: shotSel.box; x: shotSel.sx; y: shotSel.sy; width: shotSel.sw; height: shotSel.sh\n'
     '                        color: "transparent"; border.width: 1; border.color: "#ffffff" }\n'
     '            Text { visible: shotSel.box && shotSel.sw > 40; x: shotSel.sx + 6; y: shotSel.sy + shotSel.sh + 6\n'
     '                   text: Math.round(shotSel.sw) + " × " + Math.round(shotSel.sh); color: "#ffffff"\n'
     '                   style: Text.Outline; styleColor: "#000000"; font { family: root.fontBody; pixelSize: 11 } }\n'
     '        }\n'
     '    }\n}\n'),
]

# Tab shortcuts (Super+H Home, Super+C Claude, Super+Z Zen): the same shortcut opens its tab,
# switches to it from another one, or closes it; with Keep focus on, opening it also latches
# typing to the island (as if you'd double-tapped Ctrl). Super+Up/Down scroll the island while
# it's open with Keep focus on (hypr/custom/island-type.lua calls islandScroll).
SHELL += [
    ('        function controls(): void { root.togglePage("main"); }\n',
     '        function controls(): void { root.keyTab("main"); }   ' + TAG + ': Super+H\n'
     '        function tab(name: string): void { root.keyTab(name); }\n'
     '        function islandScroll(dir: string): void { root.islandScroll(dir); }\n'),
    ('    property bool keepAwake: false\n',
     '    property bool keepAwake: false\n'
     '    // ' + TAG + ': a tab opened by its shortcut takes typing right away (IslandKeys latches)\n'
     '    property bool islandLatchNext: false\n'
     '    function keyTab(name) {\n'
     '        var wasOpen = root.expanded && root.page === name;\n'
     '        root.togglePage(name);\n'
     '        if (!wasOpen && root.expanded && root.page === name && root.keepFocus) root.islandLatchNext = true;\n'
     '    }\n'
     '    // the largest scrollable view on the open page, flicked like a wheel turn\n'
     '    function islandScroll(dir) {\n'
     '        var it = contentLoader.item;\n'
     '        if (!root.expanded || !it) return;\n'
     '        var best = null, bestA = 0;\n'
     '        function walk(o, depth) {\n'
     '            if (!o || depth > 48 || o.visible === false) return;\n'
     '            if (o.flick !== undefined && o.contentHeight !== undefined && o.contentHeight > o.height + 1 && o.height > 40) {\n'
     '                var a = o.width * o.height;\n'
     '                if (a > bestA) { best = o; bestA = a; }\n'
     '            }\n'
     '            var ch = o.children;\n'
     '            if (ch) for (var i = 0; i < ch.length; i++) walk(ch[i], depth + 1);\n'
     '        }\n'
     '        walk(it, 0);\n'
     '        if (!best) return;\n'
     '        // a fixed step, eased; held keys repeat it (steps add up while one is still easing)\n'
     '        var step = dir === "up" ? -60 : 60;\n'
     '        var from = (islandScrollAnim.running && islandScrollAnim.target === best) ? islandScrollAnim.to : best.contentY;\n'
     '        var lo = best.originY, hi = best.originY + Math.max(0, best.contentHeight - best.height);\n'
     '        var to = Math.max(lo, Math.min(hi, from + step));\n'
     '        if (to === best.contentY) return;\n'
     '        islandScrollAnim.stop(); best.cancelFlick();\n'
     '        islandScrollAnim.target = best; islandScrollAnim.from = best.contentY; islandScrollAnim.to = to;\n'
     '        islandScrollAnim.start();\n'
     '    }\n'
     '    NumberAnimation { id: islandScrollAnim; property: "contentY"; duration: root.noMotion ? 0 : 120; easing.type: Easing.OutCubic }\n'),
]


# ---- Picture viewer zoom (v97): MediaView.qml (Panacea's own) - wheel / pinch / double-click /
# + - 0 zoom at the cursor, drag pans, Esc back to fit. The first zoom loads the full-resolution
# original (the normal view decodes at the stage's size), so zooming in stays sharp. Off for videos
# and while cropping (crop maps the unzoomed picture).
MEDIA = [
    ("    property bool cropMode: sys.mediaCrop\n",
     "    property bool cropMode: sys.mediaCrop\n"
     "    property real zoom: 1          " + TAG + ": zoom (1 = fit)\n"
     "    property real panX: 0\n"
     "    property real panY: 0\n"
     "    property bool everZoomed: false\n"
     "    onCropModeChanged: resetZoom()\n"
     "    onPathChanged: { resetZoom(); everZoomed = false; }\n"
     "    function resetZoom() { zoom = 1; panX = 0; panY = 0; }\n"
     "    function zoomAt(px, py, f) {\n"
     "        if (view.isVideo || view.cropMode) return;\n"
     "        var z = Math.max(1, Math.min(16, view.zoom * f));\n"
     "        if (z > 1.001) view.everZoomed = true;\n"
     "        var cx = (px - view.panX) / view.zoom, cy = (py - view.panY) / view.zoom;\n"
     "        view.zoom = z;\n"
     "        if (z <= 1.001) { view.panX = 0; view.panY = 0; return; }\n"
     "        view.panTo(px - cx * z, py - cy * z);\n"
     "    }\n"
     "    function panTo(x, y) {   // keeps the picture on the stage (centred when it's smaller)\n"
     "        var z = view.zoom, w = stage.width, h = stage.height;\n"
     "        var pw = shot.paintedWidth * z, ph = shot.paintedHeight * z, ox = shot.offX * z, oy = shot.offY * z;\n"
     "        view.panX = pw <= w ? (w - pw) / 2 - ox : Math.min(-ox, Math.max(w - ox - pw, x));\n"
     "        view.panY = ph <= h ? (h - ph) / 2 - oy : Math.min(-oy, Math.max(h - oy - ph, y));\n"
     "    }\n"),
    ("        if (view.cropMode) { view.sys.mediaCrop = false; return; }\n        view.sys.collapse();\n",
     "        if (view.cropMode) { view.sys.mediaCrop = false; return; }\n"
     "        if (view.zoom > 1.001) { view.resetZoom(); return; }\n"
     "        view.sys.collapse();\n"),
    ("        } else if (event.key === Qt.Key_C) {\n",
     "        } else if (!view.isVideo && !view.cropMode && (event.key === Qt.Key_Plus || event.key === Qt.Key_Equal)) {\n"
     "            view.zoomAt(stage.width / 2, stage.height / 2, 1.25);\n"
     "            event.accepted = true;\n"
     "        } else if (!view.isVideo && !view.cropMode && (event.key === Qt.Key_Minus || event.key === Qt.Key_Underscore)) {\n"
     "            view.zoomAt(stage.width / 2, stage.height / 2, 0.8);\n"
     "            event.accepted = true;\n"
     "        } else if (!view.isVideo && event.key === Qt.Key_0) {\n"
     "            view.resetZoom();\n"
     "            event.accepted = true;\n"
     "        } else if (event.key === Qt.Key_C) {\n"),
    ("                fillMode: Image.PreserveAspectFit\n                playing: visible\n",
     "                fillMode: Image.PreserveAspectFit\n"
     "                transform: [ Scale { xScale: view.zoom; yScale: view.zoom }, Translate { x: view.panX; y: view.panY } ]\n"
     "                playing: visible\n"),
    ("                visible: !view.isVideo && !view.isAnimated\n                source: (!view.isVideo && !view.isAnimated) ? \"file://\" + view.path : \"\"\n",
     "                visible: !view.isVideo && !view.isAnimated && !(view.zoom > 1.001 && shotFull.status === Image.Ready)\n"
     "                source: (!view.isVideo && !view.isAnimated) ? \"file://\" + view.path : \"\"\n"
     "                transform: [ Scale { xScale: view.zoom; yScale: view.zoom }, Translate { x: view.panX; y: view.panY } ]\n"),
    ("                sourceSize: Qt.size(stage.width, stage.height)\n            }\n",
     "                sourceSize: Qt.size(stage.width, stage.height)\n            }\n"
     "            Image {   // " + TAG + ": the original, full resolution, once you zoom in\n"
     "                id: shotFull\n"
     "                anchors.fill: parent\n"
     "                visible: !view.isVideo && !view.isAnimated && view.zoom > 1.001 && status === Image.Ready\n"
     "                source: (view.everZoomed && !view.isVideo && !view.isAnimated) ? \"file://\" + view.path : \"\"\n"
     "                fillMode: Image.PreserveAspectFit\n"
     "                asynchronous: true\n"
     "                cache: false\n"
     "                smooth: true\n"
     "                mipmap: true\n"
     "                transform: [ Scale { xScale: view.zoom; yScale: view.zoom }, Translate { x: view.panX; y: view.panY } ]\n"
     "            }\n"),
    ("            // клик по видео — пауза/продолжить\n",
     "            // " + TAG + ": zoom - wheel / double-click / pinch at the cursor, drag pans\n"
     "            MouseArea {\n"
     "                anchors.fill: parent\n"
     "                visible: !view.isVideo && !view.cropMode\n"
     "                cursorShape: view.zoom > 1.001 ? (pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor) : Qt.ArrowCursor\n"
     "                preventStealing: true\n"
     "                property real lx: 0\n"
     "                property real ly: 0\n"
     "                onPressed: m => { console.info(\"zoomdbg press\"); lx = m.x; ly = m.y; }\n"
     "                onPositionChanged: m => {\n"
     "                    if (pressed && view.zoom > 1.001) { view.panTo(view.panX + m.x - lx, view.panY + m.y - ly); lx = m.x; ly = m.y; }\n"
     "                }\n"
     "                onDoubleClicked: m => { if (view.zoom > 1.001) view.resetZoom(); else view.zoomAt(m.x, m.y, 3); }\n"
     "                // a touchpad (pixel deltas) scrolls the zoomed picture; a mouse wheel, or Ctrl + either, zooms\n"
     "                onWheel: w => {\n"
     "                    console.info(\"zoomdbg wheel\", w.angleDelta.x, w.angleDelta.y, w.pixelDelta.x, w.pixelDelta.y, w.modifiers, w.device ? w.device.type : -1);\n"
     "                    var pad = (w.pixelDelta.x !== 0 || w.pixelDelta.y !== 0) || (w.device && w.device.type === PointerDevice.TouchPad);\n"
     "                    if (pad && !(w.modifiers & Qt.ControlModifier)) {\n"
     "                        if (view.zoom > 1.001) {\n"
     "                            var dx = w.angleDelta.x ? w.angleDelta.x * 0.6 : w.pixelDelta.x * 6, dy = w.angleDelta.y ? w.angleDelta.y * 0.6 : w.pixelDelta.y * 6;\n"
     "                            view.panTo(view.panX + dx, view.panY + dy);\n"
     "                        }\n"
     "                    } else {\n"
     "                        var d = w.angleDelta.y || w.pixelDelta.y;\n"
     "                        if (d) view.zoomAt(w.x, w.y, Math.pow(1.0015, d));\n"
     "                    }\n"
     "                    w.accepted = true;\n"
     "                }\n"
     "                PinchHandler {   // touchpad pinch\n"
     "                    target: null\n"
     "                    acceptedDevices: PointerDevice.TouchPad | PointerDevice.TouchScreen\n"
     "                    property real last: 1\n"
     "                    onActiveChanged: { console.info(\"zoomdbg pinch active\", active); last = 1; }\n"
     "                    onActiveScaleChanged: { console.info(\"zoomdbg pinch\", activeScale); view.zoomAt(centroid.position.x, centroid.position.y, activeScale / last); last = activeScale; }\n"
     "                }\n"
     "            }\n"

     "            Rectangle {   // how far in\n"
     "                visible: view.zoom > 1.001 && !view.isVideo\n"
     "                anchors { left: parent.left; top: parent.top; margins: 10 }\n"
     "                height: 22; radius: 11\n"
     "                width: zoomLabel.implicitWidth + 16\n"
     "                color: Qt.rgba(0, 0, 0, 0.6)\n"
     "                Text {\n"
     "                    id: zoomLabel\n"
     "                    anchors.centerIn: parent\n"
     "                    text: (Math.round(view.zoom * 10) / 10) + \"×\"\n"
     "                    color: \"#ffffff\"\n"
     "                    font { family: view.sys.fontFam; pixelSize: 11 }\n"
     "                }\n"
     "            }\n"
     "            // клик по видео — пауза/продолжить\n"),
]


# ---- v104: the Claude tab opens straight to its real height. ChatView is a fixed 520 tall, but a
# big chat takes a few frames to build, so the capsule first animated to the previous page's
# height and then jumped ("settled") once the view reported its size. Prime contentH on the switch.
SHELL += [
    ("        Connections {\n            target: contentLoader\n            function onItemChanged() { capsule.refreshContentH(); }\n        }\n",
     "        Connections {\n            target: contentLoader\n            function onItemChanged() { capsule.refreshContentH(); }\n        }\n"
     "        // " + TAG + ": pages whose height is known up front get it at once (no late jump)\n"
     "        Connections {\n"
     "            target: root\n"
     "            function prime() {\n"
     "                if (root.page === \"chat\" && !root.settingsMode)\n"
     "                    capsule.contentH = 520 + (root.tabsPage ? 75 : 30);\n"
     "            }\n"
     "            function onPageChanged() { prime(); }\n"
     "            function onExpandedChanged() { if (root.expanded) prime(); }\n"
     "        }\n"),
]


# ---- v107: colours only - the island's tab pills (the tab strip and the extra page's tab) use the
# kit's `selected` (sys.pk) instead of their own white .12, like every island screen (ui/DESIGN.md).

# ---- v106: one ChatView for the shell's life (see the comment in the QML)
SHELL += [
    ("        Component { id: chatComp; ChatView { sys: root } }\n",
     '        // ' + TAG + ': the chat is built once and kept: opening the Claude tab only slots it in\n        // (it used to rebuild the whole conversation on every open, after the island had landed:\n        // a hitch and a late zoom-in that read as the island "settling")\n        Item {\n            id: chatKeepHome\n            visible: false\n            width: root.panelW - 30; height: 520\n        }\n        ChatView {\n            id: chatKeep\n            sys: root\n            parent: chatKeepHome\n            width: chatKeepHome.width; height: chatKeepHome.height\n        }\n        Component {\n            id: chatComp\n            FocusScope {\n                id: chatSlot\n                implicitHeight: chatKeep.implicitHeight\n                function goBack() { return typeof chatKeep.goBack === "function" ? chatKeep.goBack() : false; }\n                Component.onCompleted: {\n                    chatKeep.parent = chatSlot;\n                    chatKeep.width = Qt.binding(function () { return chatSlot.width; });\n                    chatKeep.height = Qt.binding(function () { return chatSlot.height; });\n                    chatKeep.focus = true;\n                    if (typeof chatKeep.takePending === "function") chatKeep.takePending();\n                    Qt.callLater(function () { chatKeep.forceActiveFocus(); });\n                }\n                Component.onDestruction: {\n                    chatKeep.parent = chatKeepHome;\n                    chatKeep.width = Qt.binding(function () { return chatKeepHome.width; });\n                    chatKeep.height = Qt.binding(function () { return chatKeepHome.height; });\n                }\n            }\n        }\n'),
]

# ---- v108: one inset (pk.inset, 12) between the island's edge and every page (ui/DESIGN.md,
# "Corners and insets"): the page is 2 * inset narrower than the island, sits inset from its sides
# and bottom (tab pages still start below the tab strip, at 55), and the heights that add the page's
# margins (contentH, pageMaxH, the chat's primed height) use the same numbers. The Zen bar's island
# corner is its field's radius + the inset while hovered (ZenBar.islandR).
# `room` (the page fades in by the room the morphing island already has) no longer hard-codes the
# old 30 px of slack: it is measured past the page's own 2 * inset, so a page at rest is fully
# opaque for any inset (v102 left every page at (20 / 24)^2 = 69 % opacity: the "grey" island).
SHELL += [
    ("root.panelW) - 30   " + TAG + "\n",
     "root.panelW) - 2 * root.pk.inset   " + TAG + ": one inset (12) on both sides\n"),
    ("            anchors.topMargin: root.tabsPage && !root.settingsMode ? 55 : 15\n",
     "            anchors.topMargin: root.tabsPage && !root.settingsMode ? 55 : root.pk.inset   " + TAG + "\n"),
    ("var target = it.implicitHeight + (root.tabsPage && !root.settingsMode ? 75 : 30);\n",
     "var target = it.implicitHeight + (root.tabsPage && !root.settingsMode ? 55 + root.pk.inset : 2 * root.pk.inset);   " + TAG + "\n"),
    ("capsule.contentH = 520 + (root.tabsPage ? 75 : 30);\n",
     "capsule.contentH = 520 + (root.tabsPage ? 55 + root.pk.inset : 2 * root.pk.inset);   " + TAG + ": = applyContentH\n"),
    ("readonly property int pageMaxH: cfg.expandedH - (tabsPage ? 75 : 30)\n",
     "readonly property int pageMaxH: cfg.expandedH - (tabsPage ? 55 + pk.inset : 2 * pk.inset)   " + TAG + "\n"),
    ("            width: root.panelW - 30; height: 520\n",
     "            width: root.panelW - 2 * root.pk.inset; height: 520   " + TAG + "\n"),
    ("root.floatFx ? (parent.width - width + 156) / 160   " + TAG + ": floating: the page grows in with the shape\n"
     "                                                                         : (parent.width - width - 4) / 24)), 2) : 0\n",
     "root.floatFx ? (parent.width - width - 2 * root.pk.inset + 186) / 160   " + TAG + ": floating: the page grows in with the shape\n"
     "                                                                         : (parent.width - width - 2 * root.pk.inset + 26) / 24)), 2) : 0   // the slack past the page's own inset: 1 at rest for any inset\n"),
    ("                   ? root.cfg.islandRadius : root.pillH / 2)\n",
     "                   ? root.cfg.islandRadius : root.zenBarShown ? zenBarItem.islandR : root.pillH / 2)   " + TAG + ": the hovered Zen bar is concentric with its field\n"),
]


# ---- v109: the island's outline has G2 corners (PkSquircle's clothoid corner, smoothing pk.smooth),
# like every surface inside it and the activity glow (IslandGlow). The capsule stays the Rectangle
# that morphs and clips (its four radii are the PkMorph springs), but draws nothing itself: its fill
# is a PkSquircle child bound to the same radii and size, so fill and outline change in the same
# binding pass, every frame. The same outline is used by everything that has to match it: the split's
# left cover, the file-drop target, the detached panel and the charging wave's clip.
SHELL += [
    ('import "Themes.js" as Themes\n',
     'import "Themes.js" as Themes\n'
     'import "PkSquircle.js" as Sq   ' + TAG + ': G2 corners\n'),
    ("        color: root.colBg\n        // Углы у прижатой кромки срезаны",
     '        color: "transparent"   ' + TAG + ': the fill is the G2 outline (capsuleFill), on the same morphing radii\n'
     "        PkSquircle {\n"
     "            id: capsuleFill\n"
     "            anchors.fill: parent\n"
     "            z: -1\n"
     "            gpu: true\n"
     "            color: root.colBg\n"
     "            smoothing: root.pk.smooth\n"
     "            topLeftRadius: capsule.topLeftRadius; topRightRadius: capsule.topRightRadius\n"
     "            bottomLeftRadius: capsule.bottomLeftRadius; bottomRightRadius: capsule.bottomRightRadius\n"
     "        }\n"
     "        // Углы у прижатой кромки срезаны"),
    ("        radius: root.cfg.islandRadius > 0 ? root.cfg.islandRadius : 24\n        color: root.colBg\n",
     "        radius: root.pk.rIsland   " + TAG + ": the island's corner, G2 (the fill below)\n"
     '        color: "transparent"\n'
     "        PkSquircle { anchors.fill: parent; z: -1; gpu: true; color: root.colBg; radius: root.pk.rIsland; smoothing: root.pk.smooth }\n"),
    ("        Rectangle {\n            id: leftCover\n",
     "        PkSquircle {   " + TAG + ": G2, exactly the capsule's fill\n            id: leftCover\n            gpu: true\n            smoothing: root.pk.smooth\n"),
    ("        Rectangle {\n            anchors.fill: parent\n            z: 499\n            visible: (root.fileOverIsland || fileAbsorbAnimation.running) && !root.expanded\n            color: root.colBg\n            radius: Math.min(18, height / 2)\n",
     "        PkSquircle {   " + TAG + ": the drop target covers the island exactly (its G2 outline)\n"
     "            anchors.fill: parent\n            z: 499\n            gpu: true\n            visible: (root.fileOverIsland || fileAbsorbAnimation.running) && !root.expanded\n            color: root.colBg\n"
     "            smoothing: root.pk.smooth\n"
     "            topLeftRadius: capsule.topLeftRadius; topRightRadius: capsule.topRightRadius\n"
     "            bottomLeftRadius: capsule.bottomLeftRadius; bottomRightRadius: capsule.bottomRightRadius\n"),
    ("                ctx.moveTo(tl, 0);\n                ctx.arcTo(width, 0, width, height, tr);\n                ctx.arcTo(width, height, 0, height, br);\n                ctx.arcTo(0, height, 0, 0, bl);\n                ctx.arcTo(0, 0, width, 0, tl);\n",
     "                var ol = Sq.path(width, height, tl, tr, br, bl, root.pk.smooth, 0);   " + TAG + ": the capsule's G2 outline\n"
     "                ctx.moveTo(ol[0].x, ol[0].y);\n"
     "                for (var oi = 1; oi < ol.length; oi++) ctx.lineTo(ol[oi].x, ol[oi].y);\n"),
]


# ---- v110: Panacea's own settings pages (shown in the detached settings island): their 32 px
# fields and buttons were r 10 / 8, between a pill and a card; the kit's rule is that fields and
# buttons are pills (h / 2, ui/DESIGN.md "Corners and insets"). Geometry only (their colours are
# Panacea's). Best effort, file by file: a page Panacea changed is skipped, never the whole patch.
PILL = "radius: height / 2   " + TAG + ": a pill (ui/DESIGN.md)\n"
SYSTEM += [("radius: 10\n", PILL, "all")]
APPEARANCE += [("                    Layout.preferredHeight: 32\n                    radius: 8\n",
                "                    Layout.preferredHeight: 32\n                    " + PILL)]
SETPAGES = {name: [("radius: 10\n", PILL, "all")]
            for name in ("SetClock.qml", "SetDisplay.qml", "SetInput.qml", "SetLauncher.qml", "SetLock.qml", "SetWeather.qml")}


# ---- v111: the "Save password?" card (VaultSavePage.qml) tells how the save went. pVaultSave /
# pVaultLoad log their stderr (console.warn); the card stays through the save: "Saving..." then
# "Saved to Proton Pass", "Saved on this computer only" (Proton unreachable, exit 4) or the reason
# (vault-proton.py's last "vault-proton: " line); a notification instead if the card was closed.
# The clipboard trigger never opens over (or for) the polkit prompt, sets the page instead of
# toggling it, and the prompt is dropped when the island collapses. The label is the window's
# title (browser suffix trimmed), not its class.
SHELL += [
    ("        id: pVaultLoad\n        stdinEnabled: true\n",
     "        id: pVaultLoad\n        stdinEnabled: true\n"
     '        stderr: StdioCollector { onStreamFinished: if (text.trim().length) console.warn("vault load: " + text.trim()) }   ' + TAG + "\n"),
    ("        id: pVaultSave\n        stdinEnabled: true\n        onExited: code => {\n",
     "        id: pVaultSave\n        stdinEnabled: true\n"
     "        stderr: StdioCollector { onStreamFinished: root.vaultSaveStderr(text) }   " + TAG + "\n"
     "        onExited: code => {\n"
     "            root.vaultSaveExited(code);   " + TAG + "\n"),
    ('                if (root.vaultPrompt && root.vaultPrompt.pw === s) return;\n'
     '                root.vaultPrompt = { pw: s, label: "" };\n'
     '                pVaultWhere.running = true;\n'
     '                root.togglePage("vaultsave");\n',
     '                ' + TAG + ': never over the polkit prompt, nor for the password just typed into it\n'
     '                if (root.authActive || root.page === "auth" || Date.now() - root.vaultAuthAt < 8000) return;\n'
     '                if (root.vaultSaveState === "saving") return;   // one save at a time\n'
     '                if (root.vaultPrompt && root.vaultPrompt.pw === s && root.expanded && root.page === "vaultsave") return;\n'
     '                root.vaultSaveState = ""; root.vaultSaveMsg = "";\n'
     '                root.vaultPrompt = { pw: s, label: "" };\n'
     '                pVaultWhere.running = true;\n'
     '                if (root.pageEnabled("vaultsave")) root.openSub("vaultsave");   // set the page, never toggle it\n'),
    (r"""            + "niri msg --json focused-window 2>/dev/null | jq -r '.app_id // \"\"'; "
            + "else hyprctl activewindow -j 2>/dev/null | jq -r '.initialClass // .class // \"\"'; fi"]
""",
     r"""            + "niri msg --json focused-window 2>/dev/null | jq -r '(.title // \"\"), (.app_id // \"\")'; "
            + "else hyprctl activewindow -j 2>/dev/null | jq -r '(.title // \"\"), (.initialClass // .class // \"\")'; fi"]   """ + TAG + """: title, then class
"""),
    ("                var c = text.trim();\n"
     "                if (c.length === 0 || !root.vaultPrompt) return;\n"
     "                root.vaultPrompt = { pw: root.vaultPrompt.pw,\n"
     "                                     label: c.charAt(0).toUpperCase() + c.slice(1) };\n",
     "                root.vaultWhereLabel(text);   " + TAG + "\n"),
    ('    function dismissVaultPrompt() {\n'
     '        root.vaultPrompt = null;\n'
     '        if (root.page === "vaultsave") root.collapse();\n'
     '    }\n',
     '    function dismissVaultPrompt() {\n'
     '        root.vaultPrompt = null;\n'
     '        if (root.vaultSaveState !== "saving") { root.vaultSaveState = ""; root.vaultSaveMsg = ""; }   ' + TAG + '\n'
     '        if (root.page === "vaultsave") root.collapse();\n'
     '    }\n'
     '\n'
     '    ' + TAG + ': the save card\'s progress and result (VaultSavePage.qml)\n'
     '    property string vaultSaveState: ""   // "" | saving | saved | local | error | exists\n'
     '    property string vaultSaveMsg: ""\n'
     '    property string vaultSaveLabel: ""\n'
     '    property int    vaultSaveCode: 0\n'
     '    property string vaultSaveErr: ""\n'
     '    property real   vaultAuthAt: 0       // the polkit prompt opened or closed (ms)\n'
     '    Connections {\n'
     '        target: root\n'
     '        function onAuthActiveChanged() {\n'
     '            root.vaultAuthAt = Date.now();\n'
     '            // copied just before the prompt: most likely the password for it\n'
     '            if (root.authActive && root.vaultPrompt && root.vaultSaveState !== "saving") {\n'
     '                root.vaultPrompt = null; root.vaultSaveState = ""; root.vaultSaveMsg = "";\n'
     '            }\n'
     '        }\n'
     '        function onExpandedChanged() { if (!root.expanded) vaultCollapseCheck.restart(); }\n'
     '    }\n'
     '    Timer {   // collapsed for good (not a page swap): drop the prompt; a running save reports by notification\n'
     '        id: vaultCollapseCheck\n'
     '        interval: root.animMs + 80\n'
     '        onTriggered: {\n'
     '            if (root.expanded || root.vaultSaveState === "saving") return;\n'
     '            root.vaultPrompt = null; root.vaultSaveState = ""; root.vaultSaveMsg = "";\n'
     '        }\n'
     '    }\n'
     '    function vaultWhereLabel(out) {\n'
     '        if (!root.vaultPrompt) return;\n'
     '        var l = String(out || "").split("\\n");\n'
     '        var title = String(l[0] || "").trim(), cls = String(l[1] || "").trim();\n'
     '        title = title.replace(/\\s+[\\u2014\\u2013-]\\s+(Zen Browser|Zen|Mozilla Firefox|Firefox( Developer Edition| Nightly)?|LibreWolf|Floorp|Waterfox|Google Chrome|Chromium|Brave|Vivaldi|Microsoft\\u200b? Edge|Opera)$/i, "").trim();\n'
     '        if (title.length > 80) title = title.slice(0, 79) + "\\u2026";\n'
     '        var c = title.length ? title : cls.length ? cls.charAt(0).toUpperCase() + cls.slice(1) : "";\n'
     '        if (c.length) root.vaultPrompt = { pw: root.vaultPrompt.pw, label: c };\n'
     '    }\n'
     '    function vaultSavePrompt(label, login) {\n'
     '        if (!root.vaultPrompt || !root.vaultUnlocked || root.vaultSaveState === "saving") return;\n'
     '        if (root.vaultHas(root.vaultPrompt.pw)) { root.vaultSaveState = "exists"; return; }\n'
     '        root.vaultSaveLabel = String(label || "Untitled");\n'
     '        root.vaultSaveMsg = ""; root.vaultSaveErr = ""; root.vaultSaveCode = 0;\n'
     '        root.vaultSaveState = "saving";\n'
     '        root.vaultAdd(root.vaultSaveLabel, login, root.vaultPrompt.pw);\n'
     '    }\n'
     '    function vaultSaveRetry() {\n'
     '        if (!root.vaultUnlocked || (root.vaultSaveState !== "error" && root.vaultSaveState !== "local")) return;\n'
     '        root.vaultSaveMsg = ""; root.vaultSaveErr = ""; root.vaultSaveCode = 0;\n'
     '        root.vaultSaveState = "saving";\n'
     '        root.vaultSave();\n'
     '    }\n'
     '    function vaultSaveStderr(text) {\n'
     '        var t = String(text || "").trim();\n'
     '        if (!t.length) return;\n'
     '        console.warn("vault save: " + t);\n'
     '        var lines = t.split("\\n"), last = "";\n'
     '        for (var i = lines.length - 1; i >= 0 && !last.length; i--)\n'
     '            if (lines[i].indexOf("vault-proton: ") === 0) last = lines[i].slice(14);\n'
     '        root.vaultSaveErr = (last.length ? last : lines[lines.length - 1]).slice(0, 240);\n'
     '    }\n'
     '    function vaultSaveExited(code) {\n'
     '        if (root.vaultSaveState !== "saving") return;\n'
     '        root.vaultSaveCode = code;   // the last write wins: it carried the whole list again\n'
     '        vaultSaveSettle.restart();\n'
     '    }\n'
     '    Timer {   // after stderr has arrived, and only once no other write follows\n'
     '        id: vaultSaveSettle\n'
     '        interval: 250\n'
     '        onTriggered: {\n'
     '            if (root.vaultSaveState !== "saving") return;\n'
     '            if (pVaultSave.running || root.vaultDirty || vaultSaveTimer.running) return;\n'
     '            root.vaultSaveFinish(root.vaultSaveCode, root.vaultSaveErr);\n'
     '        }\n'
     '    }\n'
     '    function vaultSaveFinish(code, err) {\n'
     '        var st = code === 0 ? "saved" : code === 4 ? "local" : "error";\n'
     '        var msg = code === 0 ? ""\n'
     '                : code === 4 ? "Proton Pass is unreachable. It will be added there on the next save."\n'
     '                : err.length ? err.charAt(0).toUpperCase() + err.slice(1)\n'
     '                : "Saving failed (exit code " + code + ").";\n'
     '        root.vaultSaveState = st; root.vaultSaveMsg = msg;\n'
     '        if (root.expanded && root.page === "vaultsave" && root.vaultPrompt) return;   // the card shows it\n'
     '        root.vaultNotify(st === "saved" ? "Saved to Proton Pass" : st === "local" ? "Saved on this computer only"\n'
     '                                        : "Couldn\'t save to Proton Pass",\n'
     '                         st === "saved" ? root.vaultSaveLabel : msg, st === "error");\n'
     '        root.vaultPrompt = null; root.vaultSaveState = ""; root.vaultSaveMsg = "";\n'
     '    }\n'
     '    Process { id: pVaultNotify }\n'
     '    function vaultNotify(title, body, bad) {\n'
     '        pVaultNotify.command = ["notify-send", "-a", "Proton Pass", "-i", bad ? "dialog-warning" : "dialog-password",\n'
     '                                String(title), String(body || "")];\n'
     '        pVaultNotify.running = true;\n'
     '    }\n'),
]


# ---- v112-v113: no selected / hover pill anywhere (BUILD-SPEC, owner feedback r4). The island's tab
# strip has no pill behind the current tab: its icon is filled / full white and its bold name shows;
# every tab icon and logo is full white (never dimmed: main navigation, like X's sidebar). The page
# tab, the gear / power / bell / close have no veil either: the icon fills on hover. pageIcon takes
# its names from PkFeatures.js (one icon per feature: Updates is the same arrow as on Home, not a
# box). Files: the selected rows / tiles show a check (bold name) instead of a tint and an outline,
# no hover / current washes, no veils behind the toolbar's buttons, places and disks.
NOPILL = '"transparent"   ' + TAG + ': no pill (BUILD-SPEC)'
SHELL += [
    ('import "PkSquircle.js" as Sq   ' + TAG + ': G2 corners\n',
     'import "PkSquircle.js" as Sq   ' + TAG + ': G2 corners\n'
     'import "PkFeatures.js" as Feat   ' + TAG + ': one icon per feature\n'),
    ('    function pageIcon(p) {\n        return ({',
     '    function pageIcon(p) {   ' + TAG + ': PkFeatures.js first (the same icon everywhere)\n        return Feat.icons[p] || ({'),
    ("color: root.page === modelData.page ? root.pk.selected : root.pk.veil(0)   // v107: the kit's selected", "color: " + NOPILL),
    ('kind: modelData.page === "main" ? "home" : "chat"; tint: root.page === modelData.page ? root.colFg : root.colMuted',
     'kind: modelData.page === "main" ? "home" : "chat"; tint: root.colFg'),
    ('                        Text { visible: modelData.page === "main"; anchors.verticalCenter: parent.verticalCenter\n'
     '                               width: 19; horizontalAlignment: Text.AlignHCenter\n'
     '                               text: String.fromCodePoint(0xF02DC); color: root.page === modelData.page ? root.colFg : root.colMuted\n'
     '                               font { family: root.fontFam; pixelSize: 18 } }\n',
     '                        PkIcon { visible: modelData.page === "main"; sys: root; anchors.verticalCenter: parent.verticalCenter   ' + TAG + ': the kit\'s house: outline / filled\n'
     '                                 name: "home"; size: 19; filled: root.page === "main"; color: root.colFg }\n'),
    ("                                opacity: root.page === modelData.page ? 1 : 0.55 }\n", "                                opacity: 1 }   " + TAG + ": logos never dimmed\n", "all"),
    ('                                 name: "discord-logo"; size: 18; filled: true\n'
     '                                 color: root.page === modelData.page ? root.colFg : root.colMuted\n',
     '                                 name: "discord-logo"; size: 18; filled: true\n'
     '                                 color: root.colFg   ' + TAG + '\n'),
    ('                                        opacity: root.page === "bots" ? 1 : 0.6\n', '                                        opacity: 1   ' + TAG + '\n'),
    ('                               BotsGlyph { visible: !parent.b; anchors.centerIn: parent; size: 18\n'
     '                                        color: root.page === "bots" ? root.colFg : root.colMuted }\n',
     '                               BotsGlyph { visible: !parent.b; anchors.centerIn: parent; size: 18\n'
     '                                        color: root.page === "bots" ? root.pk.accentFull : root.colFg }   ' + TAG + '\n'),
    ("                color: root.pk.selected   // v107: the kit's selected\n", "                color: " + NOPILL + "\n"),
    ('                color: gearMa.containsMouse ? root.pk.hover : "transparent"\n'
     '                PkIcon { sys: root; anchors.centerIn: parent; name: "gear-six"; size: root.pk.iMd; color: gearMa.containsMouse ? root.pk.fg : root.pk.soft }\n',
     '                color: ' + NOPILL + '\n'
     '                PkIcon { sys: root; anchors.centerIn: parent; name: "gear-six"; size: root.pk.iMd; active: gearMa.containsMouse; color: root.pk.fg }\n'),
    ('                color: powerMa.containsMouse ? root.pk.hover : "transparent"\n'
     '                PkIcon { sys: root; anchors.centerIn: parent; name: "power"; size: root.pk.iMd; color: powerMa.containsMouse ? root.pk.fg : root.pk.soft }\n',
     '                color: ' + NOPILL + '\n'
     '                PkIcon { sys: root; anchors.centerIn: parent; name: "power"; size: root.pk.iMd; active: powerMa.containsMouse; color: root.pk.fg }\n'),
    ('                color: bellMa.containsMouse || root.page === "notif" ? root.pk.hover : "transparent"\n'
     '                PkIcon { sys: root; anchors.centerIn: parent; name: root.dnd ? "bell-slash" : "bell"; size: root.pk.iMd; filled: root.page === "notif"\n'
     '                         color: bellMa.containsMouse || root.page === "notif" ? root.pk.fg : root.pk.soft }\n',
     '                color: ' + NOPILL + '\n'
     '                PkIcon { sys: root; anchors.centerIn: parent; name: root.dnd ? "bell-slash" : "bell"; size: root.pk.iMd; filled: root.page === "notif"\n'
     '                         active: bellMa.containsMouse; color: root.pk.fg }\n'),
    ('                color: keepCloseMa.containsMouse ? root.pk.hover : "transparent"\n'
     '                PkIcon { sys: root; anchors.centerIn: parent; name: "x"; size: root.pk.iMd; color: keepCloseMa.containsMouse ? root.pk.fg : root.pk.soft }\n',
     '                color: ' + NOPILL + '\n'
     '                PkIcon { sys: root; anchors.centerIn: parent; name: "x"; size: root.pk.iMd; active: keepCloseMa.containsMouse; color: root.pk.fg }\n'),
]
# no "Panacea" in a notification (BUILD-SPEC): the VPN's says VPN, a screenshot's Screenshot, the
# small toasts their own title (Files, Battery). Panacea's own update notice keeps its name.
SHELL += [
    ('"--app-name", "Panacea VPN"', '"--app-name", "VPN"', "all"),
    ('        pShotSay.command = ["notify-send", "-a", "Panacea", "-i", String(path),\n',
     '        pShotSay.command = ["notify-send", "-a", "Screenshot", "-i", String(path),   ' + TAG + '\n'),
    ('        pShotSay.command = ["notify-send", "-a", "Panacea",\n                            "-h", "int:transient:1",\n                            String(title), String(body)];\n',
     '        pShotSay.command = ["notify-send", "-a", String(title),   ' + TAG + ': no "Panacea"\n                            "-h", "int:transient:1",\n                            String(title), String(body)];\n'),
]
FILES += [
    ("                        color: row.dropTarget\n"
     "                               ? Qt.rgba(view.sys.colOn.r, view.sys.colOn.g,\n"
     "                                         view.sys.colOn.b, 0.28)\n"
     "                             : row.isSelected\n"
     "                               ? Qt.rgba(view.sys.colOn.r, view.sys.colOn.g,\n"
     "                                         view.sys.colOn.b, 0.20)\n"
     "                             : index === view.current ? Qt.rgba(1, 1, 1, 0.09)\n"
     "                             : (rowMa.containsMouse ? Qt.rgba(1, 1, 1, 0.05) : \"transparent\")\n",
     "                        color: row.dropTarget   " + TAG + ": only a drop shows a tint; selected = check + bold\n"
     "                               ? Qt.rgba(view.sys.colOn.r, view.sys.colOn.g,\n"
     "                                         view.sys.colOn.b, 0.28)\n"
     "                             : \"transparent\"\n"),
    ("                        border.color: row.dropTarget ? view.sys.colOn\n"
     "                                    : row.isSelected ? view.sys.colOn\n"
     "                                    : \"transparent\"\n"
     "                        border.width: (row.dropTarget || row.isSelected) ? 1 : 0\n",
     "                        border.color: row.dropTarget ? view.sys.colOn : \"transparent\"   " + TAG + "\n"
     "                        border.width: row.dropTarget ? 1 : 0\n"),
    ("                        color: tile.dropTarget\n"
     "                               ? Qt.rgba(view.sys.colOn.r, view.sys.colOn.g,\n"
     "                                         view.sys.colOn.b, 0.28)\n"
     "                             : tile.isSelected\n"
     "                               ? Qt.rgba(view.sys.colOn.r, view.sys.colOn.g,\n"
     "                                         view.sys.colOn.b, 0.20)\n"
     "                             : index === view.current ? Qt.rgba(1, 1, 1, 0.09)\n"
     "                             : (tileMa.containsMouse ? Qt.rgba(1, 1, 1, 0.05) : \"transparent\")\n",
     "                        color: tile.dropTarget   " + TAG + ": only a drop shows a tint; selected = check + bold\n"
     "                               ? Qt.rgba(view.sys.colOn.r, view.sys.colOn.g,\n"
     "                                         view.sys.colOn.b, 0.28)\n"
     "                             : \"transparent\"\n"),
    ("                        border.color: tile.dropTarget ? view.sys.colOn\n"
     "                                    : tile.isSelected ? view.sys.colOn\n"
     "                                    : \"transparent\"\n"
     "                        border.width: (tile.dropTarget || tile.isSelected) ? 1 : 0\n",
     "                        border.color: tile.dropTarget ? view.sys.colOn : \"transparent\"   " + TAG + "\n"
     "                        border.width: tile.dropTarget ? 1 : 0\n"),
    # the selected file's icon becomes the bold check (MDI check)
    ("                                text: view.iconFor(row.model)\n"
     "                                color: row.model.eType === \"d\" ? view.sys.colOn : view.sys.colMuted\n",
     "                                text: row.isSelected ? String.fromCodePoint(0xF012C) : view.iconFor(row.model)   " + TAG + ": selected = the check\n"
     "                                color: row.isSelected ? view.sys.colFg : row.model.eType === \"d\" ? view.sys.colOn : view.sys.colMuted\n"),
    ("                                text: view.iconFor(tile.model)\n"
     "                                color: tile.model.eType === \"d\" ? view.sys.colOn\n"
     "                                                                : view.sys.colMuted\n",
     "                                text: tile.isSelected ? String.fromCodePoint(0xF012C) : view.iconFor(tile.model)   " + TAG + ": selected = the check\n"
     "                                color: tile.isSelected ? view.sys.colFg : tile.model.eType === \"d\" ? view.sys.colOn\n"
     "                                                                : view.sys.colMuted\n"),
    ('? view.sys.colHover : "transparent"', '? "transparent" : "transparent"', "all"),
    ("                        color: placeMa.containsMouse ? view.sys.colHover\n"
     "                             : (place.active ? Qt.rgba(1, 1, 1, 0.07) : \"transparent\")\n",
     "                        color: \"transparent\"   " + TAG + ": no wash\n"),
    ("                color: diskMa.containsMouse ? view.sys.colHover\n"
     "                     : (disk.active ? Qt.rgba(1, 1, 1, 0.07) : \"transparent\")\n",
     "                color: \"transparent\"   " + TAG + ": no wash\n"),
    ("        color: itemMa.containsMouse && enabledItem\n"
     "               ? (danger ? Qt.rgba(0.94, 0.27, 0.27, 0.18) : view.sys.colHover)\n"
     "               : \"transparent\"\n",
     "        color: \"transparent\"   " + TAG + ": no veil\n"),
]


# ---- v114 (build3, owner 2026-12-06): notifications as BUILD-SPEC "Notifications" says
# (/tmp/pk/brands2 stack.png design A and claude.png). The toast card: the app tile concentric with
# the card (36 px, r14 at the 12 px inset; PkAppTile), the card itself r26 while it shows (rIsland),
# "App · project · now" (PkNotif.js: no "Panacea"; Claude Code = the real Claude logo, the island
# chat's own Claude = the critter at 3 px, no disc), actions on one line with one white pill. A stack:
# the waiting toasts peek under the card as up to two scaled black layers (NotifStack.qml) and the card
# says "Show N more", which opens them as r14 blocks. Approvals: any notification carrying the
# panacea-allow action (Claude Code's now say "Claude Code", not "Panacea Claude"), the command in a
# nested r14 well, the countdown in the caption, Deny + a white "Allow once". The island chat's
# finished reply (chat-patch v64: a "Panacea Claude" notification) opens the chat.
# Also the hover rule (BUILD-SPEC "HOVER vs SELECTED"): hover = the subtle wash + a heavier outline
# icon, selected = filled + bold with no pill: the tab strip, the gear / power / bell / close and
# Files get their hover washes back (v112-v113 took them away with the selected pills).
_TOAST_OLD = r'''        // ------------------------------------------ свёрнутое: уведомление
        RowLayout {
            id: toastCapsule
            // Выше области нажатия карточки: сама она щелчки не перехватывает
            // (это просто текст и иконки), зато крестик внутри остаётся
            // доступным — иначе его накрыло бы прозрачной областью.
            z: 110
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.leftMargin: 16
            anchors.rightMargin: 14
            anchors.topMargin: root.approvalToast ? 16 : 12
            spacing: 12
            visible: root.toastActive && !root.btToastActive && !root.wifiToastActive && !root.acToastActive && !root.recPickActive && !root.voxActive
            opacity: visible ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: root.animFast } }

            // значок программы, если прислали
            Rectangle {
                // @TAG@
                readonly property bool claude: root.notifApp === "Panacea Claude"
                Layout.preferredWidth: claude ? 44 : 34
                Layout.preferredHeight: claude ? 40 : 34
                Layout.alignment: root.approvalToast ? Qt.AlignVCenter : Qt.AlignTop
                radius: root.pk.rSmall   // @TAG@: kit
                color: claude ? "transparent" : root.pk.veil(0.08)

                Image {
                    id: toastIcon
                    anchors.fill: parent
                    anchors.margins: 5
                    source: root.notifImage
                    // не Ready — значит не открылась: пусть лучше будет свой
                    // значок, чем клетчатый прямоугольник «битой картинки»
                    visible: source != "" && status === Image.Ready && !parent.claude
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                }
                PkIcon {
                    sys: root
                    anchors.centerIn: parent
                    visible: !toastIcon.visible && !parent.claude
                    name: root.notifUrgent ? "warning-circle" : "bell"; filled: true; size: 18
                    color: root.notifUrgent ? root.pk.accentText : root.pk.soft
                }
                // the pixel Claude, asking for you: arms wave in turn, feet tap, it blinks
                Item {
                    id: toastCritter
                    visible: parent.claude
                    anchors.centerIn: parent
                    readonly property int px: 4
                    property int frame: 0          // 0 left arm up, 1 rest, 2 right arm up, 3 rest
                    property bool blink: false
                    readonly property var frames: [
                        ["..XXXXXXX..", "XXXXXXXXX..", "XXXEXXXEX..", "..XXXXXXXXX", "..XXXXXXXXX", "..XXXXXXX..", "..X.X.X.X.."],   // left arm up
                        ["..XXXXXXX..", "..XXXXXXX..", "..XEXXXEX..", "XXXXXXXXXXX", "XXXXXXXXXXX", "..XXXXXXX..", ".X.X.X.X..."],   // rest
                        ["..XXXXXXX..", "..XXXXXXXXX", "..XEXXXEXXX", "XXXXXXXXX..", "XXXXXXXXX..", "..XXXXXXX..", "..X.X.X.X.."],   // right arm up
                        ["..XXXXXXX..", "..XXXXXXX..", "..XEXXXEX..", "XXXXXXXXXXX", "XXXXXXXXXXX", "..XXXXXXX..", ".X.X.X.X..."]]   // rest
                    readonly property var rows: frames[frame]
                    width: 11 * px; height: 7 * px
                    Timer { interval: 260; repeat: true; running: toastCritter.visible
                            onTriggered: toastCritter.frame = (toastCritter.frame + 1) % 4 }
                    Timer { interval: 2600; repeat: true; running: toastCritter.visible
                            onTriggered: { toastCritter.blink = true; critterUnblink.restart(); } }
                    Timer { id: critterUnblink; interval: 150; onTriggered: toastCritter.blink = false }
                    Grid {
                        columns: 11
                        y: toastCritter.frame % 2 === 0 ? -2 : 0     // a little hop on each wave
                        Behavior on y { NumberAnimation { duration: 120; easing.type: Easing.OutQuad } }
                        Repeater {
                            model: 77
                            Rectangle {
                                required property int index
                                readonly property string ch: toastCritter.rows[Math.floor(index / 11)].charAt(index % 11)
                                width: toastCritter.px; height: toastCritter.px
                                color: ch === "." ? "transparent"
                                     : ch === "E" && !toastCritter.blink ? "#141414" : "#d97757"
                            }
                        }
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: root.approvalToast ? 7 : 2

                Row {   // @TAG@: "App", a red dot when urgent, then the title (PkNotifCard's order)
                    spacing: 6
                    Rectangle { visible: root.notifUrgent; anchors.verticalCenter: parent.verticalCenter; width: 6; height: 6; radius: 3; color: root.pk.accent }
                    Text { text: root.notifApp || "Notification"; color: root.pk.muted
                           font { family: root.pk.font; pixelSize: root.pk.tCaption; weight: Font.DemiBold } }
                }
                Text {
                    Layout.fillWidth: true
                    text: root.notifSummary
                    color: root.pk.fg
                    elide: Text.ElideRight
                    font { family: root.pk.font; pixelSize: root.pk.tEmph; weight: Font.DemiBold }
                }

                Text {
                    Layout.fillWidth: true
                    // «Показывать текст в карточке» из настроек: выключено —
                    // видно только приложение и заголовок
                    visible: root.notifBody.length > 0 && (root.cfg.notifPreview || root.approvalToast)
                    text: root.notifBody
                    color: root.colMuted
                    wrapMode: Text.WordWrap
                    maximumLineCount: 3
                    elide: Text.ElideRight
                    // Спецификация разрешает в теле подмножество разметки
                    // (<b>, <i>, <u>, <a>), и мы заявляем её поддержку в
                    // bodyMarkupSupported. PlainText показывал теги как есть —
                    // Telegram присылал «<b>Паша брат</b>» прямо текстом.
                    textFormat: Text.StyledText
                    font { family: root.pk.font; pixelSize: root.pk.tLabel }   // @TAG@
                }

            }

            Column {
                visible: root.approvalToast
                Layout.alignment: Qt.AlignVCenter
                spacing: 6
                Repeater {
                    model: [{action:"panacea-deny", label:"×"}, {action:"panacea-allow", label:"✓"}]
                    delegate: Rectangle {
                        required property var modelData
                        // @TAG@: the kit's buttons (Allow = primary, Deny = secondary), like the chat's approval card
                        width: 76; height: apBtn.height; color: "transparent"
                        PkButton { id: apBtn; sys: root; small: true; width: parent.width
                                   kind: modelData.action === "panacea-allow" ? "primary" : "secondary"
                                   text: kind === "primary" ? "Allow" : "Deny"
                                   onClicked: root.replyAgentApproval(modelData.action) }
                    }
                }
            }

            // закрыть тост
            PkIcon {   // @TAG@
                sys: root
                visible: !root.approvalToast
                Layout.alignment: Qt.AlignTop
                Layout.topMargin: 2
                name: "x"; size: 14
                color: closeMa.containsMouse ? root.pk.fg : root.pk.muted
                MouseArea {
                    id: closeMa
                    anchors.fill: parent
                    anchors.margins: -6
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { if (root.approvalToast && root.notifCurrent) root.notifCurrent.dismiss(); root.dismissToast(); }
                }
            }
        }

'''
_TOAST_NEW = r'''        // ------------------------------------------ свёрнутое: уведомление
        // @TAG@: the toast card (BUILD-SPEC "Notifications", brands2 stack.png / claude.png): the
        // app's tile concentric at the inset (36 px, r 26 - 12 = 14; the island chat's own Claude =
        // the critter, Claude Code = the real logo), "App · project · now", the title, the text; the
        // actions on one line (one white pill); a stack shows "Show N more" and opens into r14 blocks.
        ColumnLayout {
            id: toastCapsule
            // above the card's own click area (z 100): its buttons and blocks take their clicks
            z: 110
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: root.pk.inset
            spacing: 10
            visible: root.toastActive && !root.btToastActive && !root.wifiToastActive && !root.acToastActive && !root.recPickActive && !root.voxActive
            opacity: visible ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: root.animFast } }

            RowLayout {
                Layout.fillWidth: true
                spacing: 12
                PkAppTile {
                    sys: root
                    Layout.preferredWidth: 36; Layout.preferredHeight: 36
                    Layout.alignment: Qt.AlignTop
                    radius: root.pk.rSurface   // concentric: the card's 26 - the 12 inset
                    kind: root.notifKind; lab: Who.lab(root.notifApp); source: root.notifImage; urgent: root.notifUrgent; asking: root.approvalToast
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2
                    Row {
                        spacing: 6
                        Rectangle { visible: root.notifUrgent; anchors.verticalCenter: parent.verticalCenter; width: 6; height: 6; radius: 3; color: root.pk.accent }
                        Text { text: [Who.caption(root.notifApp, root.notifProject) || "Notification",
                                      root.approvalToast ? Math.ceil(root.approvalToastRemaining / 1000) + " s left" : "now"].join(" · ")
                               color: root.pk.muted
                               font { family: root.pk.font; pixelSize: root.pk.tCaption } }
                    }
                    Text {
                        Layout.fillWidth: true
                        text: root.notifSummary
                        color: root.pk.fg
                        elide: Text.ElideRight
                        font { family: root.pk.font; pixelSize: root.pk.tEmph; weight: Font.Bold }
                    }
                    Text {
                        Layout.fillWidth: true
                        // the "show text in the card" setting: off = the app and the title only
                        visible: root.notifBody.length > 0 && root.cfg.notifPreview && !root.approvalToast
                        text: root.notifBody
                        color: root.pk.soft
                        wrapMode: Text.WordWrap
                        maximumLineCount: 3
                        elide: Text.ElideRight
                        textFormat: Text.StyledText   // the spec allows <b>, <i>, <u>, <a>
                        font { family: root.pk.font; pixelSize: root.pk.tLabel }
                    }
                }
                PkIconButton {   // forget it: under the pointer only
                    sys: root
                    Layout.alignment: Qt.AlignTop
                    Layout.topMargin: -7; Layout.rightMargin: -7
                    visible: !root.approvalToast
                    opacity: capsuleHover.hovered ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: root.pk.dFast } }
                    icon: "x"; size: 14
                    onClicked: root.dismissToast()
                }
            }
            // an approval: the command in a nested r14 well at the inset
            PkSquircle {
                visible: root.approvalToast && root.notifBody.length > 0
                Layout.fillWidth: true
                Layout.preferredHeight: wellText.implicitHeight + 20
                radius: root.pk.rSurface
                color: root.pk.surface
                Text {
                    id: wellText
                    x: 12; y: 10; width: parent.width - 24
                    text: root.notifBody
                    color: root.pk.fg
                    wrapMode: Text.Wrap; maximumLineCount: 4; elide: Text.ElideRight
                    textFormat: Text.StyledText
                    font { family: root.pk.font; pixelSize: root.pk.tLabel }
                }
            }
            // the stack, opened: the waiting ones as r14 blocks, newest first (3, then "N more")
            Repeater {
                model: root.toastStackOpen ? root.toastQueue.slice().reverse().slice(0, root.toastStackN > 4 ? 3 : 4) : []
                PkSquircle {
                    id: blk
                    required property var modelData
                    readonly property var n: modelData.notif
                    Layout.fillWidth: true
                    Layout.preferredHeight: blkCol.implicitHeight + 20
                    radius: root.pk.rSurface
                    color: blkMa.pressed ? root.pk.pressed : blkMa.containsMouse ? root.pk.surfaceHover : root.pk.surface
                    Behavior on color { ColorAnimation { duration: root.pk.dFast } }
                    Column {
                        id: blkCol
                        x: 12; y: 10; width: parent.width - 24; spacing: 2
                        Item {
                            width: parent.width; height: 16
                            Text { width: parent.width - 60; elide: Text.ElideRight
                                   text: blk.n ? String(blk.n.summary || Who.label(blk.n.appName)) : ""
                                   color: root.pk.fg; font { family: root.pk.font; pixelSize: root.pk.tLabel; weight: Font.Bold } }
                            Text { anchors.right: parent.right; text: root.agoText(blk.modelData.at)
                                   color: root.pk.muted; font { family: root.pk.font; pixelSize: root.pk.tCaption } }
                        }
                        Text { width: parent.width; elide: Text.ElideRight; maximumLineCount: 1
                               visible: text !== ""
                               text: blk.n ? String(blk.n.body || "").replace(/<[^>]*>/g, "").split("\n")[0] : ""
                               color: root.pk.soft; font { family: root.pk.font; pixelSize: root.pk.tLabel } }
                    }
                    MouseArea { id: blkMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: root.openQueued(blk.modelData) }
                }
            }
            Text {
                visible: root.toastStackOpen && root.toastStackN > 4
                Layout.leftMargin: 12
                text: (root.toastStackN - 3) + " more"
                color: root.pk.muted; font { family: root.pk.font; pixelSize: root.pk.tCaption }
            }
            // the actions, one line: text buttons, one white pill
            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: 30
                visible: root.approvalToast || root.toastStackN > 0 || root.claudeReply
                spacing: 4
                PkTextButton { visible: root.approvalToast; sys: root; text: "Deny"; onClicked: root.replyAgentApproval("panacea-deny") }
                Item { Layout.fillWidth: true }
                PkTextButton { visible: !root.approvalToast && root.toastStackN > 0; sys: root
                               text: root.toastStackOpen ? "Show less" : "Show " + root.toastStackN + " more"
                               onClicked: root.toastStackOpen = !root.toastStackOpen }
                PkTextButton { visible: !root.approvalToast && root.toastStackOpen; sys: root; text: "Dismiss all"; onClicked: root.clearToasts() }
                PkTextButton { visible: root.claudeReply && !root.toastStackOpen; sys: root; text: "Open"; onClicked: root.activateNotification(root.notifCurrent) }
                PkButton { sys: root; kind: "primary"; small: true
                           text: root.approvalToast ? "Allow once" : root.claudeReply ? "Reply" : "Open"
                           icon: root.claudeReply ? "arrow-bend-up-left" : ""
                           onClicked: root.approvalToast ? root.replyAgentApproval("panacea-allow") : root.activateNotification(root.notifCurrent) }
            }
        }
'''
SHELL += [
    ('import "PkFeatures.js" as Feat   ' + TAG + ': one icon per feature\n',
     'import "PkFeatures.js" as Feat   ' + TAG + ': one icon per feature\n'
     'import "PkNotif.js" as Who   ' + TAG + ': who a notification is from (no "Panacea")\n'),
    ('    readonly property bool approvalToast: notifCurrent !== null\n'
     '        && String(notifCurrent.appName || "").indexOf("Panacea ") === 0\n'
     '        && (notifCurrent.actions',
     '    readonly property bool approvalToast: notifCurrent !== null   ' + TAG + ': any app with our allow action\n'
     '        && (notifCurrent.actions'),
    ('        var isApproval = String(n.appName || "").indexOf("Panacea ") === 0\n'
     '            && (n.actions',
     '        var isApproval = (n.actions   ' + TAG + '\n'
     '            || []).length > 0 && (n.actions'),
    ('    readonly property bool toastActive: notifCurrent !== null && !expanded\n',
     '    readonly property bool toastActive: notifCurrent !== null && !expanded\n'
     '    // ' + TAG + ': the toast stack and who the toast is from\n'
     '    readonly property int toastStackN: toastQueue.length   // waiting behind the shown one\n'
     '    property bool toastStackOpen: false\n'
     '    Connections { target: root; function onNotifCurrentChanged() { if (!root.notifCurrent) root.toastStackOpen = false; } }\n'
     '    readonly property string notifProject: notifCurrent && notifCurrent.hints ? String(notifCurrent.hints["x-panacea-project"] || "") : ""\n'
     '    readonly property string notifKind: Who.kind(notifApp)\n'
     '    readonly property bool claudeReply: notifKind === "critter" && !approvalToast   // the island chat finished a reply\n'
     '    function agoText(at) { var m = Math.floor((Date.now() - at) / 60000); return m < 1 ? "now" : m < 60 ? m + " min" : Math.floor(m / 60) + " h"; }\n'
     '    function openQueued(item) {\n'
     '        root.toastQueue = root.toastQueue.filter(function (x) { return x !== item; });\n'
     '        if (item && item.notif) root.activateNotification(item.notif);\n'
     '    }\n'
     '    function clearToasts() { root.toastQueue = []; root.toastStackOpen = false; root.dismissToast(); }\n'),
    ('    function activateNotification(what) {\n',
     '    function activateNotification(what) {\n'
     '        // ' + TAG + ': the island chat\'s own Claude (a finished reply): back to the chat\n'
     '        if (what !== null && typeof what === "object" && Who.kind(what.appName) === "critter"\n'
     '            && !(what.actions || []).some(a => String(a.identifier) === "panacea-allow")) {\n'
     '            root.dismissToast(); root.page = "chat"; root.expanded = true; root.holdOpen = true; return;\n'
     '        }\n'),
    ('                : (root.cfg.islandRadius > 0 && !root.cfg.notchMode\n'
     '                   ? root.cfg.islandRadius : root.zenBarShown',
     '                : root.toastActive ? root.pk.rIsland   ' + TAG + ': the toast card is r26, its tile r14 at the inset\n'
     '                : (root.cfg.islandRadius > 0 && !root.cfg.notchMode\n'
     '                   ? root.cfg.islandRadius : root.zenBarShown'),
    ("                                      ? (root.cfg.islandRadius > 0 ? root.cfg.islandRadius : 26)\n",
     "                                      ? (root.cfg.islandRadius > 0 ? root.cfg.islandRadius : root.pk.rIsland)   " + TAG + ": one island radius, the token\n"),
    ("                ? (root.cfg.islandRadius > 0 && !root.cfg.notchMode ? root.cfg.islandRadius : 26)\n",
     "                ? (root.cfg.islandRadius > 0 && !root.cfg.notchMode ? root.cfg.islandRadius : root.pk.rIsland)\n"),
    (_TOAST_OLD.replace("@TAG@", TAG), _TOAST_NEW.replace("@TAG@", TAG)),
    ('            visible: root.toastActive && root.approvalToast\n'
     '            color: root.pk.track   ' + TAG + '\n',
     '            visible: false   ' + TAG + ': the countdown is in the caption\n'
     '            color: root.pk.track\n'),
    ('    Rectangle {\n        id: capsule\n',
     '    NotifStack {   ' + TAG + ': the stack\'s back layers, under the toast card\n'
     '        sys: root; card: capsule\n'
     '        count: root.toastStackN\n'
     '        shown: root.toastActive && !root.pillSide && !root.pillAtBottom && !root.toastStackOpen\n'
     '               && !root.btToastActive && !root.wifiToastActive && !root.acToastActive && !root.recPickActive && !root.voxActive\n'
     '    }\n'
     '    Rectangle {\n        id: capsule\n'),
    # hover: the tabs (not the current one), the gear, power, bell and close
    ('                    color: ' + NOPILL + '\n'
     '                    Behavior on width { enabled: !root.noMotion; NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }\n',
     '                    color: tabMa.containsMouse && root.page !== modelData.page ? root.pk.hover : "transparent"   ' + TAG + ': hover wash; the current tab: filled + bold, no pill\n'
     '                    Behavior on width { enabled: !root.noMotion; NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }\n'),
    ('                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { root.page = modelData.page; root.holdOpen = modelData.page === "chat"; } }\n',
     '                    MouseArea { id: tabMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { root.page = modelData.page; root.holdOpen = modelData.page === "chat"; } }\n'),
] + [
    ('                color: ' + NOPILL + '\n'
     '                PkIcon { sys: root; anchors.centerIn: parent; name: ' + nm,
     '                color: ' + ma + '.containsMouse ? root.pk.hover : "transparent"   ' + TAG + ': hover wash\n'
     '                PkIcon { sys: root; anchors.centerIn: parent; name: ' + nm)
    for ma, nm in (("gearMa", '"gear-six"'), ("powerMa", '"power"'), ("bellMa", 'root.dnd ? "bell-slash" : "bell"'), ("keepCloseMa", '"x"'))
]
FILES += [
    ('Ma.containsMouse ? "transparent" : "transparent"', 'Ma.containsMouse ? view.sys.pk.hover : "transparent"', "all"),
    ("                        color: row.dropTarget   " + TAG + ": only a drop shows a tint; selected = check + bold\n"
     "                               ? Qt.rgba(view.sys.colOn.r, view.sys.colOn.g,\n"
     "                                         view.sys.colOn.b, 0.28)\n"
     "                             : \"transparent\"\n",
     "                        color: row.dropTarget   " + TAG + ": a drop tints; hover = the wash; selected = check + bold, no wash\n"
     "                               ? Qt.rgba(view.sys.colOn.r, view.sys.colOn.g,\n"
     "                                         view.sys.colOn.b, 0.28)\n"
     "                             : rowMa.containsMouse ? view.sys.pk.hover : \"transparent\"\n"),
    ("                        color: tile.dropTarget   " + TAG + ": only a drop shows a tint; selected = check + bold\n"
     "                               ? Qt.rgba(view.sys.colOn.r, view.sys.colOn.g,\n"
     "                                         view.sys.colOn.b, 0.28)\n"
     "                             : \"transparent\"\n",
     "                        color: tile.dropTarget   " + TAG + ": a drop tints; hover = the wash; selected = check + bold, no wash\n"
     "                               ? Qt.rgba(view.sys.colOn.r, view.sys.colOn.g,\n"
     "                                         view.sys.colOn.b, 0.28)\n"
     "                             : tileMa.containsMouse ? view.sys.pk.hover : \"transparent\"\n"),
    ("                        color: \"transparent\"   " + TAG + ": no wash\n"
     "                        Behavior on color { ColorAnimation { duration: 130 } }\n",
     "                        color: placeMa.containsMouse ? view.sys.pk.hover : \"transparent\"   " + TAG + ": hover wash; the current place: no wash\n"
     "                        Behavior on color { ColorAnimation { duration: 130 } }\n"),
    ("                color: \"transparent\"   " + TAG + ": no wash\n"
     "                Behavior on color { ColorAnimation { duration: 130 } }\n",
     "                color: diskMa.containsMouse ? view.sys.pk.hover : \"transparent\"   " + TAG + ": hover wash\n"
     "                Behavior on color { ColorAnimation { duration: 130 } }\n"),
    ("        color: \"transparent\"   " + TAG + ": no veil\n"
     "        opacity: enabledItem ? 1 : 0.35\n",
     "        color: itemMa.containsMouse && enabledItem   " + TAG + ": hover wash\n"
     "               ? (danger ? Qt.rgba(view.sys.pk.accent.r, view.sys.pk.accent.g, view.sys.pk.accent.b, 0.18) : view.sys.pk.hover)\n"
     "               : \"transparent\"\n"
     "        opacity: enabledItem ? 1 : 0.35\n"),
]
# ---- v115 (build4, owner 2026-12-06): the side rule and the real brand marks in the tab strip.
# Side rule (BUILD-SPEC "UNIVERSAL ISLAND SIDE RULE", DESIGN "The side rule"): the strip's first icon
# sits on 24 from the island side (tabs 14 in: a 40 px tab centres its icon 10.5 in), the gear's glyph
# ends on w - 24; the toast card's text starts on 56 (36 px tile at the 12 inset + 8). Brand marks
# (DESIGN "Brand marks"): Claude, Zen and Discord are PkIcon's baked logos (PkBrands.js): idle = the
# outside outline, hover = heavier, the current tab = the clean solid logo; always white.
SHELL += [
    ("            anchors.leftMargin: 16\n            z: 65\n            spacing: 6\n",
     "            anchors.leftMargin: 14   " + TAG + ": side rule: the first tab's icon on 24\n            z: 65\n            spacing: 6\n"),
    ("            anchors.right: parent.right; anchors.rightMargin: 18\n            z: 65; width: 34; height: 34; radius: 17\n",
     "            anchors.right: parent.right; anchors.rightMargin: 17   " + TAG + ": the gear's glyph ends on w - 24\n            z: 65; width: 34; height: 34; radius: 17\n"),
    ('                                        visible: modelData.page === "chat" && tabClaudeLogo.status !== Image.Ready }\n',
     '                                        visible: false }   ' + TAG + ': Claude is PkIcon\'s baked logo\n'),
    ('                        Image { id: tabClaudeLogo; visible: modelData.page === "chat" && status === Image.Ready\n'
     '                                anchors.verticalCenter: parent.verticalCenter; width: 17; height: 17\n'
     '                                sourceSize: Qt.size(68, 68); fillMode: Image.PreserveAspectFit; smooth: true; mipmap: true\n'
     '                                source: "file://" + Quickshell.env("HOME") + "/.config/panacea-claude/claude-logo.svg"\n'
     '                                opacity: 1 }   ' + TAG + ': logos never dimmed\n',
     '                        PkIcon { visible: modelData.page === "chat"; sys: root; anchors.verticalCenter: parent.verticalCenter   ' + TAG + ': the real logo, outline / solid\n'
     '                                 name: "sparkle"; size: 19; filled: root.page === modelData.page; active: tabMa.containsMouse; color: root.page === modelData.page ? root.pk.accentFull : root.colFg }\n'),
    ('                        Image { visible: modelData.page === "zentab" && status === Image.Ready\n'
     '                                anchors.verticalCenter: parent.verticalCenter; width: 17; height: 17\n'
     '                                sourceSize: Qt.size(68, 68); fillMode: Image.PreserveAspectFit; smooth: true; mipmap: true\n'
     '                                source: Qt.resolvedUrl("zen-logo.svg")\n'
     '                                opacity: 1 }   ' + TAG + ': logos never dimmed\n',
     '                        PkIcon { visible: modelData.page === "zentab"; sys: root; anchors.verticalCenter: parent.verticalCenter   ' + TAG + ': the real logo, outline / solid\n'
     '                                 name: "zen"; size: 19; filled: root.page === modelData.page; active: tabMa.containsMouse; color: root.page === modelData.page ? root.pk.accentFull : root.colFg }\n'),
    ('                                 name: "discord-logo"; size: 18; filled: true\n'
     '                                 color: root.colFg   ' + TAG + '\n',
     '                                 name: "discord"; size: 19; filled: root.page === modelData.page; active: tabMa.containsMouse\n'
     '                                 color: root.page === modelData.page ? root.pk.accentFull : root.colFg   ' + TAG + ': the real logo, outline / solid\n'),
    ('                                 name: "home"; size: 19; filled: root.page === "main"; color: root.colFg }\n',
     '                                 name: "home"; size: 19; filled: root.page === "main"; active: tabMa.containsMouse; color: root.page === "main" ? root.pk.accentFull : root.colFg }   ' + TAG + ': hover = heavier\n'),
    ('            RowLayout {\n'
     '                Layout.fillWidth: true\n'
     '                spacing: 12\n'
     '                PkAppTile {\n',
     '            RowLayout {\n'
     '                Layout.fillWidth: true\n'
     '                spacing: 8   ' + TAG + ': the text on 56 (36 px tile at the 12 inset + 8)\n'
     '                PkAppTile {\n'),
]
# ---- v116 (build5, owner 2026-12-06): every tab-strip icon is PkIcon (outline / heavier on hover /
# filled when current, always white), the hover pill is the kit's wash (PkHoverWash, G2) on hover only,
# never on the current tab; (the Bots tab stays the animated orb: v117 took back the static bot face);
# no grey press anywhere (DESIGN "Hover vs selected": pressed = no extra veil).
SHELL += [
    ('                    color: tabMa.containsMouse && root.page !== modelData.page ? root.pk.hover : "transparent"   ' + TAG + ': hover wash; the current tab: filled + bold, no pill\n',
     '                    color: "transparent"   ' + TAG + ': the wash below on hover; the current tab: filled + bold, no pill\n'
     '                    PkHoverWash { sys: root; radius: height / 2; hovered: tabMa.containsMouse && root.page !== modelData.page }\n'),
    # (v117: the Bots tab's replacement by the static bot face is gone: the tab is the animated orb again)
    ('                    PkIcon { visible: pageTab.shown !== "bots"; sys: root; anchors.verticalCenter: parent.verticalCenter; name: root.pageIcon(pageTab.shown); size: 17; filled: true; color: root.colFg }\n'
     '                    BotsGlyph { visible: pageTab.shown === "bots"; anchors.verticalCenter: parent.verticalCenter; size: 17; color: root.colFg }   // v92: boopis mark\n',
     '                    PkIcon { visible: pageTab.shown !== "bots"; sys: root; anchors.verticalCenter: parent.verticalCenter; name: root.pageIcon(pageTab.shown); size: 19; filled: true; color: root.pk.accentFull }   ' + TAG + ': the current page: filled\n'
     '                    BotsGlyph { visible: pageTab.shown === "bots"; anchors.verticalCenter: parent.verticalCenter; size: 17; color: root.pk.accentFull }   // v92: boopis mark (v117: back, as before v116)\n'),
    ('                    color: blkMa.pressed ? root.pk.pressed : blkMa.containsMouse ? root.pk.surfaceHover : root.pk.surface\n',
     '                    color: blkMa.containsMouse ? root.pk.surfaceHover : root.pk.surface   ' + TAG + ': no grey press\n'),
] + [
    ('                color: ' + ma + '.containsMouse ? root.pk.hover : "transparent"   ' + TAG + ': hover wash\n',
     '                color: "transparent"   ' + TAG + ': the kit\'s wash\n'
     '                PkHoverWash { sys: root; radius: height / 2; hovered: ' + ma + '.containsMouse }\n')
    for ma in ("gearMa", "powerMa", "bellMa", "keepCloseMa")
]
# ---- v117 (build6, owner 2026-12-06): the tab strip's hover pill reads (it was the .04 `hover` wash: on pure
# black it doesn't show; now `hoverPill`, .10, on hover only, never on the current tab; the gear / power /
# bell / close beside the tabs the same), and the collapsed island's compact pills (IslandPill.qml,
# BUILD-SPEC "Missing island states", brands2/out/claude.png, brands3/out/states3.png): a toast is a pill
# that grows into its card on hover; an approval a pill with the red dot and the countdown that opens its
# card on a click; "Allowed once" with the thick check for 1.5 s after Allow; the island chat's Claude at
# work (the critter waving, its step, the elapsed time) and asking (arm up + red dot, until seen).
SHELL += [
    ('                    PkHoverWash { sys: root; radius: height / 2; hovered: tabMa.containsMouse && root.page !== modelData.page }\n',
     '                    PkHoverWash { sys: root; anchors.fill: undefined; width: 34; height: 34; radius: 17; anchors.verticalCenter: parent.verticalCenter; x: (modelData.page === "main" ? 20 : 21) - 17; tone: root.pk.hoverPill; hovered: tabMa.containsMouse && root.page !== modelData.page }   ' + TAG + ': a round pill centred on the icon (v118)\n'),
] + [
    ('                PkHoverWash { sys: root; radius: height / 2; hovered: ' + ma + '.containsMouse }\n',
     '                PkHoverWash { sys: root; radius: height / 2; tone: root.pk.hoverPill; hovered: ' + ma + '.containsMouse }\n')
    for ma in ("gearMa", "powerMa", "bellMa", "keepCloseMa")
] + [
    # the state
    ("    readonly property bool toastActive: notifCurrent !== null && !expanded\n",
     "    readonly property bool toastActive: (notifCurrent !== null || allowedText !== \"\") && !expanded   " + TAG + ": or the \"Allowed once\" pill\n"
     "    // " + TAG + ": the compact pills (IslandPill.qml). The toast is a pill while the pointer is away and grows\n"
     "    // into its card on hover; an approval opens its card on a click; \"Allowed once\" shows 1.5 s after Allow.\n"
     "    property bool approvalOpen: false\n"
     "    property bool toastSeen: false\n"
     "    property string allowedText: \"\"\n"
     "    Timer { id: allowedTimer; interval: 1500; onTriggered: root.allowedText = \"\" }\n"
     "    readonly property bool notifHintAsks: notifCurrent && notifCurrent.hints ? String(notifCurrent.hints[\"x-panacea-asks\"] || \"\") === \"1\" : false\n"
     "    readonly property bool toastAsks: notifCurrent !== null && notifKind === \"critter\" && !approvalToast\n"
     "                                      && (notifHintAsks || /\\?\\s*$/.test(notifSummary))\n"
     "    readonly property bool toastCompact: toastActive && !pillSide && !toastStackOpen\n"
     "        && (notifCurrent === null || (approvalToast ? !approvalOpen : !capsuleHover.hovered))\n"
     "    // the island chat's Claude at work (~/.cache/panacea-claude/live.json, the bridge): the working pill\n"
     "    property bool chatLiveBusy: false\n"
     "    property string chatLiveStep: \"\"\n"
     "    property real chatLiveStarted: 0\n"
     "    FileView { id: chatLiveFile; path: Quickshell.env(\"HOME\") + \"/.cache/panacea-claude/live.json\"; printErrors: false\n"
     "        onLoaded: { try { var j = JSON.parse(text()), st = j.steps || [], s = \"\";\n"
     "                          for (var i = st.length - 1; i >= 0; i--) if (st[i].k === \"tool\" || st[i].k === \"text\") { s = String(st[i].t || \"\"); break; }\n"
     "                          root.chatLiveStep = s.split(\"\\n\")[0].slice(0, 160); root.chatLiveStarted = Number(j.started || 0);\n"
     "                          root.chatLiveBusy = !!j.busy; } catch (e) {} } }\n"
     "    Timer { interval: 1000; repeat: true; triggeredOnStart: true; running: false\n"
     "            onTriggered: chatLiveFile.reload(); onRunningChanged: if (!running) root.chatLiveBusy = false }\n"
     "    readonly property bool chatPillShown: chatLiveBusy && !expanded && !toastActive && !osdActive && !btToastActive && !wifiToastActive\n"
     "        && !acToastActive && !recPickActive && !voxActive && !splitOn && !botsPillShown && !mpvShown && !zenBarShown && !pillSide && !fileOverIsland\n"
     "    readonly property string toastPillMode: toastCompact ? (notifCurrent === null ? \"allowed\" : approvalToast ? \"approval\" : toastAsks ? \"asks\" : \"toast\")\n"
     "                                          : chatPillShown ? \"working\" : \"\"\n"
     "    Connections { target: root\n"
     "        function onNotifCurrentChanged() { root.approvalOpen = false; root.toastSeen = false; if (root.notifCurrent) { root.allowedText = \"\"; allowedTimer.stop(); } } }\n"
     "    Connections { target: capsuleHover\n"
     "        function onHoveredChanged() { if (capsuleHover.hovered && root.notifCurrent && root.toastActive) root.toastSeen = true; } }\n"
     "    // what an Allow allowed: the command (an approval's last line), else who asked\n"
     "    function allowedLine() {\n"
     "        var l = root.notifBody.replace(/<[^>]*>/g, \"\").split(/\\n+/).map(function (x) { return x.trim(); }).filter(function (x) { return x; });\n"
     "        var c = l.length ? l[l.length - 1].replace(/&lt;/g, \"<\").replace(/&gt;/g, \">\").replace(/&quot;/g, '\"').replace(/&amp;/g, \"&\") : \"\";\n"
     "        return c ? (c.length > 48 ? c.slice(0, 47) + \"…\" : c) : (Who.caption(root.notifApp, root.notifProject) || \" \");\n"
     "    }\n"),
    ("                actions[i].invoke(); root.dismissToast(); return;\n",
     "                var said = actionId === \"panacea-allow\" ? root.allowedLine() : \"\";   " + TAG + ": then the \"Allowed once\" pill\n"
     "                actions[i].invoke(); root.dismissToast();\n"
     "                if (said) { root.allowedText = said; allowedTimer.restart(); }\n"
     "                return;\n"),
    ("            if (capsuleHover.hovered) { toastTimer.interval = 1200; restart(); return; }\n",
     "            if (root.toastAsks && !root.toastSeen) { toastTimer.interval = 1500; restart(); return; }   " + TAG + ": a question stays until seen\n"
     "            if (capsuleHover.hovered) { toastTimer.interval = 1200; restart(); return; }\n"),
    # the island's size and corners
    ("                : root.toastActive ? 440\n",
     "                : root.toastActive ? (root.toastCompact ? capsule.evenUp(toastPill.implicitWidth) : (root.captureToast ? capsule.evenUp(captureToastItem.idealWidth) : 440))   " + TAG + ": the pill / the card\n"),
    ("                : root.pillSide  ? capsule.evenUp(Math.max(vertCapsule.implicitHeight + 30,\n",
     "                : root.chatPillShown ? capsule.evenUp(toastPill.implicitWidth)   " + TAG + ": Claude at work\n"
     "                : root.pillSide  ? capsule.evenUp(Math.max(vertCapsule.implicitHeight + 30,\n"),
    ("                : root.toastActive\n                ? toastCapsule.implicitHeight + 24 :",
     "                : root.toastActive\n                ? (root.toastCompact ? root.pillH : toastCapsule.implicitHeight + 24) :"),
    ("                : root.toastActive ? root.pk.rIsland   ",
     "                : root.toastActive && !root.toastCompact ? root.pk.rIsland   "),
    # the card: only when not compact; its click opens an approval's card first
    ("            visible: root.toastActive && !root.btToastActive && !root.wifiToastActive && !root.acToastActive && !root.recPickActive && !root.voxActive\n"
     "            opacity: visible ? 1 : 0\n",
     "            visible: root.toastActive && root.notifCurrent !== null && !root.btToastActive && !root.wifiToastActive && !root.acToastActive && !root.recPickActive && !root.voxActive\n"
     "            enabled: !root.toastCompact   " + TAG + ": the pill shows instead; the card comes as the island grows\n"
     "            opacity: visible && !root.toastCompact ? Math.max(0, Math.min(1, (capsule.height - root.pillH - 10) / 30)) : 0\n"),
    ("            onClicked: if (root.notifCurrent) root.activateNotification(root.notifCurrent)\n",
     "            onClicked: { if (root.approvalToast && !root.approvalOpen) { root.approvalOpen = true; return; }   " + TAG + ": the approval pill opens its card\n"
     "                         if (root.notifCurrent) root.activateNotification(root.notifCurrent); }\n"),
    ("               && !root.btToastActive && !root.wifiToastActive && !root.acToastActive && !root.recPickActive && !root.voxActive\n",
     "               && !root.btToastActive && !root.wifiToastActive && !root.acToastActive && !root.recPickActive && !root.voxActive\n"
     "               && !root.toastCompact   " + TAG + ": no stack layers under a pill\n"),
    # the clock and the mascot give way to the working pill; the pill itself
    ("                     && !root.osdActive && !root.toastActive && !root.zenBarShown && !root.mpvShown && !root.botsPillShown   " + TAG + "\n",
     "                     && !root.osdActive && !root.toastActive && !root.zenBarShown && !root.mpvShown && !root.botsPillShown && !root.chatPillShown   " + TAG + "\n"),
    ("        Mascot { id: mascot; sys: root; anchors.centerIn: parent; z: 10; visible: active && !root.pillSide && !root.zenBarShown && !root.mpvShown && !root.botsPillShown }   " + TAG + "\n",
     "        Mascot { id: mascot; sys: root; anchors.centerIn: parent; z: 10; visible: active && !root.pillSide && !root.zenBarShown && !root.mpvShown && !root.botsPillShown && !root.chatPillShown }   " + TAG + "\n"
     "        IslandPill { id: toastPill; sys: root; z: 105; width: parent.width; height: root.pillH   " + TAG + ": the compact pills\n"
     "                     y: root.pillAtBottom ? parent.height - height : 0; hostH: parent.height; mode: root.toastPillMode }\n"),
]
# Claude Code's approval and attention notifications (Panacea's agent scripts): ordinary app
# notifications, in English, as "Claude Code" with the session's folder (x-panacea-project hint).
AGENT_APPROVAL = [
    ("    body = html.escape(tool + ': ' + text)\n"
     "    result = subprocess.run(['notify-send', '--app-name', 'Panacea ' + agent,\n"
     "        '--icon', 'dialog-question', '--urgency', 'normal', '--expire-time', '30000',\n"
     "        '--action=panacea-allow=Разрешить', '--action=panacea-deny=Отклонить',\n"
     "        agent + ': требуется подтверждение', body],\n",
     "    # " + TAG + ": an ordinary app notification: \"Claude Code · <folder>\", English, no \"Panacea\"\n"
     "    body = html.escape(text)\n"
     "    project = os.path.basename(str(data.get('cwd') or '').rstrip('/'))\n"
     "    result = subprocess.run(['notify-send', '--app-name', 'Claude Code' if agent == 'Claude' else agent,\n"
     "        '--icon', 'dialog-question', '--urgency', 'normal', '--expire-time', '30000',\n"
     "        '--hint', 'string:x-panacea-project:' + project,\n"
     "        '--action=panacea-allow=Allow once', '--action=panacea-deny=Deny',\n"
     "        'Run a command?', body],\n"),
]
AGENT_NOTIFY = [
    ('    body = str(details.get("description") or details.get("command") or tool or "Требуется подтверждение")\n'
     '    title = "Codex: требуется подтверждение"\n'
     'else:\n'
     '    title = "Claude Code: требуется внимание"\n'
     '    body = str(event.get("message") or "Откройте Claude Code, чтобы ответить")\n',
     '    body = str(details.get("description") or details.get("command") or tool or "Open Codex to answer")\n'
     '    title = "Needs your approval"   # ' + TAG + ': English; the app name says who\n'
     'else:\n'
     '    title = "Needs your attention"\n'
     '    body = str(event.get("message") or "Open Claude Code to answer")\n'),
    ('    subprocess.run(["notify-send", "--app-name", agent, "--icon", "dialog-question",\n'
     '                    "--urgency", "normal", title, body],\n',
     '    project = os.path.basename(str(event.get("cwd") or "").rstrip("/"))   # ' + TAG + ': the session\'s folder\n'
     '    subprocess.run(["notify-send", "--app-name", "Claude Code" if agent in ("Claude", "Claude Code") else agent,\n'
     '                    "--icon", "dialog-question", "--urgency", "normal",\n'
     '                    "--hint", "string:x-panacea-project:" + project, title, body],\n'),
]


# ---- v119: the island OSD (volume / brightness / mic / night light) is drawn by IslandToasts.qml
# (build 7, screens-patch): Panacea's osdCapsule / nightCapsule hidden, the capsule sized from it.
SHELL += [
    ('            visible: root.osdActive && root.osdKind !== "night"\n',
     '            visible: false   ' + TAG + ': IslandToasts draws the OSD\n'),
    ('            visible: root.osdActive && root.osdKind === "night"\n',
     '            visible: false   ' + TAG + ': IslandToasts draws the night OSD\n'),
    ('        IslandToasts { sys: root; anchors.fill: parent; z: 110 }',
     '        IslandToasts { id: islandToasts; osdHooked: true; sys: root; anchors.fill: parent; z: 110 }'),
    ("""                : root.osdActive ? capsule.evenUp((root.osdKind === "night"
                                                   ? nightCapsule.implicitWidth
                                                   : osdCapsule.implicitWidth) + 32)
""",
     """                : root.osdActive ? capsule.evenUp(islandToasts.osdWidth + 32)   """ + TAG + """: IslandToasts' OSD
"""),
]

# ---- v120: owner: no per-step island updates while the island chat works; only a finished reply,
# a question or an approval reach the closed island. The working pill is off (clock / mascot stay).
SHELL += [
    ("    readonly property bool chatPillShown: chatLiveBusy && !expanded",
     "    readonly property bool chatPillShown: false && chatLiveBusy && !expanded"),
]

# ---- v121 (build 8): the island file picker's bar on the kit and the side rule: saving = a muted "Save as",
# the name field (no outline, `surface`, text on the side rule), Cancel as a text button and ONE white pill
# "Save here" reaching the 12 inset (concentric with the island's corner); opening = Cancel + the white pill.
SHELL += [
    ('            RowLayout {\n                id: pickBar\n                visible: filesWrap.pick !== null\n                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }\n                height: 34; spacing: 10\n                Rectangle {\n                    visible: filesWrap.saving\n                    Layout.fillWidth: true; Layout.preferredHeight: 34\n                    radius: 17; color: Qt.rgba(1, 1, 1, 0.06); border.color: root.colLine; border.width: 1\n                    TextInput {\n                        id: nameField\n                        anchors { fill: parent; leftMargin: 16; rightMargin: 16 }\n                        verticalAlignment: TextInput.AlignVCenter\n                        text: filesWrap.pick ? String(filesWrap.pick.name || "") : ""\n                        color: root.colFg; selectionColor: Qt.rgba(1, 1, 1, 0.25); clip: true\n                        font { family: root.fontFam; pixelSize: 13 }\n                        Keys.onReturnPressed: filesWrap.accept()\n                        Keys.onEscapePressed: root.endIslandPick(false, [])\n                    }\n                }\n                Item { visible: !filesWrap.saving; Layout.fillWidth: true }\n                Repeater {\n                    model: [{ text: root.tr("Отмена"), accept: false },\n                            { text: String((filesWrap.pick && filesWrap.pick.accept) || "") ||\n                                    (filesWrap.saving ? "Save" : filesWrap.folders ? "Use this folder" : "Open"), accept: true }]\n                    delegate: Rectangle {\n                        required property var modelData\n                        Layout.preferredWidth: Math.max(112, label.implicitWidth + 36); Layout.preferredHeight: 34\n                        radius: 17\n                        color: modelData.accept ? root.colFg : Qt.rgba(1, 1, 1, 0.09)\n                        opacity: modelData.accept && !filesWrap.canAccept ? 0.4 : 1\n                        Text { id: label; anchors.centerIn: parent; text: modelData.text\n                               color: modelData.accept ? root.colBg : root.colFg; font.family: root.fontFam }\n                        MouseArea {\n                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor\n                            enabled: !modelData.accept || filesWrap.canAccept\n                            onClicked: modelData.accept ? filesWrap.accept() : root.endIslandPick(false, [])\n                        }\n                    }\n                }\n            }\n',
     r"""            RowLayout {   """ + TAG + r""": the picker's bar (kit, side rule)
                id: pickBar
                visible: filesWrap.pick !== null
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: 34; spacing: 8
                Text {
                    visible: filesWrap.saving
                    Layout.leftMargin: root.pk.side
                    text: "Save as"
                    color: root.pk.muted
                    font { family: root.pk.font; pixelSize: root.pk.tLabel }
                }
                Rectangle {
                    visible: filesWrap.saving
                    Layout.fillWidth: true; Layout.preferredHeight: 34
                    radius: height / 2
                    color: root.pk.bg
                    border.width: 1; border.color: nameField.activeFocus ? root.pk.accentSubtle : root.pk.stroke
                    TextInput {
                        id: nameField
                        anchors { fill: parent; leftMargin: root.pk.side; rightMargin: root.pk.side }
                        verticalAlignment: TextInput.AlignVCenter
                        text: filesWrap.pick ? String(filesWrap.pick.name || "") : ""
                        color: root.pk.fg; selectionColor: root.pk.selectionAccent; selectedTextColor: root.pk.fg; selectByMouse: true; clip: true
                        font { family: root.pk.font; pixelSize: root.pk.tBody }
                        Keys.onReturnPressed: filesWrap.accept()
                        Keys.onEscapePressed: root.endIslandPick(false, [])
                    }
                }
                Item { visible: !filesWrap.saving; Layout.fillWidth: true }
                PkTextButton {
                    sys: root
                    Layout.preferredHeight: 34
                    text: "Cancel"
                    onClicked: root.endIslandPick(false, [])
                }
                PkButton {
                    sys: root
                    kind: "primary"
                    Layout.preferredHeight: 34
                    Layout.preferredWidth: Math.max(112, implicitWidth)
                    text: filesWrap.saving ? "Save here"
                        : String((filesWrap.pick && filesWrap.pick.accept) || "") || (filesWrap.folders ? "Use this folder" : "Open")
                    enabled: filesWrap.canAccept
                    onClicked: filesWrap.accept()
                }
            }
"""),
    # the shell's tooltip (the player title...): the kit's raised surface, no outline, no overshoot
    ("""        color: Qt.rgba(0.04, 0.04, 0.05, 0.98)
        border.color: root.colLine
        border.width: 1

        scale: root.tipText.length > 0 ? 1 : 0.92
        transformOrigin: Item.Right
        Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }
""",
     """        color: root.pk.raised   """ + TAG + """: the kit's raised surface, no outline

        scale: root.tipText.length > 0 ? 1 : 0.97
        transformOrigin: Item.Right
        Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
"""),
]

# ---- v122 (build 9): the Super+Tab overview sits on the blurred, dimmed desktop (owner: option A with a blurred
# backdrop, not solid black): one still frame of the screen through the same ScreencopyView + MultiEffect blur
# Launchpad uses, dimmed with `bg` so the cards read; blur + dim cached in one layer (a still texture per frame:
# the live window frames keep 60 fps on Iris Xe). The frame is taken while the layer is still clear; the overview
# fades in once it is there (or after 250 ms without one, on a plain dark dim). The overview itself:
# screens-patch mod_overview.py. And the "Typing in the island" tag: raised, no outline.
SHELL += [
    ("""        Rectangle {
            anchors.fill: parent
            color: Qt.rgba(0, 0, 0, 0.55)
            opacity: root.overviewOpen ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 160 } }
        }
""", """        Item {   """ + TAG + """: the blurred, dimmed desktop under the overview
            id: ovBackdrop
            anchors.fill: parent
            readonly property bool ready: ovShot.hasContent || ovLate.done
            ScreencopyView {
                id: ovShot
                anchors.fill: parent
                captureSource: root.screen
                live: false
                paintCursor: false
                visible: false
                layer.enabled: true
            }
            Timer { id: ovLate; property bool done: false; interval: 250; running: true; onTriggered: done = true }
            Item {
                anchors.fill: parent
                opacity: ovBackdrop.ready ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: root.pk.dBase; easing.type: Easing.OutCubic } }
                layer.enabled: true
                MultiEffect {
                    anchors.fill: parent
                    source: ovShot
                    visible: ovShot.hasContent
                    autoPaddingEnabled: false
                    blurEnabled: true
                    blurMax: 64
                    blur: 1.0
                    blurMultiplier: 1.2
                    saturation: 0.2
                }
                Rectangle { anchors.fill: parent; color: root.pk.bg; opacity: ovShot.hasContent ? 0.5 : 0.85 }
            }
        }
"""),
    ("""        OverviewView {
            anchors.fill: parent
            sys: root
        }
""", """        OverviewView {
            anchors.fill: parent
            sys: root
            opacity: ovBackdrop.ready ? 1 : 0   """ + TAG + """: shown once the desktop frame is in
            Behavior on opacity { NumberAnimation { duration: root.pk.dBase; easing.type: Easing.OutCubic } }
        }
"""),
    ('        color: "#000000"; border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.16)\n',
     '        color: root.pk.raised   ' + TAG + ': raised, no outline\n'),
]


# ---- v123: macOS-like elevation (ui/PkIslandShadow.qml): none while collapsed on its edge, a soft
# two-layer shadow when the island opens, shows a toast card or floats; same for the detached panel.
SHELL += [
    ('    NotifStack {   ',
     """    PkIslandShadow {   """ + TAG + """: the island's shadow
        card: capsule
        dx: root.dragDX; dy: root.dragDY
        radius: Math.max(capsule.bottomLeftRadius, capsule.topLeftRadius)
        lift: (root.expanded && !root.cfg.pillKeepVisible) || root.settingsMode || (root.toastActive && !root.toastCompact) ? 1
              : root.floating ? 0.55 : 0
        atTop: root.pillAtTop && capsule.topLeftRadius < 1
        atBottom: root.pillAtBottom && capsule.bottomLeftRadius < 1
        atLeft: root.pillAtLeft && capsule.topLeftRadius < 1
        atRight: root.pillAtRight && capsule.topRightRadius < 1
    }
    PkIslandShadow {   """ + TAG + """: the detached panel's shadow
        z: 49
        card: detachedPanel
        radius: root.pk.rIsland
        lift: 1
    }
    NotifStack {   """),
]

# ---- v124: owner: one hover grey everywhere (the kit's .12), Panacea's own views included
SHELL += [
    ('readonly property color colHover:  Qt.rgba(colFg.r, colFg.g, colFg.b, 0.10)',
     'readonly property color colHover:  Qt.rgba(colFg.r, colFg.g, colFg.b, 0.12)'),
]

# ---- v126: the charging light and its glow around the island; the charger's old wave canvas is off.
SHELL += [
    ("        if (!cfg.glowEnabled) return null;\n",
     "        if (!cfg.glowEnabled) return null;\n"
     "        if (chargeGlow) return chargeGlow;\n"),
    ('    property var glowLast: ["#ffffff"]',
     '    property var chargeGlow: null   ' + TAG + ': a few seconds of the accent round the edge on plugging in\n'
     '    function chargePulse() { chargeGlow = root.pk.chargeGlowColors; chargeGlowTimer.restart(); }\n'
     '    Timer { id: chargeGlowTimer; interval: 2200; onTriggered: root.chargeGlow = null }\n'
     '    property var glowLast: ["#ffffff"]'),
    ("if (root.acOnline && !root.acPrev && root.isLaptop) root.showAcToast();",
     "if (root.acOnline && !root.acPrev && root.isLaptop) { root.showAcToast(); root.chargePulse(); }"),
    ("            id: acWave\n            anchors.fill: parent\n            z: 1\n            visible: root.acToastActive\n",
     "            id: acWave\n            anchors.fill: parent\n            z: 1\n            visible: false   " + TAG + ": PkCharge, in IslandToasts\n"),
    ("IslandToasts { id: islandToasts; osdHooked: true; sys: root; anchors.fill: parent; z: 110 }",
     "IslandToasts { id: islandToasts; osdHooked: true; sys: root; anchors.fill: parent; z: 110\n"
     "                       rTL: capsule.topLeftRadius; rTR: capsule.topRightRadius; rBL: capsule.bottomLeftRadius; rBR: capsule.bottomRightRadius }"),
]


# ---- v127: owner: leaving Files / Tasks / Settings, the notch's side curves were drawn late (a
# timer waited a whole move). They now travel with the island and grow as it reaches the edge, its
# edge corners flattening at the same rate: one shape all the way down.
SHELL += [
    ("        !(root.settingsMode || root.wallsOpen || root.pillHidden)\n",
     "        !(root.wallsOpen || root.pillHidden)   " + TAG + "\n"),
    ("        topLeftRadius:     morphTL.value   " + TAG + "\n"
     "        topRightRadius:    morphTR.value\n"
     "        bottomLeftRadius:  morphBL.value\n"
     "        bottomRightRadius: morphBR.value\n",
     "        // " + TAG + ": 0 while the island is 40 px or more off its edge, 1 once it sits on it\n"
     "        readonly property real landed: !root.notchOn ? 1 : Math.max(0, Math.min(1, 1 - Math.max(anchors.topMargin,\n"
     "                anchors.bottomMargin, anchors.leftMargin, anchors.rightMargin) / 40))\n"
     "        readonly property real landR: root.pk.rIsland * (1 - landed)\n"
     "        readonly property real flareR: Math.round(root.cornerRv * landed)\n"
     "        topLeftRadius:     Math.max(morphTL.value, landR)\n"
     "        topRightRadius:    Math.max(morphTR.value, landR)\n"
     "        bottomLeftRadius:  Math.max(morphBL.value, landR)\n"
     "        bottomRightRadius: Math.max(morphBR.value, landR)\n"),
    ("        r: root.cornerR\n", "        r: capsule.flareR\n", "all"),
    ("origin.y: root.cornerR / 2\n", "origin.y: capsule.flareR / 2\n", "all"),
    ("         : root.pillAtBottom ? parent.height - height : 0\n",
     "         : root.pillAtBottom ? capsule.y + capsule.height - height : capsule.y\n", "all"),
    ("        flare: root.cornerR\n", "        flare: capsule.flareR\n"),
    ("root.cornersOn && !root.settingsMode && root.notchOn   ",
     "root.cornersOn && !root.settingsMode && root.notchOn && capsule.landed > 0.99   "),
]
# the travel to and from the edge moves with the size springs, not behind them
SHELL += [
    ("        Behavior on anchors.%sMargin {\n            NumberAnimation { duration: root.animMs; easing.type: Easing.InOutCubic }\n" % e,
     "        Behavior on anchors.%sMargin {\n            NumberAnimation { duration: root.animMs; easing.type: Easing.BezierSpline; easing.bezierCurve: PkMotion.curve }\n" % e)
    for e in ("left", "right", "top", "bottom")
]


def plan(path, repl):
    """-> (new text, pristine text to save or None), or None if an anchor is missing."""
    cur = open(path, encoding="utf-8").read()
    if TAG in cur:
        return cur, None
    if TAG_PREFIX in cur:
        if not os.path.exists(path + ".pristine"):
            print(f"portal-patch: {os.path.basename(path)} has an older patch but no pristine copy", file=sys.stderr)
            return None
        src = open(path + ".pristine", encoding="utf-8").read()
    else:
        src = cur
    out = src
    for old, new, *mode in repl:
        if mode == ["all"] and out.count(old) >= 1:
            out = out.replace(old, new)
            continue
        if out.count(old) != 1:
            print(f"portal-patch: anchor not found in {os.path.basename(path)}: {old.strip()[:50]!r}", file=sys.stderr)
            return None
        out = out.replace(old, new, 1)
    if os.path.basename(path) == "shell.qml":
        out = _zc(out)
    return out, (src if TAG_PREFIX not in src else None)


def write(path, text):
    # In place, not tmp + rename: Quickshell's file watcher loses a file that is
    # swapped for a new one, and then never reloads the shell.
    with open(path, "r+" if os.path.exists(path) else "w", encoding="utf-8") as f:
        f.seek(0)
        f.write(text)
        f.truncate()


# ---- cards that move and resize (Settings, Files, Tasks; ui/PkCardFrame.qml), notifications one at a time
SHELL += [
    ("            property bool   islBattery: true    " + TAG + ": battery icon and number\n",
     "            property bool   islBattery: true    " + TAG + ": battery icon and number\n"
     "            property bool   notifSingle: false  " + TAG + ": notifications one at a time, no stack\n"),
    ("    readonly property int toastStackN: toastQueue.length ", "    readonly property int toastStackN: cfg.notifSingle ? 0 : toastQueue.length "),
    ("    property bool wideSettings: false\n",
     "    property bool wideSettings: false\n"
     "    property var cardGeo: ({})        " + TAG + ": each card's own size and place (dx, dy, dw, dh)\n"
     "    property bool cardDragging: false\n"
     "    readonly property var cardNow: Object.assign({ dx: 0, dy: 0, dw: 0, dh: 0 }, settingsMode ? cardGeo[page] : null)\n"),
    ("                 : (wideSettings ? 1300 : 1040);\n", "                 : (wideSettings ? 1300 : 1180);\n"),
    ("        return Math.min(want, lim);\n    }\n", "        return Math.min(Math.max(want + cardNow.dw, Math.min(720, lim)), lim + 40);\n    }\n"),
    ("        anchors.horizontalCenterOffset: root.pillSide ? 0 : splitShift.value ",
     "        anchors.horizontalCenterOffset: root.pillSide ? 0 : root.settingsMode ? root.cardNow.dx : splitShift.value "),
    ("                                           ? Math.max(24, (root.height - targetH) / 2)\n",
     "                                           ? Math.max(8, (root.height - targetH) / 2 + root.cardNow.dy)\n"),
    ("        Behavior on anchors.topMargin {\n            NumberAnimation { duration: root.animMs;",
     "        Behavior on anchors.topMargin {\n            enabled: !root.cardDragging\n            NumberAnimation { duration: root.animMs;"),
    ("        PkMorph { id: morphW; to: capsule.targetW; ms: root.animMs; bounce: root.islBounce; still: root.noMotion }",
     "        PkMorph { id: morphW; to: capsule.targetW; ms: root.animMs; bounce: root.islBounce; still: root.noMotion || root.cardDragging }"),
    ("PkMorph { id: morphH; to: capsule.targetHH; ms: root.floatFx ? Math.round(root.animMs * 1.15) : root.animMs; bounce: root.islBounce; still: root.noMotion }",
     "PkMorph { id: morphH; to: capsule.targetHH; ms: root.floatFx ? Math.round(root.animMs * 1.15) : root.animMs; bounce: root.islBounce; still: root.noMotion || root.cardDragging }"),
    ("        function refreshContentH() { contentSettle.restart(); }\n",
     "        function refreshContentH() { if (root.cardDragging) applyContentH(); else contentSettle.restart(); }\n"),
    ("            if (Math.abs(target - capsule.contentH) < 8) return;\n", "            if (Math.abs(target - capsule.contentH) < (root.settingsMode ? 1 : 8)) return;\n"),
    ("    readonly property int filesListH: Math.round((screen ? screen.height : 1080) * 0.64)\n",
     "    readonly property int filesListH: Math.max(240, Math.round((screen ? screen.height : 1080) * 0.64) + (page === \"files\" ? cardNow.dh : 0))\n"),
    ("        id: capsule\n        scale: 1 - root.fileAbsorb * 0.05\n",
     "        id: capsule\n        scale: 1 - root.fileAbsorb * 0.05\n        PkCardFrame { sys: root }   " + TAG + "\n"),
]


# the notch's bounce is cushioned under its resting height: a springy close from a tall page used to
# squash it until the flares and bottom corners crossed (the glow traces that outline too)
SHELL += [
    ("        height: morphH.value - 3 * squash   " + TAG + "\n",
     "        readonly property real restH: Math.min(root.pillH, targetHH)\n"
     "        height: (morphH.value >= restH ? morphH.value : restH - 3 * (1 - Math.exp((morphH.value - restH) / 6)))\n"
     "                - 3 * squash   " + TAG + "\n"),
]

# the opened notification stack grows and fades with the island (before: the list appeared at full size while the
# island's height was still springing towards it, so the buttons were cut off and then jumped into place)
SHELL += [
    ("still: root.noMotion || root.cardDragging }\n        PkMorph { id: morphTL",
     "still: root.noMotion || root.cardDragging || (root.toastListA > 0.001 && root.toastListA < 0.999) }   " + TAG + ": the opening stack: the island's height IS the list's reveal\n        PkMorph { id: morphTL"),
    ("    property bool toastStackOpen: false\n",
     "    property bool toastStackOpen: false\n"
     "    property real toastListA: root.toastStackOpen ? 1 : 0   " + TAG + ": 0..1, the opened stack's reveal\n"
     "    Behavior on toastListA { NumberAnimation { duration: root.noMotion ? 0 : Math.round(root.animMs * 1.1); easing.type: Easing.BezierSpline; easing.bezierCurve: PkMotion.curve } }\n"),
    ("                model: root.toastStackOpen ? root.toastQueue.slice().reverse().slice(0, root.toastStackN > 4 ? 3 : 4) : []\n",
     "                model: (root.toastStackOpen || root.toastListA > 0.001) ? root.toastQueue.slice().reverse().slice(0, root.toastStackN > 4 ? 3 : 4) : []\n"),
    ("                    Layout.preferredHeight: blkCol.implicitHeight + 20\n",
     "                    Layout.preferredHeight: (blkCol.implicitHeight + 20) * root.toastListA\n                    clip: true; opacity: root.toastListA * root.toastListA\n"),
    ("                visible: root.toastStackOpen && root.toastStackN > 4\n                Layout.leftMargin: 12\n",
     "                visible: (root.toastStackOpen || root.toastListA > 0.01) && root.toastStackN > 4\n                opacity: root.toastListA\n                Layout.leftMargin: 12\n"),
    ('PkTextButton { visible: !root.approvalToast && root.toastStackOpen; sys: root; text: "Dismiss all"',
     'PkTextButton { visible: !root.approvalToast && (root.toastStackOpen || root.toastListA > 0.01); opacity: root.toastListA; sys: root; text: "Dismiss all"'),
]


# ---- v133 (SYSTEM.md section 9, batch A): the toast card on its numbers (D8 height = content + 2 x inset, D9 the white pill
# concentric at R - h/2 = 17 from the right and bottom, gap 8, secondary text on the content edge 20), the compact pills'
# widths from IslandToasts (D2 / D5: Bluetooth, Wi-Fi, charger, OSD 256 on the axis grid), D25 animFast -> dMorphFade.
SHELL += [
    ("            anchors.margins: root.pk.inset\n            spacing: 10\n",
     "            anchors.margins: root.pk.inset\n            spacing: root.pk.gap   " + TAG + ": 8 between the rows of a card\n"),
    ("                visible: root.approvalToast || root.toastStackN > 0 || root.claudeReply\n                spacing: 4\n",
     "                visible: (root.approvalToast || root.toastStackN > 0 || root.claudeReply) && !root.captureToast\n                spacing: 4\n"
     "                Layout.leftMargin: 2   " + TAG + ": the secondary text sits on the content edge 20 (10 + 2 + its 8)\n"
     "                Layout.rightMargin: root.pk.rIsland - 15 - root.pk.inset   " + TAG + ": the white pill concentric with the corner: d = R - h / 2 = 17\n"
     "                Layout.bottomMargin: root.pk.rIsland - 15 - root.pk.inset\n"),
    ("toastCapsule.implicitHeight + 24", "toastCapsule.implicitHeight + 2 * root.pk.inset", "all"),
    ("capsule.evenUp(Math.max(btCapsule.implicitWidth + 48, 240))", "capsule.evenUp(islandToasts.btWidth)"),
    ("capsule.evenUp(Math.max(wifiCapsule.implicitWidth + 48, 240))", "capsule.evenUp(islandToasts.wifiWidth)"),
    ("capsule.evenUp(Math.max(acCapsule.implicitWidth + 48, 240))", "capsule.evenUp(islandToasts.acWidth)"),
    ("capsule.evenUp(islandToasts.osdWidth + 32)", "capsule.evenUp(islandToasts.osdWidth)"),
    ("    readonly property int animFast: Math.round(animMs * 0.52)\n",
     "    readonly property int dMorphFade: Math.round(animMs * 0.52)   " + TAG + ": the shell's fade of a visibility change (325 ms); the kit's dFast (120) is the colour / hover time\n"
     "    readonly property int animFast: dMorphFade   // the old name, still read by Panacea's own views\n"),
    ("root.animFast", "root.dMorphFade", "all"),
]


# ---- v134 (SYSTEM.md section 9, batch B): D22 the recording state is polled every 2 s (was 15 s), D30 the tab / page swap of 4.1
# (label clip, the old page leaves, one 0.25 s spring; the sliding underline was removed again in v135, owner 2026-12-08), D32 the floating card's corner children
# (tile d 14, close circle d 20, text column 60).
SHELL += [
    ("        interval: root.recActive ? 1000 : 15000\n",
     "        interval: root.recActive ? 1000 : 2000   " + TAG + ": 2 s idle: an externally started recording shows within 2 s (D22)\n"),
    # D32: the toast card in the floating style
    ("            RowLayout {\n                Layout.fillWidth: true\n                spacing: 8   " + TAG + ": the text on 56 (36 px tile at the 12 inset + 8)\n",
     "            RowLayout {\n                Layout.fillWidth: true\n"
     "                Layout.leftMargin: root.floating ? root.pk.rIsland - 18 - root.pk.inset : 0   " + TAG + ": floating: the tile is concentric in the round top corner, d = R - 36 / 2 = 14 (D32)\n"
     "                Layout.topMargin: root.floating ? root.pk.rIsland - 18 - root.pk.inset : 0\n"
     "                spacing: root.pk.inset   " + TAG + ": the text column after the tile: 10 + 36 + 10 = 56 (60 floating)\n"),
    ("                    Layout.topMargin: -7; Layout.rightMargin: -7\n",
     "                    Layout.topMargin: root.floating ? root.pk.rIsland - 14 - root.pk.inset : -2   " + TAG + ": the 24 close circle's centre at 22 (notch) / 32 (floating: d = R - 12 = 20) from the top and right edges; this box is 28\n"
     "                    Layout.rightMargin: root.floating ? root.pk.rIsland - 14 - root.pk.inset : -2\n"),
    # D30: tab strip
    ("                delegate: Rectangle {\n                    required property var modelData\n                    width: root.page === modelData.page ? tabText.implicitWidth + 48 : 40\n",
     "                delegate: Rectangle {\n                    id: tabItem\n                    required property var modelData\n                    required property int index\n"
     "                    readonly property bool sel: root.page === modelData.page\n"
     "                    width: sel ? tabText.implicitWidth + 48 : 40\n"),
    ("\n                    Behavior on width { enabled: !root.noMotion; NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }\n",
     "\n                    Behavior on width { enabled: !root.noMotion; NumberAnimation { duration: PkMotion.swap; easing.type: Easing.BezierSpline; easing.bezierCurve: PkMotion.swapCurve } }\n"),
    ("\n                Behavior on width { enabled: !root.noMotion; NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }\n",
     "\n                Behavior on width { enabled: !root.noMotion; NumberAnimation { duration: PkMotion.swap; easing.type: Easing.BezierSpline; easing.bezierCurve: PkMotion.swapCurve } }\n"),
    ("                        spacing: 8\n                        IslandTabIcon {", "                        spacing: 0\n                        IslandTabIcon {"),
    ("                        Text { id: tabText; anchors.verticalCenter: parent.verticalCenter; opacity: root.page === modelData.page ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }\n"
     "                               text: modelData.title; color: root.colFg; font { family: root.fontBody; pixelSize: 12; bold: true } }\n",
     "                        Item {   " + TAG + ": the label clip: its left edge is the icon's right edge; the old label slides left behind it, the new one out from behind it (no fade, no scale)\n"
     "                            clip: true; anchors.verticalCenter: parent.verticalCenter; width: tabText.implicitWidth + 8; height: 34\n"
     "                            Text { id: tabText; anchors.verticalCenter: parent.verticalCenter\n"
     "                                   x: tabItem.sel ? 8 : -width\n"
     "                                   Behavior on x { enabled: !root.noMotion; NumberAnimation { duration: PkMotion.swap; easing.type: Easing.BezierSpline; easing.bezierCurve: PkMotion.swapCurve } }\n"
     "                                   text: modelData.title; color: root.colFg; font { family: root.fontBody; pixelSize: 12; bold: true } }\n"
     "                        }\n"),
    ("onClicked: { root.page = modelData.page; root.holdOpen = modelData.page === \"chat\"; } }\n",
     "onClicked: contentLoader.goTab(modelData.page) }\n"),
    # D30: the pager
    ("            transform: Translate { id: pageSlide }\n"
     "            NumberAnimation { id: pageSlideAnim; target: pageSlide; property: \"x\"; to: 0; duration: 300; easing.type: Easing.OutCubic }\n"
     "            NumberAnimation { id: pageFadeAnim; property: \"opacity\"; from: 0; to: 1; duration: 240; easing.type: Easing.OutCubic }\n"
     "            function pageEnter() {\n"
     "                var r = tabRank[root.page], q = tabRank[lastTabPage];\n"
     "                if (item && r !== undefined && q !== undefined && r !== q && !root.noMotion) {\n"
     "                    pageSlide.x = (r > q ? 1 : -1) * 24; pageSlideAnim.restart();\n"
     "                    item.opacity = 0; pageFadeAnim.target = item; pageFadeAnim.restart();\n"
     "                }\n"
     "                lastTabPage = r !== undefined ? root.page : \"\";\n"
     "            }\n",
     "            " + TAG + ": the pager of SYSTEM.md 4.1. A tab click grabs the page that is leaving, switches, and then the grab slides out by\n"
     "            // -(W + gap) while the new page slides in from +(W + gap): pure x translation, one 0.25 s spring, a hard clip at the page rectangle\n"
     "            property real swapP: 1\n"
     "            property int swapDir: 1\n"
     "            property bool swapPending: false\n"
     "            property var swapRes: null\n"
     "            readonly property bool swapping: swapP < 1\n"
     "            clip: swapping\n"
     "            Image { id: swapOld; visible: contentLoader.swapping && source != \"\"; y: 0; cache: false\n"
     "                    x: -contentLoader.swapP * contentLoader.swapDir * (contentLoader.width + root.pk.gap) }\n"
     "            Binding { target: contentLoader.item; property: \"x\"; when: contentLoader.swapping\n"
     "                      value: (1 - contentLoader.swapP) * contentLoader.swapDir * (contentLoader.width + root.pk.gap) }\n"
     "            NumberAnimation { id: swapAnim; target: contentLoader; property: \"swapP\"; from: 0; to: 1; duration: PkMotion.swap; easing.type: Easing.BezierSpline; easing.bezierCurve: PkMotion.swapCurve }\n"
     "            function goTab(p) {\n"
     "                var go = function () { root.page = p; root.holdOpen = p === \"chat\"; };\n"
     "                var r = tabRank[p], q = tabRank[root.page];\n"
     "                if (!item || root.noMotion || r === undefined || q === undefined || r === q || item.width < 1 || item.height < 1) { go(); return; }\n"
     "                var dir = r > q ? 1 : -1, w = item.width, h = item.height, d = root.screen ? root.screen.devicePixelRatio : 1;\n"
     "                if (!item.grabToImage(function (res) {\n"
     "                        swapAnim.stop(); swapP = 1;\n"
     "                        swapRes = res; swapOld.width = w; swapOld.height = h; swapOld.source = res.url; swapDir = dir;\n"
     "                        swapPending = true; go(); swapPending = false;\n"
     "                    }, Qt.size(Math.round(w * d), Math.round(h * d)))) go();\n"
     "            }\n"
     "            function pageEnter() {\n"
     "                var r = tabRank[root.page];\n"
     "                if (item && swapPending) { swapP = 0; swapAnim.restart(); }\n"
     "                lastTabPage = r !== undefined ? root.page : \"\";\n"
     "            }\n"),
]


# ---- v135 (owner 2026-12-08, settings redo): Displays page. Mirror / Enabled / explicit position persist in the same
# monOverrides map as resolution & scale ({w,h,rr,scale,transform,vrr,pos} + mirror: "<output>" + disabled: true), applied
# through hl.monitor{ mirror=, disabled= } (hyprctl keyword as fallback). The last lit display is never disabled (monApply,
# monReplay, and a rescue when a cable is pulled). pillFollow: the island follows the active screen (off = stays on pillScreen).
SHELL += [
    ('            property string pillScreen: "auto"\n',
     '            property string pillScreen: "auto"\n'
     '            property bool   pillFollow: false          ' + TAG + ': true = the island jumps to the active screen; false = it stays on pillScreen\n'),
    ('pillScreen: "auto", pillAutoHide: false,', 'pillScreen: "auto", pillFollow: false, pillAutoHide: false,'),
    ('        var want = root.cfg.pillScreen;\n        if (want && want !== "auto") {\n',
     '        var want = root.cfg.pillScreen;\n        if (want && want !== "auto" && !root.cfg.pillFollow) {   // ' + TAG + '\n'),
    (r'''    function monCmd(n, o) {
        var mode = o.w + "x" + o.h + "@" + Number(o.rr).toFixed(2);
        var lua = "hl.monitor({ output=\"" + n + "\", mode=\"" + mode
                + "\", position=\"" + o.pos + "\", scale=" + Number(o.scale).toFixed(6)
                + ", transform=" + o.transform + ", vrr=" + (o.vrr ? 1 : 0) + " })";
        var legacy = n + "," + mode + "," + o.pos + "," + Number(o.scale).toFixed(6)
                   + ",transform," + o.transform + ",vrr," + (o.vrr ? 1 : 0);
        return "out=$(hyprctl eval '" + lua + "' 2>&1); case \"$out\" in ok*) ;; *) "
             + "hyprctl keyword monitor '" + legacy + "' ;; esac";
    }
''',
     r'''    function monCmd(n, o) {   // ''' + TAG + r''': o.disabled switches the output off, o.mirror = "<output>" mirrors it
        var wrap = function (lua, legacy) {
            return "out=$(hyprctl eval '" + lua + "' 2>&1); case \"$out\" in ok*) ;; *) "
                 + "hyprctl keyword monitor '" + legacy + "' ;; esac";
        };
        if (o.disabled) return wrap("hl.monitor({ output=\"" + n + "\", disabled=true })", n + ",disable");
        var mode = o.w > 0 ? o.w + "x" + o.h + "@" + Number(o.rr).toFixed(2) : "preferred";
        var mir = o.mirror ? o.mirror : "";
        var lua = "hl.monitor({ output=\"" + n + "\", mode=\"" + mode
                + "\", position=\"" + (o.pos || "auto") + "\", scale=" + Number(o.scale || 1).toFixed(6)
                + ", transform=" + (o.transform || 0) + ", vrr=" + (o.vrr ? 1 : 0)
                + (mir ? ", mirror=\"" + mir + "\"" : "") + " })";
        var legacy = n + "," + mode + "," + (o.pos || "auto") + "," + Number(o.scale || 1).toFixed(6)
                   + ",transform," + (o.transform || 0) + ",vrr," + (o.vrr ? 1 : 0)
                   + (mir ? ",mirror," + mir : "");
        return wrap(lua, legacy);
    }
'''),
    ('    function monApply(n, o) {\n        pMon.args = root.monCmd(n, o);\n',
     '    function monApply(n, o) {\n'
     '        if (o.disabled) {   // ' + TAG + ': never switch off the last lit display\n'
     '            var lit = 0, scr = Quickshell.screens;\n'
     '            for (var i = 0; i < scr.length; i++) if (scr[i].name !== n) lit++;\n'
     '            if (lit < 1) o = Object.assign({}, o, { disabled: false });\n'
     '        }\n'
     '        pMon.args = root.monCmd(n, o);\n'),
    ('''        var all = root.monMap(), parts = [];
        for (var n in all) parts.push(root.monCmd(n, all[n]));
''',
     '''        var all = root.monMap(), parts = [], off = {}, lit = 0, scr = Quickshell.screens;   // ''' + TAG + '''
        for (var k in all) if (all[k].disabled) off[k] = true;
        for (var j = 0; j < scr.length; j++) if (!off[scr[j].name]) lit++;
        for (var n in all) {
            var e = all[n];
            if (e.disabled && lit < 1) e = Object.assign({}, e, { disabled: false });   // nothing would stay lit: switch them back on
            parts.push(root.monCmd(n, e));
        }
'''),
    ('            if (n === "configreloaded") monReplayTimer.restart();\n',
     '            if (n === "configreloaded") monReplayTimer.restart();\n'
     '            if (n === "monitorremoved" || n === "monitorremovedv2") monRescueTimer.restart();   // ' + TAG + '\n'),
    ('    Timer {\n        id: monReplayTimer\n',
     '    Timer {   // ' + TAG + ': a cable pulled while the other display was switched off: bring it back\n'
     '        id: monRescueTimer\n        interval: 900\n        onTriggered: if (Quickshell.screens.length === 0) root.monReplay()\n    }\n'
     '    Timer {\n        id: monReplayTimer\n'),
]
# Settings stay built. Closing the island (the click around the panel, so you can reach a browser)
# only unslots the page: the section, an open key field and a sign-in in progress are still there.
SHELL += [
    ('        function settings(): void { root.settingsTab = 0; root.togglePage("settings"); }\n',
     '        function settings(): void { root.togglePage("settings"); }   ' + TAG + ': reopen on the page you left\n'),
    ('                            onClicked: { root.settingsTab = 0; root.togglePage("settings"); } } }\n',
     '                            onClicked: root.togglePage("settings") } }   ' + TAG + ': reopen where you were\n'),
    ('        Component { id: settingsComp; SettingsPanel { sys: root; tab: root.settingsTab } }   // ' + TAG + '\n',
     '        Item {   // ' + TAG + ': settings are built on first open and kept across a close\n'
     '            id: settingsKeepHome\n'
     '            property bool primed: false\n'
     '            visible: false\n'
     '            width: root.settingsW - 2 * root.pk.inset\n'
     '            height: 780\n'
     '        }\n'
     '        Loader {\n'
     '            id: settingsKeepLoader\n'
     '            active: settingsKeepHome.primed\n'
     '            parent: settingsKeepHome\n'
     '            anchors.fill: parent\n'
     '            sourceComponent: Component { SettingsPanel { sys: root; tab: root.settingsTab } }\n'
     '        }\n'
     '        Component {\n'
     '            id: settingsComp\n'
     '            FocusScope {\n'
     '                id: settingsSlot\n'
     '                implicitWidth: settingsKeepLoader.item ? settingsKeepLoader.item.implicitWidth : root.settingsW - 2 * root.pk.inset\n'
     '                implicitHeight: settingsKeepLoader.item ? settingsKeepLoader.item.implicitHeight : 780\n'
     '                function mount() {\n'
     '                    if (!settingsKeepLoader.item) return;\n'
     '                    settingsKeepLoader.item.parent = settingsSlot;\n'
     '                    settingsKeepLoader.item.anchors.fill = settingsSlot;\n'
     '                    settingsKeepLoader.item.forceActiveFocus();\n'
     '                }\n'
     '                Connections { target: settingsKeepLoader; function onLoaded() { settingsSlot.mount(); } }\n'
     '                Component.onCompleted: { settingsKeepHome.primed = true; mount(); }\n'
     '                Component.onDestruction: {\n'
     '                    if (settingsKeepLoader.item) {\n'
     '                        settingsKeepLoader.item.parent = settingsKeepHome;\n'
     '                        settingsKeepLoader.item.anchors.fill = settingsKeepHome;\n'
     '                    }\n'
     '                }\n'
     '            }\n'
     '        }\n'),
]
# ---- v137-v138 (performance & battery): throttle collapsed subprocess pollers, clock date-cache, fullscreen fallback
SHELL += [
    ('    Timer {\n        interval: 3000\n        running: true\n        repeat: true\n        triggeredOnStart: true\n        onTriggered: { pWired.running = false; pWired.running = true; }\n    }\n',
     '    Timer {   // ' + TAG + ': throttle wired poller while collapsed\n        interval: root.expanded ? 3000 : 12000\n        running: true\n        repeat: true\n        triggeredOnStart: true\n        onTriggered: { pWired.running = false; pWired.running = true; }\n    }\n'),
    ('    Timer { interval: root.cfg.vpnPreferredClient ? 4000 : 15000; running: true; repeat: true; triggeredOnStart: true; onTriggered: root.refreshVpnStatus() }\n',
     '    Timer { interval: root.vpnBusy ? 2500 : (root.expanded && root.cfg.vpnPreferredClient ? 4000 : 15000); running: true; repeat: true; triggeredOnStart: true; onTriggered: root.refreshVpnStatus() }   // ' + TAG + '\n'),
    ('    Timer {\n        interval: 5000; running: !Compositor.isNiri; repeat: true; triggeredOnStart: true\n        onTriggered: pFullscreen.running = true\n    }\n',
     '    Timer {   // ' + TAG + ': Hyprland.onRawEvent already probes live; fallback every 15s\n        interval: 15000; running: !Compositor.isNiri; repeat: true; triggeredOnStart: true\n        onTriggered: pFullscreen.running = true\n    }\n'),
    ('                        anchors.leftMargin: 6\n\n                        spacing: 5\n                        visible: root.weatherReady && root.cfg.weatherOnIsland\n',
     '                        anchors.leftMargin: 0   ' + TAG + ': keep weather flush inside weatheritem so it does not crowd the clock\n\n                        spacing: 4\n                        visible: root.weatherReady && root.cfg.weatherOnIsland\n'),
    ('                        Text {\n                            Layout.alignment: Qt.AlignVCenter\n                            text: root.weatherTemp + "°"\n                            color: islWthMa2.containsMouse ? root.colOn : root.colFg\n                            font { family: root.fontFam; pixelSize: root.fontSize }\n                        }\n',
     '                        DotText {   // ' + TAG + ': dot-matrix temperature aligned with DotIcon and clock\n                            Layout.alignment: Qt.AlignVCenter\n                            value: root.weatherTemp + "°"\n                            size: root.dotHClock\n                            color: islWthMa2.containsMouse ? root.colOn : root.colFg\n                        }\n'),
    ('    Timer {\n        interval: 1000; running: true; repeat: true; triggeredOnStart: true\n        onTriggered: {\n            var d = new Date();\n            root.timeHour = d.getHours();\n            root.timeMinute = d.getMinutes();\n            root.timeSecond = d.getSeconds();\n            var hr = d.getHours();\n            var hr12 = (hr % 12) === 0 ? 12 : (hr % 12);\n            var mm = ("0" + d.getMinutes()).slice(-2);\n            var secStr = root.cfg.clockSeconds ? (":" + ("0" + d.getSeconds()).slice(-2)) : "";\n            var ampm = hr >= 12 ? "PM" : "AM";\n            root.timeText = root.cfg.clock12\n                ? (hr12 + ":" + mm + secStr + " " + ampm)\n                : Qt.formatDateTime(d, "HH:mm" + (root.cfg.clockSeconds ? ":ss" : ""));\n            root.secText = Qt.formatDateTime(d, "ss");\n            var dateLocale = Qt.locale(root.cfg.lang === "en" ? "en_US" : root.cfg.lang === "ru" ? "ru_RU" : root.cfg.lang === "tr" ? "tr_TR" : root.cfg.lang);\n            root.dateLong = (root.cfg.clockWeekday ? d.toLocaleDateString(dateLocale, "dddd") + ", " : "")\n                + d.toLocaleDateString(dateLocale, root.cfg.clockDateFmt || "d MMMM");\n            root.dayText = dateLocale.dayName(d.getDay(), Locale.ShortFormat);\n            root.dayNum = String(d.getDate());\n            root.weekend = d.getDay() === 0 || d.getDay() === 6;\n            root.monthText = dateLocale.monthName(d.getMonth(), Locale.LongFormat);\n        }\n    }\n',
     '    Timer {   // ' + TAG + ': skip redundant locale/date formatting every second\n        interval: 1000; running: true; repeat: true; triggeredOnStart: true\n        property string _dayKey: ""\n        property string _timeKey: ""\n        onTriggered: {\n            var d = new Date();\n            var hr = d.getHours(), mn = d.getMinutes(), sc = d.getSeconds();\n            root.timeHour = hr;\n            root.timeMinute = mn;\n            root.timeSecond = sc;\n            var ss = (sc < 10 ? "0" : "") + sc;\n            root.secText = ss;\n            var tk = hr + ":" + mn + (root.cfg.clockSeconds ? ":" + sc : "") + (root.cfg.clock12 ? "a" : "b");\n            if (tk !== _timeKey) {\n                _timeKey = tk;\n                var hr12 = (hr % 12) === 0 ? 12 : (hr % 12);\n                var hh = (hr < 10 ? "0" : "") + hr;\n                var mm = (mn < 10 ? "0" : "") + mn;\n                var secStr = root.cfg.clockSeconds ? (":" + ss) : "";\n                root.timeText = root.cfg.clock12\n                    ? (hr12 + ":" + mm + secStr + (hr >= 12 ? " PM" : " AM"))\n                    : (hh + ":" + mm + secStr);\n            }\n            var dk = d.getFullYear() + "-" + d.getMonth() + "-" + d.getDate() + "|" + root.cfg.lang + "|" + root.cfg.clockWeekday + "|" + (root.cfg.clockDateFmt || "");\n            if (dk !== _dayKey) {\n                _dayKey = dk;\n                var dateLocale = Qt.locale(root.cfg.lang === "en" ? "en_US" : root.cfg.lang === "ru" ? "ru_RU" : root.cfg.lang === "tr" ? "tr_TR" : root.cfg.lang);\n                root.dateLong = (root.cfg.clockWeekday ? d.toLocaleDateString(dateLocale, "dddd") + ", " : "")\n                    + d.toLocaleDateString(dateLocale, root.cfg.clockDateFmt || "d MMMM");\n                root.dayText = dateLocale.dayName(d.getDay(), Locale.ShortFormat);\n                root.dayNum = String(d.getDate());\n                root.weekend = d.getDay() === 0 || d.getDay() === 6;\n                root.monthText = dateLocale.monthName(d.getMonth(), Locale.LongFormat);\n            }\n        }\n    }\n'),
]
# ---- v142 (SYSTEM.md 5, 6, 10): privacy monitor + Alcove media pill/card; hide inline rec dot (D21)
SHELL += [
    ("        && !recPickActive && !voxActive && !fileOverIsland\n"
     "    property string botsOpenChat:",
     "        && !recPickActive && !voxActive && !fileOverIsland\n"
     "    // " + TAG + ": event-driven PipeWire privacy state + Alcove media pill/card\n"
     "    PrivacyMonitor { id: privacyWatch }\n"
     "    readonly property bool privacyMic: privacyWatch.mic || voxActive || (cfg.discordEnabled && discordVoice.inCall)\n"
     "    readonly property bool privacyMicMuted: {\n"
     "        if (cfg.discordEnabled && discordVoice.inCall && discordVoice.muted) return true;\n"
     "        var s = Pipewire.defaultAudioSource;\n"
     "        return !!(s && s.audio && s.audio.muted);\n"
     "    }\n"
     "    readonly property bool privacyCam: cfg.cameraDotEnabled && privacyWatch.cam\n"
     "    readonly property bool privacyShare: privacyWatch.share\n"
     "    readonly property bool privacyShareFull: privacyWatch.shareFull\n"
     "    property bool mediaCardOpen: false\n"
     "    property bool mediaPopActive: false\n"
     "    property string mediaPopSeen: \"\"\n"
     "    property bool mediaWasPlaying: false\n"
     "    readonly property string mediaTrackKey: (mediaActive && player) ? (String(player.trackTitle || \"\") + \"||\" + String(player.trackArtist || \"\") + \"||\" + String(mediaArt || \"\")) : \"\"\n"
     "    readonly property bool mediaPlayingNow: !!(mediaActive && player && player.isPlaying)\n"
     "    Timer {\n"
     "        id: mediaPopTimer\n"
     "        interval: 4500\n"
     "        onTriggered: {\n"
     "            if (capsuleHover.hovered || root.mediaCardOpen) { interval = 1500; restart(); return; }\n"
     "            root.mediaPopActive = false;\n"
     "        }\n"
     "    }\n"
     "    onMediaTrackKeyChanged: {\n"
     "        if (mediaPlayingNow && mediaTrackKey.length > 0 && mediaTrackKey !== mediaPopSeen) {\n"
     "            mediaPopSeen = mediaTrackKey;\n"
     "            mediaPopActive = true;\n"
     "            mediaPopTimer.interval = 4500;\n"
     "            mediaPopTimer.restart();\n"
     "        }\n"
     "    }\n"
     "    onMediaPlayingNowChanged: {\n"
     "        if (mediaPlayingNow && !mediaWasPlaying && mediaTrackKey.length > 0) {\n"
     "            mediaPopSeen = mediaTrackKey;\n"
     "            mediaPopActive = true;\n"
     "            mediaPopTimer.interval = 4500;\n"
     "            mediaPopTimer.restart();\n"
     "        } else if (!mediaPlayingNow) {\n"
     "            mediaPopActive = false;\n"
     "            mediaPopTimer.stop();\n"
     "        }\n"
     "        mediaWasPlaying = mediaPlayingNow;\n"
     "    }\n"
     "    readonly property bool mediaPillShown: cfg.featPlayer && mediaActive && player\n"
     "        && (mediaCardOpen || (cfg.spotifyMiniPlayer && (cfg.spotifyPillStyle || \"popup\") !== \"off\" && player.isPlaying\n"
     "            && ((cfg.spotifyPillStyle || \"popup\") === \"art\" || (cfg.spotifyPillStyle || \"popup\") === \"compact\" || mediaPopActive)))\n"
     "        && !expanded && !settingsMode && !pillSide && !pillHidden && !wallsOpen\n"
     "        && !toastActive && !osdActive && !btToastActive && !wifiToastActive && !acToastActive\n"
     "        && !recPickActive && !voxActive && !fileOverIsland && !mpvShown && !zenBarShown && !botsPillShown && !splitOn\n"
     "    readonly property color mediaAccent: mediaIslandItem.accentColor\n"
     "    Connections {\n"
     "        target: root\n"
     "        function onExpandedChanged() { if (root.expanded) root.mediaCardOpen = false; }\n"
     "        function onMediaActiveChanged() { if (!root.mediaActive) { root.mediaCardOpen = false; root.mediaPopActive = false; } }\n"
     "    }\n"
     "    property string botsOpenChat:"),
    ("        weatherDetailsOpen = false;\n",
     "        weatherDetailsOpen = false;\n"
     "        mediaCardOpen = false;   // " + TAG + "\n"),
    ("                Rectangle {\n"
     "                    Layout.preferredWidth: 7\n"
     "                    Layout.preferredHeight: 7\n"
     "                    Layout.alignment: Qt.AlignVCenter\n"
     "                    radius: 4\n"
     "                    visible: root.recActive\n"
     "                    color: root.recPaused ? root.colWarn : root.colCrit\n"
     "                    SequentialAnimation on opacity {\n"
     "                        running: root.recActive && !root.recPaused\n"
     "                        loops: Animation.Infinite\n"
     "                        NumberAnimation { to: 0.25; duration: 620; easing.type: Easing.InOutSine }\n"
     "                        NumberAnimation { to: 1.0;  duration: 620; easing.type: Easing.InOutSine }\n"
     "                    }\n"
     "                    onVisibleChanged: if (!visible) opacity = 1\n"
     "                }\n",
     "                Rectangle {   // " + TAG + ": D21 moved to IslandSideMarks\n"
     "                    Layout.preferredWidth: 7; Layout.preferredHeight: 7; radius: 4; visible: false\n"
     "                }\n"),
    ("                : root.toastActive && !root.toastCompact ? root.pk.rIsland   " + TAG + ": the toast card is r26, its tile r14 at the inset\n",
     "                : root.toastActive && !root.toastCompact ? root.pk.rIsland   " + TAG + ": the toast card is r26, its tile r14 at the inset\n"
     "                : (root.mediaPillShown && root.mediaCardOpen) ? root.pk.rIsland\n"),
    ("                : root.botsPillShown ? capsule.evenUp(botsIslandItem.implicitWidth)   " + TAG + ": bots\n",
     "                : root.botsPillShown ? capsule.evenUp(botsIslandItem.implicitWidth)   " + TAG + ": bots\n"
     "                : root.mediaPillShown ? capsule.evenUp(mediaIslandItem.implicitWidth)\n"),
    ("root.botsPillShown ? botsIslandItem.implicitHeight : root.mpvShown ? mpvBarItem.implicitHeight",
     "root.botsPillShown ? botsIslandItem.implicitHeight : root.mediaPillShown ? mediaIslandItem.implicitHeight : root.mpvShown ? mpvBarItem.implicitHeight"),
    ("                     && !root.osdActive && !root.toastActive && !root.zenBarShown && !root.mpvShown && !root.botsPillShown && !root.chatPillShown   " + TAG + "\n",
     "                     && !root.osdActive && !root.toastActive && !root.zenBarShown && !root.mpvShown && !root.botsPillShown && !root.chatPillShown && !root.mediaPillShown   " + TAG + "\n"),
    ("        Mascot { id: mascot; sys: root; anchors.centerIn: parent; z: 10; visible: active && !root.pillSide && !root.zenBarShown && !root.mpvShown && !root.botsPillShown && !root.chatPillShown }   " + TAG + "\n",
     "        Mascot { id: mascot; sys: root; anchors.centerIn: parent; z: 10; visible: active && !root.pillSide && !root.zenBarShown && !root.mpvShown && !root.botsPillShown && !root.chatPillShown && !root.mediaPillShown }   " + TAG + "\n"),
    ("        Timer {\n            id: expandTimer; interval: 0\n",
     "        Timer {\n            id: expandTimer; interval: root.mediaPillShown && !root.mediaCardOpen ? 320 : 0   // " + TAG + ": allow click on media pill\n"),
    ("                if (!root.hoverExpandArmed) return;\n",
     "                if (!root.hoverExpandArmed || root.mediaCardOpen) return;\n"),
    ("                     && !root.zenBarShown && !root.mpvShown && !root.botsPillShown   " + TAG + "\n            cursorShape: Qt.PointingHandCursor\n            onClicked: capsule.openPanel()\n",
     "                     && !root.zenBarShown && !root.mpvShown && !root.botsPillShown && !root.mediaPillShown   " + TAG + "\n"
     "            cursorShape: Qt.PointingHandCursor\n            onClicked: capsule.openPanel()\n"),
    ("                    DotText {\n"
     "                        Layout.alignment: Qt.AlignVCenter\n"
     "                        value: String(root.batteryPct)\n"
     "                        size: root.dotHSmall\n"
     "                        color: root.batteryPct <= 15 && !root.acOnline\n"
     "                               ? root.colCrit : root.colFg\n"
     "                    }\n"
     "                }\n"
     "            }\n"
     "        }\n",
     "                    DotText {\n"
     "                        Layout.alignment: Qt.AlignVCenter\n"
     "                        value: String(root.batteryPct)\n"
     "                        size: root.dotHSmall\n"
     "                        color: root.batteryPct <= 15 && !root.acOnline\n"
     "                               ? root.colCrit : root.colFg\n"
     "                    }\n"
     "                }\n"
     "                IslandMediaBadge { sys: root; hostVisible: nothingCapsule.visible }   " + TAG + "\n"
     "            }\n"
     "        }\n"),
    ("        // " + TAG + ": bots (BotsIsland.qml): the pill, growing into a reply / approval card\n",
     "        // " + TAG + ": Alcove media pill + expanded card (IslandMedia.qml)\n"
     "        IslandMedia {\n"
     "            id: mediaIslandItem\n"
     "            anchors.top: parent.top\n"
     "            anchors.horizontalCenter: parent.horizontalCenter\n"
     "            width: parent.width\n"
     "            height: parent.height\n"
     "            z: 115\n"
     "            sys: root\n"
     "            clip: true\n"
     "            active: root.mediaPillShown\n"
     "            cardOpen: root.mediaCardOpen\n"
     "            opacity: root.mediaPillShown ? 1 : 0\n"
     "            visible: opacity > 0.01\n"
     "            Behavior on opacity { NumberAnimation { duration: root.dMorphFade; easing.type: Easing.BezierSpline; easing.bezierCurve: PkMotion.soft } }\n"
     "        }\n\n"
     "        // " + TAG + ": bots (BotsIsland.qml): the pill, growing into a reply / approval card\n"),
]
WAVE_BARS = [
    ("    onActiveChanged: active ? CavaSource.acquire() : CavaSource.release()\n",
     "    property bool decaying: false   " + TAG + ": stop pause-decay timer once bars settle\n"
     "    onActiveChanged: { if (active) { decaying = false; CavaSource.acquire(); } else { decaying = true; CavaSource.release(); } }\n"),
    ("    Timer {\n        interval: 33\n        running: !wave.active\n        repeat: true\n        onTriggered: {\n            var a = [];\n            var changed = false;\n            for (var i = 0; i < wave.levels.length; i++) {\n                var v = Math.max(0.08, wave.levels[i] * 0.92);\n                if (Math.abs(v - wave.levels[i]) > 0.001) changed = true;\n                a.push(v);\n            }\n            if (changed) wave.levels = a;\n        }\n    }\n",
     "    Timer {\n        interval: 33\n        running: !wave.active && wave.decaying\n        repeat: true\n        onTriggered: {\n            var a = [];\n            var changed = false;\n            for (var i = 0; i < wave.levels.length; i++) {\n                var v = Math.max(0.08, wave.levels[i] * 0.92);\n                if (Math.abs(v - wave.levels[i]) > 0.001) changed = true;\n                a.push(v);\n            }\n            if (changed) wave.levels = a;\n            else wave.decaying = false;\n        }\n    }\n"),
]
MIC_WAVE_BARS = [
    ("    onActiveChanged: active ? MicCavaSource.acquire() : MicCavaSource.release()\n",
     "    property bool decaying: false   " + TAG + ": stop pause-decay timer once bars settle\n"
     "    onActiveChanged: { if (active) { decaying = false; MicCavaSource.acquire(); } else { decaying = true; MicCavaSource.release(); } }\n"),
    ("    Timer {\n        interval: 33\n        running: !wave.active\n        repeat: true\n        onTriggered: {\n            var a = [];\n            var changed = false;\n            for (var i = 0; i < wave.levels.length; i++) {\n                var v = Math.max(0.08, wave.levels[i] * 0.85);\n                if (Math.abs(v - wave.levels[i]) > 0.001) changed = true;\n                a.push(v);\n            }\n            if (changed) wave.levels = a;\n        }\n    }\n",
     "    Timer {\n        interval: 33\n        running: !wave.active && wave.decaying\n        repeat: true\n        onTriggered: {\n            var a = [];\n            var changed = false;\n            for (var i = 0; i < wave.levels.length; i++) {\n                var v = Math.max(0.08, wave.levels[i] * 0.85);\n                if (Math.abs(v - wave.levels[i]) > 0.001) changed = true;\n                a.push(v);\n            }\n            if (changed) wave.levels = a;\n            else wave.decaying = false;\n        }\n    }\n"),
]
NOTCH_CORNER = [
    ("import QtQuick\n",
     "import QtQuick\nimport QtQuick.Shapes   " + TAG + ": GPU curve renderer instead of CPU Canvas\n"),
    ('Canvas {\n    id: corner\n\n    // "left"  — угол слева от пилюли (выемка смотрит влево-вниз)\n    // "right" — зеркально\n    property string side: "left"\n    property color fill: "#000000"\n    property real r: 12\n\n    width: r\n    height: r\n\n    onFillChanged: requestPaint()\n    onRChanged: requestPaint()\n    onSideChanged: requestPaint()\n\n    onPaint: {\n        var ctx = getContext("2d");\n        ctx.reset();\n        ctx.fillStyle = corner.fill;\n        ctx.beginPath();\n\n        if (side === "left") {\n            // центр выреза — в точке (0, r): нижний внешний угол\n            ctx.moveTo(0, 0);\n            ctx.lineTo(r, 0);\n            ctx.lineTo(r, r);\n            ctx.arc(0, r, r, 0, -Math.PI / 2, true);\n        } else {\n            // зеркально: центр выреза в (r, r)\n            ctx.moveTo(r, 0);\n            ctx.lineTo(0, 0);\n            ctx.lineTo(0, r);\n            ctx.arc(r, r, r, Math.PI, -Math.PI / 2, false);\n        }\n\n        ctx.closePath();\n        ctx.fill();\n    }\n}\n',
     'Item {\n    id: corner\n    property string side: "left"\n    property color fill: "#000000"\n    property real r: 12\n    width: r\n    height: r\n    visible: r > 0.1 && opacity > 0.001\n    Shape {\n        anchors.fill: parent\n        preferredRendererType: Shape.CurveRenderer\n        ShapePath {\n            fillColor: corner.fill\n            strokeColor: "transparent"\n            strokeWidth: -1\n            startX: corner.side === "left" ? 0 : corner.r\n            startY: 0\n            PathLine { x: corner.side === "left" ? corner.r : 0; y: 0 }\n            PathLine { x: corner.side === "left" ? corner.r : 0; y: corner.r }\n            PathArc {\n                x: corner.side === "left" ? 0 : corner.r\n                y: 0\n                radiusX: corner.r\n                radiusY: corner.r\n                direction: corner.side === "left" ? PathArc.Counterclockwise : PathArc.Clockwise\n            }\n        }\n    }\n}\n'),
]
GENMON = [
    ('        | "    { output = \\"" + .key + "\\""\n        + ", mode = \\"" + (.value.w|tostring) + "x" + (.value.h|tostring)\n        + "@" + ((.value.rr|tonumber) | tostring) + "\\""\n',
     '        | select(.value.disabled | not)   # ' + TAG + ': off-switching is replayed by the shell (it knows what is connected)\n'
     '        | "    { output = \\"" + .key + "\\""\n'
     '        + ", mode = \\"" + (if (.value.w // 0) > 0 then (.value.w|tostring) + "x" + (.value.h|tostring) + "@" + ((.value.rr|tonumber) | tostring) else "preferred" end) + "\\""\n'
     '        + (if (.value.mirror // "") != "" then ", mirror = \\"" + .value.mirror + "\\"" else "" end)\n'),
]

# capture hover toast + a finished recording announces itself.
SHELL += [
    # shotCopied
    ('        pShotSay.command = ["notify-send", "-a", "Screenshot", "-i", String(path),   ' + TAG + '\n                            "-h", "int:transient:1",\n                            root.tr("Скриншот"),\n                            root.tr("В буфере обмена") + " · " + name];\n',
     '        pShotSay.command = ["notify-send", "-a", "Screenshot", "-i", String(path),   ' + TAG + '\n                            "-h", "int:transient:1",\n                            "Saved to Pictures",\n                            name];\n'),
    # recSaved
    ('    function sayToast(title, body) {\n',
     '    function recSaved(path) {\n        root.lastRecPath = String(path);\n        root.recPoster = "";\n        root.recDuration = "";\n        var poster = root.recPosterPath;\n        pRecPoster.command = ["sh", "-c",\n            "mkdir -p \\"$(dirname \\"$2\\")\\"; ffmpeg -y -v error -ss 0.2 -i \\"$1\\" -frames:v 1 -q:v 2 \\"$2\\" >/dev/null 2>&1; if [ -s \\"$2\\" ]; then echo poster; fi; d=$(ffprobe -v error -show_entries format=duration -of default=nw=1:nk=1 \\"$1\\" 2>/dev/null || true); if [ -n \\"$d\\" ]; then echo \\"dur $d\\"; fi",\n            "_", String(path), poster];\n        pRecPoster.running = false;\n        pRecPoster.running = true;\n        var recName = String(path).split("/").pop();\n        pShotSay.command = ["notify-send", "-a", "Recording", "-i", "video-x-generic",\n                            "-h", "int:transient:1", "Saved to Videos", recName];\n        pShotSay.running = false;\n        pShotSay.running = true;\n    }\n\n    function sayToast(title, body) {\n'),
    # activate
    ('        if (root.lastShotPath.length > 0 && n && (String(n.summary || "").indexOf("Скриншот") >= 0\n                                              || String(n.summary || "").indexOf("Screenshot") >= 0\n                                              || (String(n.appName || "") === "Panacea" && String(n.image || "").indexOf(".png") >= 0))) {\n',
     '        if (n && String(n.appName || "") === "Recording" && root.lastRecPath.length > 0) {\n            var recToOpen = root.lastRecPath;\n            root.dismissToast();\n            if (id >= 0) root.dropNotification(id);\n            Quickshell.execDetached(["xdg-open", recToOpen]);\n            return;\n        }\n\n        if (root.lastShotPath.length > 0 && n && (String(n.appName || "") === "Screenshot"\n                                              || String(n.summary || "").indexOf("Скриншот") >= 0\n                                              || String(n.summary || "").indexOf("Screenshot") >= 0\n                                              || String(n.summary || "").indexOf("Saved to Pictures") >= 0\n                                              || (String(n.appName || "") === "Panacea" && String(n.image || "").indexOf(".png") >= 0))) {\n'),
    # startRecord
    ('    function startRecord() {\n        if (root.recActive) return;\n        root.recError = "";\n',
     '    function startRecord() {\n        if (root.recActive) return;\n        root.recStopping = false;\n        root.recError = "";\n'),
    # startRecordOn
    ('    function startRecordOn(output) {\n        root.recPick = false;\n        root.recError = "";\n',
     '    function startRecordOn(output) {\n        root.recPick = false;\n        root.recStopping = false;\n        root.recError = "";\n'),
    # stopRecord
    ('    function stopRecord() {\n        if (!root.recActive) return;\n        pRecCmd.command = ["sh", "-c", root.recScript + " stop"];\n',
     '    function stopRecord() {\n        if (!root.recActive) return;\n        root.recStopping = true;\n        pRecCmd.command = ["sh", "-c", root.recScript + " stop"];\n'),
    # pRecCmd
    ('    Process {\n        id: pRecCmd\n        onRunningChanged: if (!running) pRecStatus.running = true\n        stderr: SplitParser {\n',
     '    Process {\n        id: pRecCmd\n        onRunningChanged: if (!running) pRecStatus.running = true\n        stdout: SplitParser {\n            // start() also prints the path; only a stop (recStopping) is a finished file\n            onRead: line => {\n                var t = line.trim();\n                if (!root.recStopping || t.length < 2 || t.charAt(0) !== "/") return;\n                if (t.indexOf(".mp4") < 0 && t.indexOf(".mkv") < 0 && t.indexOf(".webm") < 0) return;\n                root.recStopping = false;\n                root.recSaved(t);\n            }\n        }\n        stderr: SplitParser {\n'),
    # poster
    ('    Timer { id: recErrorClear; interval: 4000; onTriggered: root.recError = "" }\n',
     '    Timer { id: recErrorClear; interval: 4000; onTriggered: root.recError = "" }\n    readonly property string recPosterPath: (Quickshell.env("HOME") || "") + "/.cache/panacea/rec-poster.jpg"\n    Process {\n        id: pRecPoster\n        stdout: SplitParser {\n            onRead: line => {\n                var s = line.trim();\n                if (s === "poster") { root.recPoster = root.recPosterPath; return; }\n                if (s.indexOf("dur ") !== 0) return;\n                var sec = parseFloat(s.substring(4));\n                if (!(sec > 0)) return;\n                var m = Math.floor(sec / 60), r = Math.floor(sec % 60);\n                root.recDuration = m + ":" + ("0" + r).slice(-2);\n            }\n        }\n    }\n'),
    # captureProps
    ("    readonly property bool toastCompact: toastActive && !pillSide && !toastStackOpen\n        && (notifCurrent === null || (approvalToast ? !approvalOpen : !capsuleHover.hovered))\n    // the island chat's Claude at work (~/.cache/panacea-claude/live.json, the bridge): the working pill\n",
     '    readonly property bool toastCompact: toastActive && !pillSide && !toastStackOpen\n        && (notifCurrent === null || (approvalToast ? !approvalOpen : !capsuleHover.hovered))\n    property string lastRecPath: ""\n    property string recPoster: ""\n    property string recDuration: ""\n    property bool recStopping: false\n    readonly property string capturePath: {\n        if (root.notifApp === "Recording") return root.lastRecPath || "";\n        if (root.notifApp === "Screenshot") {\n            if (root.lastShotPath.length > 0) return root.lastShotPath;\n            var shotImg = root.notifImage || "";\n            if (shotImg.indexOf("/") === 0) return shotImg;\n        }\n        return "";\n    }\n    readonly property bool captureVideo: root.notifApp === "Recording"\n    readonly property bool captureToast: (root.notifApp === "Screenshot" || root.notifApp === "Recording") && root.capturePath.length > 0\n    // the island chat\'s Claude at work (~/.cache/panacea-claude/live.json, the bridge): the working pill\n'),
    # rowVisible
    ('            RowLayout {\n                Layout.fillWidth: true\n                Layout.leftMargin: root.floating ? root.pk.rIsland - 18 - root.pk.inset : 0   ' + TAG + ': floating: the tile is concentric in the round top corner, d = R - 36 / 2 = 14 (D32)\n',
     '            RowLayout {\n                visible: !root.captureToast\n                Layout.fillWidth: true\n                Layout.leftMargin: root.floating ? root.pk.rIsland - 18 - root.pk.inset : 0   ' + TAG + ': floating: the tile is concentric in the round top corner, d = R - 36 / 2 = 14 (D32)\n'),
    # captureInsert
    ('                    icon: "x"; size: 14\n                    onClicked: root.dismissToast()\n                }\n            }\n            // an approval: the command in a nested r14 well at the inset\n',
     '                    icon: "x"; size: 14\n                    onClicked: root.dismissToast()\n                }\n            }\n            CaptureToast {\n                id: captureToastItem\n                visible: root.captureToast\n                Layout.fillWidth: true\n                sys: root\n                path: root.capturePath\n                video: root.captureVideo\n                poster: root.recPoster\n                duration: root.recDuration\n            }\n            // an approval: the command in a nested r14 well at the inset\n'),
]

# ---- v150: three more shortcuts the Shortcuts page can change (Browser tab, Task manager, quiet screenshot): config keys + factory values.
# hypr/custom/keybindings.lua and quiet-shot.lua read them from lua/binds_data.lua like every other id.
SHELL += [
    ('            property string bind_lidOff: "switch:off:Lid Switch"\n',
     '            property string bind_lidOff: "switch:off:Lid Switch"\n'
     '            // ' + TAG + ': Shortcuts page ids\n'
     '            property string bind_zenTab: "SUPER + Z"\n'
     '            property string bind_tasks: "SUPER + SHIFT + Escape"\n'
     '            property string bind_quietShot: "CTRL + Print"\n'),
    ('        lidOff: "switch:off:Lid Switch"\n    })\n',
     '        lidOff: "switch:off:Lid Switch",\n'
     '        zenTab: "SUPER + Z",   // ' + TAG + '\n'
     '        tasks: "SUPER + SHIFT + Escape",\n'
     '        quietShot: "CTRL + Print"\n    })\n'),
]

def main():
    targets = [(os.path.join(D, "FilesView.qml"), FILES), (os.path.join(D, "MediaView.qml"), MEDIA), (os.path.join(D, "SetMotion.qml"), MOTION), (os.path.join(D, "SetBarIsland.qml"), ISLAND_SETTINGS), (os.path.join(D, "SetSystem.qml"), SYSTEM), (os.path.join(D, "SetAppearance.qml"), APPEARANCE), (os.path.join(D, "WaveBars.qml"), WAVE_BARS), (os.path.join(D, "MicWaveBars.qml"), MIC_WAVE_BARS), (os.path.join(D, "NotchCorner.qml"), NOTCH_CORNER), (os.path.join(D, "scripts", "voxtype.sh"), VOXSH), (os.path.join(D, "scripts", "sysload.sh"), SYSLOAD), (os.path.join(D, "shell.qml"), SHELL), (os.path.join(D, "scripts", "genmonitors.sh"), GENMON), (os.path.join(D, "scripts", "agent-approval.py"), AGENT_APPROVAL), (os.path.join(D, "scripts", "agent-notify.py"), AGENT_NOTIFY)]
    plans = []
    for path, repl in targets:
        p = plan(path, repl)
        if p is None:
            print("portal-patch: untouched - apps keep the GTK dialog", file=sys.stderr)
            return 2
        plans.append((path, p))
    changed = False
    here = os.path.dirname(os.path.abspath(__file__))
    kit = sorted(n for n in os.listdir(os.path.join(here, "..", "ui")) if n.startswith("Pk") and n.endswith((".qml", ".js"))) if os.path.isdir(os.path.join(here, "..", "ui")) else []
    for name in kit + ["HomeView.qml", "UpdatesView.qml", "LogsView.qml", "ScreenView.qml", "EditorView.qml", "StartupView.qml", "CalcView.qml", "AppChooserView.qml", "SettingsPanel.qml", "AiBackend.qml", "AiLogo.qml", "AiFlow.qml", "AiErrCard.qml", "AiConnect.qml", "NotifListView.qml", "TasksView.qml", "TasksChart.qml", "IslandGlow.qml", "PrivacyMonitor.qml", "IslandSideMarks.qml", "ShareBorderGlow.qml", "IslandMedia.qml", "IslandMediaBadge.qml", "SpotifyBackend.qml", "SpotifyView.qml", "CaptureToast.qml", "ZenTagIcon.qml", "ZenSearchView.qml", "ZenBar.qml", "MpvBar.qml", "MpvIconButton.qml", "DiscordVoice.qml", "DiscordView.qml", "DiscordOverlay.qml", "SetDiscord.qml", "OrbStore.qml", "BotTick.qml", "BotSpring.qml", "BotOrbGrok.js", "GrokData.qml", "BotOrbEyes.qml", "BotOrb.qml", "BotWave.qml", "BotSlideText.qml", "BotsLink.qml", "BotsPill.qml", "BotCard.qml", "BotApproval.qml", "BotChatBox.qml", "BotChat.qml", "BotRoom.qml", "BotTeam.qml", "BotsGlyph.qml", "BotsLastRow.qml", "BotsView.qml", "BotsPage.qml", "BotsIsland.qml", "SetBots.qml", "IslandHalf.qml", "ZenTabView.qml", "IslandToasts.qml", "LauncherPage.qml", "AuthPage.qml", "VaultPage.qml", "VaultSavePage.qml", "NotifStack.qml", "IslandPill.qml", "zen-logo.svg"] + sorted("settings/" + n for n in os.listdir(os.path.join(here, "settings")) if n.endswith(".qml")):   # written first: shell.qml uses them
        src = os.path.join(here, name)
        if not os.path.exists(src):
            src = os.path.join(here, "..", "ui", name)   # the design kit (PkMorph)
        if os.path.exists(src):
            body = open(src, encoding="utf-8").read()
            dst = os.path.join(D, os.path.basename(name))
            if not os.path.exists(dst) or open(dst, encoding="utf-8").read() != body:
                write(dst, body)
                changed = True
    for name in SET_KIT:   # Panacea's settings building blocks, redrawn with the kit (originals kept)
        src = os.path.join(here, "..", "ui", "settings", name)
        dst = os.path.join(D, name)
        if not os.path.exists(src) or not os.path.exists(dst):
            continue
        body, cur = open(src, encoding="utf-8").read(), open(dst, encoding="utf-8").read()
        if cur != body:
            if "panacea-config settings kit" not in cur:
                write(dst + ".pristine", cur)
            write(dst, body)
            changed = True
    for name, repl in SETPAGES.items():   # v110: optional, page by page
        path = os.path.join(D, name)
        if not os.path.exists(path):
            continue
        p = plan(path, repl)
        if p is None:
            print(f"portal-patch: {name} skipped (Panacea changed it)", file=sys.stderr)
            continue
        plans.append((path, p))
    for path, (out, pristine) in plans:   # FilesView first: shell.qml uses its new signal
        if pristine is not None:
            write(path + ".pristine", pristine)
        if out != open(path, encoding="utf-8").read():
            write(path, out)
            changed = True
    if changed:
        print(f"portal-patch: applied {VERSION}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
