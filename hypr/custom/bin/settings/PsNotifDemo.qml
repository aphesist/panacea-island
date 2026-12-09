import QtQuick

// panacea-island settings: notifications coming out of the island, drawn on your wallpaper (a PsScreen goes
// around this). Stacked: they arrive one after another and pile up behind the front one; then the pointer
// hovers the pile and it opens into a list, every notification on its own, then it closes and tucks away.
// One at a time: each grows out of the island, rests, tucks away, and the next one follows.
// One clock drives everything.
Item {
    id: d
    property var sys
    property bool stack: true
    property bool detail: false                      // true: real text and bigger; false: the little tile
    property bool running: true
    property bool preview: true                      // show the message text line (detail only)
    property var samples: []
    readonly property var t: sys.pk
    readonly property bool fl: sys.cfg.islandStyle === "floating"

    property real tm: 0
    FrameAnimation { running: d.running && d.visible && !d.sys.noMotion; onTriggered: d.tm += Math.min(frameTime, 0.05) }
    function out(x) { x = Math.max(0, Math.min(1, x)); return 1 - Math.pow(1 - x, 4); }
    function back(x) { x = Math.max(0, Math.min(1, x)) - 1; return 1 + 2.2 * x * x * x + 1.2 * x * x; }

    readonly property real period: stack ? 10 : 9
    readonly property real cyc: Math.floor(tm / period)
    readonly property real ph: d.sys.noMotion ? (stack ? 5 : 1.2) : tm - cyc * period

    // geometry
    readonly property real ch: detail ? (preview ? 62 : 46) : 30      // one notification
    readonly property real rowh: ch + (detail ? 2 : 0)
    readonly property real cw: detail ? 320 : 150
    readonly property real w0: detail ? 130 : (fl ? 62 : 54)
    readonly property real h0: detail ? 26 : (fl ? 20 : 12)

    // stacked: arrivals at 0.4 / 1.5 / 2.6, opens 4.1, closes 7.0, tucks 8.2
    readonly property var arrive: [0.4, 1.5, 2.6]
    readonly property real cnt: stack ? (ph >= 2.75 ? 3 : ph >= 1.65 ? 2 : 1) : 1
    readonly property real e: stack ? back((ph - 4.1) / 0.75) * (1 - out((ph - 7.0) / 0.6)) : 0
    // one at a time: three in a row
    readonly property int sIdx: stack ? 0 : Math.floor(ph / 3) % 3
    readonly property real lph: stack ? 0 : ph - Math.floor(ph / 3) * 3
    readonly property real g: stack
        ? back((ph - 0.4) / 0.65) * (1 - out((ph - 8.2) / 0.5))
        : back(lph / 0.65) * (1 - out((lph - 2.25) / 0.5))
    // a little push every time another one lands on the pile
    function pulse(a) { var x = ph - a; return (x < 0 || x > 0.5) ? 0 : Math.sin(x / 0.5 * Math.PI) * (detail ? 5 : 3); }
    readonly property real bump: stack && cnt > 1 ? pulse(arrive[1]) + pulse(arrive[2]) : 0

    readonly property real padT: detail ? 6 * e : 3 * e
    readonly property real padB: detail ? 8 * e : 4 * e
    readonly property real capH: (h0 + (ch - h0) * g) + (stack ? e * (rowh * 2 + padT + padB) : 0) + bump * g
    readonly property real capW: w0 + (cw - w0) * g

    function landed() {   // 0 -> 1 after each arrival: the old line fades, the new one drops in
        var a = ph >= arrive[2] ? arrive[2] : ph >= arrive[1] ? arrive[1] : -1;
        if (a < 0) return 1;
        var x = ph - a;
        return x < 0.14 ? 1 - x / 0.14 : out((x - 0.14) / 0.4);
    }
    function sample(k) {               // row k from the top, newest first
        if (samples.length === 0) return ["", "", "", ""];
        return stack ? samples[(cnt - 1 - k + 3) % 3 % samples.length] : samples[sIdx % samples.length];
    }

    Repeater {   // the pile: older ones peeking out under the front one, each a little smaller and dimmer
        model: 2
        PsIsle {
            id: lay
            required property int index
            sys: d.sys; animate: false
            readonly property real arr: d.stack ? d.out((d.ph - d.arrive[index + 1] - 0.1) / 0.5) : 0
            readonly property real depth: (index + 1) * (d.detail ? 9 : 6)
            readonly property real vis: arr * d.g * Math.pow(Math.max(0, 1 - d.e), 3)
            w: (d.capW) * (1 - 0.055 * (index + 1))
            h: d.capH
            round: card.round
            flare: 0
            drop: d.fl ? -(depth * vis) : -(depth * vis)
            body: Qt.rgba(0.075 - index * 0.02, 0.075 - index * 0.02, 0.08 - index * 0.02, 1)
            opacity: vis > 0.01 ? 1 : 0
            z: -1 - index
        }
    }
    PsIsle {
        id: card
        sys: d.sys; animate: false
        w: d.capW; h: d.capH
        round: d.fl ? Math.min(d.t.rControl + 6, d.capH / 2) : Math.min(d.detail ? d.t.rIsland * 0.75 : 12, d.capH * 0.5)
        PkSquircle {   // hover pill: concentric with the island (8 in from the sides, same inset below)
            visible: d.stack && d.detail
            readonly property real inset: 8
            x: (card.width - d.cw) / 2 + inset; y: d.padT + d.hp * d.rowh + 2
            width: d.cw - inset * 2; height: d.rowh - 4; radius: Math.max(6, card.round - inset)
            color: d.t.veil(0.09); opacity: d.e * d.inP
            scale: 0.96 + 0.04 * d.inP
        }
        Repeater {
            model: 3
            Item {
                id: row
                required property int index
                readonly property var s: d.sample(index)
                x: (card.width - d.cw) / 2; y: d.padT + index * d.rowh
                width: d.cw; height: d.rowh
                readonly property real show: index === 0 ? Math.max(0, (d.g - 0.55) / 0.45)
                                                          : (index < d.cnt ? Math.max(0, Math.min(1, d.e * 1.25 - index * 0.2)) * Math.max(0, (d.g - 0.55) / 0.45) : 0)
                readonly property real swap: index === 0 && d.stack ? d.landed() : 1
                opacity: show * swap
                visible: show > 0.01
                transform: Translate { y: row.index === 0 && d.stack ? (1 - row.swap) * -9 : 0 }
                PkSquircle {
                    x: d.detail ? 14 : 10; y: (d.rowh - height) / 2; width: d.detail ? 32 : 16; height: width
                    radius: d.detail ? 10 : 6; color: d.t.veil(0.12)
                    PkIcon { visible: d.detail; sys: d.sys; anchors.centerIn: parent; name: row.s[3]; size: 16; filled: true; color: "white" }
                }
                Column {   // text (detail)
                    visible: d.detail
                    x: 58; anchors.verticalCenter: parent.verticalCenter; spacing: 2
                    Text { text: row.s[0]; color: d.t.muted; font { family: d.t.font; pixelSize: 10; weight: Font.DemiBold } }
                    Text { text: row.s[1]; color: "white"; font { family: d.t.font; pixelSize: 13; weight: Font.DemiBold } }
                    Text { visible: d.preview; text: row.s[2]; color: d.t.soft; font { family: d.t.font; pixelSize: 11 } }
                }
                Item {   // bars (tile)
                    visible: !d.detail; x: 34; anchors.verticalCenter: parent.verticalCenter; width: 100; height: 14
                    Rectangle { y: 1; width: 46; height: 4; radius: 2; color: Qt.rgba(1, 1, 1, 0.85) }
                    Rectangle { y: 9; width: 72; height: 3.5; radius: 1.75; color: Qt.rgba(1, 1, 1, 0.4) }
                }
                // a dismiss mark that shows on the row being hovered
                Text {
                    visible: d.detail; anchors.verticalCenter: parent.verticalCenter; x: d.cw - 28
                    text: "✕"; color: d.t.muted; font.pixelSize: 11
                    opacity: d.stack ? d.e * Math.max(0, 1 - Math.abs(d.hp - row.index) * 1.5) : 0
                }
            }
        }
    }

    // the pointer: comes in while it is piled, then glides down the rows; a pill follows it
    readonly property real hp: stack ? 0 + 1.0 * out((ph - 5.2) / 0.5) + 1.0 * out((ph - 6.0) / 0.5) : 0
    readonly property real inP: stack ? out((ph - 3.4) / 0.7) * (1 - out((ph - 7.0) / 0.4)) : 0
    Rectangle {
        visible: d.stack && d.detail; z: 2
        opacity: d.inP
        x: card.x + card.width * 0.62 + (1 - d.inP) * 50; y: card.y + d.hp * d.rowh + d.rowh * 0.62
        width: 12; height: 12; radius: 6; color: Qt.rgba(1, 1, 1, 0.9); border.width: 2; border.color: Qt.rgba(0, 0, 0, 0.45)
    }
}
