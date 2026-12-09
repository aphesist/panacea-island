import QtQuick

// Alcove-style Media / Spotify compact pill + expanded card (SYSTEM.md sections 5 & 10 O3).
Item {
    id: im
    property var sys
    readonly property var t: sys.pk
    readonly property var p: sys.player
    readonly property bool still: !!sys.noMotion
    property bool cardOpen: false
    property bool active: false

    PkAlbumColor { id: dom; sys: im.sys; source: im.sys.mediaArt || "" }
    readonly property color accentColor: (sys && sys.cfg && sys.cfg.spotifyAlbumAccent === false) ? t.accentSubtle : dom.color
    readonly property bool compactPill: !!(sys && sys.cfg && (sys.cfg.spotifyPillStyle || "art") === "compact")

    readonly property real h: sys.pillH
    readonly property real artD: 26
    readonly property real artPad: (h - artD) / 2
    readonly property real labelX: artPad + artD + 8
    readonly property string title: p ? String(p.trackTitle || "") : ""
    readonly property string artist: p ? String(p.trackArtist || "") : ""
    readonly property string album: p ? String(p.trackAlbum || "") : ""
    readonly property string subCard: [artist, album].filter(function (x) { return x; }).join(" · ")
    readonly property bool playing: !!(p && p.isPlaying)

    readonly property real pillNaturalW: compactPill
        ? Math.ceil(artPad + artD + 14 + 18 + Math.round(h / 2))
        : Math.ceil(labelX + titleNat.advanceWidth + (artist ? 6 + artistNat.advanceWidth : 0) + 12 + (h / 2 + 9))
    readonly property real pillW: compactPill ? Math.max(96, pillNaturalW) : Math.max(240, Math.min(360, pillNaturalW))
    implicitWidth: cardOpen ? 440 : Math.round(pillW / 2) * 2
    implicitHeight: cardOpen ? 155 : h

    // ---- shared live spectrum (only acquired while visible and playing)
    readonly property bool waveLive: im.active && im.visible && im.playing && !im.still
    property bool _cavaOn: false
    property var bars4: [0.55, 1.0, 0.70, 0.40]
    property var bars5: [0.45, 0.85, 1.0, 0.68, 0.42]
    onWaveLiveChanged: {
        if (waveLive && !_cavaOn) {
            _cavaOn = true;
            CavaSource.acquire();
            if (CavaSource.hasCava) sampleCava(CavaSource.levels);
        } else if (!waveLive && _cavaOn) {
            _cavaOn = false;
            CavaSource.release();
        }
    }
    Component.onDestruction: if (_cavaOn) { _cavaOn = false; CavaSource.release(); }

    function sampleN(src, k) {
        var n = src ? src.length : 0;
        var out = [];
        for (var i = 0; i < k; i++) {
            if (n <= 0) { out.push(0.25); continue; }
            var a = Math.floor(i * n / k), b = Math.max(a + 1, Math.floor((i + 1) * n / k));
            var s = 0;
            for (var j = a; j < b; j++) s += src[j];
            out.push(Math.min(1, s / (b - a)));
        }
        return out;
    }
    function sampleCava(src) {
        im.bars4 = sampleN(src, 4);
        im.bars5 = sampleN(src, 5);
    }
    Connections {
        target: CavaSource
        enabled: im.waveLive && CavaSource.hasCava
        function onLevelsChanged() { im.sampleCava(CavaSource.levels); }
    }

    function fmt(sec) {
        var s = Math.max(0, Math.floor(sec || 0));
        var h = Math.floor(s / 3600), m = Math.floor((s % 3600) / 60), r = s % 60;
        return (h > 0 ? h + ":" + (m < 10 ? "0" : "") : "") + m + ":" + (r < 10 ? "0" : "") + r;
    }

    TextMetrics { id: titleNat; text: im.title; font: pTitle.font }
    TextMetrics { id: artistNat; text: im.artist; font: pArtist.font }

    // Scroll anywhere on the media pill/card changes system volume
    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        property real acc: 0
        onWheel: w => {
            var a = im.sys.sinkAudio;
            if (!a) return;
            acc += w.angleDelta.y;
            var step = (acc / 120) | 0;
            if (!step) step = Math.abs(acc) >= 36 ? (acc > 0 ? 1 : -1) : 0;
            if (!step) return;
            acc = 0;
            if (a.muted) a.muted = false;
            a.volume = Math.max(0, Math.min(1, Math.round((a.volume + step * 0.04) * 100) / 100));
        }
    }

    // ---- COMPACT PILL
    Item {
        id: pill
        width: parent.width; height: im.h
        readonly property real room: Math.max(0, Math.min(1, (im.width - 210) / 30))
                                   * Math.max(0, Math.min(1, (im.h + 16 - im.height) / 16))
        opacity: !im.cardOpen ? room * room : 0
        visible: opacity > 0.01
        enabled: !im.cardOpen && im.active

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: im.sys.mediaCardOpen = true
        }
        HoverHandler {
            enabled: im.active && !im.cardOpen && !!(im.sys && im.sys.cfg && im.sys.cfg.spotifyHoverCard)
            onHoveredChanged: if (hovered) im.sys.mediaCardOpen = true
        }

        PkSquircle {
            x: im.artPad; anchors.verticalCenter: parent.verticalCenter
            width: im.artD; height: im.artD; radius: 8; color: im.t.surface
            PkRoundImage {
                id: pArt
                sys: im.sys; anchors.fill: parent; radius: 8
                source: im.sys.mediaArt || ""; sourceSize: Qt.size(52, 52)
                visible: status === Image.Ready
            }
            PkIcon {
                sys: im.sys; anchors.centerIn: parent; visible: pArt.status !== Image.Ready
                name: "music-note"; filled: true; size: 14; color: im.t.muted
            }
        }

        Item {
            visible: !im.compactPill
            x: im.labelX; anchors.verticalCenter: parent.verticalCenter
            width: Math.max(0, pWave.x - 10 - x); height: pTitle.implicitHeight
            clip: true
            Text {
                id: pTitle
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(implicitWidth, parent.width)
                text: im.title; color: im.t.fg; elide: Text.ElideRight
                font { family: im.t.font; pixelSize: im.t.tLabel; weight: Font.Bold }
            }
            Text {
                id: pArtist
                visible: im.artist !== "" && pTitle.width + 6 < parent.width
                x: pTitle.width + 6; width: Math.max(0, parent.width - x)
                anchors.verticalCenter: parent.verticalCenter
                text: im.artist; color: im.t.soft; elide: Text.ElideRight
                font { family: im.t.font; pixelSize: im.t.tLabel }
            }
        }

        Row {
            id: pWave
            x: parent.width - Math.round(im.h / 2) - 9
            anchors.verticalCenter: parent.verticalCenter
            width: 18; height: 14; spacing: 2
            Repeater {
                model: 4
                Rectangle {
                    required property int index
                    anchors.verticalCenter: parent.verticalCenter
                    width: 3; radius: 1.5
                    color: im.accentColor
                    readonly property real lv: Math.pow(Math.min(1, im.bars4[index] || 0), 0.6)
                    height: im.playing ? Math.max(3, Math.round(lv * 14)) : 3
                    opacity: im.playing ? 1 : 0.55
                    Behavior on height { NumberAnimation { duration: im.still ? 0 : 120; easing.type: Easing.BezierSpline; easing.bezierCurve: PkMotion.curve } }
                }
            }
        }
    }

    // ---- EXPANDED CARD (W = 440, H = 155, SYSTEM.md section 5)
    Item {
        id: card
        anchors.fill: parent
        readonly property real room: Math.max(0, Math.min(1, (im.height - im.h - 10) / 30))
        opacity: im.cardOpen ? room : 0
        visible: opacity > 0.01
        enabled: im.cardOpen && im.active

        // Clicking empty card space collapses back to the pill
        MouseArea {
            anchors.fill: parent
            z: 0
            onClicked: im.sys.mediaCardOpen = false
        }

        PkSquircle {
            id: cArtBox
            x: 10; y: 10; width: 56; height: 56; radius: 22; color: im.t.surface
            property real artScale: 1
            property string lastTrack: im.title
            Connections {
                target: im
                function onTitleChanged() {
                    if (im.title !== cArtBox.lastTrack) {
                        cArtBox.lastTrack = im.title;
                        if (!im.still) artSettle.restart();
                    }
                }
            }
            NumberAnimation { id: artSettle; target: cArtBox; property: "artScale"; from: 0.96; to: 1.0; duration: 200; easing.type: Easing.BezierSpline; easing.bezierCurve: PkMotion.soft }
            scale: artScale
            PkRoundImage {
                id: cArt
                sys: im.sys; anchors.fill: parent; radius: 22
                source: im.sys.mediaArt || ""; sourceSize: Qt.size(112, 112)
                visible: status === Image.Ready
            }
            PkIcon {
                sys: im.sys; anchors.centerIn: parent; visible: cArt.status !== Image.Ready
                name: "music-note"; filled: true; size: 24; color: im.t.muted
            }
            PkHoverWash { sys: im.sys; radius: 22; hovered: cArtMa.containsMouse }
            MouseArea {
                id: cArtMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                onClicked: { im.sys.mediaCardOpen = false; im.sys.togglePage("main"); }
            }
        }

        Text {
            x: 76; y: 19; width: cWave.x - 12 - 76
            text: im.title; color: im.t.fg; elide: Text.ElideRight
            font { family: im.t.font; pixelSize: im.t.tEmph; weight: Font.Bold }
        }
        Text {
            x: 76; y: 39; width: cWave.x - 12 - 76
            text: im.subCard; color: im.t.soft; elide: Text.ElideRight
            font { family: im.t.font; pixelSize: im.t.tLabel }
        }

        // 5-bar waveform: 3w / gap 3 / 20h -> width 27, right edge W - 20, centred on art centre y (38)
        Row {
            id: cWave
            x: card.width - 20 - width
            y: 10 + (56 - height) / 2
            width: 27; height: 20; spacing: 3
            Repeater {
                model: 5
                Rectangle {
                    required property int index
                    anchors.verticalCenter: parent.verticalCenter
                    width: 3; radius: 1.5
                    color: im.accentColor
                    readonly property real lv: Math.pow(Math.min(1, im.bars5[index] || 0), 0.6)
                    height: im.playing ? Math.max(4, Math.round(lv * 20)) : 4
                    opacity: im.playing ? 1 : 0.55
                    Behavior on height { NumberAnimation { duration: im.still ? 0 : 120; easing.type: Easing.BezierSpline; easing.bezierCurve: PkMotion.curve } }
                }
            }
        }

        // Progress bar at y = 78, edge 20, height 4 (hover knob 12)
        property real pos: 0
        readonly property real dur: im.p ? Math.max(0, im.p.length) : 0
        readonly property bool canSeek: !!(im.p && dur > 0 && im.p.positionSupported && im.p.canSeek)
        readonly property real frac: dur > 0 ? Math.max(0, Math.min(1, (scrubMa.pressed ? scrubMa.at : pos) / dur)) : 0
        Timer {
            interval: 500; repeat: true; triggeredOnStart: true
            running: card.visible && im.active && !!im.p && (im.playing || scrubMa.pressed)
            onTriggered: if (im.p && !scrubMa.pressed) { im.p.positionChanged(); card.pos = im.p.position; }
        }
        onVisibleChanged: if (visible && im.p) { im.p.positionChanged(); pos = im.p.position; }
        Connections {
            target: im.p; ignoreUnknownSignals: true
            function onTrackTitleChanged() { card.pos = 0; }
        }

        Item {
            id: trackBar
            x: 20; y: 78; width: card.width - 40; height: 4
            Rectangle { anchors.fill: parent; radius: 2; color: im.t.track }
            Rectangle { width: parent.width * card.frac; height: 4; radius: 2; color: im.accentColor }
            Rectangle {
                visible: scrubMa.containsMouse || scrubMa.pressed
                width: 12; height: 12; radius: 6; color: im.t.fg
                x: Math.max(0, Math.min(parent.width - 12, parent.width * card.frac - 6))
                anchors.verticalCenter: parent.verticalCenter
            }
            MouseArea {
                id: scrubMa
                anchors.fill: parent; anchors.topMargin: -8; anchors.bottomMargin: -8
                enabled: card.canSeek; hoverEnabled: true; cursorShape: card.canSeek ? Qt.PointingHandCursor : Qt.ArrowCursor
                preventStealing: true
                property real at: 0
                function pick(mx) { at = Math.max(0, Math.min(1, mx / width)) * card.dur; }
                onPressed: m => pick(m.x)
                onPositionChanged: m => { if (pressed) pick(m.x); }
                onReleased: { if (card.canSeek && im.p) { im.p.position = at; card.pos = at; } }
            }
        }

        Text {
            x: 20; y: 86
            text: card.dur > 0 ? im.fmt(scrubMa.pressed ? scrubMa.at : card.pos) : ""
            color: im.t.muted; font { family: im.t.font; pixelSize: im.t.tCaption; features: { "tnum": 1 } }
        }
        Text {
            x: card.width - 20 - implicitWidth; y: 86
            text: card.dur > 0 ? im.fmt(card.dur) : ""
            color: im.t.muted; font { family: im.t.font; pixelSize: im.t.tCaption; features: { "tnum": 1 } }
        }

        // Controls row: y = 109..145 (height 36)
        Item {
            y: 109; width: parent.width; height: 36
            readonly property real cx: width / 2

            Item {
                x: parent.cx - 56 - 18; width: 36; height: 36
                PkHoverWash { sys: im.sys; radius: 18; hovered: prevMa.containsMouse && enabled }
                scale: prevMa.pressed ? 0.97 : 1
                Behavior on scale { NumberAnimation { duration: im.still ? 0 : im.t.dFast } }
                PkIcon { sys: im.sys; anchors.centerIn: parent; name: "skip-back"; filled: true; size: 20; color: im.p && im.p.canGoPrevious ? im.t.fg : im.t.faint }
                MouseArea { id: prevMa; anchors.fill: parent; hoverEnabled: true; enabled: !!(im.p && im.p.canGoPrevious); cursorShape: Qt.PointingHandCursor; onClicked: im.p.previous() }
            }

            Rectangle {
                x: parent.cx - 18; width: 36; height: 36; radius: 18
                color: playMa.containsMouse ? Qt.darker(im.t.on, 1.05) : im.t.on
                Behavior on color { ColorAnimation { duration: im.still ? 0 : im.t.dFast } }
                scale: playMa.pressed ? 0.97 : 1
                Behavior on scale { NumberAnimation { duration: im.still ? 0 : im.t.dFast } }
                PkIcon { sys: im.sys; anchors.centerIn: parent; name: im.playing ? "pause" : "play"; filled: true; size: 20; color: im.t.onInk }
                MouseArea { id: playMa; anchors.fill: parent; hoverEnabled: true; enabled: !!im.p; cursorShape: Qt.PointingHandCursor; onClicked: if (im.p) im.p.togglePlaying() }
            }

            Item {
                x: parent.cx + 56 - 18; width: 36; height: 36
                PkHoverWash { sys: im.sys; radius: 18; hovered: nextMa.containsMouse && enabled }
                scale: nextMa.pressed ? 0.97 : 1
                Behavior on scale { NumberAnimation { duration: im.still ? 0 : im.t.dFast } }
                PkIcon { sys: im.sys; anchors.centerIn: parent; name: "skip-forward"; filled: true; size: 20; color: im.p && im.p.canGoNext ? im.t.fg : im.t.faint }
                MouseArea { id: nextMa; anchors.fill: parent; hoverEnabled: true; enabled: !!(im.p && im.p.canGoNext); cursorShape: Qt.PointingHandCursor; onClicked: im.p.next() }
            }
        }
    }
}
