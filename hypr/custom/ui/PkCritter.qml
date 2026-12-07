import QtQuick

// Panacea kit - the pixel Claude: the island chat's own Claude, and nowhere else (Claude Code and
// other sessions use the real Claude logo, PkAppTile kind "claude"). No disc behind it. Integer
// cells only (crisp): px 2 in a pill (22 x 14), 3 in a card's 36 px slot (33 x 21). `wave`: the arms
// wave in turn (260 ms frames) with a 1 px hop; `armUp`: one arm held up (it asks); it blinks every few seconds. Brand colour (Claude
// #d97757) is a functional colour, like a logo.
Item {
    id: cr
    property int px: 2
    property bool wave: true
    property bool armUp: false     // asks / waiting for you: the left arm held up, no hop (claude.png)
    property bool blink: false
    property int frame: 1          // 0 left arm up, 1 rest, 2 right arm up, 3 rest
    readonly property var frames: [
        ["..XXXXXXX..", "XXXXXXXXX..", "XXXEXXXEX..", "..XXXXXXXXX", "..XXXXXXXXX", "..XXXXXXX..", "..X.X.X.X.."],
        ["..XXXXXXX..", "..XXXXXXX..", "..XEXXXEX..", "XXXXXXXXXXX", "XXXXXXXXXXX", "..XXXXXXX..", ".X.X.X.X..."],
        ["..XXXXXXX..", "..XXXXXXXXX", "..XEXXXEXXX", "XXXXXXXXX..", "XXXXXXXXX..", "..XXXXXXX..", "..X.X.X.X.."],
        ["..XXXXXXX..", "..XXXXXXX..", "..XEXXXEX..", "XXXXXXXXXXX", "XXXXXXXXXXX", "..XXXXXXX..", ".X.X.X.X..."]]
    readonly property var rows: armUp ? frames[0] : frames[frame]
    implicitWidth: 11 * px; implicitHeight: 7 * px
    Timer { interval: 260; repeat: true; running: cr.wave && cr.visible
            onTriggered: cr.frame = (cr.frame + 1) % 4
            onRunningChanged: if (!running) cr.frame = 1 }
    Timer { interval: 2600; repeat: true; running: cr.visible
            onTriggered: { cr.blink = true; unblink.restart(); } }
    Timer { id: unblink; interval: 150; onTriggered: cr.blink = false }
    Grid {
        columns: 11
        y: cr.wave && cr.frame % 2 === 0 ? -1 : 0     // the 1 px hop on each wave
        Repeater {
            model: 77
            Rectangle {
                required property int index
                readonly property string ch: cr.rows[Math.floor(index / 11)].charAt(index % 11)
                width: cr.px; height: cr.px
                color: ch === "." ? "transparent" : ch === "E" && !cr.blink ? "#141414" : "#d97757"
            }
        }
    }
}
