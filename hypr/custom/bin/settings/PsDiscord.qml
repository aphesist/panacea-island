pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell

// panacea-island settings: Discord (redo). The island's Discord tab and the corner voice overlay
// (DiscordView / DiscordOverlay), fed by DiscordVoice. Same keys: discordEnabled, discordTab, discordOverlay,
// discordOverlayLayout / Mode / Size / Self / Dim / Full, discordRing. Layout and ring are visual choices:
// tiles holding the overlay itself in miniature, drawn from the current settings (size, who, ring, dim, yourself).
ColumnLayout {
    id: page
    property var sys
    readonly property var t: sys.pk
    readonly property var cfg: sys.cfg
    readonly property var dc: sys.discord
    Layout.fillWidth: true
    spacing: 22
    function set(k, v) { sys.cfg[k] = v; sys.saveCfg(); }
    readonly property color okC: "#30D158"
    readonly property string ringHex: (page.cfg.discordRing || "green") === "white" ? "#ffffff" : "#23a55a"   // Discord green is a brand colour

    component Title: Text {
        Layout.fillWidth: true
        color: page.t.fg; elide: Text.ElideRight
        font { family: page.t.font; pixelSize: page.t.tBody; weight: Font.DemiBold }
    }
    component Note: Text {
        Layout.fillWidth: true; wrapMode: Text.WordWrap
        color: page.t.muted; font { family: page.t.font; pixelSize: page.t.tCaption }
    }
    component Face: Item {
            id: fc
            property var u
            property real d: 32
            property string ring: "#23a55a"
            width: d; height: d
            opacity: page.cfg.discordOverlayDim && !u.talk ? 0.45 : 1
            Rectangle { anchors.fill: parent; radius: width / 2; color: Qt.rgba(u.c, u.c, u.c, 1)
                        border { width: u.talk ? Math.max(1.5, fc.d * 0.07) : 0; color: fc.ring }
                        Text { anchors.centerIn: parent; text: u.n[0]; color: "black"; font { family: page.t.font; pixelSize: fc.d * 0.42; weight: Font.Bold } } }
        }
    // the overlay as it draws on the screen; k scales it down for a preview
    component Overlay: Item {
        id: ov
        property real k: 0.5
        property string layout: page.cfg.discordOverlayLayout || "row"
        property string ring: page.ringHex
        readonly property real d: Math.max(8, (page.cfg.discordOverlaySize || 32) * k)
        readonly property var all: [{ n: "Mira", talk: true, c: 0.62 }, { n: "Jonas", talk: false, c: 0.45 }, { n: "Ana", talk: false, c: 0.55 }, { n: "You", talk: false, c: 0.7, me: true }]
        readonly property var shown: all.filter(u => (page.cfg.discordOverlaySelf || !u.me) && ((page.cfg.discordOverlayMode || "all") === "all" || u.talk))
        implicitWidth: lay.implicitWidth; implicitHeight: lay.implicitHeight
        Loader {
            id: lay
            sourceComponent: ov.layout === "list" ? listC : rowC
            Component { id: rowC; Row { spacing: ov.d * 0.18; Repeater { model: ov.shown; Face { required property var modelData; u: modelData; d: ov.d; ring: ov.ring } } } }
            Component { id: listC; Column { spacing: ov.d * 0.18
                Repeater { model: ov.shown; Row { required property var modelData; spacing: ov.d * 0.3
                    Face { u: parent.modelData; d: ov.d; ring: ov.ring }
                    Text { anchors.verticalCenter: parent.verticalCenter; text: parent.modelData.n; color: page.t.fg; opacity: page.cfg.discordOverlayDim && !parent.modelData.talk ? 0.45 : 1
                           font { family: page.t.font; pixelSize: Math.max(8, ov.d * 0.42); weight: Font.DemiBold } } } } } }
        }
    }

    // ------------------------------------------------------------------ the link
    PsGroup {
        sys: page.sys
        PsSwitch { sys: page.sys; label: "Discord on the island"; on: page.cfg.discordEnabled; onToggled: v => page.set("discordEnabled", v) }
        RowLayout {
            Layout.fillWidth: true; Layout.topMargin: -8; spacing: 8; visible: page.cfg.discordEnabled
            Rectangle { Layout.alignment: Qt.AlignTop; Layout.topMargin: 3; width: 7; height: 7; radius: 3.5; color: page.dc.up ? page.okC : page.t.muted }
            Note {
                text: page.dc.inCall ? "Connected: in " + page.dc.channel + (page.dc.guild ? " (" + page.dc.guild + ")" : "") + "."
                    : page.dc.up ? "Connected. Not in a call right now."
                    : page.dc.why === "restart" ? "Discord was started before the island could reach it. Restart it once (this leaves any call)."
                    : page.dc.why === "noflag" ? "Island controls need one line in ~/.config/vesktop-flags.conf: --remote-debugging-port=9223 (a local-only DevTools port). Then restart Discord."
                    : "Discord isn't running. The island finds it as soon as it opens."
            }
            PkTextButton { sys: page.sys; visible: page.dc.why === "restart"; text: "Restart Discord"; icon: "arrows-clockwise"
                           onClicked: Quickshell.execDetached(["sh", "-c", "pkill -x vesktop; sleep 2; gtk-launch vesktop"]) }
        }
        SetSelect {
            sys: page.sys; visible: page.cfg.discordEnabled; label: "Discord tab"
            value: page.cfg.discordTab || "call"
            options: [{ id: "call", text: "In a call" }, { id: "open", text: "While open" }, { id: "off", text: "Never" }]
            onPicked: id => page.set("discordTab", id)
        }
    }

    // ------------------------------------------------------------------ the overlay
    PsGroup {
        sys: page.sys
        visible: page.cfg.discordEnabled
        title: "Voice overlay"
        PsSwitch { sys: page.sys; label: "Show the overlay"; on: page.cfg.discordOverlay; onToggled: v => page.set("discordOverlay", v) }
        Note { Layout.topMargin: -12; text: "Everyone in the call in the screen's top-right corner, with a ring while they talk. Clicks pass through it." }

        ColumnLayout {
            Layout.fillWidth: true; spacing: 10; visible: page.cfg.discordOverlay
            Title { text: "Layout" }
            PsChoice {
                sys: page.sys
                value: page.cfg.discordOverlayLayout || "row"
                options: [{ id: "row", text: "Pictures in a row" }, { id: "list", text: "List with names" }]
                previewH: 116
                preview: Component {
                    PsScreen {
                        id: lp
                        property var option: ({ id: "row" })
                        property bool chosen: false
                        sys: page.sys; dim: 0.4; round: page.t.rControl - 3
                        Overlay { k: 0.5; layout: lp.option.id; anchors.top: parent.top; anchors.right: parent.right; anchors.margins: 10 }
                    }
                }
                onPicked: id => page.set("discordOverlayLayout", id)
            }
        }
        SetSelect {
            sys: page.sys; visible: page.cfg.discordOverlay; label: "Who"
            value: page.cfg.discordOverlayMode || "all"
            options: [{ id: "all", text: "Everyone" }, { id: "speaking", text: "Who's talking" }]
            onPicked: id => page.set("discordOverlayMode", id)
        }
        SetSlider {
            sys: page.sys; visible: page.cfg.discordOverlay; label: "Picture size"; from: 20; to: 56; step: 2; suffix: "px"
            value: page.cfg.discordOverlaySize; onMoved: v => page.set("discordOverlaySize", Math.round(v))
        }
        ColumnLayout {
            Layout.fillWidth: true; spacing: 10; 
            Title { text: "Talking ring" }
            PsChoice {
                sys: page.sys
                value: page.cfg.discordRing || "green"
                options: [{ id: "green", text: "Discord green" }, { id: "white", text: "White" }]
                previewH: 64
                preview: Component {
                    Item {
                        id: rp
                        property var option: ({ id: "green" })
                        property bool chosen: false
                        Rectangle { anchors.centerIn: parent; width: 34; height: 34; radius: 17; color: Qt.rgba(0.62, 0.62, 0.62, 1)
                                    border { width: 2.5; color: rp.option.id === "white" ? "#ffffff" : "#23a55a" }
                                    Text { anchors.centerIn: parent; text: "M"; color: "black"; font { family: page.t.font; pixelSize: 14; weight: Font.Bold } } }
                    }
                }
                onPicked: id => page.set("discordRing", id)
            }
        }
        PsSwitch { sys: page.sys; visible: page.cfg.discordOverlay; label: "Show yourself"; on: page.cfg.discordOverlaySelf; onToggled: v => page.set("discordOverlaySelf", v) }
        PsSwitch { sys: page.sys; visible: page.cfg.discordOverlay; label: "Dim who's quiet"; on: page.cfg.discordOverlayDim; onToggled: v => page.set("discordOverlayDim", v) }
        PsSwitch { sys: page.sys; visible: page.cfg.discordOverlay; label: "Over fullscreen apps"; on: page.cfg.discordOverlayFull; onToggled: v => page.set("discordOverlayFull", v) }
    }

    Note {
        Layout.leftMargin: 4; visible: page.cfg.discordEnabled
        text: "For your own shortcuts: qs -p ~/.config/panacea ipc call pill discordMute (also discordDeafen, discordLeave, discord)."
    }
}
