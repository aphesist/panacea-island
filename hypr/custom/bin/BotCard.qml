import QtQuick

// A bot's notification card, dropping out of the island (d6): no surface of its own, the island
// is the card. The bot's live orb, a caption ("kai · now"), a title, up to `lines` of its message,
// then Reply / Open. Reply turns the card's bottom into a field in place. A ping (an @mention of
// you in a room) is told only by its caption: a red dot and "to you" ("sage in ops-night"), and
// Open becomes "Open room". No red outline.
Item {
    id: c
    property var sys
    readonly property var t: sys.pk
    property var bot: null                     // {id, name, shape, color, reaction, attention}
    property string time: "now"
    property string title: ""
    property string body: ""
    property int lines: 3
    property bool replying: false
    property bool ping: false                  // an @mention of you in a room: red dot + "to you"
    property string room: ""                   // the ping's room id (its name goes in the caption)
    readonly property string roomName: {
        if (!room || !sys.bots) return "";
        var rs = sys.bots.rooms || [];
        for (var i = 0; i < rs.length; i++) if (rs[i].id === room) return rs[i].name || room;
        return room;
    }
    signal opened()
    signal closed()
    signal replied(string text)

    width: 370
    implicitHeight: col.implicitHeight + 4

    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: c.opened() }

    BotOrb { instantBot: true; id: orb; x: 0; y: 4; size: 40; store: c.sys.orbs
             botId: c.bot ? c.bot.id : ""; shape: c.bot ? c.bot.shape : "circle"
             color: c.bot ? c.bot.color : "#a6a6ab"; reaction: c.bot ? c.bot.reaction : "idle"
             hover: ma.containsMouse      // orb 3: the pointer on the card turns the bot to look at it
             pointer: ma.containsMouse ? orb.mapFromItem(ma, ma.mouseX, ma.mouseY) : null }

    PkIconButton { sys: c.sys; anchors.right: parent.right; anchors.rightMargin: -6; y: -2; icon: "x"; size: 13
                   opacity: ma.containsMouse ? 1 : 0; z: 2
                   Behavior on opacity { NumberAnimation { duration: c.t.dFast } }
                   onClicked: c.closed() }

    Column {
        id: col
        x: 52; y: 4; width: parent.width - x - 18
        spacing: 0
        Row {
            spacing: 6
            height: 16
            Rectangle { visible: c.ping || !!(c.bot && c.bot.attention); anchors.verticalCenter: parent.verticalCenter
                        width: 6; height: 6; radius: 3; color: c.t.accent }
            Text { anchors.verticalCenter: parent.verticalCenter; visible: c.ping; text: "to you"
                   color: c.t.accentText; font { family: c.t.font; pixelSize: c.t.tCaption } }
            Text { anchors.verticalCenter: parent.verticalCenter
                   text: (c.ping ? "· " : "") + (c.bot ? c.bot.name : "") + (c.ping && c.roomName ? " in " + c.roomName : "") + " · " + c.time
                   color: c.t.muted; font { family: c.t.font; pixelSize: c.t.tCaption } }
        }
        Item { width: 1; height: 3 }
        Text { width: parent.width; text: c.title; visible: text !== ""; elide: Text.ElideRight; textFormat: Text.PlainText
               color: c.t.fg; font { family: c.t.font; pixelSize: c.t.tEmph; weight: Font.Bold } }
        Item { width: 1; height: 2 }
        Text { width: parent.width; visible: c.body !== ""; text: c.body; color: c.t.soft; wrapMode: Text.Wrap
               textFormat: Text.PlainText; maximumLineCount: c.lines; elide: Text.ElideRight; lineHeight: 1.12
               font { family: c.t.font; pixelSize: c.t.tLabel } }
        Item { width: 1; height: 10 }
        Item {
            width: parent.width; height: 28
            Row { spacing: 6; visible: !c.replying
                PkButton { sys: c.sys; small: true; text: "Reply"; icon: "arrow-bend-up-left"; onClicked: { c.replying = true; field.focusIn(); } }
                PkButton { sys: c.sys; small: true; kind: "ghost"; text: c.ping ? "Open room" : "Open"; onClicked: c.opened() } }
            PkField { id: field; sys: c.sys; anchors.fill: parent; visible: c.replying; placeholder: "Reply to " + (c.bot ? c.bot.name : "") + "…"
                      onAccepted: { c.replied(text); text = ""; c.replying = false; } }
        }
    }
}
