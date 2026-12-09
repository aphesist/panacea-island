pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

// panacea-island settings: the island - a live miniature on top; everything below changes it as you go.
ColumnLayout {
    id: page
    property var sys
    readonly property var t: sys.pk
    readonly property var cfg: sys.cfg
    readonly property bool floating: cfg.islandStyle === "floating"
    property bool peek: false            // a size slider is moving: show the island open
    spacing: 22
    function set(k, v) { sys.cfg[k] = v; sys.saveCfg(); }
    function peekNow() { peek = true; peekOff.restart(); }
    Timer { id: peekOff; interval: 1800; onTriggered: page.peek = false }
    property date now: new Date()
    Timer { interval: 1000; running: page.visible; repeat: true; triggeredOnStart: true; onTriggered: page.now = new Date() }

    component Bit: Item {       // one thing on the collapsed island; it grows in and out
        id: bit
        property bool shown: true
        default property alias content: box.data
        width: shown ? box.childrenRect.width + 10 : 0
        height: 20
        opacity: shown ? 1 : 0
        scale: shown ? 1 : 0.4
        Behavior on width { NumberAnimation { duration: 380; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: 240 } }
        Behavior on scale { NumberAnimation { duration: 420; easing.type: Easing.OutBack } }
        Item { id: box; x: 5; width: childrenRect.width; height: parent.height }
    }
    component Ink: Text {
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        color: "white"; font { family: page.t.font; pixelSize: 11; weight: Font.DemiBold }
    }
    component Glyph: PkIcon {
        sys: page.sys; anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        size: 14; filled: true; color: "white"
    }

    PsScreen {
        id: screen
        sys: page.sys
        implicitHeight: 200

        // a window: starts under the island, or runs to the top edge
        PkSquircle {
            x: 40; width: parent.width - 80
            y: page.cfg.pillAutoHide || page.cfg.pillOverlay ? 8 : isle.h + isle.gap + 12
            height: parent.height
            radius: 10; color: "#d0101012"
            outlined: true; strokeColor: page.t.veil(0.10)
            Behavior on y { NumberAnimation { duration: 480; easing.type: Easing.OutBack; easing.overshoot: 0.8 } }
            Row { x: 12; y: 10; spacing: 5; Repeater { model: 3; Rectangle { width: 7; height: 7; radius: 3.5; color: page.t.veil(0.22) } } }
        }
        Row {   // workspaces in the corner
            x: 14; spacing: 5
            y: page.cfg.wsCorner ? 12 : -14
            opacity: page.cfg.wsCorner ? 1 : 0
            Behavior on y { NumberAnimation { duration: 380; easing.type: Easing.OutBack } }
            Behavior on opacity { NumberAnimation { duration: 200 } }
            Repeater { model: 4; Rectangle { required property int index; width: index === 0 ? 16 : 6; height: 6; radius: 3; color: index === 0 ? "white" : page.t.veil(0.45) } }
        }
        PsIsle {
            id: isle
            sys: page.sys
            w: page.peek ? Math.min(page.cfg.panelW * 0.6, screen.width - 40)
                         : Math.max(page.cfg.collapsedW * 0.62, bits.width + 28)
            h: page.peek ? Math.min(page.cfg.expandedH * 0.42, 180) : (page.floating ? page.cfg.floatH : page.cfg.pillH) * 0.78
            gap: page.floating ? page.cfg.floatGap * 0.8 : 0
            flare: page.floating ? 0 : Math.max(0, page.cfg.notchFlare * 0.7)
            round: page.floating ? (page.peek ? page.cfg.floatRadius * 0.7 : h / 2) : (page.peek ? page.t.rIsland * 0.75 : 14)
            Row {
                id: bits
                anchors.centerIn: parent
                opacity: page.peek ? 0 : 1
                Behavior on opacity { NumberAnimation { duration: 160 } }
                Bit { shown: page.cfg.islClock; Ink { text: Qt.formatTime(page.now, page.cfg.clock12 ? "h:mm" : "hh:mm") } }
                Bit { shown: page.cfg.weatherOnIsland; Row { spacing: 3; height: 20; Glyph { name: "cloud" } Ink { text: (page.sys.weatherReady ? page.sys.weatherTemp : "21") + "°" } } }
                Bit { shown: page.cfg.featPlayer
                      Row { spacing: 2; height: 20
                            Repeater { model: 4
                                Rectangle { required property int index
                                    width: 2; radius: 1; color: "white"; anchors.verticalCenter: parent.verticalCenter; height: 4
                                    SequentialAnimation on height { loops: Animation.Infinite; running: page.visible && page.cfg.featPlayer && !page.sys.noMotion
                                        NumberAnimation { to: 12; duration: 260 + index * 70; easing.type: Easing.InOutSine }
                                        NumberAnimation { to: 4; duration: 300 + index * 50; easing.type: Easing.InOutSine } } } } } }
                Bit { shown: page.cfg.mascotEnabled
                      Row { id: eyes; spacing: 4; height: 20
                            property real open: 1
                            SequentialAnimation on open { loops: Animation.Infinite; running: page.visible && page.cfg.mascotEnabled && !page.sys.noMotion
                                PauseAnimation { duration: 2600 }
                                NumberAnimation { to: 0.15; duration: 80 }
                                NumberAnimation { to: 1; duration: 140 } }
                            Repeater { model: 2; Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 6; height: 9 * eyes.open; radius: 3; color: "white" } } } }
                Bit { shown: page.cfg.systemLoadOnIsland; Ink { text: "12% 48°" } }
                Bit { shown: page.cfg.kbOnIsland; Ink { text: String(page.cfg.keyboardLayouts || "us").split(",")[0].toUpperCase() } }
                Bit { shown: page.cfg.islNet; Glyph { name: "wifi-high" } }
                Bit { shown: page.cfg.islVolume; Glyph { name: "speaker-high" } }
                Bit { shown: page.cfg.islBattery; Row { spacing: 3; height: 20; Glyph { name: "battery-high" } Ink { text: Math.max(0, page.sys.batteryPct) + "%" } } }
            }
            SequentialAnimation on drop {
                running: page.visible && page.cfg.pillAutoHide && !page.peek && !page.sys.noMotion
                loops: Animation.Infinite
                alwaysRunToEnd: true
                PauseAnimation { duration: 1400 }
                NumberAnimation { to: 60; duration: 380; easing.type: Easing.InCubic }
                PauseAnimation { duration: 900 }
                NumberAnimation { to: 0; duration: 520; easing.type: Easing.OutBack }
            }
        }
    }

    PsChoice {
        sys: page.sys
        value: page.floating ? "floating" : "notch"
        options: [{ id: "notch", text: "Notch" }, { id: "floating", text: "Dynamic island" }]
        previewH: 62
        preview: Component {
            PsScreen {
                id: pick
                property var option: ({})
                property bool chosen: false
                sys: page.sys; round: page.t.rControl; dim: 0.2
                PsIsle { sys: page.sys; floating: pick.option.id === "floating"; w: pick.chosen ? 112 : 88; h: 20 }
            }
        }
        onPicked: id => { page.sys.cfg.islandStyle = id; if (id === "notch") page.sys.cfg.notchMode = true; page.sys.saveCfg(); }
    }

    PsGroup {
        sys: page.sys
        title: "On the island"
        PsTiles {
            sys: page.sys
            Layout.fillWidth: true
            tileW: 92
            items: [
                { key: "islClock", text: "Clock", icon: "clock", on: page.cfg.islClock },
                { key: "mascotEnabled", text: "Mascot", icon: "cat", on: page.cfg.mascotEnabled },
                { key: "islNet", text: "Network", icon: "wifi-high", on: page.cfg.islNet },
                { key: "islVolume", text: "Volume", icon: "speaker-high", on: page.cfg.islVolume },
                { key: "islBattery", text: "Battery", icon: "battery-high", on: page.cfg.islBattery },
                { key: "featPlayer", text: "Playing", icon: "music-note", on: page.cfg.featPlayer },
                { key: "weatherOnIsland", text: "Weather", icon: "cloud", on: page.cfg.weatherOnIsland },
                { key: "systemLoadOnIsland", text: "Load", icon: "cpu", on: page.cfg.systemLoadOnIsland },
                { key: "kbOnIsland", text: "Keyboard", icon: "keyboard", on: page.cfg.kbOnIsland },
                { key: "wsCorner", text: "Corner dots", icon: "squares-four", on: page.cfg.wsCorner }
            ]
            onFlipped: (k, v) => { page.set(k, v); if (k === "weatherOnIsland" && v) page.sys.refreshWeather(); }
        }
    }

    PsGroup {
        sys: page.sys
        title: "Size"
        SetSlider { sys: page.sys; label: "Height"; from: 24; to: page.floating ? 60 : 72; step: 1; suffix: "px"
                    value: page.floating ? page.cfg.floatH : page.cfg.pillH
                    onMoved: v => page.set(page.floating ? "floatH" : "pillH", v) }
        SetSlider { sys: page.sys; label: "Width"; from: 160; to: 640; step: 4; suffix: "px"; value: page.cfg.collapsedW; onMoved: v => page.set("collapsedW", v) }
        SetSlider { sys: page.sys; label: "Open width"; from: 380; to: 900; step: 10; suffix: "px"; value: page.cfg.panelW
                    onMoved: v => { page.set("panelW", v); page.peekNow(); } }
        SetSlider { sys: page.sys; label: "Open height"; from: 260; to: 1000; step: 10; suffix: "px"; value: page.cfg.expandedH
                    onMoved: v => { page.set("expandedH", v); page.peekNow(); } }
        SetSlider { sys: page.sys; visible: page.floating; label: "Gap from the top"; from: 0; to: 30; step: 5; suffix: "px"; value: page.cfg.floatGap
                    onMoved: v => page.set("floatGap", Math.round(v / 5) * 5) }
        SetSlider { sys: page.sys; visible: page.floating; label: "Open corners"; from: 16; to: 48; step: 1; suffix: "px"; value: page.cfg.floatRadius
                    onMoved: v => { page.set("floatRadius", v); page.peekNow(); } }
        SetSlider { sys: page.sys; visible: !page.floating; label: "Shoulders"; from: 0; to: 32; step: 1; suffix: "px"; value: page.cfg.notchFlare
                    onMoved: v => page.set("notchFlare", v) }
    }

    PsGroup {
        sys: page.sys
        title: "Behaviour"
        PsSwitch { sys: page.sys; label: "Hide until you reach for it"; on: page.cfg.pillAutoHide; onToggled: v => page.set("pillAutoHide", v) }
        PsSwitch { sys: page.sys; label: "Windows leave room"; on: !page.cfg.pillOverlay; onToggled: v => page.set("pillOverlay", !v) }
        PsSwitch { sys: page.sys; label: "Stay put when pages open"; on: page.cfg.pillKeepVisible; onToggled: v => page.set("pillKeepVisible", v) }
        PsSwitch { sys: page.sys; visible: page.floating; label: "Fluid motion"; on: page.cfg.floatMotion; onToggled: v => page.set("floatMotion", v) }
        PsSwitch { sys: page.sys; visible: page.floating; label: "Split into two pills"; on: page.cfg.floatSplit; onToggled: v => page.set("floatSplit", v) }
        SetSelect { sys: page.sys; visible: page.floating && page.cfg.floatSplit; label: "Activity side"
                    options: [{ id: "window", text: "Its window" }, { id: "fixed", text: "Fixed" }]
                    value: page.cfg.floatSides === "fixed" ? "fixed" : "window"; onPicked: id => page.set("floatSides", id) }
        SetSelect { sys: page.sys; label: "Hold to type into it"; value: page.cfg.islandTypeKey || "Control_L"
                    options: [{ id: "Control_L", text: "Left Ctrl" }, { id: "Control_R", text: "Right Ctrl" }, { id: "Caps_Lock", text: "Caps Lock" }, { id: "Menu", text: "Menu key" }]
                    onPicked: id => page.set("islandTypeKey", id) }
    }
}
