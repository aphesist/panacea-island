// panacea-local motion v1
import QtQuick
import QtQuick.Effects

// written by portal-patch.py (panacea-island) - one half of the floating island's split
// (Settings > Island > Style: Dynamic island, "Split left and right"). It holds the live activities
// that belong to its side of the screen (root.splitLeft / root.splitRight, see portal-patch's
// "Floating island" block for the side rule). One shows at a time; with more than one they take
// turns every 5 s, cross-fading (with a slight blur and scale when Dynamic island motion is on), and
// a column of small dots at the trailing end says how many there are.
// Kinds: mpv (the real MpvBar, grows into its controls on hover), media (MPRIS: play/pause, title),
// bots (the real BotsPill), voice (Discord call), rec (screen recording). Clicking a half opens its
// page; the split then merges back into one island as it expands.
Item {
    id: half
    property var sys
    readonly property var t: sys.pk
    property var acts: []
    property bool live: true              // loaded only while it can be seen (no hidden mpv socket, no hidden pill)
    property int idx: 0
    readonly property int n: acts ? acts.length : 0
    readonly property var cur: n ? acts[Math.min(idx, n - 1)] : null
    readonly property int pillH: sys.pillH
    readonly property real dotsW: n > 1 ? 12 : 0

    // what shows (lags `cur` while the old one fades out)
    property string kind: ""
    onCurChanged: {
        var k = cur ? cur.kind : "";
        if (k === kind) return;
        if (kind === "" || sys.noMotion) { kind = k; swap.stop(); body.opacity = 1; return; }
        swap.next = k; swap.restart();
    }
    Component.onCompleted: kind = cur ? cur.kind : ""
    SequentialAnimation {
        id: swap
        property string next: ""
        NumberAnimation { target: body; property: "opacity"; to: 0; duration: 140; easing.type: Easing.InCubic }
        ScriptAction { script: half.kind = swap.next }
        NumberAnimation { target: body; property: "opacity"; to: 1; duration: 220; easing.type: Easing.BezierSpline; easing.bezierCurve: PkMotion.soft }
    }

    implicitWidth: (ld.item ? ld.item.implicitWidth : pillH * 2) + dotsW
    implicitHeight: Math.max(pillH, ld.item ? ld.item.implicitHeight : pillH)

    Timer {
        interval: 5000; repeat: true
        running: half.n > 1 && !hov.hovered
        onTriggered: half.idx = (half.idx + 1) % half.n
    }
    HoverHandler { id: hov }

    Item {
        id: body
        width: parent.width - half.dotsW; height: parent.height
        scale: half.sys.floatFx ? 0.9 + 0.1 * opacity : 1
        layer.enabled: half.sys.floatFx && opacity > 0.02 && opacity < 0.98
        layer.effect: MultiEffect { blurEnabled: true; blurMax: 16; blur: 1 - body.opacity }
        Loader {
            id: ld
            active: half.live
            width: parent.width; height: parent.height
            sourceComponent: half.kind === "mpv" ? mpvC : half.kind === "media" ? mediaC
                           : half.kind === "bots" ? botsC : half.kind === "voice" ? voiceC
                           : half.kind === "rec" ? recC : null
        }
    }

    // more than one: dots at the trailing end, the current one white
    Column {
        visible: half.n > 1
        anchors.right: parent.right; anchors.rightMargin: 8
        y: Math.round((half.pillH - height) / 2)
        spacing: 4
        Repeater { model: half.n
            Rectangle { width: 4; height: 4; radius: 2; color: half.t.fg
                        opacity: index === Math.min(half.idx, half.n - 1) ? 1 : 0.3
                        Behavior on opacity { NumberAnimation { duration: half.t.dFast } } } }
    }

    Component {
        id: mpvC
        MpvBar { sys: half.sys; pid: half.sys.mpvPid }
    }
    Component {
        id: botsC
        Item {
            implicitWidth: bp.implicitWidth; implicitHeight: half.pillH
            BotsPill { id: bp; sys: half.sys; width: parent.width; height: half.pillH }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: half.sys.botsOpen("", false) }
        }
    }
    Component {
        id: mediaC
        Item {
            readonly property var p: half.sys.player
            implicitWidth: Math.min(260, mt.implicitWidth) + 2 * half.t.sidePad(half.pillH, half.t.iSm) + 22 + 10
            implicitHeight: half.pillH
            PkIcon {
                id: mi; x: half.t.sidePad(half.pillH, half.t.iSm); anchors.verticalCenter: parent.verticalCenter   // under the round end (side rule)
                sys: half.sys; filled: true; size: half.t.iSm; color: half.t.fg
                name: parent.p && parent.p.isPlaying ? "pause" : "play"
                MouseArea { anchors.fill: parent; anchors.margins: -8; cursorShape: Qt.PointingHandCursor; onClicked: if (half.sys.player) half.sys.player.togglePlaying() }
            }
            Text {
                id: mt
                x: mi.x + 22 + 10; width: Math.min(260, implicitWidth); anchors.verticalCenter: parent.verticalCenter
                text: parent.p ? String(parent.p.trackTitle || "") : ""
                elide: Text.ElideRight; color: half.t.fg
                font { family: half.t.font; pixelSize: half.t.tLabel; weight: Font.DemiBold }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: half.sys.togglePage("main") }
            }
        }
    }
    Component {
        id: voiceC
        Item {
            implicitWidth: vr.implicitWidth + 2 * half.t.sidePad(half.pillH, half.t.iSm); implicitHeight: half.pillH
            Row {
                id: vr; x: half.t.sidePad(half.pillH, half.t.iSm); anchors.verticalCenter: parent.verticalCenter; spacing: 8
                PkIcon { sys: half.sys; name: "discord-logo"; filled: true; size: half.t.iSm; color: half.t.fg; anchors.verticalCenter: parent.verticalCenter }
                Text { text: "In a call"; color: half.t.fg; anchors.verticalCenter: parent.verticalCenter
                       font { family: half.t.font; pixelSize: half.t.tLabel; weight: Font.DemiBold } }
            }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: half.sys.togglePage("discord") }
        }
    }
    Component {
        id: recC
        Item {
            implicitWidth: rr.implicitWidth + 2 * half.t.sidePad(half.pillH, 8); implicitHeight: half.pillH
            Row {
                id: rr; x: half.t.sidePad(half.pillH, 8); anchors.verticalCenter: parent.verticalCenter; spacing: 8
                Rectangle { width: 8; height: 8; radius: 4; color: half.t.accent; anchors.verticalCenter: parent.verticalCenter }
                Text { text: "Recording"; color: half.t.fg; anchors.verticalCenter: parent.verticalCenter
                       font { family: half.t.font; pixelSize: half.t.tLabel; weight: Font.DemiBold } }
            }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: half.sys.togglePage("record") }
        }
    }
}
