import QtQuick
import QtQuick.Layouts

// Compact album cover + live album-coloured audio wave (no text) shown on the right side
// of the normal collapsed island while media plays. Clicking opens the expanded media card.
Item {
    id: badge
    property var sys
    property bool hostVisible: true
    readonly property var t: sys.pk
    readonly property bool still: !!sys.noMotion
    readonly property bool playing: !!(sys && sys.mediaActive && sys.player && sys.player.isPlaying)
    readonly property bool shown: !!(sys && sys.cfg && sys.cfg.featPlayer && sys.cfg.spotifyIdleBadge && playing)

    visible: shown
    implicitWidth: shown ? row.implicitWidth : 0
    implicitHeight: 24
    Layout.preferredWidth: implicitWidth
    Layout.preferredHeight: 24
    Layout.alignment: Qt.AlignVCenter

    // Acquire shared CavaSource only while actually visible on screen and playing
    readonly property bool waveLive: badge.shown && badge.hostVisible && !badge.still
    property bool _cavaOn: false
    property var bars: [0.45, 0.92, 0.68, 0.38]

    onWaveLiveChanged: {
        if (waveLive && !_cavaOn) {
            _cavaOn = true;
            CavaSource.acquire();
        } else if (!waveLive && _cavaOn) {
            _cavaOn = false;
            CavaSource.release();
        }
    }
    Component.onDestruction: if (_cavaOn) { _cavaOn = false; CavaSource.release(); }

    Connections {
        target: CavaSource
        enabled: badge.waveLive && CavaSource.hasCava
        function onLevelsChanged() {
            var src = CavaSource.levels;
            var n = src ? src.length : 0;
            if (n <= 0) return;
            var out = [];
            for (var i = 0; i < 4; i++) {
                var a = Math.floor(i * n / 4), b = Math.max(a + 1, Math.floor((i + 1) * n / 4));
                var s = 0;
                for (var j = a; j < b; j++) s += src[j];
                out.push(Math.min(1, s / (b - a)));
            }
            badge.bars = out;
        }
    }

    Row {
        id: row
        anchors.verticalCenter: parent.verticalCenter
        spacing: 7

        Rectangle {
            width: 1; height: 12; radius: 0.5
            color: badge.t.divider
            anchors.verticalCenter: parent.verticalCenter
        }

        PkSquircle {
            width: 24; height: 24; radius: 6
            color: badge.t.surface
            anchors.verticalCenter: parent.verticalCenter
            PkRoundImage {
                id: bArt
                sys: badge.sys; anchors.fill: parent; radius: 6
                source: badge.sys.mediaArt || ""; sourceSize: Qt.size(48, 48)
                visible: status === Image.Ready
            }
            PkIcon {
                sys: badge.sys; anchors.centerIn: parent; visible: bArt.status !== Image.Ready
                name: "music-notes"; filled: true; size: 12; color: badge.t.muted
            }
        }

        Row {
            width: 16; height: 14; spacing: 2
            anchors.verticalCenter: parent.verticalCenter
            Repeater {
                model: 4
                Rectangle {
                    required property int index
                    anchors.verticalCenter: parent.verticalCenter
                    width: 2.5; radius: 1.25
                    color: badge.sys.mediaAccent
                    readonly property real lv: Math.pow(Math.min(1, badge.bars[index] || 0), 0.6)
                    height: badge.playing ? Math.max(3, Math.round(lv * 14)) : 3
                    Behavior on height { NumberAnimation { duration: badge.still ? 0 : 120; easing.type: Easing.BezierSpline; easing.bezierCurve: PkMotion.curve } }
                }
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        anchors.margins: -4
        cursorShape: Qt.PointingHandCursor
        onClicked: badge.sys.mediaCardOpen = true
    }
}
