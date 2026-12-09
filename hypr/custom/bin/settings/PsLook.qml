pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

// panacea-island settings: appearance and motion. Springs you can watch, the glow running on a miniature
// island, widgets and type as they'd look.
ColumnLayout {
    id: page
    property var sys
    readonly property var t: sys.pk
    readonly property var cfg: sys.cfg
    spacing: 22
    function set(k, v) { sys.cfg[k] = v; sys.saveCfg(); }
    property string show: "claude"       // whose glow the miniature shows
    readonly property var glowColours: ({ claude: ["#d97757", "#ffb089", "#c4502c"], vpn: ["#ffffff"], agents: ["#4cc2ff", "#a06bff", "#ff6fae", "#ffd166"] })
    property bool beat: false
    Timer { interval: 1700; running: page.visible && !page.sys.noMotion; repeat: true; onTriggered: page.beat = !page.beat }

    PsColour { sys: page.sys }

    PsGroup {
        sys: page.sys
        title: "Motion"
        PsChoice {
            sys: page.sys
            enabled: !page.cfg.reduceMotion
            opacity: enabled ? 1 : 0.4
            value: PkMotion.preset
            options: [{ id: "smooth", text: "Smooth", bounce: 0 }, { id: "snappy", text: "Snappy", bounce: 0.15 }, { id: "bouncy", text: "Bouncy", bounce: 0.3 }]
            previewH: 70
            preview: Component {
                // the island miniature on your wallpaper, in the style that is on; it swells and settles with
                // this preset's own spring (smooth: none, snappy: a touch, bouncy: a visible overshoot)
                Item {
                    id: demo
                    property var option: ({ bounce: 0 })
                    property bool chosen: false
                    property real k: page.beat ? 1 : 0
                    Behavior on k { NumberAnimation { duration: 625; easing.type: Easing.BezierSpline; easing.bezierCurve: PkMotion.spring(demo.option.bounce) } }
                    readonly property bool fl: page.cfg.islandStyle === "floating"
                    PsScreen {
                        sys: page.sys; anchors.fill: parent; dim: 0.15
                        PsIsle {
                            sys: page.sys; animate: false
                            w: (demo.fl ? 64 : 56) + (demo.fl ? 76 : 88) * demo.k
                            h: (demo.fl ? 22 : 14) + (demo.fl ? 20 : 30) * demo.k
                        }
                    }
                }
            }
            onPicked: id => PkMotion.set(id)
        }
        PsSwitch { sys: page.sys; label: "Reduce motion"; on: page.cfg.reduceMotion; onToggled: v => page.set("reduceMotion", v) }
    }

    PsGroup {
        sys: page.sys
        title: "Activity glow"
        PsScreen {
            id: glowScreen
            sys: page.sys
            implicitHeight: 150
            dim: 0.5
            IslandGlow {
                z: 5; enabled: false      // over the island, like on the real one
                active: page.cfg.glowEnabled
                colors: page.glowColours[page.show]
                lap: page.cfg.glowLap
                intensity: page.cfg.glowIntensity / 100
                still: page.cfg.reduceMotion
                cx: mini.x; cy: mini.y; cw: mini.w; ch: mini.h
                rTL: mini.floating ? mini.round : 0; rTR: rTL
                rBL: mini.round; rBR: mini.round
                attached: !mini.floating
                flare: mini.flare
            }
            PsIsle {
                id: mini
                sys: page.sys
                w: Math.min(420, glowScreen.width - 90); h: 74; round: 28
                PkIcon { sys: page.sys; anchors.centerIn: parent; size: 16; filled: true
                         name: page.show === "claude" ? "claude" : page.show === "vpn" ? "shield" : "robot"; color: "white" }
            }
        }
        PsSwitch { sys: page.sys; label: "Glow while something works"; on: page.cfg.glowEnabled; onToggled: v => page.set("glowEnabled", v) }
        PsTiles {
            sys: page.sys
            Layout.fillWidth: true
            visible: page.cfg.glowEnabled
            items: [
                { key: "claude", text: "AI", icon: "claude", on: page.cfg.glowClaude },
                { key: "vpn", text: "VPN", icon: "shield", on: page.cfg.glowVpn },
                { key: "agents", text: "Apps & agents", icon: "robot", on: page.cfg.glowAgents }
            ]
            onFlipped: (k, v) => { page.show = k; page.set(k === "claude" ? "glowClaude" : k === "vpn" ? "glowVpn" : "glowAgents", v); }
        }
        SetSlider { sys: page.sys; visible: page.cfg.glowEnabled; label: "Speed"; from: 700; to: 4000; step: 100
                    value: 4700 - page.cfg.glowLap; valueText: (page.cfg.glowLap / 1000).toFixed(1) + " s a lap"
                    onMoved: v => page.set("glowLap", 4700 - v) }
        SetSlider { sys: page.sys; visible: page.cfg.glowEnabled; label: "Brightness"; from: 20; to: 100; step: 5; suffix: "%"
                    value: page.cfg.glowIntensity; onMoved: v => page.set("glowIntensity", v) }
    }

    PsGroup {
        sys: page.sys
        title: "Desktop widgets"
        PsSwitch { sys: page.sys; label: "Show widgets"; on: page.cfg.featWidgets; onToggled: v => page.set("featWidgets", v) }
        PkPrefs { id: prefs }
        PsChoice {
            sys: page.sys
            visible: page.cfg.featWidgets
            value: prefs.adapter.widgetStyle
            options: [{ id: "glass", text: "Glass" }, { id: "black", text: "Black" }]
            previewH: 86
            preview: Component {
                PsScreen {
                    id: ws
                    property var option: ({})
                    property bool chosen: false
                    sys: page.sys; round: page.t.rControl; dim: 0.15
                    PkSquircle {
                        anchors.centerIn: parent; width: 110; height: 54; radius: page.t.rControl
                        color: ws.option.id === "black" ? "black" : "#59000000"
                        outlined: true; strokeColor: page.t.veil(ws.option.id === "black" ? 0.1 : 0.25)
                        Text { anchors.centerIn: parent; text: Qt.formatTime(new Date(), "hh:mm"); color: "white"; font { family: page.t.font; pixelSize: 20; weight: Font.Bold } }
                    }
                }
            }
            onPicked: id => prefs.set("widgetStyle", id)
        }
        PsTiles {
            sys: page.sys
            Layout.fillWidth: true
            visible: page.cfg.featWidgets
            items: [
                { key: "widgetMusic", text: "Music", icon: "music-note", on: page.cfg.widgetMusic !== false },
                { key: "widgetScratchpad", text: "Notes", icon: "note-pencil", on: page.cfg.widgetScratchpad !== false }
            ]
            onFlipped: (k, v) => page.set(k, v)
        }
        SetSelect { sys: page.sys; visible: page.cfg.featWidgets; label: "Clock"; value: page.cfg.widgetClockMode || "analog"
                    options: [{ id: "analog", text: "Analog" }, { id: "digital", text: "Dot matrix" }]; onPicked: id => page.set("widgetClockMode", id) }
        SetSelect { sys: page.sys; visible: page.cfg.featWidgets; label: "Info card"; value: page.cfg.widgetRightMode || "weather"
                    options: [{ id: "weather", text: "Weather" }, { id: "system", text: "Memory & disk" }]; onPicked: id => page.set("widgetRightMode", id) }
        SetSelect { sys: page.sys; visible: page.cfg.featWidgets; label: "Progress bar"; value: page.cfg.widgetProgressMode || "day"
                    options: [{ id: "day", text: "The day" }, { id: "year", text: "The year" }]; onPicked: id => page.set("widgetProgressMode", id) }
    }

    PsGroup {
        sys: page.sys
        title: "Text"
        Text {
            Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter
            text: "Aa  The quick brown fox"; color: page.t.fg; elide: Text.ElideRight
            font { family: page.cfg.fontBody || page.cfg.fontFam; pixelSize: page.cfg.fontSize + 8 }
            Behavior on font.pixelSize { NumberAnimation { duration: 220; easing.type: Easing.OutBack } }
        }
        SetSlider { sys: page.sys; label: "Size"; from: 10; to: 24; step: 1; suffix: "px"; value: page.cfg.fontSize; onMoved: v => page.set("fontSize", v) }
        SetPick { sys: page.sys; label: "Text font"; searchable: true; options: page.sys.fontList; value: page.cfg.fontBody || page.cfg.fontFam; onPicked: id => page.set("fontBody", id) }
        SetPick { sys: page.sys; label: "Headline font"; searchable: true; options: page.sys.fontList; value: page.cfg.fontDisplay || page.cfg.fontFam; onPicked: id => page.set("fontDisplay", id) }
    }
}
