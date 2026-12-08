import QtQuick
import "PkNotif.js" as Who

// panacea-local (portal-patch v117): the collapsed island's compact pills (BUILD-SPEC "Missing island
// states", previews /tmp/pk/brands2/out/claude.png and brands3/out/states3.png), on the side rule:
// the lead icon under the pill's round end (pk.pillPad), the label on icon + 8, trailing text mirrored.
//   toast     any notification while the pointer is away: icon, app name (bold), what it says, "now";
//             the island grows it into the card on hover (shell.qml, toastCompact)
//   asks      the island chat's Claude asks something: the critter with an arm up + the red dot; stays
//             until seen (hovered)
//   approval  an approval waiting: icon + red dot, "Claude wants to run git push", the countdown; a click
//             opens the card (Deny / Allow once)
//   allowed   1.5 s after Allow once: the thick check, "Allowed once", what was allowed
//   working   the island chat's Claude at work (live.json): the critter waving (2 px cells), "Claude",
//             the current step in a shimmer, the elapsed time
// Lays itself out on the island's animated size: it fades in only once the island is pill-sized
// (DESIGN "Morphing", rule 3).
Item {
    id: ip
    property var sys
    readonly property var t: sys.pk
    property string mode: ""              // "", toast, asks, approval, allowed, working
    property real hostH: height           // the island's current height
    property string lastMode: ""          // keeps drawing the last state while it fades out
    onModeChanged: if (mode !== "") { lastMode = mode; shown = true; } else hideLater.restart()
    // drawn while it shows or fades out (not bound to the opacity: that would loop through the width)
    property bool shown: false
    Component.onCompleted: if (mode !== "") { lastMode = mode; shown = true; }
    Timer { id: hideLater; interval: 200; onTriggered: if (ip.mode === "") ip.shown = false }
    readonly property string m: mode !== "" ? mode : lastMode

    readonly property real h: sys.pillH
    readonly property real iconW: m === "allowed" ? 18 : 22
    readonly property real lead: t.pillPad(h, iconW)          // 11 for a 22 px icon in a 38 px pill
    readonly property real trail: t.pillPad(h, 22)

    function plain(s) { return String(s || "").replace(/<[^>]*>/g, "").replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&quot;/g, "\"").replace(/&#39;/g, "'").replace(/&amp;/g, "&").replace(/\s+/g, " ").trim(); }
    // the command an approval is about: its last line ("why" comes first)
    function lastLine(s) { var l = String(s || "").replace(/<[^>]*>/g, "").split(/\n+/).map(function (x) { return ip.plain(x); }).filter(function (x) { return x; }); return l.length ? l[l.length - 1] : ""; }
    function clock(sec) { sec = Math.max(0, Math.floor(sec)); return Math.floor(sec / 60) + ":" + ("0" + sec % 60).slice(-2); }

    property real now: Date.now()
    Timer { interval: 1000; repeat: true; running: ip.mode === "working" || ip.mode === "toast"; triggeredOnStart: true; onTriggered: ip.now = Date.now() }

    readonly property string label: m === "allowed" ? "Allowed once"
                                  : m === "working" || m === "asks" ? "AI"
                                  : (Who.label(sys.notifApp) || "Notification")
    readonly property string detail: {
        if (m === "allowed") return sys.allowedText;
        if (m === "working") return plain(sys.chatLiveStep) || "Thinking…";
        if (m === "approval") {
            var cmd = lastLine(sys.notifBody), sum = plain(sys.notifSummary);
            return cmd && /command|run/i.test(sum) ? "wants to run " + cmd : [sum, cmd].filter(function (x) { return x; }).join(" · ");
        }
        return [sys.notifProject, plain(sys.notifSummary)].filter(function (x) { return x; }).join(" · ");
    }
    readonly property string trailing: m === "approval" ? clock(Math.ceil(sys.approvalToastRemaining / 1000))
                                     : m === "working" ? (sys.chatLiveStarted > 0 ? clock(now / 1000 - sys.chatLiveStarted) : "")
                                     : m === "toast" ? "now" : ""

    // natural width: lead, icon, 8, label, 6, detail, (12, trailing), trail; 240..440
    implicitWidth: Math.ceil(Math.max(240, Math.min(440, lead + iconW + 8 + lbl.implicitWidth + 6 + Math.ceil(dtNat.advanceWidth) + 3
                                                     + (trailing !== "" ? 12 + tr.implicitWidth : 0) + trail)))

    // (no `visible` bound to the opacity: Text sizes follow visibility, and implicitWidth feeds the opacity)
    readonly property real room: Math.max(0, Math.min(1, (width - implicitWidth + 30) / 30))
                               * Math.max(0, Math.min(1, (h + 16 - hostH) / 16))
    opacity: mode !== "" ? room * room : 0
    Behavior on opacity { enabled: ip.mode === ""; NumberAnimation { duration: ip.t.dFast } }

    // ---- the lead icon
    Item {
        id: icon
        x: ip.lead; anchors.verticalCenter: parent.verticalCenter
        width: ip.iconW; height: ip.iconW
        // reply finished: one wave, then rest (claude.png)
        property bool waved: false
        Connections { target: ip; function onModeChanged() { icon.waved = false; waveOnce.restart(); } }
        Timer { id: waveOnce; interval: 1040; onTriggered: icon.waved = true }
        PkAppTile {
            visible: (ip.m === "toast" || ip.m === "approval") && ip.shown
            sys: ip.sys; anchors.fill: parent; radius: width / 2
            kind: ip.sys.notifKind; lab: Who.lab(ip.sys.notifApp); source: ip.sys.notifImage; urgent: ip.sys.notifUrgent
            wave: !icon.waved && ip.m === "toast"
        }
        PkLabMark {   // another lab's reply that asks: its own animated mark
            visible: ip.m === "asks" && ip.shown && Who.lab(ip.sys.notifApp) !== ""
            anchors.centerIn: parent; sys: ip.sys; lab: Who.lab(ip.sys.notifApp); size: 22; state: "needs"
        }
        PkCritter {
            visible: (ip.m === "working" || ip.m === "asks") && ip.shown && !(ip.m === "asks" && Who.lab(ip.sys.notifApp) !== "")   // its timers run only while it shows
            anchors.centerIn: parent; px: 2
            wave: ip.m === "working"
            armUp: ip.m === "asks"
        }
        PkIcon { visible: ip.m === "allowed"; sys: ip.sys; anchors.centerIn: parent; name: "check"; size: 18; filled: true; color: ip.t.fg }
        Rectangle {   // the red dot: it needs you
            visible: ip.m === "asks" || ip.m === "approval"
            x: parent.width - 6; y: ip.m === "asks" ? 1 : -2
            width: 9; height: 9; radius: 4.5
            color: ip.t.accent; border.width: 2; border.color: ip.t.bg
        }
    }

    // ---- label, what it says, trailing (the natural width from a TextMetrics: an elided Text reports its cut width)
    TextMetrics { id: dtNat; text: ip.detail; font: dt.font }
    Text {
        id: lbl
        x: icon.x + icon.width + 8; anchors.verticalCenter: parent.verticalCenter
        text: ip.label; color: ip.t.fg
        font { family: ip.t.font; pixelSize: ip.t.tLabel; weight: Font.Bold }
    }
    Item {
        id: dtBox
        x: lbl.x + lbl.implicitWidth + 6; anchors.verticalCenter: parent.verticalCenter
        width: Math.max(0, (tr.visible ? tr.x - 12 : ip.width - ip.trail) - x); height: dt.implicitHeight
        clip: true
        Text {
            id: dt
            width: parent.width; elide: Text.ElideRight
            text: ip.detail; color: ip.t.soft
            font { family: ip.t.font; pixelSize: ip.t.tLabel }
        }
        // working: a light band sweeps the step (the chat's shimmer)
        Item {
            id: band
            visible: ip.m === "working" && !ip.sys.noMotion && ip.shown
            width: 46; height: parent.height; clip: true
            property real pos: -46
            x: pos
            NumberAnimation on pos { running: band.visible; from: -46; to: Math.max(60, dt.contentWidth + 20); duration: 1600; loops: Animation.Infinite }
            Text { x: -band.x; width: dt.width; elide: Text.ElideRight; text: dt.text; color: ip.t.fg
                   font: dt.font }
        }
    }
    Text {
        id: tr
        visible: ip.trailing !== ""
        x: ip.width - ip.trail - implicitWidth; anchors.verticalCenter: parent.verticalCenter
        text: ip.trailing; color: ip.t.muted
        font { family: ip.t.font; pixelSize: ip.t.tCaption; features: { "tnum": 1 } }
    }
}
