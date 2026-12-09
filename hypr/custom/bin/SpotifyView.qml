pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell

// Expanded Island Spotify tab: Now Playing hero with album-colour scrubber & transport,
// inline Devices popover, PkChip nav (Library / Playlists / Albums / Liked / Queue / Search),
// and playlist/album drill-down. All cards strictly pure #000000 + t.stroke hairline.
Item {
    id: view
    property var sys
    readonly property var t: sys.pk
    readonly property var sp: sys.spotify
    readonly property bool still: !!sys.noMotion

    property string tab: "library"      // library | playlists | albums | liked | queue | search
    property bool devicesOpen: false
    property string searchQuery: ""

    PkAlbumColor { id: dom; sys: view.sys; source: (view.sp && view.sp.art) ? view.sp.art : "" }
    readonly property color albAccent: (view.sys && view.sys.cfg && view.sys.cfg.spotifyAlbumAccent !== false)
                                       ? dom.color : view.t.accentSubtle

    readonly property real maxH: (view.sys && view.sys.pageMaxH) ? view.sys.pageMaxH : 580
    implicitHeight: view.sp && view.sp.signedIn ? view.maxH : Math.min(view.maxH, col.implicitHeight + 4)

    focus: true
    Component.onCompleted: {
        forceActiveFocus();
        if (view.sp) {
            view.sp.refreshStatus();
            if (view.sp.signedIn) view.sp.refreshLibrary();
        }
    }
    onVisibleChanged: {
        if (visible && view.sp) {
            if (view.sp.signedIn) view.sp.refreshLibrary();
            else view.sp.refreshStatus();
        } else if (!visible) {
            view.devicesOpen = false;
        }
    }
    function goBack() {
        if (view.devicesOpen) { view.devicesOpen = false; return true; }
        if (view.sp && view.sp.drillOpen) { view.sp.closeDrill(); return true; }
        view.sys.page = "main";
        return true;
    }
    Keys.onEscapePressed: view.goBack()

    // Live position ticker while playing and visible
    property real _posTick: 0
    Timer {
        interval: 1000; repeat: true
        running: view.visible && !!view.sp && view.sp.playing
        onTriggered: view._posTick++
    }
    function fmtTime(sec) {
        var s = Math.max(0, Math.floor(sec || 0));
        var m = Math.floor(s / 60), r = s % 60;
        return m + ":" + (r < 10 ? "0" : "") + r;
    }
    function devIcon(kind) {
        var k = String(kind || "").toLowerCase();
        if (k.indexOf("head") >= 0 || k.indexOf("bud") >= 0) return "headphones";
        if (k.indexOf("speaker") >= 0 || k.indexOf("tv") >= 0 || k.indexOf("avr") >= 0) return "speaker-high";
        if (k.indexOf("phone") >= 0 || k.indexOf("mobile") >= 0) return "device-mobile";
        return "laptop";
    }

    Timer {
        id: searchDeb
        interval: 340
        onTriggered: if (view.sp) view.sp.search(view.searchQuery)
    }

    component Card: PkSquircle {
        property alias body: cCol.data
        property int pad: 12
        Layout.fillWidth: true
        implicitHeight: cCol.implicitHeight + pad * 2
        radius: view.t.rSurface
        color: "#000000"
        outlined: true
        strokeColor: view.t.stroke
        ColumnLayout {
            id: cCol
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: parent.pad }
            spacing: 0
        }
    }

    component TrackRow: Item {
        id: tr
        property var track
        property string contextUri: ""
        property bool showDivider: false
        Layout.fillWidth: true
        Layout.preferredHeight: 46

        Rectangle {
            visible: tr.showDivider
            anchors { left: parent.left; right: parent.right; top: parent.top; leftMargin: 8; rightMargin: 8 }
            height: 1; color: view.t.divider
        }
        PkSquircle {
            anchors { fill: parent; topMargin: 2; bottomMargin: 2 }
            radius: view.t.rControl
            color: trMa.containsMouse ? view.t.hover : "transparent"
            Behavior on color { ColorAnimation { duration: view.t.dFast } }
        }
        RowLayout {
            anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
            spacing: 10
            PkSquircle {
                Layout.preferredWidth: 32; Layout.preferredHeight: 32; radius: 8; color: view.t.control
                PkRoundImage {
                    id: tImg; sys: view.sys; anchors.fill: parent; radius: 8
                    source: (tr.track && tr.track.image) ? tr.track.image : ""
                    sourceSize: Qt.size(64, 64); visible: status === Image.Ready
                }
                PkIcon {
                    anchors.centerIn: parent; sys: view.sys; visible: tImg.status !== Image.Ready
                    name: "music-notes"; size: 14; color: view.t.muted
                }
            }
            ColumnLayout {
                Layout.fillWidth: true; spacing: 1
                Text {
                    Layout.fillWidth: true; elide: Text.ElideRight
                    text: tr.track ? String(tr.track.name || "") : ""
                    color: view.t.fg
                    font { family: view.t.font; pixelSize: view.t.tLabel; weight: Font.Medium }
                }
                Text {
                    Layout.fillWidth: true; elide: Text.ElideRight
                    text: tr.track ? String(tr.track.artist || "") : ""
                    color: view.t.muted
                    font { family: view.t.font; pixelSize: view.t.tCaption }
                }
            }
            Text {
                visible: tr.track && (tr.track.durationMs || 0) > 0
                text: view.fmtTime((tr.track ? (tr.track.durationMs || 0) : 0) / 1000)
                color: view.t.muted
                font { family: view.t.font; pixelSize: 10; features: { "tnum": 1 } }
            }
            PkIcon {
                sys: view.sys; name: "play"; size: 13; filled: true
                color: trMa.containsMouse ? view.t.fg : view.t.muted
            }
        }
        MouseArea {
            id: trMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
            onClicked: if (view.sp && tr.track && tr.track.uri) view.sp.playTrack(tr.track.uri, tr.contextUri)
        }
    }

    ColumnLayout {
        id: col
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: view.sp && view.sp.signedIn ? view.height : implicitHeight
        spacing: 10

        // ---- NOW PLAYING CARD
        Card {
            pad: 12
            body: [
                ColumnLayout {
                    Layout.fillWidth: true; spacing: 10

                    RowLayout {
                        Layout.fillWidth: true; spacing: 12
                        PkSquircle {
                            Layout.preferredWidth: 54; Layout.preferredHeight: 54; radius: view.t.rControl; color: view.t.control
                            PkRoundImage {
                                id: npArt; sys: view.sys; anchors.fill: parent; radius: view.t.rControl
                                source: (view.sp && view.sp.art) ? view.sp.art : ""
                                sourceSize: Qt.size(128, 128); visible: status === Image.Ready
                            }
                            PkIcon {
                                anchors.centerIn: parent; sys: view.sys; visible: npArt.status !== Image.Ready
                                name: "spotify"; filled: true; size: 22; color: view.t.muted
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true; spacing: 1
                            Text {
                                Layout.fillWidth: true; elide: Text.ElideRight
                                text: (view.sp && view.sp.hasTrack) ? view.sp.title : "Nothing playing"
                                color: view.t.fg
                                font { family: view.t.font; pixelSize: view.t.tEmph; weight: Font.Bold }
                            }
                            Text {
                                visible: text.length > 0; Layout.fillWidth: true; elide: Text.ElideRight
                                text: (view.sp && view.sp.hasTrack) ? view.sp.artist : "Start a track from Spotify or your library"
                                color: view.t.soft
                                font { family: view.t.font; pixelSize: view.t.tLabel }
                            }
                            Text {
                                visible: text.length > 0; Layout.fillWidth: true; elide: Text.ElideRight
                                text: (view.sp && view.sp.hasTrack) ? view.sp.album : ""
                                color: view.t.muted
                                font { family: view.t.font; pixelSize: view.t.tCaption }
                            }
                        }

                        ColumnLayout {
                            spacing: 6; Layout.alignment: Qt.AlignTop
                            Item {
                                Layout.alignment: Qt.AlignRight
                                Layout.preferredWidth: 24; Layout.preferredHeight: 24
                                visible: !!(view.sp && view.sp.signedIn && view.sp.trackId)
                                PkIcon {
                                    anchors.centerIn: parent; sys: view.sys; name: "heart"; size: 17
                                    filled: !!(view.sp && view.sp.likedCurrent)
                                    color: (view.sp && view.sp.likedCurrent) ? view.albAccent : view.t.muted
                                }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: if (view.sp) view.sp.toggleLike()
                                }
                            }
                            PkSquircle {
                                visible: !!(view.sp && view.sp.signedIn)
                                Layout.preferredHeight: 24
                                Layout.preferredWidth: Math.min(130, devPillRow.implicitWidth + 16)
                                radius: 12
                                color: view.devicesOpen || devPillMa.containsMouse ? view.t.controlHover : view.t.control
                                Behavior on color { ColorAnimation { duration: view.t.dFast } }
                                Row {
                                    id: devPillRow; anchors.centerIn: parent; spacing: 5
                                    PkIcon {
                                        sys: view.sys; name: view.devIcon(view.sp ? view.sp.activeDeviceType : ""); size: 12
                                        color: view.devicesOpen ? view.t.accentFull : view.t.fg
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                    Text {
                                        text: view.sp ? view.sp.activeDeviceName : "Devices"
                                        width: Math.min(implicitWidth, 92); elide: Text.ElideRight
                                        color: view.t.fg; font { family: view.t.font; pixelSize: 10; weight: Font.Medium }
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }
                                MouseArea {
                                    id: devPillMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        view.devicesOpen = !view.devicesOpen;
                                        if (view.devicesOpen && view.sp) view.sp.refreshLibrary();
                                    }
                                }
                            }
                        }
                    }

                    // Album-tinted draggable scrubber
                    ColumnLayout {
                        Layout.fillWidth: true; spacing: 3
                        Item {
                            id: scrub
                            Layout.fillWidth: true; Layout.preferredHeight: 14
                            readonly property real frac: {
                                void view._posTick;
                                if (!view.sp || view.sp.lengthSec <= 0) return 0;
                                return Math.max(0, Math.min(1, view.sp.positionSec / view.sp.lengthSec));
                            }
                            property real dragFrac: -1
                            readonly property real shown: dragFrac >= 0 ? dragFrac : frac
                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 4; radius: 2; color: view.t.track
                                Rectangle { width: parent.width * scrub.shown; height: 4; radius: 2; color: view.albAccent }
                            }
                            Rectangle {
                                visible: view.sp && view.sp.lengthSec > 0
                                x: Math.max(0, Math.min(parent.width - width, parent.width * scrub.shown - width / 2))
                                anchors.verticalCenter: parent.verticalCenter
                                width: scrubMa.containsMouse || scrubMa.pressed ? 11 : 9
                                height: width; radius: width / 2; color: view.t.fg
                            }
                            MouseArea {
                                id: scrubMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onPressed: m => { scrub.dragFrac = Math.max(0, Math.min(1, m.x / Math.max(1, width))); }
                                onPositionChanged: m => { if (pressed) scrub.dragFrac = Math.max(0, Math.min(1, m.x / Math.max(1, width))); }
                                onReleased: {
                                    if (scrub.dragFrac >= 0 && view.sp) view.sp.seekRatio(scrub.dragFrac);
                                    scrub.dragFrac = -1;
                                }
                                onCanceled: scrub.dragFrac = -1
                            }
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                text: { void view._posTick; return view.sp ? view.fmtTime(view.sp.positionSec) : "0:00"; }
                                color: view.t.muted; font { family: view.t.font; pixelSize: 10; features: { "tnum": 1 } }
                            }
                            Item { Layout.fillWidth: true }
                            Text {
                                text: view.sp ? view.fmtTime(view.sp.lengthSec) : "0:00"
                                color: view.t.muted; font { family: view.t.font; pixelSize: 10; features: { "tnum": 1 } }
                            }
                        }
                    }

                    // Transport controls
                    RowLayout {
                        Layout.fillWidth: true; spacing: 14
                        Item { Layout.fillWidth: true }
                        PkIconButton {
                            sys: view.sys; icon: "shuffle"; size: 15
                            enabled: !!(view.sp && view.sp.signedIn)
                            selected: !!(view.sp && view.sp.shuffle)
                            onClicked: if (view.sp) view.sp.toggleShuffle()
                        }
                        PkIconButton {
                            sys: view.sys; icon: "skip-back"; size: 18; selected: true
                            onClicked: if (view.sp) view.sp.prev()
                        }
                        Rectangle {
                            Layout.preferredWidth: 36; Layout.preferredHeight: 36; radius: 18
                            color: playMa.containsMouse ? Qt.darker(view.t.on, 1.06) : view.t.on
                            scale: playMa.pressed ? 0.96 : 1
                            Behavior on scale { NumberAnimation { duration: view.t.dFast } }
                            PkIcon {
                                anchors.centerIn: parent; sys: view.sys; filled: true; size: 16; color: view.t.onInk
                                name: (view.sp && view.sp.playing) ? "pause" : "play"
                                anchors.horizontalCenterOffset: (view.sp && view.sp.playing) ? 0 : 1
                            }
                            MouseArea {
                                id: playMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: if (view.sp) view.sp.togglePlay()
                            }
                        }
                        PkIconButton {
                            sys: view.sys; icon: "skip-forward"; size: 18; selected: true
                            onClicked: if (view.sp) view.sp.next()
                        }
                        PkIconButton {
                            sys: view.sys; icon: "repeat"; size: 15
                            enabled: !!(view.sp && view.sp.signedIn)
                            selected: !!(view.sp && view.sp.repeatMode !== "off")
                            onClicked: if (view.sp) view.sp.cycleRepeat()
                        }
                        Item { Layout.fillWidth: true }
                    }
                }
            ]
        }

        // ---- INLINE DEVICES POPOVER (shown when tapping the device pill)
        PkSquircle {
            visible: view.devicesOpen && !!(view.sp && view.sp.signedIn)
            Layout.fillWidth: true
            implicitHeight: devCol.implicitHeight + 20
            radius: view.t.rSurface
            color: view.t.raised
            outlined: true; strokeColor: view.t.stroke
            ColumnLayout {
                id: devCol
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 10 }
                spacing: 4
                RowLayout {
                    Layout.fillWidth: true; Layout.leftMargin: 6; Layout.rightMargin: 6
                    Text { text: "Devices"; color: view.t.muted; font { family: view.t.font; pixelSize: 10; weight: Font.Bold } }
                    Item { Layout.fillWidth: true }
                    PkTextButton { sys: view.sys; text: "Refresh"; onClicked: if (view.sp) view.sp.refreshLibrary() }
                }
                Repeater {
                    model: view.sp ? view.sp.devices : []
                    PkSquircle {
                        id: dRow
                        required property var modelData
                        Layout.fillWidth: true; Layout.preferredHeight: 36; radius: view.t.rControl
                        color: dRow.modelData.active ? view.t.selected : (dRowMa.containsMouse ? view.t.hover : "transparent")
                        RowLayout {
                            anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                            spacing: 8
                            PkIcon {
                                sys: view.sys; name: view.devIcon(dRow.modelData.type); size: 15
                                filled: !!dRow.modelData.active
                                color: dRow.modelData.active ? view.t.accentFull : view.t.soft
                            }
                            Text {
                                Layout.fillWidth: true; elide: Text.ElideRight
                                text: String(dRow.modelData.name || "Device")
                                color: dRow.modelData.active ? view.t.fg : view.t.soft
                                font { family: view.t.font; pixelSize: view.t.tLabel; weight: dRow.modelData.active ? Font.DemiBold : Font.Normal }
                            }
                            PkIcon { visible: !!dRow.modelData.active; sys: view.sys; name: "check"; size: 14; color: view.t.accentFull }
                        }
                        MouseArea {
                            id: dRowMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (view.sp) view.sp.selectDevice(dRow.modelData.id);
                                view.devicesOpen = false;
                            }
                        }
                    }
                }
                Text {
                    visible: !view.sp || view.sp.devices.length === 0
                    Layout.fillWidth: true; Layout.margins: 8; horizontalAlignment: Text.AlignHCenter
                    text: "No active Spotify devices found"
                    color: view.t.muted; font { family: view.t.font; pixelSize: view.t.tCaption }
                }
            }
        }

        // ---- NOT SIGNED IN CARD (when browsing library without Web API auth)
        Card {
            visible: !view.sp || !view.sp.signedIn
            pad: 16
            body: [
                ColumnLayout {
                    Layout.fillWidth: true; spacing: 10
                    RowLayout {
                        Layout.fillWidth: true; spacing: 10
                        Image {
                            Layout.preferredWidth: 34; Layout.preferredHeight: 34
                            sourceSize: Qt.size(72, 72); fillMode: Image.PreserveAspectFit
                            source: "file://" + Quickshell.env("HOME") + "/.local/share/panacea-island/app-icons/spotify-client.png"
                            smooth: true; mipmap: true
                        }
                        ColumnLayout {
                            Layout.fillWidth: true; spacing: 2
                            Text { text: "Connect Spotify"; color: view.t.fg; font { family: view.t.font; pixelSize: view.t.tBody; weight: Font.DemiBold } }
                            Text {
                                Layout.fillWidth: true; wrapMode: Text.WordWrap
                                text: "Sign in to browse playlists, albums, liked songs, queue, and devices."
                                color: view.t.muted; font { family: view.t.font; pixelSize: view.t.tCaption }
                            }
                        }
                    }
                    RowLayout {
                        Layout.fillWidth: true; spacing: 8
                        PkButton {
                            sys: view.sys; kind: "primary"; small: true; text: "Open Settings"; icon: "gear-six"
                            onClicked: view.sys.openSettingsPage("spotify")
                        }
                        PkButton {
                            sys: view.sys; small: true; text: "Launch Spotify"; icon: "arrow-square-out"
                            onClicked: Quickshell.execDetached(["gtk-launch", "spotify"])
                        }
                    }
                }
            ]
        }

        // ---- NAV CHIPS + SEARCH (when signed in and not drilled into a playlist/album)
        RowLayout {
            visible: !!(view.sp && view.sp.signedIn && !view.sp.drillOpen)
            Layout.fillWidth: true; Layout.leftMargin: 4; Layout.rightMargin: 4; spacing: 0
            Repeater {
                model: [
                    { id: "library",   label: "Library" },
                    { id: "playlists", label: "Playlists" },
                    { id: "albums",    label: "Albums" },
                    { id: "liked",     label: "Liked" },
                    { id: "queue",     label: "Queue" },
                    { id: "search",    label: "Search" }
                ]
                PkChip {
                    required property var modelData
                    sys: view.sys
                    text: modelData.label
                    selected: view.tab === modelData.id
                    onClicked: {
                        view.tab = modelData.id;
                        if (modelData.id === "search") searchBox.input.forceActiveFocus();
                    }
                }
            }
            Item { Layout.fillWidth: true }
        }

        PkSearch {
            id: searchBox
            visible: !!(view.sp && view.sp.signedIn && !view.sp.drillOpen && (view.tab === "library" || view.tab === "search"))
            sys: view.sys
            Layout.fillWidth: true
            placeholder: "Search library..."
            onTextChanged: {
                view.searchQuery = text;
                if (text.trim().length > 0) view.tab = "search";
                searchDeb.restart();
            }
            onAccepted: if (view.sp) view.sp.search(text)
        }

        // ---- DRILL-DOWN HEADER (when viewing a playlist or album)
        RowLayout {
            visible: !!(view.sp && view.sp.signedIn && view.sp.drillOpen)
            Layout.fillWidth: true; Layout.leftMargin: 4; Layout.rightMargin: 4; spacing: 10
            PkIconButton { sys: view.sys; icon: "caret-left"; size: 18; onClicked: if (view.sp) view.sp.closeDrill() }
            PkSquircle {
                Layout.preferredWidth: 38; Layout.preferredHeight: 38; radius: 8; color: view.t.control
                PkRoundImage {
                    id: dArt; sys: view.sys; anchors.fill: parent; radius: 8
                    source: view.sp ? view.sp.drillImage : ""; sourceSize: Qt.size(80, 80); visible: status === Image.Ready
                }
                PkIcon { anchors.centerIn: parent; sys: view.sys; visible: dArt.status !== Image.Ready; name: "playlist"; size: 16; color: view.t.muted }
            }
            ColumnLayout {
                Layout.fillWidth: true; spacing: 1
                Text {
                    Layout.fillWidth: true; elide: Text.ElideRight
                    text: view.sp ? view.sp.drillTitle : ""; color: view.t.fg
                    font { family: view.t.font; pixelSize: view.t.tBody; weight: Font.Bold }
                }
                Text {
                    Layout.fillWidth: true; elide: Text.ElideRight
                    text: view.sp ? view.sp.drillSub : ""; color: view.t.muted
                    font { family: view.t.font; pixelSize: view.t.tCaption }
                }
            }
            PkButton {
                sys: view.sys; kind: "primary"; small: true; text: "Play"; icon: "play"
                visible: !!(view.sp && view.sp.drillContextUri)
                onClicked: if (view.sp) view.sp.playContext(view.sp.drillContextUri)
            }
        }

        // ---- SCROLLABLE BROWSER AREA
        Flickable {
            id: flick
            visible: !!(view.sp && view.sp.signedIn)
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: width
            contentHeight: browseCol.implicitHeight + 12
            clip: true
            boundsBehavior: Flickable.DragOverBounds
            layer.enabled: flick.contentHeight > flick.height + 1
            layer.effect: PkScrollFade { flick: flick }

            ColumnLayout {
                id: browseCol
                width: flick.width
                spacing: 10

                // 1) DRILL-DOWN TRACKS
                Card {
                    visible: !!(view.sp && view.sp.drillOpen)
                    pad: 6
                    body: [
                        Text {
                            visible: !!(view.sp && view.sp.drillLoading)
                            Layout.fillWidth: true; Layout.margins: 12; horizontalAlignment: Text.AlignHCenter
                            text: "Loading tracks..."; color: view.t.muted; font { family: view.t.font; pixelSize: view.t.tCaption }
                        },
                        Repeater {
                            model: (view.sp && view.sp.drillOpen) ? view.sp.drillTracks : []
                            TrackRow {
                                required property var modelData
                                required property int index
                                track: modelData
                                contextUri: view.sp ? view.sp.drillContextUri : ""
                                showDivider: index > 0
                            }
                        }
                    ]
                }

                // 2) LIBRARY HOME (Saved Albums 2-up shelf + Playlists & Liked)
                ColumnLayout {
                    visible: !!(view.sp && !view.sp.drillOpen && view.tab === "library")
                    Layout.fillWidth: true; spacing: 10

                    Text {
                        visible: view.sp && view.sp.albums.length > 0
                        text: "Saved albums"; Layout.leftMargin: 10; color: view.t.soft
                        font { family: view.t.font; pixelSize: view.t.tLabel; weight: Font.DemiBold }
                    }
                    GridLayout {
                        visible: view.sp && view.sp.albums.length > 0
                        Layout.fillWidth: true; columns: 2; rowSpacing: 8; columnSpacing: 8
                        Repeater {
                            model: view.sp ? view.sp.albums.slice(0, 4) : []
                            PkSquircle {
                                id: albTile
                                required property var modelData
                                Layout.fillWidth: true; Layout.preferredHeight: 68
                                radius: view.t.rSurface; color: "#000000"; outlined: true
                                strokeColor: albMa.containsMouse ? view.t.veil(0.28) : view.t.stroke
                                RowLayout {
                                    anchors.fill: parent; anchors.margins: 9; spacing: 10
                                    PkSquircle {
                                        Layout.preferredWidth: 50; Layout.preferredHeight: 50; radius: view.t.rControl; color: view.t.control
                                        PkRoundImage {
                                            sys: view.sys; anchors.fill: parent; radius: view.t.rControl
                                            source: albTile.modelData.image || ""; sourceSize: Qt.size(100, 100)
                                        }
                                    }
                                    ColumnLayout {
                                        Layout.fillWidth: true; spacing: 2
                                        Text {
                                            Layout.fillWidth: true; elide: Text.ElideRight
                                            text: albTile.modelData.name || ""; color: view.t.fg
                                            font { family: view.t.font; pixelSize: view.t.tLabel; weight: Font.DemiBold }
                                        }
                                        Text {
                                            Layout.fillWidth: true; elide: Text.ElideRight
                                            text: [albTile.modelData.artist, albTile.modelData.year].filter(function (x) { return x; }).join(" · ")
                                            color: view.t.muted; font { family: view.t.font; pixelSize: view.t.tCaption }
                                        }
                                    }
                                }
                                MouseArea {
                                    id: albMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: if (view.sp) view.sp.openAlbum(albTile.modelData)
                                }
                            }
                        }
                    }

                    Text {
                        text: "Playlists"; Layout.leftMargin: 10; color: view.t.soft
                        font { family: view.t.font; pixelSize: view.t.tLabel; weight: Font.DemiBold }
                    }
                    Card {
                        pad: 6
                        body: [
                            // Pinned Liked Songs row
                            Item {
                                Layout.fillWidth: true; Layout.preferredHeight: 46
                                PkSquircle {
                                    anchors { fill: parent; topMargin: 2; bottomMargin: 2 }
                                    radius: view.t.rControl; color: lkMa.containsMouse ? view.t.hover : "transparent"
                                }
                                RowLayout {
                                    anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                                    spacing: 10
                                    Rectangle {
                                        Layout.preferredWidth: 32; Layout.preferredHeight: 32; radius: 8
                                        gradient: Gradient {
                                            GradientStop { position: 0.0; color: "#4D3DF5" }
                                            GradientStop { position: 1.0; color: "#9B8FFF" }
                                        }
                                        PkIcon { anchors.centerIn: parent; sys: view.sys; name: "heart"; size: 15; filled: true; color: "#ffffff" }
                                    }
                                    ColumnLayout {
                                        Layout.fillWidth: true; spacing: 1
                                        Text { text: "Liked Songs"; color: view.t.fg; font { family: view.t.font; pixelSize: view.t.tLabel; weight: Font.DemiBold } }
                                        Text {
                                            text: view.sp && view.sp.liked.length ? (view.sp.liked.length + "+ saved tracks") : "Saved tracks"
                                            color: view.t.muted; font { family: view.t.font; pixelSize: view.t.tCaption }
                                        }
                                    }
                                    PkIcon { sys: view.sys; name: "caret-right"; size: 14; color: view.t.muted }
                                }
                                MouseArea {
                                    id: lkMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: view.tab = "liked"
                                }
                            },
                            Repeater {
                                model: view.sp ? view.sp.playlists.slice(0, 8) : []
                                Item {
                                    id: plRow
                                    required property var modelData
                                    Layout.fillWidth: true; Layout.preferredHeight: 46
                                    Rectangle { anchors { left: parent.left; right: parent.right; top: parent.top; leftMargin: 8; rightMargin: 8 } height: 1; color: view.t.divider }
                                    PkSquircle {
                                        anchors { fill: parent; topMargin: 2; bottomMargin: 2 }
                                        radius: view.t.rControl; color: plMa.containsMouse ? view.t.hover : "transparent"
                                    }
                                    RowLayout {
                                        anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                                        spacing: 10
                                        PkSquircle {
                                            Layout.preferredWidth: 32; Layout.preferredHeight: 32; radius: 8; color: view.t.control
                                            PkRoundImage {
                                                id: plImg; sys: view.sys; anchors.fill: parent; radius: 8
                                                source: plRow.modelData.image || ""; sourceSize: Qt.size(64, 64); visible: status === Image.Ready
                                            }
                                            PkIcon { anchors.centerIn: parent; sys: view.sys; visible: plImg.status !== Image.Ready; name: "playlist"; size: 15; color: view.t.muted }
                                        }
                                        ColumnLayout {
                                            Layout.fillWidth: true; spacing: 1
                                            Text { Layout.fillWidth: true; elide: Text.ElideRight; text: plRow.modelData.name || ""; color: view.t.fg; font { family: view.t.font; pixelSize: view.t.tLabel; weight: Font.Medium } }
                                            Text { text: (plRow.modelData.count || 0) + " tracks"; color: view.t.muted; font { family: view.t.font; pixelSize: view.t.tCaption } }
                                        }
                                        PkIconButton {
                                            sys: view.sys; icon: "play"; size: 14; selected: true
                                            onClicked: if (view.sp) view.sp.playContext(plRow.modelData.uri)
                                        }
                                    }
                                    MouseArea {
                                        id: plMa; anchors.fill: parent; z: -1; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: if (view.sp) view.sp.openPlaylist(plRow.modelData)
                                    }
                                }
                            }
                        ]
                    }
                }

                // 3) ALL PLAYLISTS
                Card {
                    visible: !!(view.sp && !view.sp.drillOpen && view.tab === "playlists")
                    pad: 6
                    body: [
                        Repeater {
                            model: view.sp ? view.sp.playlists : []
                            Item {
                                id: plAll
                                required property var modelData
                                required property int index
                                Layout.fillWidth: true; Layout.preferredHeight: 48
                                Rectangle { visible: plAll.index > 0; anchors { left: parent.left; right: parent.right; top: parent.top; leftMargin: 8; rightMargin: 8 } height: 1; color: view.t.divider }
                                PkSquircle { anchors { fill: parent; topMargin: 2; bottomMargin: 2 } radius: view.t.rControl; color: plAllMa.containsMouse ? view.t.hover : "transparent" }
                                RowLayout {
                                    anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                                    spacing: 10
                                    PkSquircle {
                                        Layout.preferredWidth: 34; Layout.preferredHeight: 34; radius: 8; color: view.t.control
                                        PkRoundImage { id: pImg; sys: view.sys; anchors.fill: parent; radius: 8; source: plAll.modelData.image || ""; sourceSize: Qt.size(68, 68); visible: status === Image.Ready }
                                        PkIcon { anchors.centerIn: parent; sys: view.sys; visible: pImg.status !== Image.Ready; name: "playlist"; size: 15; color: view.t.muted }
                                    }
                                    ColumnLayout {
                                        Layout.fillWidth: true; spacing: 1
                                        Text { Layout.fillWidth: true; elide: Text.ElideRight; text: plAll.modelData.name || ""; color: view.t.fg; font { family: view.t.font; pixelSize: view.t.tLabel; weight: Font.Medium } }
                                        Text { text: (plAll.modelData.count || 0) + " tracks"; color: view.t.muted; font { family: view.t.font; pixelSize: view.t.tCaption } }
                                    }
                                    PkIconButton { sys: view.sys; icon: "play"; size: 14; selected: true; onClicked: if (view.sp) view.sp.playContext(plAll.modelData.uri) }
                                }
                                MouseArea { id: plAllMa; anchors.fill: parent; z: -1; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: if (view.sp) view.sp.openPlaylist(plAll.modelData) }
                            }
                        }
                    ]
                }

                // 4) ALL ALBUMS
                GridLayout {
                    visible: !!(view.sp && !view.sp.drillOpen && view.tab === "albums")
                    Layout.fillWidth: true; columns: 2; rowSpacing: 8; columnSpacing: 8
                    Repeater {
                        model: view.sp ? view.sp.albums : []
                        PkSquircle {
                            id: albAll
                            required property var modelData
                            Layout.fillWidth: true; Layout.preferredHeight: 72
                            radius: view.t.rSurface; color: "#000000"; outlined: true
                            strokeColor: albAllMa.containsMouse ? view.t.veil(0.28) : view.t.stroke
                            RowLayout {
                                anchors.fill: parent; anchors.margins: 10; spacing: 10
                                PkSquircle {
                                    Layout.preferredWidth: 52; Layout.preferredHeight: 52; radius: view.t.rControl; color: view.t.control
                                    PkRoundImage { sys: view.sys; anchors.fill: parent; radius: view.t.rControl; source: albAll.modelData.image || ""; sourceSize: Qt.size(104, 104) }
                                }
                                ColumnLayout {
                                    Layout.fillWidth: true; spacing: 2
                                    Text { Layout.fillWidth: true; elide: Text.ElideRight; text: albAll.modelData.name || ""; color: view.t.fg; font { family: view.t.font; pixelSize: view.t.tLabel; weight: Font.DemiBold } }
                                    Text { Layout.fillWidth: true; elide: Text.ElideRight; text: [albAll.modelData.artist, albAll.modelData.year].filter(function (x) { return x; }).join(" · "); color: view.t.muted; font { family: view.t.font; pixelSize: view.t.tCaption } }
                                }
                            }
                            MouseArea { id: albAllMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: if (view.sp) view.sp.openAlbum(albAll.modelData) }
                        }
                    }
                }

                // 5) LIKED SONGS
                Card {
                    visible: !!(view.sp && !view.sp.drillOpen && view.tab === "liked")
                    pad: 6
                    body: [
                        Repeater {
                            model: view.sp ? view.sp.liked : []
                            TrackRow { required property var modelData; required property int index; track: modelData; showDivider: index > 0 }
                        },
                        Text {
                            visible: !view.sp || view.sp.liked.length === 0
                            Layout.fillWidth: true; Layout.margins: 12; horizontalAlignment: Text.AlignHCenter
                            text: "No liked tracks loaded"; color: view.t.muted; font { family: view.t.font; pixelSize: view.t.tCaption }
                        }
                    ]
                }

                // 6) QUEUE
                Card {
                    visible: !!(view.sp && !view.sp.drillOpen && view.tab === "queue")
                    pad: 6
                    body: [
                        Text {
                            text: "Up next"; Layout.leftMargin: 8; Layout.topMargin: 4; Layout.bottomMargin: 4
                            color: view.t.muted; font { family: view.t.font; pixelSize: 10; weight: Font.Bold }
                        },
                        Repeater {
                            model: view.sp ? view.sp.queue : []
                            TrackRow { required property var modelData; required property int index; track: modelData; showDivider: index > 0 }
                        },
                        Text {
                            visible: !view.sp || view.sp.queue.length === 0
                            Layout.fillWidth: true; Layout.margins: 12; horizontalAlignment: Text.AlignHCenter
                            text: "Queue is empty"; color: view.t.muted; font { family: view.t.font; pixelSize: view.t.tCaption }
                        }
                    ]
                }

                // 7) SEARCH RESULTS
                ColumnLayout {
                    visible: !!(view.sp && !view.sp.drillOpen && view.tab === "search")
                    Layout.fillWidth: true; spacing: 10
                    Text {
                        visible: !!(view.sp && view.sp.searching)
                        Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter
                        text: "Searching..."; color: view.t.muted; font { family: view.t.font; pixelSize: view.t.tCaption }
                    }
                    Card {
                        visible: !!(view.sp && view.sp.searchTracks.length > 0)
                        pad: 6
                        body: [
                            Text { text: "Tracks"; Layout.leftMargin: 8; Layout.topMargin: 4; color: view.t.muted; font { family: view.t.font; pixelSize: 10; weight: Font.Bold } },
                            Repeater {
                                model: view.sp ? view.sp.searchTracks : []
                                TrackRow { required property var modelData; required property int index; track: modelData; showDivider: index > 0 }
                            }
                        ]
                    }
                    Card {
                        visible: !!(view.sp && view.sp.searchAlbums.length > 0)
                        pad: 6
                        body: [
                            Text { text: "Albums"; Layout.leftMargin: 8; Layout.topMargin: 4; color: view.t.muted; font { family: view.t.font; pixelSize: 10; weight: Font.Bold } },
                            Repeater {
                                model: view.sp ? view.sp.searchAlbums : []
                                Item {
                                    id: sAlb
                                    required property var modelData
                                    required property int index
                                    Layout.fillWidth: true; Layout.preferredHeight: 46
                                    Rectangle { visible: sAlb.index > 0; anchors { left: parent.left; right: parent.right; top: parent.top; leftMargin: 8; rightMargin: 8 } height: 1; color: view.t.divider }
                                    PkSquircle { anchors { fill: parent; topMargin: 2; bottomMargin: 2 } radius: view.t.rControl; color: sAlbMa.containsMouse ? view.t.hover : "transparent" }
                                    RowLayout {
                                        anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                                        spacing: 10
                                        PkSquircle {
                                            Layout.preferredWidth: 32; Layout.preferredHeight: 32; radius: 8; color: view.t.control
                                            PkRoundImage { sys: view.sys; anchors.fill: parent; radius: 8; source: sAlb.modelData.image || ""; sourceSize: Qt.size(64, 64) }
                                        }
                                        ColumnLayout {
                                            Layout.fillWidth: true; spacing: 1
                                            Text { Layout.fillWidth: true; elide: Text.ElideRight; text: sAlb.modelData.name || ""; color: view.t.fg; font { family: view.t.font; pixelSize: view.t.tLabel; weight: Font.Medium } }
                                            Text { Layout.fillWidth: true; elide: Text.ElideRight; text: sAlb.modelData.artist || ""; color: view.t.muted; font { family: view.t.font; pixelSize: view.t.tCaption } }
                                        }
                                        PkIcon { sys: view.sys; name: "caret-right"; size: 14; color: view.t.muted }
                                    }
                                    MouseArea { id: sAlbMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: if (view.sp) view.sp.openAlbum(sAlb.modelData) }
                                }
                            }
                        ]
                    }
                    Text {
                        visible: view.searchQuery.trim().length > 0 && view.sp && !view.sp.searching
                                 && view.sp.searchTracks.length === 0 && view.sp.searchAlbums.length === 0
                        Layout.fillWidth: true; Layout.margins: 12; horizontalAlignment: Text.AlignHCenter
                        text: "No matches"; color: view.t.muted; font { family: view.t.font; pixelSize: view.t.tCaption }
                    }
                }
            }
        }
    }
}
