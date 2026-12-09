pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

// panacea-island settings: AI (approved round 3, owner corrections of round 5). Sign in with a lab's own CLI,
// API keys (GNOME keyring), the model for new chats, what every model may do, and the chat and browser settings at the bottom. Labs are shown by their STATIC official logos (AiLogo); the animated
// marks live in notifications, the thinking bubble and approval cards only. Backend: ~/.local/bin/panacea-ai.
ColumnLayout {
    id: page
    property var sys
    readonly property var t: sys.pk
    readonly property color okC: "#30D158"
    Layout.fillWidth: true
    spacing: 22

    AiBackend { id: be; polling: page.visible; Component.onCompleted: { be.refresh(); } }
    property alias backend: be
    Connections { target: be; function onLoadedChanged() { if (be.loaded) be.loadAllModels(); } }
    Component.onCompleted: { mk.running = true; if (be.loaded) be.loadAllModels(); }
    Process { id: mk; command: ["mkdir", "-p", Quickshell.env("HOME") + "/.config/panacea-ai"] }

    // ---- the page's own preferences (the helper reads `first`; the rest is for the chat)
    FileView {
        id: prefsFile
        path: Quickshell.env("HOME") + "/.config/panacea-ai/prefs.json"
        watchChanges: true; printErrors: false; blockLoading: true
        onFileChanged: reload()
        adapter: JsonAdapter { id: prefs
            property string first: "account"        // account | key : which one a lab uses first
            property string defaultModel: ""        // "lab:model"
            property bool notebook: true
            property bool pc: true
            property string approvals: "changes" }    // everything | changes | risky | never: ONE policy for every model (approve-mcp.py)
    }
    function savePrefs() { prefsFile.writeAdapter(); refreshLater.restart(); }
    Timer { id: refreshLater; interval: 500; onTriggered: be.refresh() }

    component Txt: Text { color: page.t.fg; font { family: page.t.font; pixelSize: page.t.tBody } }
    component Cap: Text { Layout.leftMargin: 4; color: page.t.muted; font { family: page.t.font; pixelSize: page.t.tLabel; weight: Font.DemiBold } }
    component Note: Text { Layout.leftMargin: 4; Layout.fillWidth: true; wrapMode: Text.WordWrap; color: page.t.muted; font { family: page.t.font; pixelSize: page.t.tCaption } }
    component Card: PkSquircle { color: "#000"; outlined: true; strokeColor: page.t.stroke; radius: page.t.rSurface }
    component Hair: Rectangle { Layout.fillWidth: true; height: 1; color: page.t.divider }
    component Dot: Rectangle { property color c: page.okC; width: 7; height: 7; radius: 3.5; color: c }

    // =================================================================== hero: the island AI chat, live in the real island
    property string heroState: "idle"
    readonly property string heroModel: {
        var raw = String(page.sys.cfg.aiModel || prefs.defaultModel || "opus");
        return raw.indexOf(":") >= 0 ? raw : ("claude:" + raw);
    }
    readonly property string curLab: heroModel.split(":")[0]
    function nextHeroState() {
        var seq = ["idle", "thinking", "needs", "done"];
        var i = seq.indexOf(heroState);
        heroState = seq[(i + 1) % seq.length];
    }
    PsScreen {
        id: hero; sys: page.sys; Layout.fillWidth: true; implicitHeight: 276; round: page.t.rSurface
        Item {
            id: vs; width: 1000; height: hero.height / sc
            readonly property real sc: hero.width / 1000
            scale: sc; transformOrigin: Item.TopLeft
            PsIsle {
                sys: page.sys; floating: false; animate: false; w: 540; h: 276; round: page.t.rIsland; flare: 12
                Item {
                    anchors.fill: parent
                    // Top island tab bar
                    Row {
                        x: 20; y: 12; spacing: 14
                        PkIcon { sys: page.sys; name: "house"; size: 17; color: page.t.muted; anchors.verticalCenter: parent.verticalCenter }
                        PkSquircle {
                            height: 28; width: aiTabRow.implicitWidth + 18; radius: 14; color: page.t.selected
                            Row {
                                id: aiTabRow; anchors.centerIn: parent; spacing: 6
                                PkIcon { sys: page.sys; name: "sparkle"; filled: true; size: 15; color: page.t.accentFull; anchors.verticalCenter: parent.verticalCenter }
                                Txt {
                                    text: "AI"
                                    anchors.verticalCenter: parent.verticalCenter
                                    font { pixelSize: 12; weight: Font.Bold }
                                }
                            }
                        }
                        PkIcon { sys: page.sys; name: "discord-logo"; size: 17; color: page.t.muted; anchors.verticalCenter: parent.verticalCenter }
                        PkIcon { sys: page.sys; name: "spotify"; size: 17; color: page.t.muted; anchors.verticalCenter: parent.verticalCenter }
                    }
                    Row {
                        anchors.right: parent.right; anchors.rightMargin: 20; y: 16; spacing: 14
                        PkIcon { sys: page.sys; name: "bell"; size: 16; color: page.t.muted }
                        PkIcon { sys: page.sys; name: "gear"; size: 16; color: page.t.muted }
                    }

                    // Live 3D stippled liquid sphere + prompt
                    Column {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 44; spacing: 8
                        PkAiOrb {
                            anchors.horizontalCenter: parent.horizontalCenter
                            sys: page.sys
                            size: 112
                            state: page.heroState
                            alive: page.visible
                            interactive: true
                            onClicked: page.nextHeroState()
                        }
                        Txt {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: page.heroState === "thinking" ? "Thinking"
                                : page.heroState === "needs" ? "Waiting for you"
                                : page.heroState === "done" ? "Ready"
                                : "Ask anything"
                            font { pixelSize: 17; weight: Font.Bold }
                        }
                    }

                    // Composer bar with the user's real selected default model
                    PkSquircle {
                        x: 20; y: 214; width: 500; height: 44; radius: 22
                        color: "#000000"; outlined: true; strokeColor: page.t.stroke
                        PkIcon { sys: page.sys; name: "plus"; size: 18; x: 14; anchors.verticalCenter: parent.verticalCenter; color: page.t.soft }
                        Txt { x: 44; anchors.verticalCenter: parent.verticalCenter; text: "Message AI…"; color: page.t.muted; font.pixelSize: 14 }
                        Row {
                            anchors.right: parent.right; anchors.rightMargin: 52; anchors.verticalCenter: parent.verticalCenter; spacing: 6
                            AiLogo { labId: page.curLab; grey: true; size: 16; anchors.verticalCenter: parent.verticalCenter }
                            Txt {
                                text: page.modelLabel(page.heroModel)
                                color: page.t.soft
                                anchors.verticalCenter: parent.verticalCenter
                                font { pixelSize: 12; weight: Font.DemiBold }
                            }
                            PkIcon { sys: page.sys; name: "caret-down"; size: 12; color: page.t.muted; anchors.verticalCenter: parent.verticalCenter }
                        }
                        Rectangle {
                            x: parent.width - 36; anchors.verticalCenter: parent.verticalCenter; width: 28; height: 28; radius: 14; color: page.t.on
                            PkIcon { sys: page.sys; anchors.centerIn: parent; name: "arrow-up"; size: 16; color: page.t.onInk }
                        }
                    }
                }
            }
        }
        // Subtle animation-state switcher along the bottom of the visualizer frame
        PkSquircle {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom; anchors.bottomMargin: 10
            height: 26; width: stRow.implicitWidth + 8; radius: 13
            color: Qt.rgba(0, 0, 0, 0.72); outlined: true; strokeColor: page.t.stroke
            Row {
                id: stRow; anchors.centerIn: parent; spacing: 2
                Repeater {
                    model: [{ id: "idle", label: "Idle" }, { id: "thinking", label: "Thinking" }, { id: "needs", label: "Asking" }, { id: "done", label: "Done" }]
                    PkSquircle {
                        required property var modelData
                        readonly property bool sel: page.heroState === modelData.id
                        height: 20; width: stLbl.implicitWidth + 14; radius: 10
                        color: sel ? page.t.selected : (stMa.containsMouse ? page.t.hover : "transparent")
                        Behavior on color { ColorAnimation { duration: page.t.dFast } }
                        Text {
                            id: stLbl; anchors.centerIn: parent; text: parent.modelData.label
                            color: parent.sel ? page.t.accentSubtle : page.t.muted
                            font { family: page.t.font; pixelSize: 11; weight: parent.sel ? Font.DemiBold : Font.Normal }
                        }
                        MouseArea {
                            id: stMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: page.heroState = parent.modelData.id
                        }
                    }
                }
            }
        }
    }

    // =================================================================== sign in
    property string confirm: ""
    ColumnLayout {
        Layout.fillWidth: true; spacing: 10
        Cap { text: "Sign in" }
        Card {
            Layout.fillWidth: true; visible: be.flowState !== "idle"
            implicitHeight: flow.implicitHeight + 36
            AiFlow { id: flow; sys: page.sys; be: be; x: 18; y: 18; width: parent.width - 36 }
        }
        Flow {
            id: sg
            spacing: 12; Layout.fillWidth: true; Layout.preferredWidth: page.width
            opacity: be.flowState !== "idle" ? 0.4 : 1
            enabled: be.flowState === "idle"
            readonly property real cw: (page.width - 12) / 2
            Repeater {
                model: be.order
                Card {
                    id: card
                    required property string modelData
                    required property int index
                    readonly property var info: be.lab(modelData)
                    readonly property bool signed: !!info && info.account.signedIn
                    readonly property bool missing: !!info && !info.cli.installed
                    readonly property bool ask: page.confirm === modelData
                    width: index === be.order.length - 1 && be.order.length % 2 === 1 ? page.width : sg.cw   // no orphan gap: the odd one spans
                    height: 138
                    AiLogo { labId: card.modelData; size: 30; x: 16; y: 16 }
                    Txt { x: 64; y: 15; text: card.info ? card.info.name : card.modelData; font { pixelSize: 15; weight: Font.DemiBold } }
                    Row { x: 64; y: 40; spacing: 7; visible: !card.ask
                        Dot { c: card.signed ? page.okC : page.t.muted; anchors.verticalCenter: parent.verticalCenter }
                        Txt { color: page.t.muted; font.pixelSize: 12; width: card.width - 64 - 30; elide: Text.ElideRight
                              text: !card.info ? "Checking" : card.signed ? "Signed in  ·  " + card.info.account.plan
                                    : card.missing ? "Needs " + card.info.name + "'s command-line tool" : "Not connected" } }
                    Txt { visible: card.ask; x: 64; y: 40; width: parent.width - 80; elide: Text.ElideRight; color: page.t.soft; font { family: "monospace"; pixelSize: 11 }
                          text: card.ask ? card.info.cli.install : "" }
                    PkButton {
                        sys: page.sys; x: 16; y: parent.height - 16 - height
                        visible: !!card.info && (card.signed ? card.info.cli.name !== "" : true)
                        text: card.ask ? "Run this" : card.signed ? "Sign out" : card.missing ? (card.info.cli.install ? "Install" : "No installer yet") : "Sign in"
                        icon: card.ask || (card.missing && !card.signed) ? "download" : ""
                        kind: card.signed ? "secondary" : "primary"
                        enabled: !(card.missing && !card.signed && !card.info.cli.install)
                        onClicked: {
                            if (card.signed) be.logout(card.modelData);
                            else if (card.missing) { if (card.ask) { page.confirm = ""; be.install(card.modelData); } else page.confirm = card.modelData; }
                            else be.login(card.modelData);
                        }
                    }
                    PkTextButton { sys: page.sys; visible: card.ask; x: 120; y: parent.height - 16 - 30; text: "Cancel"; onClicked: page.confirm = "" }
                }
            }
        }
        Cap { text: "Each lab's own tool handles the sign-in, so your password never touches Panacea."; font.weight: Font.Normal; font.pixelSize: page.t.tCaption }
    }

    // =================================================================== API keys
    property string editing: ""
    ColumnLayout {
        Layout.fillWidth: true; spacing: 4
        RowLayout {
            Layout.fillWidth: true; Layout.bottomMargin: 6
            Cap { Layout.fillWidth: true; text: "API keys" }
            Text { text: "Use first"; color: page.t.muted; font { family: page.t.font; pixelSize: page.t.tLabel } }
            PkMenuSelect {
                sys: page.sys
                options: [{ id: "account", text: "Account" }, { id: "key", text: "API key" }]
                value: prefs.first
                onPicked: id => { prefs.first = id; page.savePrefs(); }
            }
        }
        Repeater {
            model: be.keyOrder
            ColumnLayout {
                id: kr
                required property string modelData
                readonly property var info: be.lab(modelData)
                readonly property var ks: be.keyState[modelData] || ({ busy: false, ok: false, msg: "" })
                readonly property bool saved: !!info && info.key.saved
                readonly property bool open: page.editing === modelData
                Layout.fillWidth: true; spacing: 0
                Hair {}
                Item {
                    Layout.fillWidth: true; implicitHeight: 54
                    AiLogo { labId: kr.modelData; size: 22; x: 4; anchors.verticalCenter: parent.verticalCenter }
                    Txt { x: 44; anchors.verticalCenter: parent.verticalCenter; text: kr.info ? kr.info.keyName : kr.modelData; font.weight: Font.DemiBold }
                    Row { x: 190; anchors.verticalCenter: parent.verticalCenter; spacing: 7
                        Dot { visible: kr.saved; anchors.verticalCenter: parent.verticalCenter }
                        Txt { color: page.t.muted; font.pixelSize: 12
                              text: kr.ks.msg !== "" ? kr.ks.msg : kr.saved ? "Saved  ·  " + kr.info.key.hint
                                    + (kr.info.account.signedIn ? (kr.info.active === "key" ? "  ·  used first" : "  ·  backup") : "") : "No key" } }
                    PkTextButton { sys: page.sys; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                                   text: kr.open ? "Close" : kr.saved ? "Edit" : "Add key"
                                   onClicked: { page.editing = kr.open ? "" : kr.modelData; keyField.text = ""; } }
                }
                Item {
                    Layout.fillWidth: true; visible: kr.open; implicitHeight: kr.open ? 56 : 0
                    PkField { id: keyField; sys: page.sys; x: 44; y: 0; width: parent.width - 44 - 300; tinted: true; password: true
                              placeholder: "Paste your " + (kr.info ? kr.info.keyName : "") + " key"
                              onAccepted: if (text.length) { be.saveKey(kr.modelData, text); text = ""; } }
                    Row { x: parent.width - 292; y: 2; spacing: 4
                        PkButton { sys: page.sys; text: be.keyState[kr.modelData] && be.keyState[kr.modelData].busy ? "Checking" : "Test and save"; kind: "primary"
                                   enabled: keyField.text.length > 0 && !(be.keyState[kr.modelData] && be.keyState[kr.modelData].busy)
                                   onClicked: { be.saveKey(kr.modelData, keyField.text); keyField.text = ""; } }
                        PkTextButton { sys: page.sys; anchors.verticalCenter: parent.verticalCenter; visible: kr.saved; text: "Remove"; danger: true
                                       onClicked: be.removeKey(kr.modelData) }
                        PkTextButton { sys: page.sys; anchors.verticalCenter: parent.verticalCenter; text: "Get a key"; icon: "arrow-square-out"
                                       onClicked: Quickshell.execDetached(["xdg-open", kr.info ? kr.info.keyUrl : ""]) }
                    }
                }
            }
        }
        Hair {}
        Note { Layout.topMargin: 6; text: "A key works even without the account above. Keys live in your GNOME keyring, never in a file." }
    }

    // =================================================================== models
    function modelLabel(id) {
        var p = String(id).split(":"), l = be.modelList(p[0]);
        for (var i = 0; i < l.length; i++) if (l[i].id === p.slice(1).join(":")) return l[i].name;
        return p.slice(1).join(":") ? p[1].charAt(0).toUpperCase() + p[1].slice(1) : "";
    }
    readonly property string curDefault: {
        if (prefs.defaultModel) return prefs.defaultModel;
        var m = String(page.sys.cfg.aiModel || "opus");
        return m.indexOf(":") >= 0 ? m : ("claude:" + m);
    }
    function pick(lab, id) {
        prefs.defaultModel = lab + ":" + id;
        page.sys.cfg.aiModel = lab === "claude" ? id : lab + ":" + id; page.sys.saveCfg();   // the bridge routes "lab:model" to that lab (a bare opus/sonnet/haiku is Claude)
        page.savePrefs();
    }
    readonly property var modelOpts: {
        var o = [], labs = ["claude", "openai", "gemini", "grok", "copilot", "openrouter"];
        for (var i = 0; i < labs.length; i++) {
            if (!be.connected(labs[i])) continue;
            var l = be.modelList(labs[i]), nm = be.lab(labs[i]).name;
            for (var j = 0; j < l.length; j++) o.push({ id: labs[i] + ":" + l[j].id, text: nm + "  ·  " + l[j].name });
        }
        return o;
    }
    ColumnLayout {
        Layout.fillWidth: true; spacing: 12
        Cap { text: "Models" }
        Item {
            Layout.fillWidth: true; implicitHeight: 44
            Txt { x: 4; anchors.verticalCenter: parent.verticalCenter; text: "Model for new chats"; font.weight: Font.DemiBold }
            PkMenuSelect {
                sys: page.sys; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                options: page.modelOpts; value: page.curDefault
                onPicked: id => { var i = id.indexOf(":"); page.pick(id.slice(0, i), id.slice(i + 1)); }
            }
        }
        Grid {
            id: mg; columns: 3; spacing: 12; Layout.fillWidth: true; Layout.preferredWidth: page.width; Layout.topMargin: 6
            readonly property real cw: (page.width - 24) / 3
            Repeater {
                model: ["claude", "openai", "gemini", "grok", "copilot", "openrouter"]
                Item {
                    id: mc
                    required property string modelData
                    readonly property var info: be.lab(modelData)
                    readonly property bool on: be.connected(modelData)
                    readonly property var list: be.modelList(modelData).slice(0, 5)
                    width: mg.cw; height: Math.max(90, 40 + Math.max(1, list.length) * 30 + 8); opacity: on ? 1 : 0.45
                    AiLogo { labId: mc.modelData; size: 20; x: 4; y: 2 }
                    Txt { x: 34; y: 3; text: mc.info ? mc.info.name : mc.modelData; font.weight: Font.DemiBold }
                    Repeater {
                        model: mc.on ? mc.list : []
                        Item {
                            required property var modelData; required property int index
                            readonly property bool cur: page.curDefault === mc.modelData + ":" + modelData.id
                            x: 0; y: 34 + index * 30; width: parent.width; height: 30
                            Txt { x: 4; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 34; elide: Text.ElideRight
                                  text: modelData.name; font.weight: parent.cur ? Font.Bold : Font.Normal; font.pixelSize: 12 }
                            PkIcon { visible: parent.cur; sys: page.sys; anchors.right: parent.right; anchors.rightMargin: 6; anchors.verticalCenter: parent.verticalCenter; name: "check"; size: 14; color: page.t.fg }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: page.pick(mc.modelData, modelData.id) }
                        }
                    }
                    Txt { visible: !mc.on || mc.list.length === 0; x: 4; y: 36; width: parent.width - 8; wrapMode: Text.WordWrap; color: page.t.muted; font.pixelSize: 11
                          text: !mc.on ? "Sign in or add a key to use" : be.models[mc.modelData] ? "No models to show" : "Fetching" }
                }
            }
        }
        Note { text: "Lists come from each lab itself and stay cached; only current models show." }
    }

    // =================================================================== what every model may do
    ColumnLayout {
        Layout.fillWidth: true; spacing: 10
        Cap { text: "Every model can" }
        PsGroup {
            sys: page.sys
            PsSwitch { sys: page.sys; label: "Use the web"; on: page.sys.cfg.claudeBrowser
                       onToggled: v => { page.sys.cfg.claudeBrowser = v; page.sys.saveCfg(); } }
            PsSwitch { sys: page.sys; label: "Keep a notebook"; on: prefs.notebook
                       onToggled: v => { prefs.notebook = v; page.savePrefs(); } }
            PsSwitch { sys: page.sys; label: "Do things on this PC"; on: prefs.pc
                       onToggled: v => { prefs.pc = v; page.savePrefs(); } }
        }
        Note { text: "The web goes through the browser window." }
        PsGroup {
            sys: page.sys
            PsSwitch { sys: page.sys; label: "Panacea orb for every model"; on: !!page.sys.pk.prefs.adapter.aiOrbOnly
                       onToggled: v => page.sys.pk.prefs.set("aiOrbOnly", v) }
        }
        Note { text: "Notifications, the thinking bubble and approval cards show the orb instead of each lab's own animation." }
    }

    // =================================================================== what asks first (one policy for every model)
    ColumnLayout {
        Layout.fillWidth: true; spacing: 10
        Cap { text: "Ask me before" }
        PsApprovals { sys: page.sys; value: prefs.approvals
                      onPicked: id => { prefs.approvals = id; page.savePrefs(); } }
        Note { text: prefs.approvals === "everything" ? "Every action waits for you, reads and searches too. Some assistants don't ask before reading, so those reads still run."
                   : prefs.approvals === "risky" ? "Only the destructive ones wait: deleting trees, root, disks, force pushes, removing packages, power."
                   : prefs.approvals === "never" ? "Nothing waits for you, not even the destructive ones. Use with care."
                   : "Edits, commands that change things, deletes and posts wait for you. Reading, searching and fetching never do. The destructive ones always ask." }
    }

    // =================================================================== chat and browser (was the Claude page)
    // Reads the same settings.json keys and chat-ui.json as before; bridge.py and ask_claude.sh read them on every use.
    property string zilla: "checking"      // on | off | missing | leak | noaddon | checking
    readonly property bool spaceMode: (page.sys.cfg.claudeBrowserMode || "space") !== "profile"
    Process {
        id: pZilla
        command: ["sh", "-c", page.spaceMode
            ? "[ -f \"$HOME/.local/share/claudezilla/mcp/server.js\" ] || { echo missing; exit; }; " +
              "found=; for e in \"$HOME\"/.config/zen/*/extensions.json; do case \"$e\" in */zen/claude/*) continue;; esac; " +
              "jq -e '.addons[] | select(.id == \"claude-zen@aphesist\" and .active)' \"$e\" >/dev/null 2>&1 && found=1; done; " +
              "[ -n \"$found\" ] || { echo noaddon; exit; }; " +
              "[ -S \"${XDG_RUNTIME_DIR:-/tmp}/claudezilla.sock\" ] && echo on || echo off"
            : "[ -f \"$HOME/.local/share/claudezilla/mcp/server.js\" ] && [ -d \"$HOME/.config/zen/claude\" ] || { echo missing; exit; }; " +
              "for e in \"$HOME\"/.config/zen/*/extensions.json; do case \"$e\" in */zen/claude/*) continue;; esac; " +
              "jq -e '.addons[] | select((.id == \"claudezilla@boot.industries\" or .id == \"claude-zen@aphesist\") and (.pendingUninstall | not))' \"$e\" >/dev/null 2>&1 && { echo leak; exit; }; done; " +
              "[ -S \"${XDG_RUNTIME_DIR:-/tmp}/claudezilla.sock\" ] && echo on || echo off"]
        stdout: StdioCollector { onStreamFinished: page.zilla = text.trim() || "off" }
    }
    Timer { interval: 3000; repeat: true; running: page.visible && page.sys.cfg.claudeBrowser; triggeredOnStart: true; onTriggered: pZilla.running = true }
    Process { id: pRun; property var argv: []; command: argv }
    function run(argv) { pRun.argv = argv; pRun.running = true; }
    FileView {
        id: chatUiFile
        path: Quickshell.env("HOME") + "/.config/panacea-claude/chat-ui.json"
        watchChanges: true; printErrors: false; blockLoading: true
        onFileChanged: reload()
        adapter: JsonAdapter { id: chatUi; property string cardStyle: "dark"; property string pickerStyle: "rich"; property string composerStyle: "stroke" }
    }
    // a label and its pop-up choice, one line
    component SelRow: RowLayout {
        id: sr
        property string label: ""
        property var options: []
        property string value: ""
        signal picked(string id)
        Layout.fillWidth: true; spacing: 16
        Txt { Layout.fillWidth: true; text: sr.label; elide: Text.ElideRight }
        PkMenuSelect { sys: page.sys; options: sr.options; value: sr.value; onPicked: id => sr.picked(id) }
    }

    ColumnLayout {
        Layout.fillWidth: true; spacing: 10
        visible: page.sys.cfg.claudeBrowser
        Cap { text: "Browser" }
        PsGroup {
            sys: page.sys
            SelRow {
                label: "Where"; value: page.spaceMode ? "space" : "profile"
                options: [{ id: "space", text: "Space in your Zen" }, { id: "profile", text: "Own profile" }]
                onPicked: id => { page.sys.cfg.claudeBrowserMode = id; page.sys.saveCfg(); page.zilla = "checking"; }
            }
            SelRow {
                label: "Ask before"; value: page.sys.cfg.claudeBrowserAsk || "actions"
                options: [{ id: "actions", text: "Actions" }, { id: "all", text: "Everything" }, { id: "none", text: "Nothing" }]
                onPicked: id => { page.sys.cfg.claudeBrowserAsk = id; page.sys.saveCfg(); }
            }
            SelRow {
                visible: !page.spaceMode
                label: "Opens on"; value: page.sys.cfg.claudeBrowserPlace || "desktop"
                options: [{ id: "desktop", text: "Desktop 10" }, { id: "hidden", text: "Hidden" }, { id: "current", text: "Current" }]
                // hypr/custom/zen-claude.lua reads it on reload; settings.json is written a moment later
                onPicked: id => { page.sys.cfg.claudeBrowserPlace = id; page.sys.saveCfg();
                                  page.run(["sh", "-c", "sleep 0.6; hyprctl reload >/dev/null"]); }
            }
            PsSwitch {
                sys: page.sys; visible: !page.spaceMode; label: "Start it when needed"; on: page.sys.cfg.claudeBrowserAutostart
                onToggled: v => { page.sys.cfg.claudeBrowserAutostart = v; page.sys.saveCfg(); }
            }
            RowLayout {
                Layout.fillWidth: true; spacing: 10
                Dot { c: page.zilla === "on" ? page.okC : (page.zilla === "missing" || page.zilla === "leak") ? "#FF453A" : page.t.muted }
                Txt {
                    Layout.fillWidth: true; wrapMode: Text.WordWrap
                    color: page.zilla === "leak" ? page.t.fg : page.t.muted
                    text: page.spaceMode
                        ? (page.zilla === "on" ? "Connected to your Zen"
                           : page.zilla === "noaddon" ? "Add-on not installed in your Zen yet: run install.sh from claude-zen-sandbox"
                           : page.zilla === "missing" ? "Not set up: run install.sh from claude-zen-sandbox"
                           : page.zilla === "checking" ? "Checking" : "Not connected: open Zen")
                        : page.zilla === "on" ? "Its Zen is running and connected"
                        : page.zilla === "leak" ? "Off for safety: your own Zen still has Claudezilla. Remove it there (about:addons)."
                        : page.zilla === "missing" ? "Not set up: run install.sh from claude-zen-sandbox"
                        : page.zilla === "checking" ? "Checking"
                        : page.sys.cfg.claudeBrowserAutostart ? "Not running: it starts when needed" : "Not running"
                }
                PkTextButton { sys: page.sys; visible: page.zilla === "off" && !page.spaceMode; text: "Start"
                               onClicked: page.run(["systemctl", "--user", "start", "zen-claude.service"]) }
                PkTextButton { sys: page.sys; text: "Show"; visible: page.zilla === "on" && !page.spaceMode && page.sys.cfg.claudeBrowserPlace !== "current"
                               onClicked: page.run(["hyprctl", "dispatch", page.sys.cfg.claudeBrowserPlace === "hidden"
                                                    ? "hl.dsp.workspace.toggle_special(\"claude\")" : "hl.dsp.focus({ workspace = 10 })"]) }
                PkTextButton { sys: page.sys; visible: page.zilla === "on" && !page.spaceMode; text: "Quit"
                               onClicked: page.run(["systemctl", "--user", "stop", "zen-claude.service"]) }
            }
        }
        Note { text: page.spaceMode ? "Tabs open in the background in a Space of your own Zen; your other tabs only when you ask."
                                    : "A Zen profile of its own: your tabs and logins stay out of reach. Desktop 10 is Super+0." }
    }

    ColumnLayout {
        Layout.fillWidth: true; spacing: 10
        Cap { text: "Chat" }
        PsGroup {
            sys: page.sys
            ColumnLayout {   // a choice you can see: PkPictureChoice (ui/DESIGN.md "Choices")
                Layout.fillWidth: true; spacing: 10
                Txt { text: "Approval cards" }
                PkPictureChoice {
                    sys: page.sys; value: chatUi.cardStyle
                    options: [{ id: "dark", text: "Dark", swatch: page.t.raised, ink: page.t.fg },
                              { id: "light", text: "White", swatch: page.t.on, ink: page.t.onInk }]
                    onPicked: id => { chatUi.cardStyle = id; chatUiFile.writeAdapter(); }
                }
            }
            ColumnLayout {
                Layout.fillWidth: true; spacing: 10
                Txt { text: "Message box" }
                PkPictureChoice {
                    sys: page.sys; value: chatUi.composerStyle
                    options: [{ id: "stroke", text: "Outline", swatch: page.t.bg, ink: page.t.soft, stroke: true },
                              { id: "fill", text: "Grey", swatch: page.t.surface, ink: page.t.soft }]
                    onPicked: id => { chatUi.composerStyle = id; chatUiFile.writeAdapter(); }
                }
            }
            SelRow {
                label: "Command picker"; value: chatUi.pickerStyle
                options: [{ id: "rich", text: "With details" }, { id: "simple", text: "Simple list" }]
                onPicked: id => { chatUi.pickerStyle = id; chatUiFile.writeAdapter(); }
            }
        }
    }

    ColumnLayout {
        Layout.fillWidth: true; spacing: 10
        Cap { text: "Ask about this" }
        PsGroup {
            sys: page.sys
            SelRow {
                label: "Sends"; value: page.sys.cfg.askSource || "auto"
                options: [{ id: "auto", text: "Selection first" }, { id: "region", text: "Screen area" }, { id: "selection", text: "Selection" }]
                onPicked: id => { page.sys.cfg.askSource = id; page.sys.saveCfg(); }
            }
            SelRow {
                label: "Then"; value: page.sys.cfg.askThen || "wait"
                options: [{ id: "wait", text: "Wait for me" }, { id: "explain", text: "Explain it" }]
                onPicked: id => { page.sys.cfg.askThen = id; page.sys.saveCfg(); }
            }
            RowLayout {
                Layout.fillWidth: true; spacing: 16
                ColumnLayout {
                    Layout.fillWidth: true; spacing: 4
                    Txt { Layout.fillWidth: true; elide: Text.ElideRight; text: "Open the chat: " + (page.sys.cfg.bind_claudeChat || "off") }
                    Txt { Layout.fillWidth: true; elide: Text.ElideRight; text: "Ask about this: " + (page.sys.cfg.bind_askClaude || "off") }
                }
                PkTextButton { sys: page.sys; text: "Change"
                               onClicked: page.run(["qs", "-p", Quickshell.env("HOME") + "/.config/panacea", "ipc", "call", "pill", "shortcuts"]) }
            }
        }
        Note { text: "The shortcut sends your selection, or a screen area you draw, to the chat." }
    }
}
