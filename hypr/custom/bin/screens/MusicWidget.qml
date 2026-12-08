pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

// panacea-local screens patch (build 7, Widgets A / B): the desktop player as a piece of the island.
// No background of its own: WidgetsView puts it in a Card (Glass / Black, rIsland G2, no stroke).
// Album art at the card's inset, concentric (rSurface = rIsland - inset); title, artist, a thin white line;
// the one white disc = play / pause; previous / next as bare glyphs on hover.
Item {
    id: card
    property var sys
    readonly property var t: sys ? sys.pk : null
    readonly property var player: sys ? sys.player : null
    readonly property bool playing: player ? player.isPlaying : false
    readonly property bool hasTrack: player && String(player.trackTitle || "").trim().length > 0
    property real position: 0
    readonly property real duration: player ? Math.max(0, player.length) : 0
    readonly property real progress: duration > 0 ? Math.max(0, Math.min(1, position / duration)) : 0
    readonly property bool hovered: hov.hovered
    readonly property real inset: card.t ? card.t.inset : 10
    implicitWidth: 300
    implicitHeight: 84

    HoverHandler { id: hov }
    Timer {
        interval: 500; repeat: true
        running: card.visible && card.player !== null
        triggeredOnStart: true
        onTriggered: {
            if (card.player) {
                card.player.positionChanged();
                card.position = card.player.position || 0;
            }
        }
    }
    Connections {
        target: card.player
        ignoreUnknownSignals: true
        function onTrackTitleChanged() { card.position = 0; }
    }

    PkSquircleClip {
        id: artBox
        x: inset; y: inset; width: card.height - 2 * inset; height: width
        radius: card.t ? card.t.rSurface : 22
        Rectangle { anchors.fill: parent; color: card.t ? card.t.control : "#222" }
        PkIcon { anchors.centerIn: parent; sys: card.sys; name: "music-note"; size: 24; color: card.t ? card.t.muted : "#888"
                 visible: art.status !== Image.Ready }
        Image {
            id: art
            anchors.fill: parent
            source: card.sys ? card.sys.mediaArt : ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            sourceSize.width: 160; sourceSize.height: 160
            visible: status === Image.Ready
        }
    }

    Column {
        x: artBox.x + artBox.width + 12
        anchors.verticalCenter: parent.verticalCenter
        width: playDisc.x - x - 12
        spacing: 2
        Text {
            width: parent.width; elide: Text.ElideRight
            text: card.hasTrack ? card.player.trackTitle : "No media"
            color: card.t ? card.t.fg : "#fff"
            font { family: card.sys ? card.sys.fontFam : "sans-serif"; pixelSize: 13; bold: true }
        }
        Text {
            width: parent.width; elide: Text.ElideRight
            text: card.hasTrack ? (card.player.trackArtist || "") : "Start playing"
            color: card.t ? card.t.muted : "#888"
            font { family: card.sys ? card.sys.fontFam : "sans-serif"; pixelSize: 11 }
        }
        Item { width: 1; height: 8 }
        Rectangle {
            width: parent.width; height: 3; radius: 1.5
            color: card.t ? card.t.track : "#333"
            Rectangle { width: parent.width * card.progress; height: parent.height; radius: 1.5; color: card.t ? card.t.fg : "#fff" }
        }
    }

    // previous / next: bare glyphs, shown while the pointer is over the card
    Row {
        anchors.right: playDisc.left; anchors.rightMargin: 4; anchors.verticalCenter: parent.verticalCenter
        spacing: 0
        opacity: card.hovered ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 120 } }
        Repeater {
            model: [{ n: "previous", ok: card.player && card.player.canGoPrevious, a: "prev" }, { n: "next", ok: card.player && card.player.canGoNext, a: "next" }]
            delegate: Item {
                id: sk
                required property var modelData
                width: 28; height: 28
                opacity: sk.modelData.ok ? 1 : 0.35
                PkHoverWash { anchors.fill: parent; sys: card.sys; hovered: skMa.containsMouse; radius: height / 2 }
                PkIcon { anchors.centerIn: parent; sys: card.sys; name: sk.modelData.n; size: 16; filled: true
                         active: skMa.containsMouse; color: card.t ? (skMa.containsMouse ? card.t.fg : card.t.soft) : "#fff" }
                MouseArea { id: skMa; anchors.fill: parent; hoverEnabled: true; enabled: !!sk.modelData.ok; cursorShape: Qt.PointingHandCursor
                            onClicked: sk.modelData.a === "prev" ? card.player.previous() : card.player.next() }
            }
        }
    }

    // the one white disc: play / pause (its round end concentric with the card's corner)
    Rectangle {
        id: playDisc
        width: 40; height: 40; radius: 20
        anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter
        color: card.t ? card.t.on : "#f4f4f4"
        opacity: card.player && card.player.canTogglePlaying ? 1 : 0.35
        scale: playMa.pressed ? 0.97 : 1
        Behavior on scale { NumberAnimation { duration: 120 } }
        PkIcon { anchors.centerIn: parent; sys: card.sys; name: card.playing ? "pause" : "play"; size: 18; filled: true
                 color: card.t ? card.t.onInk : "#000" }
        MouseArea { id: playMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    enabled: !!(card.player && card.player.canTogglePlaying); onClicked: card.player.togglePlaying() }
    }
}
