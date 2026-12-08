import QtQuick
import QtQuick.Layouts

// written by portal-patch.py (panacea-island) - a boopis team room (Group Chat: two to six bots
// who all read the thread), laid out like the island's other chats (BotChat, the Claude chat):
// (d6) a header (‹, the room over "round 3 · 3 bots", its members' orbs), the thread (yours in a
// bubble; each bot under its orb and name, "→ nina" when it talks to another bot, @names in white;
// rounds as a quiet caption), a question to you told only by a red "to you" by the name, with its
// answers inline (Yes / No / Continue round), who's working as one quiet shimmering line,
// "Continue" when the room waits for you, and the same message box with an
// @name picker (Up/Down, Tab or Enter to complete, Esc to dismiss). Writing without an @name asks
// everyone. Data: sys.bots.room ({id, name, members, working, log, round?, waiting?}).
Item {
    id: rm
    property var sys
    readonly property var t: sys.pk
    readonly property var link: sys.bots
    readonly property var room: link.room
    signal back()
    readonly property real boxR: sys.pk.rSurface       // one inset (12) inside the island: 26 - 12 = 14, G2
    readonly property real rInner: sys.pk.rControl     // 6 px inside the box: rNested(14) = 8
    readonly property var members: room ? room.members || [] : []
    readonly property var working: room ? room.working || [] : []
    readonly property var log: room ? room.log || [] : []

    width: 400
    implicitHeight: 520
    // pings: messages that @mention you say "to you" in red by the name; the ones you hadn't seen pulse a few times
    readonly property var pingRe: /(^|[^\w@])@(user|you|owner|human)\b/i
    property int seenBefore: -1
    function forYou(m) { return !!m && m.who !== "you" && pingRe.test(String(m.text || "")); }
    Component.onCompleted: {
        sys.botsChatOpen = true; sys.holdOpen = true; box.input.forceActiveFocus();
        if (room) { var p = link.pingOf(room.id); seenBefore = p ? p.seen : -1; link.roomOnScreen = room.id; link.seen(room.id); }
    }
    Component.onDestruction: { sys.botsChatOpen = false; if (link.roomOnScreen === (room ? room.id : "")) link.roomOnScreen = ""; if (sys.page === "bots") sys.holdOpen = false; }
    onVisibleChanged: if (visible) { sys.holdOpen = true; box.input.forceActiveFocus(); if (room) { link.roomOnScreen = room.id; link.seen(room.id); } }

    function nameOf(id) { var b = link.bot(id); return b ? b.name : id; }
    function nameList(ids) {
        var n = ids.map(nameOf);
        return n.length < 2 ? n.join("") : n.slice(0, -1).join(", ") + " and " + n[n.length - 1];
    }
    // the other members a message speaks to
    function mentions(text, who) {
        var out = [], re = /@([\w-]+)/g, m;
        while ((m = re.exec(text)) !== null) {
            var id = m[1].toLowerCase();
            if (members.indexOf(id) >= 0 && id !== who && out.indexOf(id) < 0) out.push(id);
        }
        return out;
    }
    function marked(text) { text = text.replace(/(^|[^\w@`*])@(user|you|owner|human)\b/gi, function (all, pre) { return pre + "**@you**"; });   // @you in white, like the other @names
                            return text.replace(/(^|[^\w`*])@([\w-]+)/g, function (all, pre, n) { return members.indexOf(n.toLowerCase()) >= 0 ? pre + "**@" + n + "**" : all; }); }

    // ---- the @name picker
    property int pickIndex: 0
    property string pickDismissed: ""
    readonly property string pickQuery: {
        var tx = box.text, pos = box.input.cursorPosition, pre = tx.slice(0, pos);
        var m = /(^|\s)@([\w-]*)$/.exec(pre);
        return m && box.text !== pickDismissed ? m[2].toLowerCase() : "\u0000";
    }
    readonly property var picks: pickQuery === "\u0000" ? [] : members.filter(function (id) {
        return id.indexOf(pickQuery) === 0 || rm.nameOf(id).toLowerCase().indexOf(pickQuery) === 0; })
    readonly property bool pickerShown: picks.length > 0
    onPicksChanged: pickIndex = Math.min(pickIndex, Math.max(0, picks.length - 1))
    function complete() {
        var id = picks[pickIndex]; if (!id) return;
        var tx = box.text, pos = box.input.cursorPosition, pre = tx.slice(0, pos);
        var at = pre.lastIndexOf("@");
        box.text = tx.slice(0, at) + "@" + id + " " + tx.slice(pos);
        box.input.cursorPosition = at + id.length + 2;
    }
    function keyHook(e) {
        if (!pickerShown) return false;
        if (e.key === Qt.Key_Down || e.key === Qt.Key_Up) { pickIndex = (pickIndex + (e.key === Qt.Key_Down ? 1 : -1) + picks.length) % picks.length; return true; }
        if (e.key === Qt.Key_Tab || e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { complete(); return true; }
        if (e.key === Qt.Key_Escape) { pickDismissed = box.text; return true; }
        return false;
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 10

        // ‹  room / round · bots (or who's working)          member orbs
        RowLayout {
            z: 2   // floats over the thread
            Layout.fillWidth: true
            Layout.preferredHeight: 36
            spacing: 8
            PkIconButton { sys: rm.sys; icon: "caret-left"; size: 16; Layout.alignment: Qt.AlignVCenter; Layout.leftMargin: -7
                           onClicked: rm.back() }
            Column {
                Layout.fillWidth: true; Layout.alignment: Qt.AlignVCenter
                spacing: 0
                Text { width: parent.width; text: rm.room ? rm.room.name : ""; elide: Text.ElideRight; textFormat: Text.PlainText
                       color: rm.t.fg; font { family: rm.t.font; pixelSize: rm.t.tLabel; weight: Font.Bold } }
                Text { width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText
                       text: rm.working.length ? rm.nameList(rm.working) + (rm.working.length > 1 ? " are" : " is") + " working"
                                               : (rm.room && rm.room.round ? "round " + rm.room.round + " · " : "") + rm.members.length + " bots"
                       color: rm.t.muted; font { family: rm.t.font; pixelSize: 10 } }
            }
            Row {
                Layout.alignment: Qt.AlignVCenter; spacing: -6
                Repeater { model: rm.members
                    Item { required property var modelData
                           readonly property var b: rm.link.bot(modelData)
                           width: 24; height: 24
                        PkSquircle { anchors.fill: parent; radius: 12; color: rm.t.bg }
                        BotOrb { instantBot: true; anchors.centerIn: parent; size: 22; store: rm.sys.orbs; clock: rm.sys.clock
                                 botId: parent.modelData; shape: parent.b ? parent.b.shape : "circle"; color: parent.b ? parent.b.color : "#a6a6ab"
                                 reaction: rm.working.indexOf(parent.modelData) >= 0 ? "working" : parent.b ? parent.b.reaction : "idle" }
                        Rectangle { visible: !!(parent.b && parent.b.attention); width: 6; height: 6; radius: 3; color: rm.t.accent
                                    anchors.right: parent.right; anchors.top: parent.top } } }
            }
        }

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
                    model: rm.log
                    delegate: Column {
                        id: msg
                        required property var modelData
                        required property int index
                        readonly property bool mine: modelData.who === "you"
                        readonly property var prev: index > 0 ? rm.log[index - 1] : null
                        readonly property bool newRound: !!modelData.round && (!prev || prev.round !== modelData.round)
                        readonly property var to: mine ? [] : rm.mentions(String(modelData.text || ""), modelData.who)
                        readonly property var b: mine ? null : rm.link.bot(modelData.who)
                        width: col.width; spacing: 10
                        // a new round: a quiet caption, no line
                        Item {
                            visible: msg.newRound
                            width: parent.width; height: visible ? 16 : 0
                            Text { anchors.centerIn: parent; text: "Round " + msg.modelData.round
                                   color: rm.t.faint; font { family: rm.t.font; pixelSize: rm.t.tCaption } }
                        }
                        // yours
                        Item {
                            visible: msg.mine
                            width: parent.width; height: visible ? bubble.height : 0
                            PkSquircle {
                                id: bubble
                                anchors.right: parent.right
                                width: message.width + 28; height: message.implicitHeight + 18
                                radius: rm.t.rSurface; color: rm.t.bubble
                                Text { id: message; x: 14; y: 9
                                       width: Math.min(implicitWidth, msg.width * 0.78 - 28)
                                       text: msg.mine ? String(msg.modelData.text || "") : ""; color: rm.sys.colFg; wrapMode: Text.Wrap
                                       textFormat: Text.PlainText; lineHeight: 1.15; font { family: rm.sys.fontBody; pixelSize: 13 } }
                            }
                        }
                        readonly property bool ping: rm.forYou(modelData)
                        readonly property bool fresh: ping && rm.seenBefore >= 0 && (modelData.seq || 0) > rm.seenBefore
                        // answers inline under the newest question to you (Continue round only while the room waits)
                        readonly property bool asks: ping && index === rm.log.length - 1
                        readonly property bool yesNo: asks && /\?\s*$/.test(String(modelData.text || ""))
                        // a bot's: its orb, name (→ who it talks to, · to you), the formatted text
                        Item {
                            visible: !msg.mine
                            width: parent.width; height: visible ? Math.max(26, botCol.height) : 0
                            BotOrb { instantBot: true; y: 0; size: 26; store: rm.sys.orbs; clock: rm.sys.clock
                                     botId: msg.modelData.who; shape: msg.b ? msg.b.shape : "circle"; color: msg.b ? msg.b.color : "#a6a6ab"
                                     reaction: msg.asks ? "needs" : "idle" }
                            Column {
                                id: botCol
                                x: 36; width: parent.width - 36; spacing: 3
                                Row {
                                    spacing: 6
                                    Text { text: msg.b ? msg.b.name : String(msg.modelData.who); color: rm.t.fg
                                           font { family: rm.t.font; pixelSize: rm.t.tCaption; weight: Font.Bold } }
                                    Text { visible: msg.to.length > 0; text: "→ " + rm.nameList(msg.to); color: rm.t.muted
                                           font { family: rm.t.font; pixelSize: rm.t.tCaption } }
                                    Text { visible: msg.ping; text: "·"; color: rm.t.muted
                                           font { family: rm.t.font; pixelSize: rm.t.tCaption } }
                                    Text { id: toYou; visible: msg.ping; text: "to you"; color: rm.t.accentText
                                           font { family: rm.t.font; pixelSize: rm.t.tCaption }
                                           // one you hadn't seen: it pulses a few times, then stays
                                           SequentialAnimation on opacity {
                                               running: msg.fresh && !rm.t.still; loops: 4
                                               NumberAnimation { to: 0.35; duration: 520; easing.type: Easing.InOutSine }
                                               NumberAnimation { to: 1; duration: 720; easing.type: Easing.InOutSine }
                                           } }
                                }
                                PanaceaClaudeText { width: parent.width; sys: rm.sys; r: rm.rInner
                                                    text: msg.mine ? "" : rm.marked(String(msg.modelData.text || "")) }
                                Item { width: 1; height: msg.asks ? 5 : 0; visible: msg.asks }
                                Row {
                                    visible: msg.asks
                                    spacing: 6
                                    PkButton { sys: rm.sys; small: true; kind: "primary"; visible: msg.yesNo; text: "Yes"
                                               onClicked: if (rm.room) rm.link.roomSend(rm.room.id, "@" + msg.modelData.who + " yes") }
                                    PkButton { sys: rm.sys; small: true; visible: msg.yesNo; text: "No"
                                               onClicked: if (rm.room) rm.link.roomSend(rm.room.id, "@" + msg.modelData.who + " no") }
                                    PkButton { sys: rm.sys; small: true; kind: "ghost"; visible: !!(rm.room && rm.room.waiting); text: "Continue round"
                                               onClicked: rm.link.roomSend(rm.room.id, "continue") }
                                }
                            }
                        }
                    }
                }
                // who's working now: one quiet line, shimmering
                Item {
                    visible: rm.working.length > 0
                    width: col.width; height: 24
                    Row { id: workOrbs; spacing: -4; anchors.verticalCenter: parent.verticalCenter
                        Repeater { model: rm.working
                            BotOrb { instantBot: true; required property var modelData; readonly property var b: rm.link.bot(modelData)
                                     size: 16; store: rm.sys.orbs; clock: rm.sys.clock
                                     botId: modelData; shape: b ? b.shape : "circle"; color: b ? b.color : "#a6a6ab"; reaction: "thinking" } } }
                    PanaceaClaudeShimmer {
                        x: workOrbs.width + 8; anchors.verticalCenter: parent.verticalCenter
                        width: Math.min(implicitWidth + 2, parent.width - x); height: 18
                        sys: rm.sys; size: rm.t.tCaption
                        text: rm.nameList(rm.working) + (rm.working.length > 1 ? " are" : " is") + " thinking"
                    }
                }
            }
        }

        // the room waits for you after a round: carry on, or say something (a quiet line; not when
        // the question it waits on carries its own answers)
        readonly property bool inlineAnswers: rm.log.length > 0 && rm.forYou(rm.log[rm.log.length - 1])
        RowLayout {
            Layout.fillWidth: true
            visible: !!(rm.room && rm.room.waiting) && rm.working.length === 0 && !parent.inlineAnswers
            Layout.preferredHeight: 30
            spacing: 6
            Text { Layout.fillWidth: true; elide: Text.ElideRight
                   text: rm.room && rm.room.round ? "Round " + rm.room.round + " done · your turn" : "Your turn"
                   color: rm.t.muted; font { pixelSize: rm.t.tLabel; family: rm.t.font } }
            PkButton { sys: rm.sys; small: true; kind: "primary"; text: "Continue round"
                       onClicked: rm.link.roomSend(rm.room.id, "continue") }
        }

        // @name picker, as the Claude chat's / command picker
        PkSquircle {
            id: picker
            Layout.fillWidth: true
            visible: rm.pickerShown
            readonly property real inset: 6                    // rows concentric at this inset
            Layout.preferredHeight: Math.min(rm.picks.length, 4) * 28 + 2 * inset
            radius: rm.boxR
            color: rm.t.raised
            ListView {
                id: pickList
                layer.enabled: pickList.contentHeight > pickList.height + 1   // the kit's scroll fade (build 10)
                layer.effect: PkScrollFade { flick: pickList }
                anchors.fill: parent; anchors.margins: picker.inset; clip: true
                model: rm.picks
                currentIndex: rm.pickIndex
                highlightMoveDuration: 90; highlightMoveVelocity: -1
                highlightResizeDuration: 0; highlightResizeVelocity: -1
                boundsBehavior: Flickable.DragAndOvershootBounds
                PkRubber {}
                highlight: Item {}   // no veil (BUILD-SPEC): the current name is white and bold, the rest soft
                delegate: Item {
                    required property var modelData
                    required property int index
                    readonly property var b: rm.link.bot(modelData)
                    width: pickList.width; height: 28
                    BotOrb { instantBot: true; x: 8; anchors.verticalCenter: parent.verticalCenter; size: 18; store: rm.sys.orbs
                             botId: parent.modelData; shape: parent.b ? parent.b.shape : "circle"; color: parent.b ? parent.b.color : "#a6a6ab"; reaction: "idle" }
                    Text { id: pickName; x: 34; anchors.verticalCenter: parent.verticalCenter
                           text: "@" + parent.modelData; color: parent.index === rm.pickIndex ? rm.sys.colFg : rm.t.soft
                            font { family: rm.sys.fontFam; pixelSize: 11; bold: parent.index === rm.pickIndex } }
                    Text { anchors.left: pickName.right; anchors.leftMargin: 10; anchors.right: parent.right; anchors.rightMargin: 10
                           anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideRight
                           text: parent.b ? parent.b.role : ""; color: rm.sys.colMuted; font { pixelSize: 11; family: rm.sys.fontBody } }
                    MouseArea { anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onEntered: rm.pickIndex = index
                                onClicked: { rm.pickIndex = index; rm.complete(); box.input.forceActiveFocus(); } }
                }
            }
        }

        BotChatBox {
            id: box
            sys: rm.sys
            Layout.fillWidth: true
            Layout.preferredHeight: implicitHeight
            placeholder: "Message the room · @ to address one"
            busy: rm.working.length > 0
            canStop: false
            keyHook: function (e) { return rm.keyHook(e); }
            onSend: text => { if (rm.room) rm.link.roomSend(rm.room.id, text); }
            onEscaped: rm.back()
        }
    }

    // the thread fades out at its edges: the kit's PkScrollFade on `scroll` (build 10)

    // a room with nothing said yet
    Column {
        anchors.centerIn: parent
        width: parent.width - 60
        spacing: 12
        visible: rm.log.length === 0 && rm.working.length === 0
        Row {
            anchors.horizontalCenter: parent.horizontalCenter; spacing: -8
            Repeater { model: rm.members
                Item { required property var modelData; readonly property var b: rm.link.bot(modelData); width: 44; height: 44
                    PkSquircle { anchors.fill: parent; radius: 22; color: rm.t.bg }
                    BotOrb { instantBot: true; anchors.centerIn: parent; size: 40; store: rm.sys.orbs; clock: rm.sys.clock; alive: 0
                             botId: parent.modelData; shape: parent.b ? parent.b.shape : "circle"; color: parent.b ? parent.b.color : "#a6a6ab"; reaction: "idle" } } }
        }
        Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: rm.room ? rm.room.name : ""
               color: rm.sys.colFg; font { family: rm.sys.fontDisplay || rm.sys.fontBody; pixelSize: 19; bold: true } }
    }
}
