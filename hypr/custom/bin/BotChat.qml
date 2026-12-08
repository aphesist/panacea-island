// panacea-local motion v1
import QtQuick
import QtQuick.Layouts
import "PkModel.js" as Model

// written by portal-patch.py (panacea-island) - talking to one boopis bot from the island, built
// like the island's Claude chat (ChatView as patched by panacea-claude-bridge's chat-patch.py) and
// with its parts (d6): your messages in a bubble on the right, the bot's replies as formatted text
// (PanaceaClaudeText), the same message box (Enter sends, Shift+Enter a new line, send / stop).
// Its work is never a row per tool: while it works ONE quiet live line (the bot's orb in the
// critter's place, the current action with the shimmer, "3 steps · 41s ›"); a finished reply
// keeps one summary line ("Worked · 3 steps ›") above it. › opens the steps inline. An approval
// is the one card. The header: ‹ (Esc too), the orb, the name over "role · model", its state.
Item {
    id: ch
    property var sys
    property var args: []
    readonly property var t: sys.pk
    readonly property var link: sys.bots
    property string botId: args[0] || link.current
    readonly property var bot: link.bot(botId)
    readonly property var thread: link.threads[botId] || []
    readonly property var steps: link.steps ? (link.steps[botId] || []) : []   // the turn in progress
    signal back()

    // the Claude chat's radius system, from the island's corner
    readonly property real boxR: sys.pk.rSurface       // one inset (12) inside the island: 26 - 12 = 14, G2
    readonly property real rInner: sys.pk.rControl     // 6 px inside the box: rNested(14) = 8

    readonly property var pending: {
        var l = link.approvals || [];
        for (var i = 0; i < l.length; i++) if (l[i].bot === botId) return l[i];
        return null;
    }
    readonly property bool streaming: thread.length > 0 && !thread[thread.length - 1].done && thread[thread.length - 1].who !== "you"
    readonly property bool waitingReply: thread.length > 0 && thread[thread.length - 1].who === "you"
    readonly property bool busy: !!pending || streaming || waitingReply || steps.length > 0
        || (bot && ["thinking", "working", "compute", "speaking"].indexOf(bot.reaction) >= 0)
    readonly property string mood: pending ? "waiting" : (steps.length && !steps[steps.length - 1].done) || (bot && bot.reaction === "working") ? "working" : "thinking"

    width: 400
    implicitHeight: 520                          // the Claude chat's
    Keys.onEscapePressed: back()
    onBotIdChanged: if (botId) link.current = botId
    Component.onCompleted: {
        syncHead();
        sys.botsChatOpen = true;
        sys.holdOpen = true;                     // the island takes the keyboard while a chat box is open
        if (sys.botsDraft) { box.text = sys.botsDraft; sys.botsDraft = ""; }   // talk mode on the stage: the dictated text, not sent
        box.input.forceActiveFocus();
        box.input.cursorPosition = box.text.length;
    }
    Component.onDestruction: { sys.botsChatOpen = false; if (sys.page === "bots") sys.holdOpen = false; }
    onVisibleChanged: if (visible) { sys.holdOpen = true; box.input.forceActiveFocus(); }
    // the orb the Bots tab's flying hero lands on: the big one while nothing's been said, else the header's
    readonly property Item hero: thread.length === 0 && !busy ? emptyOrb : headOrb
    property bool heroHidden: false
    // the header's orb is drawn at once. Coming in: when the flying hero is headed for it, it
    // cross-fades in over the second half of the flight (both are the same bot on the same spot by
    // then), instead of popping in after the spring has fully settled; when the hero goes to the big
    // orb, it is simply there. Leaving from it: gone at once (the hero takes its place).
    property real headShown: 1
    property bool entering: true
    readonly property int flightMs: sys.noMotion ? 0 : (sys.animMs || 380)
    function syncHead() {
        headIn.stop();
        if (heroHidden && hero === headOrb) {
            if (entering && flightMs > 0) { headShown = 0; headIn.start(); }
            else headShown = entering ? 1 : 0;
        } else headShown = 1;
        if (!heroHidden) entering = false;
    }
    onHeroHiddenChanged: syncHead()
    SequentialAnimation {
        id: headIn
        PauseAnimation { duration: Math.round(ch.flightMs * 0.35) }
        NumberAnimation { target: ch; property: "headShown"; from: 0; to: 1; duration: Math.round(ch.flightMs * 0.5); easing.type: Easing.InOutSine }
    }

    ColumnLayout {
        // exactly the Claude chat's: the island gives the page its inset (pk.inset, 12) on the sides and bottom
        anchors.fill: parent
        spacing: 10

        // ‹  orb  name / role · model                    ● state
        RowLayout {
            z: 2   // floats over the thread
            Layout.fillWidth: true
            Layout.preferredHeight: 36
            spacing: 8
            PkIconButton { sys: ch.sys; icon: "caret-left"; size: 16; Layout.alignment: Qt.AlignVCenter; Layout.leftMargin: -7   // the glyph on the inset
                           onClicked: ch.back() }
            BotOrb { instantBot: true; id: headOrb; Layout.alignment: Qt.AlignVCenter; size: 26; store: ch.sys.orbs; clock: ch.sys.clock
                     // one orb of this bot on screen while it flies: the header's waits, and fades in once it lands
                     opacity: ch.headShown
                     botId: ch.botId; shape: ch.bot ? ch.bot.shape : "circle"; color: ch.bot ? ch.bot.color : "#a6a6ab"
                     reaction: ch.bot ? ch.bot.reaction : "idle" }
            Column {
                Layout.fillWidth: true; Layout.alignment: Qt.AlignVCenter
                spacing: 0
                Text { width: parent.width; text: ch.bot ? ch.bot.name : ""; elide: Text.ElideRight; textFormat: Text.PlainText
                       color: ch.t.fg; font { family: ch.t.font; pixelSize: ch.t.tLabel; weight: Font.Bold } }
                // the model only: its lab's mark, greyed, and its name ("Opus"); the role shows elsewhere
                Row {
                    visible: !!(ch.bot && ch.bot.model)
                    width: parent.width; height: 14; spacing: 5; clip: true
                    PkLabIcon { anchors.verticalCenter: parent.verticalCenter; sys: ch.sys; size: 11
                                model: ch.bot && ch.bot.model ? ch.bot.model : ""; provider: ch.bot && ch.bot.provider ? ch.bot.provider : ""
                                color: ch.t.muted }
                    Text { anchors.verticalCenter: parent.verticalCenter; textFormat: Text.PlainText
                           text: ch.bot ? Model.name(ch.bot.model) : ""
                           color: ch.t.muted; font { family: ch.t.font; pixelSize: 10 } }
                }
            }
            Rectangle { visible: !!(ch.bot && ch.bot.attention); Layout.alignment: Qt.AlignVCenter
                        Layout.preferredWidth: 6; Layout.preferredHeight: 6; radius: 3; color: ch.t.accent }
            Text { Layout.alignment: Qt.AlignVCenter; visible: text !== ""
                   text: ch.bot ? (ch.bot.attention ? "needs you" : ch.bot.word) : ""
                   color: ch.t.muted; font { family: ch.t.font; pixelSize: ch.t.tCaption } }
        }

        // the thread
        Flickable {
            id: scroll
            layer.enabled: scroll.contentHeight > scroll.height + 1   // the kit's scroll fade (build 10)
            layer.effect: PkScrollFade { flick: scroll; len: 36; headLen: scroll.under + 44 }
            // up under its own header, never under the tabs
            readonly property real under: 36 + 32   // up to just under the tabs
            Layout.topMargin: -under
            Layout.bottomMargin: -22   // behind the box's top edge: the fade ends on it
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            contentWidth: width
            contentHeight: col.height
            boundsBehavior: Flickable.DragAndOvershootBounds
            PkRubber {}
            // follows the conversation down while you're at the bottom (and when a line opens at the end)
            property real lastH: 0
            onContentHeightChanged: {
                if (contentY >= lastH - height - 40) contentY = Math.max(0, contentHeight - height);
                lastH = contentHeight;
            }
            Column {
                id: col
                width: scroll.width
                bottomPadding: 22
                spacing: 14
                Item { width: 1; height: Math.max(0, scroll.under - 14) }   // the first message starts below the header
                Repeater {
                    model: ch.thread
                    delegate: Column {
                        id: msg
                        required property var modelData
                        required property int index
                        readonly property bool mine: modelData.who === "you"
                        readonly property bool live: !mine && !modelData.done && index === ch.thread.length - 1
                        // the steps it took for this reply (kept on the message; the running ones are the live line)
                        readonly property var rows: mine ? [] : (modelData.steps || [])
                        width: col.width; spacing: 8
                        // the work behind a finished reply: one summary line, › opens its steps
                        Loader {
                            readonly property var steps: msg.rows
                            readonly property bool live: false
                            active: !msg.live && msg.rows.length > 0
                            visible: active
                            width: msg.width
                            sourceComponent: workLineC
                        }
                        Item {
                            id: body
                            readonly property string content: String(msg.modelData.text || "")
                            visible: content.length > 0
                            width: parent.width
                            height: msg.mine ? bubble.height : reply.height
                            PkSquircle {
                                id: bubble
                                visible: msg.mine
                                anchors.right: parent.right
                                width: message.width + 28; height: message.implicitHeight + 18
                                radius: ch.t.rSurface
                                color: ch.t.bubble
                                Text { id: message; x: 14; y: 9
                                       width: Math.min(implicitWidth, msg.width * 0.78 - 28)
                                       text: msg.mine ? body.content : ""; color: ch.sys.colFg; wrapMode: Text.Wrap
                                       textFormat: Text.PlainText; lineHeight: 1.15; font { family: ch.sys.fontBody; pixelSize: 13 } }
                            }
                            PanaceaClaudeText {
                                id: reply
                                visible: !msg.mine
                                x: ch.t.side; width: parent.width - 2 * ch.t.side   // the side rule: text at the content edge
                                sys: ch.sys; r: ch.rInner
                                text: msg.mine ? "" : body.content
                            }
                        }
                    }
                }
                // what it asks before it acts: the kit's approval card (the Claude chat's, with the bot's orb)
                BotApproval {
                    visible: !!ch.pending
                    width: col.width
                    sys: ch.sys
                    bot: ch.bot
                    flat: false
                    command: ch.pending ? ch.pending.command : ""
                    why: ch.pending ? ch.pending.description : ""
                    model: ch.bot && ch.bot.model ? ch.bot.model : ""
                    provider: ch.bot && ch.bot.provider ? ch.bot.provider : ""
                    tool: ch.pending && ch.pending.origin && ch.pending.origin.tool ? ch.pending.origin.tool : ""
                    origin: ch.bot ? ch.bot.name + (ch.pending && ch.pending.origin && ch.pending.origin.tool ? " · " + ch.pending.origin.tool : "") : ""
                    timeout: ch.pending ? ch.pending.timeout : 0
                    allowed: ch.pending && ch.pending.answerable ? ch.pending.answerable : []
                    onAnswered: choice => ch.link.approve(choice, ch.pending)
                }
                // while it works: ONE live line (the Claude chat's): the orb, the action shimmering, steps · time ›
                Loader {
                    readonly property var steps: ch.steps
                    readonly property bool live: true
                    active: ch.busy && !ch.pending
                    visible: active
                    width: col.width
                    sourceComponent: workLineC
                }
            }
        }

        BotChatBox {
            id: box
            sys: ch.sys
            Layout.fillWidth: true
            // 12 px from the island (the page's own inset), like the bottom
            Layout.preferredHeight: implicitHeight
            placeholder: "Message " + (ch.bot ? ch.bot.name : "") + "…"
            busy: ch.busy
            canStop: ch.busy && !ch.pending
            onSend: text => ch.link.send(ch.botId, text)
            onStop: ch.link.interrupt(ch.botId)
            onEscaped: ch.back()
        }
    }

    // the thread fades out at its edges: the kit's PkScrollFade on `scroll` (build 10)

    // a tool's words: what the stage says for it ("Running a command"), else its name, tidied
    function toolWord(n) {
        n = String(n || "");
        var w = ch.link._toolWords ? ch.link._toolWords[n] : undefined;
        return w || n.replace(/[_.]/g, " ").replace(/^./, function (c) { return c.toUpperCase(); });
    }
    function fmt(s) { s = Math.max(0, Math.round(s)); return s < 60 ? s + "s" : Math.floor(s / 60) + "m " + ("0" + (s % 60)).slice(-2) + "s"; }

    // the work, as one quiet line. live: the bot's orb, the current action with the light sweeping
    // through it, "N steps · 41s" and › at the right. done: a check, "Worked · N steps", ›.
    // › opens the steps under it, one quiet line each.
    Component {
        id: workLineC
        Column {
            id: wl
            width: parent ? parent.width : 0
            readonly property var steps: parent && parent.steps ? parent.steps : []   // from its Loader
            readonly property bool live: !!(parent && parent.live)
            property bool open: false
            property real now: Date.now()
            readonly property var cur: { for (var i = steps.length - 1; i >= 0; i--) if (!steps[i].done) return steps[i]; return null; }
            readonly property string action: ch.mood === "waiting" ? "Waiting for you"
                                           : cur ? ch.toolWord(cur.text)
                                           : ch.streaming ? "Replying" : "Thinking"
            readonly property real since: ch.bot && ch.bot.since ? ch.bot.since : 0
            readonly property string meta: [steps.length ? steps.length + (steps.length === 1 ? " step" : " steps") : "",
                                            live && since > 0 ? ch.fmt((now - since) / 1000) : ""].filter(function (x) { return !!x; }).join(" · ")
            Timer { interval: 1000; repeat: true; running: wl.live && wl.visible && wl.since > 0; triggeredOnStart: true; onTriggered: wl.now = Date.now() }
            spacing: 0
            Item {
                id: wlHead
                width: parent.width; height: 30
                Rectangle {   // a faint wash under the pointer when it opens something
                    x: wl.live ? -6 : -8; width: wl.live ? parent.width + 12 : wlSum.x + wlSum.implicitWidth + 30; height: parent.height; radius: height / 2
                    color: wlMa.containsMouse && wl.steps.length ? ch.t.hover : ch.t.veil(0)   // hover wash (BUILD-SPEC "HOVER vs SELECTED")
                    Behavior on color { ColorAnimation { duration: ch.t.dFast } }
                }
                BotOrb { id: wlOrb; instantBot: true; visible: wl.live; size: 22; store: ch.sys.orbs; clock: ch.sys.clock
                         anchors.verticalCenter: parent.verticalCenter
                         botId: ch.botId; shape: ch.bot ? ch.bot.shape : "circle"; color: ch.bot ? ch.bot.color : "#a6a6ab"
                         reaction: ch.mood === "waiting" ? "needs" : ch.mood }
                PanaceaClaudeShimmer {
                    visible: wl.live
                    x: wlOrb.width + 10; anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(implicitWidth + 2, wlMeta.x - x - 10); height: 20
                    sys: ch.sys; text: wl.action; size: ch.t.tLabel
                    running: ch.mood !== "waiting"
                }
                PkIcon { id: wlCheck; visible: !wl.live; sys: ch.sys; name: "check"; size: ch.t.iXs - 1; color: ch.t.muted
                         anchors.verticalCenter: parent.verticalCenter }
                Text {
                    id: wlSum
                    visible: !wl.live
                    x: wlCheck.width + 8; anchors.verticalCenter: parent.verticalCenter
                    textFormat: Text.StyledText
                    text: "Worked<font color=\"" + ch.t.muted + "\"> · " + wl.meta + "</font>"
                    color: ch.t.soft; font { family: ch.t.font; pixelSize: ch.t.tLabel }
                }
                Text {
                    id: wlMeta
                    visible: wl.live
                    anchors.right: wl.steps.length ? wlChev.left : parent.right; anchors.rightMargin: wl.steps.length ? 6 : 0
                    anchors.verticalCenter: parent.verticalCenter
                    text: wl.meta; color: ch.t.muted; font { family: ch.t.font; pixelSize: ch.t.tCaption }
                }
                PkIcon {
                    id: wlChev
                    visible: wl.steps.length > 0
                    x: wl.live ? parent.width - width : wlSum.x + wlSum.implicitWidth + 8
                    anchors.verticalCenter: parent.verticalCenter
                    sys: ch.sys; name: "caret-right"; size: ch.t.iXs - 2
                    color: wlMa.containsMouse ? ch.t.fg : ch.t.muted
                    rotation: wl.open ? 90 : 0
                    Behavior on rotation { NumberAnimation { duration: ch.t.dBase; easing.type: Easing.BezierSpline; easing.bezierCurve: PkMotion.curve } }
                }
                MouseArea { id: wlMa; anchors.fill: parent; hoverEnabled: true; enabled: wl.steps.length > 0
                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: wl.open = !wl.open }
            }
            // the steps, opened: one quiet line each (a check when done, the running one bright)
            Repeater {
                model: wl.open ? wl.steps : []
                delegate: Item {
                    required property var modelData
                    width: wl.width; height: 24
                    Item { x: wl.live ? 3 : 0; width: 16; height: parent.height
                        PkIcon { anchors.centerIn: parent; visible: !!modelData.done; sys: ch.sys; name: "check"; size: 11; color: ch.t.faint }
                        Rectangle { anchors.centerIn: parent; visible: !modelData.done; width: 6; height: 6; radius: 3; color: ch.t.on } }
                    Text { x: 32; anchors.verticalCenter: parent.verticalCenter; width: parent.width - x - 4; elide: Text.ElideRight
                           textFormat: Text.StyledText
                           text: ch.toolWord(modelData.text) + "<font color=\"" + ch.t.faint + "\">  " + String(modelData.text || "") + "</font>"
                           color: modelData.done ? ch.t.soft : ch.t.fg; font { family: ch.t.font; pixelSize: ch.t.tCaption } }
                }
            }
        }
    }

    // nothing said yet: the bot, big and alive, like the Claude chat's empty state
    Column {
        anchors.centerIn: parent
        width: parent.width - 60
        spacing: 8
        visible: ch.thread.length === 0 && !ch.busy
        BotOrb { instantBot: true; id: emptyOrb; anchors.horizontalCenter: parent.horizontalCenter; size: 72; store: ch.sys.orbs; clock: ch.sys.clock
                 opacity: ch.heroHidden && ch.hero === emptyOrb ? 0 : 1
                 botId: ch.botId; shape: ch.bot ? ch.bot.shape : "circle"; color: ch.bot ? ch.bot.color : "#a6a6ab"
                 reaction: ch.bot ? ch.bot.reaction : "idle" }
        Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: "Talk to " + (ch.bot ? ch.bot.name : "")
               color: ch.sys.colFg; font { family: ch.sys.fontDisplay || ch.sys.fontBody; pixelSize: 19; bold: true } }
    }
}
