pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell

// panacea-island settings: Connections -> Spotify.
// Concise copy, unified 7 px dot connected row, baked Spotify icon, and visual mini-player choices.
ColumnLayout {
    id: page
    property var sys
    readonly property var t: sys.pk
    readonly property var cfg: sys.cfg
    readonly property var sp: sys.spotify
    Layout.fillWidth: true
    spacing: 22
    function set(k, v) { sys.cfg[k] = v; sys.saveCfg(); }
    readonly property color okC: "#30D158"
    readonly property color sampleAccent: page.cfg.spotifyAlbumAccent !== false ? "#F46B45" : page.t.accentSubtle
    readonly property string pillMode: page.cfg.spotifyPillStyle || "popup"

    Component.onCompleted: if (page.sp) page.sp.refreshStatus()

    component Title: Text {
        Layout.fillWidth: true
        color: page.t.fg; elide: Text.ElideRight
        font { family: page.t.font; pixelSize: page.t.tBody; weight: Font.DemiBold }
    }
    component Note: Text {
        Layout.fillWidth: true; wrapMode: Text.WordWrap
        color: page.t.muted; font { family: page.t.font; pixelSize: page.t.tCaption }
    }

    // ---- Hero preview (follows mini-player mode, right-side badge, and album-colour toggle live)
    PsScreen {
        sys: page.sys; Layout.fillWidth: true; implicitHeight: 148; round: page.t.rSurface; dim: 0.38
        PsIsle {
            sys: page.sys; floating: page.cfg.islandStyle === "floating"; animate: true
            w: page.pillMode === "art" && page.cfg.spotifyMiniPlayer ? 312
               : (page.cfg.spotifyIdleBadge ? 228 : 156)
            h: 38; round: 19; flare: 12

            // Full track pill (Always mode)
            RowLayout {
                visible: page.pillMode === "art" && page.cfg.spotifyMiniPlayer
                anchors.fill: parent; anchors.leftMargin: 6; anchors.rightMargin: 12; spacing: 8
                Rectangle {
                    Layout.preferredWidth: 26; Layout.preferredHeight: 26; radius: 6; clip: true
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: "#7B3FE4" }
                        GradientStop { position: 1.0; color: "#F46B45" }
                    }
                    Rectangle { anchors.centerIn: parent; width: 10; height: 10; radius: 5; color: "#FFD27D" }
                }
                Column {
                    Layout.fillWidth: true; Layout.alignment: Qt.AlignVCenter; spacing: 0
                    Text {
                        text: "Midnight City"; color: page.t.fg; elide: Text.ElideRight; width: parent.width
                        font { family: page.t.font; pixelSize: 12; weight: Font.DemiBold }
                    }
                    Text { text: "M83"; color: page.t.muted; font { family: page.t.font; pixelSize: 10 } }
                }
                Row {
                    spacing: 2.5; Layout.alignment: Qt.AlignVCenter
                    Repeater {
                        model: [8, 15, 11, 14]
                        Rectangle {
                            required property real modelData
                            width: 2.5; height: modelData; radius: 1.25
                            color: page.sampleAccent; anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                }
            }

            // Normal island with optional right-side album cover + wave badge
            RowLayout {
                visible: !(page.pillMode === "art" && page.cfg.spotifyMiniPlayer)
                anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 10; spacing: 10
                Text {
                    text: "9:41"; color: page.t.fg
                    font { family: page.t.font; pixelSize: 13; weight: Font.Bold }
                }
                Item { Layout.fillWidth: true }
                Row {
                    visible: page.cfg.spotifyIdleBadge
                    spacing: 6; Layout.alignment: Qt.AlignVCenter
                    Rectangle {
                        width: 22; height: 22; radius: 5; clip: true
                        anchors.verticalCenter: parent.verticalCenter
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: "#7B3FE4" }
                            GradientStop { position: 1.0; color: "#F46B45" }
                        }
                        Rectangle { anchors.centerIn: parent; width: 8; height: 8; radius: 4; color: "#FFD27D" }
                    }
                    Row {
                        spacing: 2; anchors.verticalCenter: parent.verticalCenter
                        Repeater {
                            model: [7, 13, 10, 12]
                            Rectangle {
                                required property real modelData
                                width: 2.5; height: modelData; radius: 1.25
                                color: page.sampleAccent; anchors.verticalCenter: parent.verticalCenter
                            }
                        }
                    }
                }
            }
        }
    }

    // ---- Account card (real baked icon + unified connected row)
    PsGroup {
        sys: page.sys
        RowLayout {
            Layout.fillWidth: true; spacing: 12
            Image {
                Layout.preferredWidth: 38; Layout.preferredHeight: 38
                sourceSize: Qt.size(96, 96); fillMode: Image.PreserveAspectFit
                source: "file://" + Quickshell.env("HOME") + "/.local/share/panacea-island/app-icons/spotify-client.png"
                smooth: true; mipmap: true
            }
            ColumnLayout {
                Layout.fillWidth: true; spacing: 3
                Title { text: (page.sp && page.sp.signedIn && page.sp.user) ? page.sp.user : "Spotify" }
                Row {
                    spacing: 7
                    Rectangle {
                        width: 7; height: 7; radius: 3.5; anchors.verticalCenter: parent.verticalCenter
                        color: (page.sp && page.sp.signedIn) ? page.okC : page.t.muted
                    }
                    Text {
                        text: (page.sp && page.sp.signedIn)
                              ? ("Connected" + (page.sp.product ? ("  ·  " + page.sp.product) : ""))
                              : (page.sp && page.sp.authBusy ? "Waiting for browser..." : "Not connected")
                        color: page.t.muted
                        font { family: page.t.font; pixelSize: page.t.tCaption }
                    }
                }
            }
            PkTextButton {
                sys: page.sys; visible: !!(page.sp && page.sp.signedIn)
                text: "Sign out"; danger: true
                onClicked: if (page.sp) page.sp.logout()
            }
            PkButton {
                sys: page.sys; small: true
                visible: !!(page.sp && page.sp.signedIn)
                text: "Reconnect"
                onClicked: if (page.sp) page.sp.login()
            }
        }

        ColumnLayout {
            visible: !page.sp || !page.sp.signedIn
            Layout.fillWidth: true; spacing: 10
            Rectangle { Layout.fillWidth: true; height: 1; color: page.t.divider }
            Note { text: "Create an app in the Spotify Developer Dashboard, add the redirect URI below, and paste its Client ID." }
            RowLayout {
                Layout.fillWidth: true; spacing: 8
                PkField {
                    id: cidField
                    sys: page.sys
                    Layout.fillWidth: true
                    placeholder: "Spotify Client ID"
                    text: page.sp ? page.sp.clientId : ""
                }
                PkButton {
                    sys: page.sys; kind: "primary"; small: true
                    enabled: !page.sp || !page.sp.authBusy
                    text: (page.sp && page.sp.authBusy) ? "Signing in..." : "Sign in"
                    onClicked: {
                        if (!page.sp) return;
                        var v = cidField.text.trim();
                        if (v && v !== page.sp.clientId) page.sp.saveClientId(v);
                        signInDelay.restart();
                    }
                }
                Timer { id: signInDelay; interval: 180; onTriggered: if (page.sp) page.sp.login() }
            }
            RowLayout {
                Layout.fillWidth: true; spacing: 8
                Text {
                    Layout.fillWidth: true; elide: Text.ElideRight
                    text: "Redirect URI: " + (page.sp ? page.sp.redirectUri : "http://127.0.0.1:8889/callback")
                    color: page.t.muted; font { family: page.t.font; pixelSize: 11 }
                }
                PkTextButton {
                    sys: page.sys; text: "Copy"; icon: "copy"
                    onClicked: Quickshell.execDetached(["wl-copy", page.sp ? page.sp.redirectUri : "http://127.0.0.1:8889/callback"])
                }
            }
            Text {
                visible: !!(page.sp && page.sp.authError)
                Layout.fillWidth: true; wrapMode: Text.WordWrap
                text: page.sp ? page.sp.authError : ""
                color: page.t.accentText; font { family: page.t.font; pixelSize: page.t.tCaption }
            }
        }
    }

    // ---- Behaviour switches
    PsGroup {
        sys: page.sys
        title: "Island"
        PsSwitch { sys: page.sys; label: "Spotify tab"; on: page.cfg.spotifyEnabled; onToggled: v => page.set("spotifyEnabled", v) }
        Note { Layout.topMargin: -12; text: "Library, playlists, and search." }
        PsSwitch { sys: page.sys; label: "Now playing badge"; on: page.cfg.spotifyIdleBadge; onToggled: v => page.set("spotifyIdleBadge", v) }
        Note { Layout.topMargin: -12; text: "Show album art and wave on the right side of the island." }
        PsSwitch { sys: page.sys; label: "Album colour"; on: page.cfg.spotifyAlbumAccent; onToggled: v => page.set("spotifyAlbumAccent", v) }
        Note { Layout.topMargin: -12; text: "Tint wave and progress bar from cover art." }
        PsSwitch { sys: page.sys; label: "Expand on hover"; on: page.cfg.spotifyHoverCard; onToggled: v => page.set("spotifyHoverCard", v) }
        Note { Layout.topMargin: -12; text: "Show playback controls on pointer hover." }
    }

    // ---- Mini player behaviour
    PsGroup {
        sys: page.sys
        title: "Mini player"
        PsChoice {
            sys: page.sys
            value: page.pillMode
            options: [{ id: "popup", text: "On track change" }, { id: "art", text: "Always" }, { id: "off", text: "Off" }]
            previewH: 70
            preview: Component {
                PsScreen {
                    id: mp
                    property var option: ({ id: "popup" })
                    property bool chosen: false
                    sys: page.sys; dim: 0.18
                    PsIsle {
                        sys: page.sys; animate: false
                        w: mp.option.id === "art" ? 124 : mp.option.id === "popup" ? 104 : 62
                        h: page.sys.cfg.islandStyle === "floating" ? 22 : 24
                        Row {
                            anchors.centerIn: parent; spacing: 5
                            Text {
                                visible: mp.option.id !== "art"
                                text: "9:41"; color: page.t.soft; anchors.verticalCenter: parent.verticalCenter
                                font { family: page.t.font; pixelSize: 9; weight: Font.Bold }
                            }
                            Rectangle {
                                visible: mp.option.id !== "off"
                                width: 11; height: 11; radius: 3; color: page.sampleAccent
                                anchors.verticalCenter: parent.verticalCenter
                            }
                            Rectangle {
                                visible: mp.option.id === "art"
                                width: 42; height: 4; radius: 2; color: page.t.soft
                                anchors.verticalCenter: parent.verticalCenter
                            }
                            Rectangle {
                                visible: mp.option.id !== "off"
                                width: 12; height: 8; radius: 2; color: page.sampleAccent
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }
                    }
                }
            }
            onPicked: id => {
                page.set("spotifyPillStyle", id);
                page.set("spotifyMiniPlayer", id !== "off");
            }
        }
    }
}
