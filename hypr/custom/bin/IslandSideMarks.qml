import QtQuick
import QtQuick.Effects

// Panacea - persistent floating side marks (SYSTEM.md section 6, fixes D21/D23/D24).
// Right of the island: 12 px red dot for recording/share/dictation (or optional green camera dot).
// Left of the island: 18x14 gold #FF9F0A live 4-bar waveform for microphone/call audio.
Item {
    id: sm
    property var sys
    required property Item capsule
    readonly property var t: sys.pk
    readonly property bool still: !!sys.noMotion
    readonly property real h: sys.pillH
    readonly property real g: (sys.notchOn ? capsule.flareR : 0) + 8
    readonly property bool allow: !sys.wallsOpen && capsule.visible && !sys.pillSide
    readonly property alias rightHit: rightSlot
    readonly property alias leftHit: leftSlot

    anchors.fill: parent

    // ---- right mark: screen recording / screen share / voice dictation / optional camera
    readonly property bool rightRec: sm.allow && (sys.recActive || sys.privacyShare || sys.voxActive)
    readonly property bool rightPaused: sys.recActive && sys.recPaused && !sys.privacyShare && !sys.voxActive
    readonly property bool rightCam: sm.allow && !rightRec && sys.privacyCam
    readonly property bool rightActive: rightRec || rightCam
    readonly property color rightTargetColor: rightPaused ? t.muted
                                            : rightRec ? t.accent
                                            : Qt.color(sys.cfg.cameraDotColor || "#30D158")
    property color rightColor: t.accent
    onRightActiveChanged: if (rightActive) rightColor = rightTargetColor
    onRightTargetColorChanged: if (rightActive) rightColor = rightTargetColor

    readonly property string rightLabel: sys.recActive ? sys.recTimeText
                                       : sys.privacyShare ? "Sharing"
                                       : sys.voxActive ? "Voice"
                                       : "Camera"
    property real breathA: 1.0
    SequentialAnimation on breathA {
        running: rightSlot.visible && sm.rightActive && !sm.rightPaused && !sm.still
        loops: Animation.Infinite
        onRunningChanged: if (!running) sm.breathA = 1.0
        NumberAnimation { to: 0.84; duration: 600; easing.type: Easing.InOutSine }
        PauseAnimation { duration: 250 }
        NumberAnimation { to: 1.0; duration: 600; easing.type: Easing.InOutSine }
        PauseAnimation { duration: 250 }
    }

    Item {
        id: rightSlot
        readonly property real baseX: Math.min(sm.width - 8 - sm.h, sm.capsule.x + sm.capsule.width + sm.g)
        property real xSlide: sm.rightActive ? 0 : -12
        Behavior on xSlide { NumberAnimation { duration: sm.still ? 0 : PkMotion.ms; easing.type: Easing.BezierSpline; easing.bezierCurve: PkMotion.curve } }
        x: baseX + xSlide
        y: sm.capsule.y
        width: sm.h; height: sm.h
        opacity: sm.rightActive ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: sm.still ? 0 : sm.t.dBase; easing.type: Easing.BezierSpline; easing.bezierCurve: PkMotion.soft } }
        visible: opacity > 0.005

        Item {
            id: rightDotWrap
            anchors.centerIn: parent
            width: 12; height: 12
            opacity: sm.breathA
            scale: sm.rightActive ? (rightMa.containsMouse ? 1.15 : 1.0) : 0.4
            Behavior on scale { NumberAnimation { duration: sm.still ? 0 : (rightMa.containsMouse ? sm.t.dFast : PkMotion.ms); easing.type: Easing.BezierSpline; easing.bezierCurve: PkMotion.curve } }
            layer.enabled: true
            layer.effect: MultiEffect {
                shadowEnabled: true; shadowColor: "#000000"
                shadowOpacity: 0.6; shadowBlur: 0.55
                shadowHorizontalOffset: 0; shadowVerticalOffset: 0
            }
            Rectangle {
                anchors.fill: parent
                radius: 6
                color: sm.rightColor
            }
        }

        // hover label on outer right
        Item {
            x: sm.h + 4; anchors.verticalCenter: parent.verticalCenter
            width: rLbl.implicitWidth; height: rLbl.implicitHeight
            opacity: rightMa.containsMouse && sm.rightActive && sm.rightLabel !== "" ? 1 : 0
            visible: opacity > 0.01
            Behavior on opacity { NumberAnimation { duration: sm.still ? 0 : sm.t.dFast } }
            Text {
                id: rLbl
                text: sm.rightLabel; color: sm.t.fg
                font { family: sm.t.font; pixelSize: sm.t.tLabel; weight: Font.Bold; features: { "tnum": 1 } }
            }
            Loader {
                active: parent.visible
                anchors.fill: parent
                sourceComponent: MultiEffect {
                    source: rLbl; shadowEnabled: true; shadowColor: "#000000"
                    shadowOpacity: 0.75; shadowBlur: 0.5; shadowHorizontalOffset: 0; shadowVerticalOffset: 0
                }
            }
        }

        MouseArea {
            id: rightMa
            anchors.fill: parent
            enabled: sm.rightActive
            hoverEnabled: true
            cursorShape: (sys.recActive || sys.privacyShare) ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: if (sys.recActive || sys.privacyShare) sys.togglePage("record")
        }
    }

    // ---- left mark: microphone / active voice call (#FF9F0A live 4-bar waveform)
    readonly property bool leftActive: sm.allow && sm.sys.privacyMic
    readonly property bool leftMuted: sm.sys.privacyMicMuted || sm.still
    readonly property bool waveLive: leftSlot.visible && leftActive && !leftMuted
    property bool _micAcquired: false
    property var bands: [0.22, 0.22, 0.22, 0.22]

    onWaveLiveChanged: {
        if (waveLive && !_micAcquired) {
            _micAcquired = true;
            MicCavaSource.acquire();
            if (MicCavaSource.hasCava) sampleMic(MicCavaSource.levels);
        } else if (!waveLive && _micAcquired) {
            _micAcquired = false;
            MicCavaSource.release();
        }
    }
    Component.onDestruction: if (_micAcquired) { _micAcquired = false; MicCavaSource.release(); }

    function sampleMic(src) {
        var n = src ? src.length : 0;
        if (n <= 0) return;
        var out = [];
        for (var i = 0; i < 4; i++) {
            var a = Math.floor(i * n / 4), b = Math.max(a + 1, Math.floor((i + 1) * n / 4));
            var s = 0;
            for (var j = a; j < b; j++) s += src[j];
            out.push(Math.min(1, s / (b - a)));
        }
        sm.bands = out;
    }
    Connections {
        target: MicCavaSource
        enabled: sm.waveLive && MicCavaSource.hasCava
        function onLevelsChanged() { sm.sampleMic(MicCavaSource.levels); }
    }

    function fmtDur(sec) {
        sec = Math.max(0, Math.floor(sec));
        return Math.floor(sec / 60) + ":" + ("0" + (sec % 60)).slice(-2);
    }
    property int _secTick: 0
    Timer {
        interval: 1000; repeat: true
        running: leftSlot.visible && leftMa.containsMouse && sys.discord && sys.discord.inCall
        onTriggered: sm._secTick++
    }
    readonly property string leftLabel: {
        void sm._secTick;
        // muted wins over the call timer. leftMuted also means "no motion", which is not muted.
        if (sm.sys.privacyMicMuted) return "Muted";
        var since = 0;
        if (sys.discord) since = sys.discord.callSince || sys.discord.since || 0;
        if (sys.discord && sys.discord.inCall && since > 0)
            return sm.fmtDur((Date.now() - since) / 1000);
        return "Mic";
    }

    Item {
        id: leftSlot
        readonly property real baseX: Math.max(8, sm.capsule.x - sm.g - sm.h)
        property real xSlide: sm.leftActive ? 0 : 12
        Behavior on xSlide { NumberAnimation { duration: sm.still ? 0 : PkMotion.ms; easing.type: Easing.BezierSpline; easing.bezierCurve: PkMotion.curve } }
        x: baseX + xSlide
        y: sm.capsule.y
        width: sm.h; height: sm.h
        opacity: sm.leftActive ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: sm.still ? 0 : sm.t.dBase; easing.type: Easing.BezierSpline; easing.bezierCurve: PkMotion.soft } }
        visible: opacity > 0.005

        Item {
            id: waveWrap
            anchors.centerIn: parent
            width: 18; height: 14
            scale: sm.leftActive ? (leftMa.containsMouse ? 1.15 : 1.0) : 0.4
            Behavior on scale { NumberAnimation { duration: sm.still ? 0 : (leftMa.containsMouse ? sm.t.dFast : PkMotion.ms); easing.type: Easing.BezierSpline; easing.bezierCurve: PkMotion.curve } }
            layer.enabled: true
            layer.effect: MultiEffect {
                shadowEnabled: true; shadowColor: "#000000"
                shadowOpacity: 0.6; shadowBlur: 0.55
                shadowHorizontalOffset: 0; shadowVerticalOffset: 0
            }
            Row {
                anchors.centerIn: parent; spacing: 2; height: 14
                Repeater {
                    model: 4
                    Rectangle {
                        required property int index
                        anchors.verticalCenter: parent.verticalCenter
                        width: 3; radius: 1.5
                        color: "#FF9F0A"
                        readonly property real lv: sm.leftMuted ? 0 : Math.pow(Math.min(1, sm.bands[index] || 0), 0.6)
                        readonly property bool liveBar: sm.leftActive && !sm.leftMuted && lv > 0.04
                        height: liveBar ? Math.max(3, Math.round(lv * 14)) : 3
                        opacity: sm.leftMuted ? 0.6 : 1.0
                        Behavior on height { NumberAnimation { duration: sm.still ? 0 : 120; easing.type: Easing.BezierSpline; easing.bezierCurve: PkMotion.curve } }
                        Behavior on opacity { NumberAnimation { duration: sm.still ? 0 : sm.t.dFast } }
                    }
                }
            }
        }

        // hover label on outer left
        Item {
            x: -lLbl.implicitWidth - 4; anchors.verticalCenter: parent.verticalCenter
            width: lLbl.implicitWidth; height: lLbl.implicitHeight
            opacity: leftMa.containsMouse && sm.leftActive && sm.leftLabel !== "" ? 1 : 0
            visible: opacity > 0.01
            Behavior on opacity { NumberAnimation { duration: sm.still ? 0 : sm.t.dFast } }
            Text {
                id: lLbl
                text: sm.leftLabel; color: sm.t.fg
                font { family: sm.t.font; pixelSize: sm.t.tLabel; weight: Font.Bold; features: { "tnum": 1 } }
            }
            Loader {
                active: parent.visible
                anchors.fill: parent
                sourceComponent: MultiEffect {
                    source: lLbl; shadowEnabled: true; shadowColor: "#000000"
                    shadowOpacity: 0.75; shadowBlur: 0.5; shadowHorizontalOffset: 0; shadowVerticalOffset: 0
                }
            }
        }

        MouseArea {
            id: leftMa
            anchors.fill: parent
            enabled: sm.leftActive
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                if (sys.discord && sys.discord.inCall) sys.togglePage("discord");
                else sys.togglePage("audio");
            }
        }
    }
}
