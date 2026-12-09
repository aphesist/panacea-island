pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell

// panacea-island settings: Bots (Boopis). Product presentation + slow exploding-outward BotOrb hero,
// unified connected status, real BotOrb cards, and visual choices for the Bots tab & collapsed pill.
ColumnLayout {
    id: page
    property var sys
    readonly property var t: sys.pk
    readonly property var cfg: sys.cfg
    readonly property var bl: sys.bots
    readonly property bool still: !!sys.noMotion
    Layout.fillWidth: true
    spacing: 22
    function set(k, v) { sys.cfg[k] = v; sys.saveCfg(); }
    readonly property color okC: "#30D158"

    readonly property var heroSpecs: [
        { sh: "star",     col: "#6C63FF", sz: 54, rx: -158, ry: -48, delay: 0.18, ph: 0.0, react: "working" },
        { sh: "cloud",    col: "#4FC9A8", sz: 52, rx: -154, ry:  48, delay: 0.28, ph: 1.2, react: "speaking" },
        { sh: "squircle", col: "#FF9F0A", sz: 48, rx:  158, ry: -46, delay: 0.38, ph: 2.3, react: "done" },
        { sh: "clover",   col: "#F46B45", sz: 52, rx:  152, ry:  48, delay: 0.48, ph: 3.1, react: "needs" },
        { sh: "ghost",    col: "#5AC8FA", sz: 40, rx: -206, ry:   2, delay: 0.58, ph: 4.0, react: "listening" },
        { sh: "flower",   col: "#BF5AF2", sz: 42, rx:   64, ry: -58, delay: 0.68, ph: 5.2, react: "idle" },
        { sh: "bean",     col: "#30D158", sz: 40, rx:  206, ry:   0, delay: 0.78, ph: 2.8, react: "thinking" }
    ]

    Component.onCompleted: {
        if (page.sys && page.sys.orbs) {
            page.sys.orbs.preload(["star", "cloud", "squircle", "clover", "ghost", "flower", "bean"]);
        }
        if (page.still) heroClock.elapsed = 5.0;
    }

    onVisibleChanged: {
        if (visible && !page.still) heroClock.elapsed = 0;
    }

    component Title: Text {
        Layout.fillWidth: true
        color: page.t.fg; elide: Text.ElideRight
        font { family: page.t.font; pixelSize: page.t.tBody; weight: Font.DemiBold }
    }
    component Note: Text {
        Layout.fillWidth: true; wrapMode: Text.WordWrap
        color: page.t.muted; font { family: page.t.font; pixelSize: page.t.tCaption }
    }
    component Step: RowLayout {
        id: step
        property string n: ""
        property string head: ""
        property string body: ""
        Layout.fillWidth: true
        spacing: 10
        PkSquircle {
            Layout.alignment: Qt.AlignTop; Layout.topMargin: 1
            Layout.preferredWidth: 22; Layout.preferredHeight: 22; radius: 11
            color: "#000000"; outlined: true; strokeColor: page.t.stroke
            Text {
                anchors.centerIn: parent; text: step.n; color: page.t.fg
                font { family: page.t.font; pixelSize: 10; weight: Font.Bold }
            }
        }
        ColumnLayout {
            Layout.fillWidth: true; spacing: 1
            Title { text: step.head }
            Note { text: step.body }
        }
    }

    readonly property bool connected: !!(page.bl && page.bl.up)
    readonly property string statusLine: !page.bl ? "Not connected"
        : page.bl.up ? "Connected  ·  " + page.bl.bots.length + (page.bl.bots.length === 1 ? " bot" : " bots")
                       + (page.bl.rooms.length ? "  ·  " + page.bl.rooms.length + (page.bl.rooms.length === 1 ? " room" : " rooms") : "")
        : page.bl.why === "off" ? "Running  ·  Local API is off"
        : page.bl.why === "error" ? "Reconnecting..."
        : "Not connected"

    // =================================================================== Hero: slow exploding-outward Boopis burst
    PsScreen {
        id: hero
        sys: page.sys
        Layout.fillWidth: true
        implicitHeight: 196
        round: page.t.rSurface
        dim: 0.44

        QtObject {
            id: heroClock
            property real elapsed: page.still ? 5.0 : 0.0
            function burstSpring(tNorm) {
                if (tNorm <= 0) return 0;
                if (tNorm >= 1.4) return 1.0;
                var u = Math.min(1.4, tNorm);
                return 1 - Math.exp(-4.8 * u) * (Math.cos(7.2 * u) + 0.48 * Math.sin(7.2 * u));
            }
        }
        FrameAnimation {
            running: page.visible && !page.still && !page.sys.orbs.missing
            onTriggered: heroClock.elapsed += Math.min(frameTime, 0.05)
        }

        Item {
            anchors.fill: parent

            // Soft expanding ring during the initial slow bloom
            Rectangle {
                readonly property real p: page.still ? 1 : Math.max(0, Math.min(1, (heroClock.elapsed - 0.16) / 1.15))
                anchors.centerIn: parent
                width: 24 + p * 340; height: width; radius: width / 2
                color: "transparent"
                border.width: Math.max(0.5, 2.2 * (1 - p))
                border.color: page.t.sysAccent
                opacity: p > 0 && p < 1 ? (1 - p) * 0.45 : 0
            }

            Rectangle {
                anchors.centerIn: parent
                width: 220; height: 110; radius: 55
                color: page.t.sysAccent
                opacity: page.still ? 0.15 : Math.min(0.15, Math.max(0, (heroClock.elapsed - 0.20) * 0.2))
                layer.enabled: true
                layer.effect: MultiEffect { blurEnabled: true; blur: 1.0; blurMax: 48 }
            }

            Repeater {
                model: page.heroSpecs
                Item {
                    required property var modelData
                    readonly property real localT: heroClock.elapsed - modelData.delay
                    readonly property real sp: page.still ? 1.0 : heroClock.burstSpring(localT / 1.65)
                    readonly property real settle: page.still ? 0.0 : Math.min(1, Math.max(0, (localT - 1.1) / 0.9))
                    readonly property real bobY: settle * Math.sin(heroClock.elapsed * 1.25 + modelData.ph) * 3.5
                    readonly property real bobX: settle * Math.cos(heroClock.elapsed * 0.95 + modelData.ph) * 1.8
                    readonly property real sx: hero.width / 504
                    width: modelData.sz; height: modelData.sz
                    x: Math.round(parent.width / 2 + modelData.rx * sx * sp + bobX - width / 2)
                    y: Math.round(parent.height / 2 + modelData.ry * sp + bobY - height / 2)
                    scale: Math.max(0.001, Math.min(1.10, sp))
                    opacity: page.still ? 1.0 : (localT <= 0 ? 0 : Math.min(1, localT / 0.22))
                    rotation: (1 - sp) * (modelData.rx < 0 ? -18 : 18)

                    BotOrb {
                        anchors.centerIn: parent
                        store: page.sys.orbs
                        shape: modelData.sh
                        color: modelData.col
                        size: modelData.sz
                        reaction: modelData.react
                        live: page.visible && !page.still
                        alive: page.visible && !page.still ? 1 : 0
                    }
                }
            }

            Column {
                readonly property real tp: page.still ? 1.0 : Math.max(0, Math.min(1, (heroClock.elapsed - 0.55) / 0.85))
                readonly property real ease: 1 - Math.pow(1 - tp, 3)
                anchors.centerIn: parent; spacing: 3
                opacity: ease
                scale: 0.90 + 0.10 * ease
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "Meet Boopis"; color: page.t.fg
                    font { family: page.t.font; pixelSize: 20; weight: Font.Bold }
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "Local bots, right in the notch"; color: page.t.soft
                    font { family: page.t.font; pixelSize: page.t.tCaption }
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: if (!page.still) heroClock.elapsed = 0
            }
        }
    }

    // =================================================================== Connection & live bots
    PsGroup {
        sys: page.sys
        RowLayout {
            Layout.fillWidth: true; spacing: 10
            Image {
                Layout.preferredWidth: 36; Layout.preferredHeight: 36
                sourceSize: Qt.size(96, 96)
                fillMode: Image.PreserveAspectFit
                source: "file://" + Quickshell.env("HOME") + "/.local/share/panacea-island/app-icons/boopis.png"
                smooth: true; mipmap: true
            }
            ColumnLayout {
                Layout.fillWidth: true; spacing: 3
                Title { text: "Boopis" }
                Row {
                    spacing: 7
                    Rectangle {
                        width: 7; height: 7; radius: 3.5; anchors.verticalCenter: parent.verticalCenter
                        color: page.connected ? page.okC : page.t.muted
                    }
                    Text {
                        text: page.statusLine; color: page.t.muted
                        font { family: page.t.font; pixelSize: page.t.tCaption }
                    }
                }
            }
            PkButton {
                sys: page.sys; small: true
                kind: page.connected ? "secondary" : "primary"
                text: page.connected ? "Open" : "Open Boopis"
                icon: "arrow-square-out"
                onClicked: Quickshell.execDetached(["gtk-launch", "boopis"])
            }
        }

        // Real BotOrb cards for active bots when connected
        Flow {
            visible: page.connected && page.bl && page.bl.bots.length > 0
            Layout.fillWidth: true
            spacing: 8
            Repeater {
                model: page.bl ? page.bl.bots : []
                PkSquircle {
                    id: bCard
                    required property var modelData
                    width: Math.max(96, Math.floor((parent.width - 24) / 4))
                    height: 74
                    radius: page.t.rControl
                    color: "#000000"; outlined: true; strokeColor: page.t.stroke
                    ColumnLayout {
                        anchors.centerIn: parent; spacing: 4
                        BotOrb {
                            Layout.alignment: Qt.AlignHCenter
                            store: page.sys.orbs
                            botId: String(bCard.modelData.id || "")
                            shape: String(bCard.modelData.shape || "circle")
                            color: bCard.modelData.color || "#4fc9a8"
                            size: 34
                            reaction: String(bCard.modelData.reaction || "idle")
                            live: page.visible && !page.still
                            alive: page.visible && !page.still ? 1 : 0
                        }
                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            Layout.maximumWidth: bCard.width - 12
                            elide: Text.ElideRight
                            text: String(bCard.modelData.name || bCard.modelData.id || "Bot")
                            color: page.t.soft
                            font { family: page.t.font; pixelSize: 10; weight: Font.Medium }
                        }
                    }
                }
            }
        }

        Rectangle { Layout.fillWidth: true; height: 1; color: page.t.divider }
        PsSwitch { sys: page.sys; label: "Bots on the island"; on: page.cfg.botsEnabled; onToggled: v => page.set("botsEnabled", v) }

        Text {
            Layout.fillWidth: true; visible: page.cfg.botsEnabled && page.sys.orbs.missing; wrapMode: Text.WordWrap
            text: "Bot artwork is missing (~/.local/share/panacea-island/orbs). Re-run install.sh."
            color: page.t.accentText; font { family: page.t.font; pixelSize: page.t.tCaption }
        }
    }

    // =================================================================== First-time presentation + setup (when not connected)
    PsGroup {
        sys: page.sys
        visible: !page.connected
        title: "What Boopis does"
        Note { text: "Runs AI bots on your computer and connects them straight to the island." }
        Rectangle { Layout.fillWidth: true; height: 1; color: page.t.divider }
        Repeater {
            model: [
                { ic: "shield-check", t: "Approve actions", s: "Allow or deny tasks from a notification" },
                { ic: "sparkle", t: "Live status", s: "See when a bot is working or waiting" },
                { ic: "chat-circle", t: "Quick chat", s: "Reply from the Bots tab anytime" }
            ]
            RowLayout {
                required property var modelData
                Layout.fillWidth: true; spacing: 10
                PkSquircle {
                    Layout.preferredWidth: 28; Layout.preferredHeight: 28; radius: 8; color: page.t.control
                    PkIcon { anchors.centerIn: parent; sys: page.sys; name: modelData.ic; size: 15; filled: true; color: page.t.accentSubtle }
                }
                ColumnLayout {
                    Layout.fillWidth: true; spacing: 1
                    Title { text: modelData.t }
                    Note { text: modelData.s }
                }
            }
        }
    }

    PsGroup {
        sys: page.sys
        visible: page.cfg.botsEnabled && !page.connected
        title: "Connect"
        Step { n: "1"; head: "Open Boopis"; body: "Launch the app on this computer." }
        Step { n: "2"; head: "Turn on Local API"; body: "Boopis → Settings → Local API." }
        Step { n: "3"; head: "Automatic link"; body: "The island connects as soon as it's on." }
    }

    // =================================================================== Island presence (real BotOrb visual choices)
    PsGroup {
        sys: page.sys
        visible: page.cfg.botsEnabled
        title: "On the island"
        ColumnLayout {
            Layout.fillWidth: true; spacing: 10
            Title { text: "Collapsed island" }
            PsChoice {
                sys: page.sys
                value: page.cfg.botsPill || "busy"
                options: [{ id: "busy", text: "While busy" }, { id: "needs", text: "Waiting only" }, { id: "off", text: "Off" }]
                previewH: 70
                preview: Component {
                    PsScreen {
                        id: cp
                        property var option: ({ id: "busy" })
                        property bool chosen: false
                        sys: page.sys; dim: 0.18
                        PsIsle {
                            sys: page.sys; animate: false; w: 112; h: page.sys.cfg.islandStyle === "floating" ? 22 : 24
                            Row {
                                anchors.centerIn: parent; spacing: 5
                                BotOrb {
                                    visible: cp.option.id === "busy"
                                    store: page.sys.orbs; shape: "star"; color: "#6C63FF"
                                    size: 13; live: false; alive: 0; reaction: "working"
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                                Rectangle {
                                    visible: cp.option.id === "busy"
                                    width: 34; height: 4; radius: 2; color: page.t.soft
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                                Item {
                                    visible: cp.option.id === "needs"; width: 13; height: 13; anchors.verticalCenter: parent.verticalCenter
                                    BotOrb { store: page.sys.orbs; shape: "clover"; color: "#F46B45"; size: 13; live: false; alive: 0; reaction: "needs" }
                                    Rectangle { x: 9; y: -2; width: 6; height: 6; radius: 3; color: page.t.accent; border { width: 1.5; color: "black" } }
                                }
                                Text { visible: cp.option.id === "off"; text: "9:41"; color: page.t.soft; font { family: page.t.font; pixelSize: 10; weight: Font.Bold } }
                            }
                        }
                    }
                }
                onPicked: id => page.set("botsPill", id)
            }
        }
        ColumnLayout {
            Layout.fillWidth: true; spacing: 10
            Title { text: "Tab bar" }
            PsChoice {
                sys: page.sys
                value: page.cfg.botsTab || "open"
                options: [{ id: "open", text: "While open" }, { id: "always", text: "Always" }, { id: "off", text: "Off" }]
                previewH: 70
                preview: Component {
                    PsScreen {
                        id: tp
                        property var option: ({ id: "open" })
                        property bool chosen: false
                        sys: page.sys; dim: 0.18
                        PsIsle {
                            sys: page.sys; animate: false; w: 124; h: 26
                            Row {
                                anchors.centerIn: parent; spacing: 7
                                Repeater {
                                    model: 3
                                    Rectangle {
                                        width: 9; height: 9; radius: 4.5; color: "transparent"
                                        anchors.verticalCenter: parent.verticalCenter
                                        border { width: 1.5; color: page.t.muted }
                                    }
                                }
                                Item {
                                    visible: tp.option.id !== "off"; width: 13; height: 13; anchors.verticalCenter: parent.verticalCenter
                                    BotOrb { store: page.sys.orbs; shape: "cloud"; color: "#4FC9A8"; size: 13; live: false; alive: 0; reaction: "idle" }
                                    Rectangle { visible: tp.option.id === "open"; x: 9; y: 8; width: 5; height: 5; radius: 2.5; color: page.okC; border { width: 1.5; color: "black" } }
                                }
                            }
                        }
                    }
                }
                onPicked: id => page.set("botsTab", id)
            }
        }
    }

    PsGroup {
        sys: page.sys
        visible: page.cfg.botsEnabled
        title: "Cards"
        PsSwitch { sys: page.sys; label: "Reply cards"; on: page.cfg.botsCards; onToggled: v => page.set("botsCards", v) }
        Note { Layout.topMargin: -12; text: "Show a card when a bot finishes a reply." }
        PsSwitch { sys: page.sys; label: "Approval prompts"; on: page.cfg.botsApprovals; onToggled: v => page.set("botsApprovals", v) }
        Note { Layout.topMargin: -12; text: "Allow or deny bot actions directly from notifications." }
    }
}
