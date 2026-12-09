import QtQuick
import Quickshell
import Quickshell.Io

// written by portal-patch.py (panacea-island): the AI backend for Settings > AI, the island's "Connect an AI"
// and the chat's error cards. Everything goes through ~/.local/bin/panacea-ai (status, login, install, keys, models).
// Keys are only ever handed to the helper on its stdin; nothing here keeps or shows one.
Item {
    id: be
    visible: false
    property bool polling: false               // true while a screen that shows the state is up
    property bool loaded: false
    property var labs: ({})
    property bool anySignedIn: true            // optimistic until the first answer: no onboarding flash
    property var models: ({})                  // lab -> { models: [{id, name, note}], source, stale }
    readonly property string bin: Quickshell.env("HOME") + "/.local/bin/panacea-ai"
    readonly property var order: ["claude", "openai", "grok", "copilot", "gemini"]   // sign-in cards
    readonly property var keyOrder: ["claude", "openai", "gemini", "grok", "openrouter"]

    function lab(id) { return be.labs[id] || null; }
    function connected(id) { var l = be.labs[id]; return !!(l && l.active); }

    // ---- status
    Process {
        id: pStatus
        command: [be.bin, "status"]
        stdout: StdioCollector { onStreamFinished: {
            try {
                var was = be.labs, firstLoad = !be.loaded;
                var d = JSON.parse(text); be.labs = d.labs; be.loaded = true;
                // a lab that just connected (signed in here, in Settings or in a terminal), or a connected lab whose list is still
                // empty, fetches its models now: every AiBackend copy (chat, Settings) catches up on its own
                if (!firstLoad) for (var lb in d.labs) {
                    var on = !!(d.labs[lb] && d.labs[lb].active), before = !!(was[lb] && was[lb].active);
                    if (on && (!before || be.modelList(lb).length === 0) && !be.mq.some(function (q) { return q[0] === lb; })) be.loadModels(lb, !before);
                }
                // if a sign-in flow is running and the lab is now signed in (in-flow or in a terminal), finish cleanly
                if (be.flowState === "running" && be.flowKind === "login" && be.flowLab && d.labs[be.flowLab] && d.labs[be.flowLab].account && d.labs[be.flowLab].account.signedIn) {
                    var doneLab = be.flowLab;
                    be.flowState = "idle"; be.flowLab = ""; be.flowErr = "";
                    if (pFlow.running) pFlow.running = false;
                    be.loadModels(doneLab, true);
                }
                // "nobody is signed in" must hold twice in a row (a slow CLI check must never cover a working chat)
                be.negStreak = d.anySignedIn ? 0 : be.negStreak + 1;
                be.anySignedIn = d.anySignedIn || be.negStreak < 2;
                if (!d.anySignedIn && be.negStreak < 2) recheck.restart();
            } catch (e) {}
        } }
    }
    property int negStreak: 0
    Timer { id: recheck; interval: 1500; onTriggered: be.refresh() }
    function refresh() { if (!pStatus.running) pStatus.running = true; }
    Timer { interval: be.flowState === "running" ? 2500 : 6000; repeat: true; running: be.polling; triggeredOnStart: true; onTriggered: be.refresh() }
    Component.onCompleted: refresh()

    // ---- a sign-in (or install) in flight: the card shows its url / code
    property string flowLab: ""
    property string flowKind: ""               // login | install
    property string flowState: "idle"          // idle | running | failed
    property string flowUrl: ""
    property string flowCode: ""
    property string flowNeed: ""              // "code": the page showed a code to paste back
    property bool flowOpened: false           // open the browser once when the helper asks (NO_BROWSER CLIs)
    property var flowLines: []
    property string flowErr: ""
    Process {
        id: pFlow
        stdinEnabled: true
        stdout: SplitParser { onRead: line => be.flowLine(line) }
        onExited: if (be.flowState === "running") { be.flowState = "failed"; be.refresh(); }
    }
    function flowLine(line) {
        var e; try { e = JSON.parse(line); } catch (x) { return; }
        if (e.event === "url") {
            be.flowUrl = e.url;
            // Only open the browser from here when the helper says the CLI didn't open it itself (e.g. NO_BROWSER).
            if (e.open && e.url && !be.flowOpened) {
                be.flowOpened = true;
                Quickshell.execDetached(["xdg-open", e.url]);
            }
        }
        else if (e.event === "code") be.flowCode = e.code;
        else if (e.event === "need") be.flowNeed = e.what || "";
        else if (e.event === "line") be.flowLines = be.flowLines.concat([e.text]).slice(-6);
        else if (e.event === "done") {
            be.flowErr = e.error || "";
            be.flowState = e.ok ? "idle" : (e.cancelled ? "idle" : "failed");
            if (e.ok) { be.flowLab = ""; be.loadModels(be.flowLabWas, true); }
            be.refresh();
        }
    }
    property string flowLabWas: ""
    function startFlow(kind, lab) {
        if (pFlow.running) pFlow.running = false;
        be.flowLab = lab; be.flowLabWas = lab; be.flowKind = kind; be.flowState = "running";
        be.flowUrl = ""; be.flowCode = ""; be.flowNeed = ""; be.flowOpened = false; be.flowLines = []; be.flowErr = "";
        pFlow.command = [be.bin, kind, lab];
        pFlow.running = true;
    }
    function login(lab) { startFlow("login", lab); }
    function submit(text) { if (pFlow.running && String(text || "").trim()) pFlow.write(String(text).trim() + "\n"); }
    function install(lab) { startFlow("install", lab); }      // only ever called from a click
    function cancel() { if (pFlow.running) pFlow.running = false; be.flowState = "idle"; be.flowLab = ""; be.refresh(); }

    Process { id: pOut; command: [be.bin, "logout", be.outLab]; onExited: be.refresh() }
    property string outLab: ""
    function logout(lab) { be.outLab = lab; pOut.running = true; }

    // ---- keys: one operation at a time
    property var keyState: ({})                // lab -> { busy, ok, msg }
    property string keyLab: ""
    property string keyOp: ""
    property string keyText: ""
    function setKeyState(lab, o) { var m = Object.assign({}, be.keyState); m[lab] = o; be.keyState = m; }
    Process {
        id: pKey
        stdinEnabled: true
        onStarted: { if (be.keyOp === "set") { write(be.keyText + "\n"); be.keyText = ""; } stdinEnabled = false; }
        stdout: StdioCollector { onStreamFinished: be.keyDone(text) }
    }
    function keyRun(op, lab, key) {
        if (pKey.running) return;
        be.keyOp = op; be.keyLab = lab; be.keyText = key || "";
        be.setKeyState(lab, { busy: true, ok: false, msg: op === "test" ? "Checking" : "" });
        pKey.stdinEnabled = true;
        pKey.command = [be.bin, "key", op, lab];
        pKey.running = true;
    }
    function keyDone(text) {
        var d = {}; try { d = JSON.parse(text); } catch (e) {}
        var lab = be.keyLab;
        if (be.keyOp === "set") {          // saved: now prove it with a models-list call
            if (d.ok) { be.keyOp = ""; be.refresh(); Qt.callLater(function () { be.keyRun("test", lab); }); return; }
            be.setKeyState(lab, { busy: false, ok: false, msg: d.error || "Couldn't save" });
        } else if (be.keyOp === "test") {
            var bad = !d.ok;
            be.setKeyState(lab, { busy: false, ok: !bad, kind: d.kind || "",
                msg: bad ? (d.kind === "invalid" ? "That key was rejected" : d.kind === "offline" ? "Can't reach the service" : d.kind === "credits" ? "Out of credits" : (d.error || "Failed")) : "Key works" });
            if (!bad) be.loadModels(lab, true);
        } else be.setKeyState(lab, { busy: false, ok: false, msg: "" });
        be.keyOp = ""; be.refresh();
    }
    function saveKey(lab, key) { be.keyRun("set", lab, key); }
    function testKey(lab) { be.keyRun("test", lab); }
    function removeKey(lab) { be.keyRun("remove", lab); Qt.callLater(function () { be.loadModels(lab); }); }

    // ---- models: the cache first (instant), then a refresh for the labs that are connected
    property var mq: []
    property string mqLab: ""
    Process {
        id: pModels
        stdout: StdioCollector { onStreamFinished: {
            try { var d = JSON.parse(text); var m = Object.assign({}, be.models); m[be.mqLab] = d; be.models = m; } catch (e) {}
            be.nextModel();
        } }
    }
    function nextModel() {
        if (pModels.running || !be.mq.length) return;
        var j = be.mq[0]; be.mq = be.mq.slice(1);
        be.mqLab = j[0];
        pModels.command = [be.bin, "models", j[0]].concat(j[1] ? [j[1]] : []);
        pModels.running = true;
    }
    function loadModels(lab, force) {
        be.mq = be.mq.concat([[lab, force ? "--refresh" : ""]]); be.nextModel();
    }
    function loadAllModels() {
        var q = [];
        for (var i = 0; i < be.keyOrder.length; i++) q.push([be.keyOrder[i], "--cached"]);
        be.mq = q; be.nextModel();
        for (var k = 0; k < be.order.length; k++) if (be.connected(be.order[k])) be.loadModels(be.order[k]);
        if (be.connected("openrouter")) be.loadModels("openrouter");
    }
    function modelList(lab) { var m = be.models[lab]; return m && m.models ? m.models : []; }

    // ---- which lab shows which logo
    readonly property var logoLab: ({ claude: "claude", openai: "openai", gemini: "google", grok: "xai", copilot: "copilot", openrouter: "openrouter" })
}
