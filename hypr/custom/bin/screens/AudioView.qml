pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire

// Apple-style Sound & Volume Mixer (pure #000000 + t.stroke cards, thick capsule sliders,
// inline output device switcher, live mic level meter, and baked app icons from app-icons.py).
Item {
    id: view
    property var sys
    readonly property var t: sys.pk
    readonly property bool still: !!sys.noMotion

    implicitHeight: col.implicitHeight + 4
    focus: true

    Component.onCompleted: {
        forceActiveFocus();
        pStreams.running = true;
    }
    function goBack() { view.sys.page = "main"; return true; }
    Keys.onEscapePressed: view.goBack()

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var sinkAudio: sink ? sink.audio : null
    readonly property string sinkLabel: sink ? String(sink.nickname || sink.description || sink.name || "Output") : "No output"

    readonly property var source: Pipewire.defaultAudioSource
    readonly property var sourceAudio: source ? source.audio : null
    readonly property bool sourceMuted: !sourceAudio || !!sourceAudio.muted

    // ---- Live microphone meter (only acquires MicCavaSource while visible and unmuted)
    readonly property bool micMeterLive: view.visible && !!view.sourceAudio && !view.sourceMuted && !view.still
    property bool _micAcquired: false
    property var micBands: [0.18, 0.18, 0.18, 0.18]
    onMicMeterLiveChanged: {
        if (micMeterLive && !_micAcquired) {
            _micAcquired = true;
            MicCavaSource.acquire();
        } else if (!micMeterLive && _micAcquired) {
            _micAcquired = false;
            MicCavaSource.release();
        }
    }
    Component.onDestruction: if (_micAcquired) { _micAcquired = false; MicCavaSource.release(); }
    Connections {
        target: MicCavaSource
        enabled: view.micMeterLive && MicCavaSource.hasCava
        function onLevelsChanged() {
            var src = MicCavaSource.levels;
            var n = src ? src.length : 0;
            if (n <= 0) return;
            var out = [];
            for (var i = 0; i < 4; i++) {
                var a = Math.floor(i * n / 4), b = Math.max(a + 1, Math.floor((i + 1) * n / 4));
                var s = 0;
                for (var j = a; j < b; j++) s += src[j];
                out.push(Math.min(1, s / (b - a)));
            }
            view.micBands = out;
        }
    }

    // ---- Per-app streams (audio_streams.sh / pactl)
    property var streamsList: []
    property bool isUserDragging: false

    Process {
        id: pStreams
        command: ["sh", "-c", Quickshell.env("HOME") + "/.config/panacea/scripts/audio_streams.sh list"]
        stdout: SplitParser {
            onRead: data => {
                if (view.isUserDragging) return;
                try {
                    var parsed = JSON.parse(data.trim());
                    if (Array.isArray(parsed)) view.streamsList = parsed;
                } catch (e) {}
            }
        }
    }
    Timer {
        interval: 1200; repeat: true; running: view.visible
        onTriggered: if (!view.isUserDragging && !pStreams.running) pStreams.running = true
    }
    Process { id: pStreamAction }
    Timer { id: quickRefresh; interval: 160; onTriggered: if (!pStreams.running) pStreams.running = true }

    function setAppVolume(streamId, pct) {
        pStreamAction.command = ["sh", "-c", Quickshell.env("HOME")
            + "/.config/panacea/scripts/audio_streams.sh set-volume " + streamId + " " + pct];
        pStreamAction.running = false;
        pStreamAction.running = true;
    }
    function toggleAppMute(streamId) {
        pStreamAction.command = ["sh", "-c", Quickshell.env("HOME")
            + "/.config/panacea/scripts/audio_streams.sh toggle-mute " + streamId];
        pStreamAction.running = false;
        pStreamAction.running = true;
        quickRefresh.restart();
    }

    function deviceIcon(node) {
        var s = (String(node.nickname || "") + " " + String(node.description || "") + " " + String(node.name || "")).toLowerCase();
        if (s.indexOf("airpod") >= 0 || s.indexOf("headphone") >= 0 || s.indexOf("headset") >= 0
            || s.indexOf("bud") >= 0 || s.indexOf("ear") >= 0 || s.indexOf("bluez") >= 0) return "headphones";
        if (s.indexOf("hdmi") >= 0 || s.indexOf("display") >= 0 || s.indexOf("dp-") >= 0 || s.indexOf("monitor") >= 0) return "monitor";
        return "speaker-high";
    }

    readonly property string bakedDir: "file://" + Quickshell.env("HOME") + "/.local/share/panacea-island/app-icons/"
    function bakedSlug(name, bin, icon) {
        var s = (String(name || "") + " " + String(bin || "") + " " + String(icon || "")).toLowerCase();
        if (s.indexOf("spotify") >= 0) return "spotify-client";
        if (s.indexOf("discord") >= 0 || s.indexOf("vesktop") >= 0 || s.indexOf("webcord") >= 0) return "discord";
        if (s.indexOf("zen") >= 0) return "zen-browser";
        if (s.indexOf("firefox") >= 0) return "firefox";
        if (s.indexOf("chromium") >= 0 || s.indexOf("chrome") >= 0) return "chromium";
        if (s.indexOf("mpv") >= 0) return "mpv";
        if (s.indexOf("boopis") >= 0) return "boopis";
        if (s.indexOf("moonlight") >= 0) return "moonlight";
        if (s.indexOf("obsidian") >= 0) return "obsidian";
        if (s.indexOf("notion") >= 0) return "com-notion-app-desktop";
        if (s.indexOf("figma") >= 0) return "figma";
        if (s.indexOf("claude") >= 0) return "claude-desktop";
        var raw = String(icon || bin || "").toLowerCase().replace(/[^a-z0-9_-]/g, "");
        return raw;
    }

    component Card: PkSquircle {
        property alias body: cardCol.data
        property int pad: 14
        Layout.fillWidth: true
        implicitHeight: cardCol.implicitHeight + pad * 2
        radius: view.t.rSurface
        color: "#000000"
        outlined: true
        strokeColor: view.t.stroke
        ColumnLayout {
            id: cardCol
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: parent.pad }
            spacing: 0
        }
    }

    component CapsuleSlider: Item {
        id: cap
        property real value: 0
        property string icon: "speaker-high"
        property bool muted: false
        property bool compact: false
        property bool showValue: !compact
        signal moved(real v)
        signal iconClicked()
        signal dragChanged(bool active)

        Layout.fillWidth: true
        Layout.preferredHeight: compact ? 28 : 42

        readonly property real shown: Math.max(0, Math.min(1, value))
        readonly property real fillW: muted ? 0 : Math.max(shown > 0.005 ? height : 0, width * shown)

        function setX(px) {
            var r = Math.max(0, Math.min(1, px / Math.max(1, width)));
            cap.moved(r);
        }

        PkSquircle {
            anchors.fill: parent
            radius: height / 2
            color: view.t.track
        }
        // Unfilled layer (light ink on dark track)
        RowLayout {
            x: cap.compact ? 9 : 13
            y: 0
            width: Math.max(0, cap.width - (cap.compact ? 18 : 27))
            height: cap.height
            spacing: 0
            PkIcon {
                sys: view.sys; name: cap.icon; filled: true; size: cap.compact ? 13 : 18
                color: view.t.fg
            }
            Item { Layout.fillWidth: true }
            Text {
                visible: cap.showValue
                text: cap.muted ? "Muted" : Math.round(cap.shown * 100) + "%"
                color: view.t.soft
                font { family: view.t.font; pixelSize: view.t.tCaption; weight: Font.DemiBold; features: { "tnum": 1 } }
            }
        }
        // Filled layer clipped at exact fillW (identical pixel coords, inverse ink on fill)
        PkSquircleClip {
            anchors.fill: parent
            radius: height / 2
            Item {
                anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
                width: cap.fillW
                clip: true
                Rectangle {
                    anchors.fill: parent
                    color: cap.muted ? view.t.faint : view.t.accentFullOn
                }
                RowLayout {
                    x: cap.compact ? 9 : 13
                    y: 0
                    width: Math.max(0, cap.width - (cap.compact ? 18 : 27))
                    height: cap.height
                    spacing: 0
                    PkIcon {
                        sys: view.sys; name: cap.icon; filled: true; size: cap.compact ? 13 : 18
                        color: view.t.accentFullInk
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        visible: cap.showValue
                        text: cap.muted ? "Muted" : Math.round(cap.shown * 100) + "%"
                        color: view.t.accentFullInk
                        font { family: view.t.font; pixelSize: view.t.tCaption; weight: Font.DemiBold; features: { "tnum": 1 } }
                    }
                }
            }
        }
        MouseArea {
            id: capMa
            anchors.fill: parent
            hoverEnabled: true
            preventStealing: true
            cursorShape: Qt.PointingHandCursor
            property bool dragged: false
            property real startX: 0
            onPressed: m => {
                startX = m.x;
                dragged = false;
                if (m.x > cap.height) {
                    dragged = true;
                    cap.dragChanged(true);
                    cap.setX(m.x);
                }
            }
            onPositionChanged: m => {
                if (!pressed) return;
                if (!dragged && Math.abs(m.x - startX) > 4) {
                    dragged = true;
                    cap.dragChanged(true);
                }
                if (dragged) cap.setX(m.x);
            }
            onReleased: m => {
                if (!dragged && m.x <= cap.height) cap.iconClicked();
                if (dragged) cap.dragChanged(false);
                dragged = false;
            }
            onCanceled: {
                if (dragged) cap.dragChanged(false);
                dragged = false;
            }
        }
    }

    ColumnLayout {
        id: col
        width: parent.width
        spacing: 12

        PkHeader {
            Layout.fillWidth: true
            sys: view.sys
            back: true
            title: "Sound"
            sub: view.sinkLabel
            onBackClicked: view.goBack()
        }

        // ---- OUTPUT CARD
        Card {
            pad: 14
            body: [
                ColumnLayout {
                    Layout.fillWidth: true; spacing: 10
                    Text {
                        text: "Output"; color: view.t.fg
                        font { family: view.t.font; pixelSize: view.t.tBody; weight: Font.DemiBold }
                    }
                    CapsuleSlider {
                        id: masterVol
                        property real held: -1
                        readonly property real liveV: view.sinkAudio ? Math.max(0, Math.min(1, view.sinkAudio.volume)) : 0
                        value: held >= 0 ? held : liveV
                        muted: !view.sinkAudio || view.sinkAudio.muted
                        icon: muted || value < 0.01 ? "speaker-x" : value < 0.45 ? "speaker-low" : "speaker-high"
                        onMoved: v => {
                            held = v; holdT.restart();
                            if (view.sinkAudio) {
                                if (view.sinkAudio.muted) view.sinkAudio.muted = false;
                                view.sinkAudio.volume = v;
                            }
                        }
                        onIconClicked: if (view.sinkAudio) view.sinkAudio.muted = !view.sinkAudio.muted
                        Timer { id: holdT; interval: 320; onTriggered: masterVol.held = -1 }
                    }
                    Rectangle { Layout.fillWidth: true; height: 1; color: view.t.divider }
                    ColumnLayout {
                        Layout.fillWidth: true; spacing: 4
                        Repeater {
                            model: view.sys.audioSinks
                            PkSquircle {
                                id: dev
                                required property var modelData
                                readonly property bool active: Pipewire.defaultAudioSink === dev.modelData
                                Layout.fillWidth: true; Layout.preferredHeight: 42; radius: view.t.rControl
                                color: dev.active ? view.t.selected : (devMa.containsMouse ? view.t.hover : "transparent")
                                Behavior on color { ColorAnimation { duration: view.t.dFast } }
                                RowLayout {
                                    anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10; spacing: 10
                                    PkIcon {
                                        sys: view.sys; name: view.deviceIcon(dev.modelData); size: 18; filled: dev.active
                                        color: dev.active ? view.t.accentFull : view.t.soft
                                    }
                                    ColumnLayout {
                                        Layout.fillWidth: true; spacing: 0
                                        Text {
                                            Layout.fillWidth: true; elide: Text.ElideRight
                                            text: String(dev.modelData.nickname || dev.modelData.description || dev.modelData.name || "Output")
                                            color: view.t.fg
                                            font { family: view.t.font; pixelSize: view.t.tLabel; weight: dev.active ? Font.DemiBold : Font.Normal }
                                        }
                                        Text {
                                            visible: dev.active
                                            text: "Active"; color: view.t.muted
                                            font { family: view.t.font; pixelSize: 10 }
                                        }
                                    }
                                    PkIcon { visible: dev.active; sys: view.sys; name: "check"; size: 16; color: view.t.accentFull }
                                }
                                MouseArea {
                                    id: devMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: view.sys.setSink(dev.modelData)
                                }
                            }
                        }
                        Text {
                            visible: view.sys.audioSinks.length === 0
                            Layout.fillWidth: true; Layout.topMargin: 4; Layout.bottomMargin: 4
                            horizontalAlignment: Text.AlignHCenter; text: "No output devices"
                            color: view.t.muted; font { family: view.t.font; pixelSize: view.t.tCaption }
                        }
                    }
                }
            ]
        }

        // ---- MICROPHONE CARD
        Card {
            visible: !!view.sourceAudio
            pad: 14
            body: [
                ColumnLayout {
                    Layout.fillWidth: true; spacing: 10
                    RowLayout {
                        Layout.fillWidth: true; spacing: 8
                        Text {
                            text: "Microphone"; color: view.t.fg
                            font { family: view.t.font; pixelSize: view.t.tBody; weight: Font.DemiBold }
                        }
                        Item { Layout.fillWidth: true }
                        Row {
                            visible: !view.sourceMuted
                            spacing: 2.5
                            Repeater {
                                model: 4
                                Rectangle {
                                    required property int index
                                    width: 2.5; radius: 1.25; color: "#FF9F0A"
                                    anchors.verticalCenter: parent.verticalCenter
                                    readonly property real lv: Math.pow(Math.min(1, view.micBands[index] || 0), 0.6)
                                    height: Math.max(4, Math.round(lv * 14))
                                    Behavior on height { NumberAnimation { duration: view.still ? 0 : 120; easing.type: Easing.BezierSpline; easing.bezierCurve: PkMotion.curve } }
                                }
                            }
                        }
                        Text {
                            text: view.sourceMuted ? "Muted" : "Live"
                            color: view.sourceMuted ? view.t.muted : "#FF9F0A"
                            font { family: view.t.font; pixelSize: 10; weight: Font.Bold }
                        }
                    }
                    RowLayout {
                        Layout.fillWidth: true; spacing: 8
                        CapsuleSlider {
                            id: micSl
                            property real held: -1
                            readonly property real liveV: view.sourceAudio ? Math.max(0, Math.min(1, view.sourceAudio.volume)) : 0
                            value: held >= 0 ? held : liveV
                            muted: view.sourceMuted
                            icon: view.sourceMuted ? "microphone-slash" : "microphone"
                            onMoved: v => {
                                held = v; micHold.restart();
                                if (view.sourceAudio) {
                                    if (view.sourceAudio.muted) view.sourceAudio.muted = false;
                                    view.sourceAudio.volume = v;
                                }
                            }
                            onIconClicked: if (view.sourceAudio) view.sourceAudio.muted = !view.sourceAudio.muted
                            Timer { id: micHold; interval: 320; onTriggered: micSl.held = -1 }
                        }
                        PkSquircle {
                            Layout.preferredWidth: 42; Layout.preferredHeight: 42; radius: 21
                            color: micMuteMa.containsMouse ? view.t.controlHover : view.t.control
                            Behavior on color { ColorAnimation { duration: view.t.dFast } }
                            PkIcon {
                                anchors.centerIn: parent; sys: view.sys
                                name: view.sourceMuted ? "microphone-slash" : "microphone"
                                size: 17; color: view.sourceMuted ? view.t.accentText : view.t.fg
                            }
                            MouseArea {
                                id: micMuteMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: if (view.sourceAudio) view.sourceAudio.muted = !view.sourceAudio.muted
                            }
                        }
                    }
                }
            ]
        }

        // ---- APPLICATIONS CARD (real baked app icons + compact capsule sliders)
        Card {
            pad: 14
            body: [
                ColumnLayout {
                    Layout.fillWidth: true; spacing: 8
                    Text {
                        text: "Applications"; color: view.t.fg
                        font { family: view.t.font; pixelSize: view.t.tBody; weight: Font.DemiBold }
                    }
                    Repeater {
                        model: view.streamsList
                        RowLayout {
                            id: appRow
                            required property var modelData
                            property int volPct: modelData.volume_pct !== undefined ? modelData.volume_pct : Math.round((modelData.volume || 1.0) * 100)
                            property bool muted: !!modelData.muted
                            readonly property string slug: view.bakedSlug(modelData.name, modelData.binary, modelData.icon)

                            Layout.fillWidth: true; Layout.preferredHeight: 36; spacing: 10

                            Item {
                                Layout.preferredWidth: 30; Layout.preferredHeight: 30
                                Image {
                                    id: appImg
                                    anchors.fill: parent
                                    source: appRow.slug ? (view.bakedDir + appRow.slug + ".png") : ""
                                    sourceSize: Qt.size(64, 64)
                                    fillMode: Image.PreserveAspectFit
                                    smooth: true; mipmap: true
                                    opacity: appRow.muted ? 0.5 : 1.0
                                    visible: status === Image.Ready
                                }
                                PkSquircle {
                                    anchors.fill: parent; radius: 8; color: view.t.control
                                    visible: appImg.status !== Image.Ready
                                    PkIcon {
                                        anchors.centerIn: parent; sys: view.sys; name: "speaker-high"; size: 15
                                        color: appRow.muted ? view.t.muted : view.t.soft
                                    }
                                }
                            }
                            Text {
                                Layout.preferredWidth: 74; elide: Text.ElideRight
                                text: appRow.modelData.name || appRow.modelData.binary || "Audio"
                                color: appRow.muted ? view.t.muted : view.t.fg
                                font { family: view.t.font; pixelSize: view.t.tLabel; weight: Font.Medium }
                            }
                            CapsuleSlider {
                                value: Math.min(1, appRow.volPct / 100)
                                muted: appRow.muted
                                compact: true
                                icon: appRow.muted || appRow.volPct < 1 ? "speaker-x" : appRow.volPct < 45 ? "speaker-low" : "speaker-high"
                                onDragChanged: active => { view.isUserDragging = active; }
                                onMoved: v => {
                                    var pct = Math.round(v * 100);
                                    appRow.volPct = pct;
                                    if (appRow.muted && pct > 0) {
                                        appRow.muted = false;
                                        view.toggleAppMute(appRow.modelData.id);
                                    }
                                    view.setAppVolume(appRow.modelData.id, pct);
                                }
                                onIconClicked: {
                                    appRow.muted = !appRow.muted;
                                    view.toggleAppMute(appRow.modelData.id);
                                }
                            }
                            Text {
                                Layout.preferredWidth: 36; horizontalAlignment: Text.AlignRight
                                text: appRow.muted ? "Mute" : appRow.volPct + "%"
                                color: appRow.muted ? view.t.muted : view.t.soft
                                font { family: view.t.font; pixelSize: 10; features: { "tnum": 1 } }
                            }
                        }
                    }
                    Text {
                        visible: view.streamsList.length === 0
                        Layout.fillWidth: true; Layout.topMargin: 4; Layout.bottomMargin: 4
                        horizontalAlignment: Text.AlignHCenter; text: "No active audio apps"
                        color: view.t.muted; font { family: view.t.font; pixelSize: view.t.tCaption }
                    }
                }
            ]
        }
    }
}
