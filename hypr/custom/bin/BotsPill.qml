import QtQuick

// The collapsed island while bots are around: the bot that matters most (needs you > working >
// the one you last talked to), its name and a quiet state word, a red dot at the right when it
// needs you; the other bots that are busy as small orbs, a red dot on any that needs you. Orbs here hold still (`live: false`) and only
// move when something changes, so a quiet desktop costs no frames.
Item {
    id: p
    property var sys
    readonly property var t: sys.pk
    readonly property var link: sys.bots
    property string focusId: ""                    // override: the bot to show (else picked)
    readonly property var lead: {
        var bs = link ? link.bots || [] : [], best = null, score = -1;
        for (var i = 0; i < bs.length; i++) {
            var b = bs[i], s = b.attention ? 3 : ["working", "thinking", "compute", "speaking"].indexOf(b.reaction) >= 0 ? 2
                    : b.id === link.current ? 1 : 0;
            if (b.id === focusId) s = 9;
            if (s > score) { score = s; best = b; }
        }
        return best;
    }
    readonly property var others: (link ? link.bots || [] : []).filter(function (b) {
        return b !== p.lead && (b.attention || ["working", "thinking", "compute", "speaking"].indexOf(b.reaction) >= 0);
    })
    implicitWidth: row.implicitWidth + 2 * t.pillPad(38, 24) + (needsDot.visible ? 22 : 0)
    implicitHeight: 38

    // d6: orb, name, a quiet state word; a bot that needs you is told by one red dot at the right
    Row {
        id: row
        x: p.width > p.implicitWidth + 4 ? 15 : p.t.pillPad(38, 24); anchors.verticalCenter: parent.verticalCenter; spacing: 10   // wider (a card hangs below): in line with it
        BotOrb { store: p.sys.orbs; size: 24; live: !!(p.lead && p.lead.reaction !== "idle" && p.lead.reaction !== "sleeping")
                 anchors.verticalCenter: parent.verticalCenter
                 botId: p.lead ? p.lead.id : ""; shape: p.lead ? p.lead.shape : "circle"
                 color: p.lead ? p.lead.color : "#a6a6ab"; reaction: p.lead ? p.lead.reaction : "idle" }
        Text { anchors.verticalCenter: parent.verticalCenter; text: p.lead ? p.lead.name : ""
               color: p.t.fg; font { family: p.t.font; pixelSize: p.t.tLabel; weight: Font.DemiBold } }
        Text { anchors.verticalCenter: parent.verticalCenter; visible: text !== ""
               text: p.lead ? (p.lead.attention ? "needs you" : p.lead.word) : ""
               color: p.t.muted
               font { family: p.t.font; pixelSize: p.t.tCaption } }
        Item { width: p.others.length ? 2 : 0; height: 1 }
        Row {
            anchors.verticalCenter: parent.verticalCenter; spacing: -4
            Repeater { model: p.others
                Item { width: 18; height: 18
                    Rectangle { anchors.centerIn: parent; width: 18; height: 18; radius: 9; color: p.t.bg }
                    BotOrb { anchors.centerIn: parent; store: p.sys.orbs; size: 15; live: false
                             botId: modelData.id; shape: modelData.shape; color: modelData.color; reaction: modelData.reaction }
                    Rectangle { visible: modelData.attention; width: 6; height: 6; radius: 3; color: p.t.accent
                                anchors.right: parent.right; anchors.top: parent.top }
                }
            }
        }
    }
    Rectangle { id: needsDot; visible: !!(p.lead && p.lead.attention); width: 6; height: 6; radius: 3; color: p.t.accent
                anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter }
}
