import QtQuick
import "PkModel.js" as Model

// A bot asks before it acts (the engine's approval.request), as the Claude chat's approval card
// (d6): the bot's orb with the needs face beside the question ("pixel wants to run a command")
// and where it comes from with the countdown ("pixel · sonnet · Bash · 0:42 left"), the command
// sunk into the card, why, then Deny on the left and This session / Always / Allow once (white,
// the main one, ↵) on the right. `flat`: in the island the island itself is the card (no surface,
// the command on a grey veil); in a chat it is a surface card with the command on a scrim.
// boopis's local API accepts only once and deny from outside its window (`allowed`); the others hide.
PkSquircle {
    id: a
    property var sys
    readonly property var t: sys.pk
    property var bot: null
    property string what: "run a command"
    property string command: ""
    property string why: ""
    property string origin: ""                // a plain caption (used when `model` isn't given)
    property string model: ""                 // the bot's model id: shown as lab mark + name ("Opus")
    property string provider: ""
    property string tool: ""
    property int timeout: 0                   // seconds left when it arrived, 0 = none
    property var allowed: []                  // the answers boopis takes from here ([] = all four)
    property bool flat: true                  // in the island: no surface of its own
    property bool keyHint: false              // show ↵ on Allow once (only where Enter answers)
    function can(c) { return !allowed || allowed.length === 0 || allowed.indexOf(c) >= 0; }
    signal answered(string choice)            // once | session | always | deny

    // the countdown: from the timeout it arrived with
    property real deadline: 0
    property int secsLeft: 0
    onTimeoutChanged: { deadline = timeout > 0 ? Date.now() + timeout * 1000 : 0; tickLeft(); }
    Component.onCompleted: { deadline = timeout > 0 ? Date.now() + timeout * 1000 : 0; tickLeft(); }
    function tickLeft() { secsLeft = deadline > 0 ? Math.max(0, Math.ceil((deadline - Date.now()) / 1000)) : 0; }
    Timer { interval: 1000; repeat: true; running: a.deadline > 0 && a.visible && a.secsLeft > 0; onTriggered: a.tickLeft() }
    function mss(s) { return Math.floor(s / 60) + ":" + ("0" + (s % 60)).slice(-2); }

    readonly property real inset: flat ? 0 : t.inset      // pk.inset (12); the command box is concentric with the card
    width: 370
    implicitHeight: col.implicitHeight + 2 * inset + (flat ? 4 : 0)
    radius: t.rSurface
    color: flat ? "transparent" : t.surface

    Column {
        id: col
        x: a.inset; y: a.inset + (a.flat ? 4 : 0); width: parent.width - 2 * a.inset
        spacing: 0
        Item {
            width: parent.width; height: 40
            BotOrb { instantBot: true; x: 0; y: 0; size: 40; store: a.sys.orbs
                     botId: a.bot ? a.bot.id : ""; shape: a.bot ? a.bot.shape : "circle"
                     color: a.bot ? a.bot.color : "#a6a6ab"; reaction: "needs" }
            Column {
                x: 52; width: parent.width - x; anchors.verticalCenter: parent.verticalCenter
                spacing: 1
                Text { width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText
                       text: (a.bot ? a.bot.name : "") + " wants to " + a.what
                       color: a.t.fg; font { family: a.t.font; pixelSize: a.t.tEmph; weight: Font.Bold } }
                // "pixel · [lab] Opus · Bash · 0:42 left"
                Row {
                    width: parent.width; height: 16; spacing: 5; clip: true
                    readonly property string pre: a.model ? (a.bot ? a.bot.name : "") : a.origin
                    readonly property string post: [a.model ? a.tool : "", a.secsLeft > 0 ? a.mss(a.secsLeft) + " left" : ""].filter(function (s) { return s; }).join(" · ")
                    Text { anchors.verticalCenter: parent.verticalCenter; visible: text !== ""; textFormat: Text.PlainText
                           text: parent.pre + (a.model && parent.pre ? " ·" : "")
                           color: a.t.muted; font { family: a.t.font; pixelSize: a.t.tCaption } }
                    PkLabIcon { visible: a.model !== ""; anchors.verticalCenter: parent.verticalCenter; sys: a.sys; size: 11
                                model: a.model; provider: a.provider; color: a.t.muted }
                    Text { anchors.verticalCenter: parent.verticalCenter; visible: a.model !== ""; textFormat: Text.PlainText
                           text: Model.name(a.model); color: a.t.muted; font { family: a.t.font; pixelSize: a.t.tCaption } }
                    Text { anchors.verticalCenter: parent.verticalCenter; visible: parent.post !== ""; textFormat: Text.PlainText
                           text: (a.model || parent.pre ? "· " : "") + parent.post
                           color: a.t.muted; font { family: a.t.font; pixelSize: a.t.tCaption } }
                }
            }
        }
        Item { width: 1; height: 12 }
        PkSquircle {
            visible: a.command !== ""
            width: parent.width; height: cmd.implicitHeight + 18; radius: a.t.concentric(a.t.rSurface, a.inset)
            color: a.flat ? a.t.surface : a.t.scrim
            // the command word in red, the rest white
            readonly property string head: a.command.replace(/^\s+/, "").split(/\s/)[0]
            Text { id: cmd; x: 12; y: 9; width: parent.width - 24; wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                   textFormat: Text.StyledText
                   function esc(s) { return s.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/\n/g, "<br>"); }
                   readonly property string cmdText: a.command.replace(/^\s+/, "")
                   text: "<font color=\"" + a.t.accentText + "\">" + esc(parent.head) + "</font>" + esc(cmdText.slice(parent.head.length))
                   color: a.t.fg; font { family: a.t.font; pixelSize: a.t.tLabel } }
        }
        Item { width: 1; height: a.command !== "" ? 8 : 0 }
        Text { width: parent.width; visible: a.why !== ""; text: a.why; color: a.t.soft; wrapMode: Text.Wrap
               textFormat: Text.PlainText; lineHeight: 1.12
               font { family: a.t.font; pixelSize: a.t.tLabel } }
        Item { width: 1; height: a.why !== "" ? 12 : 4 }
        Item {
            width: parent.width; height: 28
            PkButton { sys: a.sys; small: true; kind: "ghost"; text: "Deny"; onClicked: a.answered("deny") }
            Row {
                anchors.right: parent.right
                spacing: 6
                PkButton { sys: a.sys; small: true; visible: a.can("session"); text: "This session"; onClicked: a.answered("session") }
                PkButton { sys: a.sys; small: true; visible: a.can("always"); text: "Always"; onClicked: a.answered("always") }
                Rectangle {     // Allow once: the white one, with its key
                    height: 28; width: onceRow.implicitWidth + 24; radius: 14
                    color: onceMa.containsMouse ? Qt.darker(a.t.on, 1.05) : a.t.on
                    Behavior on color { ColorAnimation { duration: a.t.dFast } }
                    Row { id: onceRow; anchors.centerIn: parent; spacing: 7
                        Text { anchors.verticalCenter: parent.verticalCenter; text: "Allow once"; color: a.t.onInk
                               font { family: a.t.font; pixelSize: a.t.tCaption; weight: Font.DemiBold } }
                        Text { anchors.verticalCenter: parent.verticalCenter; visible: a.keyHint; text: "\u21b5"; color: a.t.onSub
                               font { family: a.t.font; pixelSize: 10; weight: Font.DemiBold } } }
                    MouseArea { id: onceMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: a.answered("once") }
                }
            }
        }
    }
}
