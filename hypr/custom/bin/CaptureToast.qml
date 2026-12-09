import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

// Hover card for a screenshot or a finished recording (the collapsed pill stays IslandPill).
// Dynamically widens the island (360..540 px) to fit any capture aspect ratio — ultra-wide strips,
// small crops, standard 16:10/4:3 landscapes, square-ish crops, and tall portraits — with
// mathematically concentric outerInset corners and standard Panacea toast actions.
ColumnLayout {
    id: cap
    property var sys
    property string path: ""
    property bool video: false
    property string poster: ""
    property string duration: ""
    readonly property var t: sys ? sys.pk : null
    readonly property int ins: t ? t.inset : 10
    readonly property string fileName: path.split("/").pop()
    readonly property string title: video ? "Recording" : "Screenshot"
    readonly property string activePath: video ? poster : path
    property int natW: 0
    property int natH: 0
    readonly property real ratio: (natW > 0 && natH > 0) ? (natW / natH) : (video ? 16 / 9 : 16 / 10)
    // Near-square and tall captures (< 1.05) use side-by-side layout; wider captures stack vertically
    readonly property bool portrait: natW > 0 && natH > 0 && ratio < 1.05
    readonly property bool ultraWide: !portrait && ratio >= 2.2
    readonly property bool tinyCrop: natW > 0 && natH > 0 && natW <= 300 && natH <= 180
    property bool copied: false

    // ---- Dynamic ideal card width (read by shell.qml capsule width; never depends on cap.width!)
    readonly property int portH: Math.round(Math.max(152, Math.min(240, 200 / Math.max(0.35, ratio))))
    readonly property int portW: Math.round(Math.max(96, Math.min(220, portH * ratio)))

    readonly property int idealFrameW: {
        if (portrait) return portW;
        if (ultraWide) {
            // Widen up to 520 px for wide strips (e.g. 677x70, 851x134, 994x350)
            var want = Math.round(Math.max(360, Math.min(520, Math.max(natW / 1.35, 420))));
            return want;
        }
        if (tinyCrop) return 340;
        if (ratio >= 1.55) return 420;   // 16:10, 16:9
        return 360;                      // 4:3, 5:4
    }
    readonly property int idealWidth: portrait
        ? Math.max(400, Math.min(480, portW + 240 + 2 * ins))
        : Math.max(360, Math.min(540, idealFrameW + 2 * ins))

    // Landscape frame height: true aspect ratio with a minimum dark stage height so ultra-thin
    // strips (e.g. 677x70) aren't crushed under the close button or corner curves.
    // Anchored to idealFrameW so height springs once cleanly without chasing cap.width.
    readonly property int landW: idealFrameW
    readonly property int naturalLandH: Math.round(landW / Math.max(1.0, ratio))
    readonly property bool paddedStage: tinyCrop || naturalLandH < 78
    readonly property int landH: paddedStage
        ? Math.round(Math.max(88, Math.min(180, (tinyCrop ? Math.min(natH, 140) : naturalLandH) + 28)))
        : Math.round(Math.max(88, Math.min(260, naturalLandH)))

    Layout.fillWidth: true
    spacing: cap.t ? cap.t.gap : 8

    onActivePathChanged: {
        natW = 0;
        natH = 0;
    }

    function fileUrl(p) { return p && p.length ? ("file://" + encodeURI(p)) : ""; }
    function mimeOf() {
        var p = path.toLowerCase();
        if (p.endsWith(".jpg") || p.endsWith(".jpeg")) return "image/jpeg";
        if (p.endsWith(".webp")) return "image/webp";
        if (p.endsWith(".gif")) return "image/gif";
        return "image/png";
    }
    function copyIt() {
        cap.copied = true; copyReset.restart();
        if (video)
            copier.command = ["sh", "-c", "printf 'file://%s' \"$1\" | wl-copy -t text/uri-list", "_", path];
        else
            copier.command = ["sh", "-c", "wl-copy -t \"$1\" < \"$2\"", "_", mimeOf(), path];
        copier.running = false; copier.running = true;
    }
    function openIt() {
        if (!sys) return;
        sys.dismissToast();
        if (video) Quickshell.execDetached(["xdg-open", path]);
        else sys.openMedia(path);
    }
    function folder() {
        if (!sys) return;
        var i = path.lastIndexOf("/");
        sys.dismissToast();
        if (i > 0) sys.openFilesAt(path.substring(0, i));
    }
    Process { id: copier }
    Timer { id: copyReset; interval: 1200; onTriggered: cap.copied = false }
    HoverHandler { id: capHover }

    Image {
        id: probe
        visible: false; asynchronous: true; cache: false
        source: cap.fileUrl(cap.activePath)
        onStatusChanged: if (status === Image.Ready && implicitWidth > 0 && implicitHeight > 0) {
            cap.natW = implicitWidth;
            cap.natH = implicitHeight;
        }
    }

    component Frame: Item {
        id: frame
        property alias source: shot.source
        property bool showPlay: false
        property bool showClose: true
        property bool insetImage: false
        property string badge: ""
        signal played()
        signal closed()

        PkSquircle {
            anchors.fill: parent
            radius: cap.t ? cap.t.rSurface : 22
            outerInset: cap.ins
            color: "#000000"
        }
        PkSquircleClip {
            anchors.fill: parent
            radius: cap.t ? cap.t.rSurface : 22
            outerInset: cap.ins
            Item {
                anchors.fill: parent
                Image {
                    id: shot
                    anchors.centerIn: parent
                    width: frame.insetImage ? Math.min(parent.width - 28, Math.max(cap.natW, 120)) : parent.width
                    height: frame.insetImage ? Math.min(parent.height - 24, Math.max(cap.natH, 48)) : parent.height
                    asynchronous: true
                    cache: false
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                    mipmap: true
                }
            }
            Rectangle {
                visible: frame.badge.length > 0
                anchors.left: parent.left; anchors.bottom: parent.bottom; anchors.margins: 8
                height: 20; width: badgeText.implicitWidth + 14; radius: 10
                color: Qt.rgba(0, 0, 0, 0.78)
                border.width: 1; border.color: cap.t ? cap.t.stroke : Qt.rgba(1, 1, 1, 0.14)
                Text {
                    id: badgeText; anchors.centerIn: parent; text: frame.badge; color: cap.t ? cap.t.fg : "#ffffff"
                    font { family: cap.t ? cap.t.font : "sans-serif"; pixelSize: cap.t ? cap.t.tCaption : 11; features: { "tnum": 1 } }
                }
            }
        }
        PkSquircle {
            anchors.fill: parent
            radius: cap.t ? cap.t.rSurface : 22
            outerInset: cap.ins
            color: "transparent"
            outlined: true
            strokeColor: cap.t ? cap.t.stroke : Qt.rgba(1, 1, 1, 0.14)
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: frame.played()
        }
        Rectangle {
            visible: frame.showPlay
            anchors.centerIn: parent; width: 44; height: 44; radius: 22
            color: cap.t ? cap.t.on : "#f4f4f4"
            PkIcon {
                sys: cap.sys; anchors.centerIn: parent; anchors.horizontalCenterOffset: 1
                name: "play"; filled: true; size: 17; color: cap.t ? cap.t.onInk : "#0a0a0a"
            }
        }
        PkSquircle {
            visible: frame.showClose
            z: 2
            anchors.top: parent.top; anchors.right: parent.right; anchors.margins: 8
            width: 28; height: 28; radius: 14
            color: Qt.rgba(0, 0, 0, 0.74)
            outlined: true; strokeColor: cap.t ? cap.t.stroke : Qt.rgba(1, 1, 1, 0.14)
            opacity: capHover.hovered ? 1 : 0.72
            Behavior on opacity { NumberAnimation { duration: cap.t ? cap.t.dFast : 120 } }
            PkIconButton { anchors.centerIn: parent; sys: cap.sys; icon: "x"; size: 12; onClicked: frame.closed() }
        }
    }

    // Landscape, wide strips, tiny crops, and recordings
    ColumnLayout {
        visible: !cap.portrait
        Layout.fillWidth: true
        spacing: cap.t ? cap.t.gap : 8

        Frame {
            Layout.fillWidth: true
            Layout.preferredHeight: cap.landH
            source: cap.fileUrl(cap.activePath)
            showPlay: cap.video
            showClose: true
            insetImage: cap.paddedStage
            badge: cap.video ? cap.duration : ""
            onPlayed: cap.openIt()
            onClosed: if (cap.sys) cap.sys.dismissToast()
        }
        ColumnLayout {
            Layout.fillWidth: true
            Layout.leftMargin: cap.t ? cap.t.side : 10
            Layout.rightMargin: cap.t ? cap.t.side : 10
            spacing: 2
            Text {
                Layout.fillWidth: true; elide: Text.ElideRight; color: cap.t ? cap.t.fg : "#ffffff"
                text: cap.title + (cap.natW > 0 ? ("  ·  " + cap.natW + " × " + cap.natH) : "")
                font { family: cap.t ? cap.t.font : "sans-serif"; pixelSize: cap.t ? cap.t.tEmph : 14; weight: Font.Bold }
            }
            Text {
                Layout.fillWidth: true; elide: Text.ElideRight; text: cap.fileName
                color: cap.t ? cap.t.muted : Qt.rgba(1, 1, 1, 0.45)
                font { family: cap.t ? cap.t.font : "sans-serif"; pixelSize: cap.t ? cap.t.tCaption : 11 }
            }
        }
        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 30
            spacing: 4
            Layout.leftMargin: 2
            Layout.rightMargin: cap.t ? (cap.t.rIsland - 15 - cap.t.inset) : 7
            Layout.bottomMargin: cap.t ? (cap.t.rIsland - 15 - cap.t.inset) : 7
            PkTextButton { sys: cap.sys; text: "Folder"; icon: "folder"; onClicked: cap.folder() }
            PkTextButton { sys: cap.sys; visible: !cap.video; text: "Open"; icon: "arrow-square-out"; onClicked: cap.openIt() }
            PkTextButton { sys: cap.sys; visible: cap.video; text: cap.copied ? "Copied" : "Copy"; icon: cap.copied ? "check" : "copy"; onClicked: cap.copyIt() }
            Item { Layout.fillWidth: true }
            PkButton {
                sys: cap.sys; kind: "primary"; small: true
                text: cap.video ? "Play" : (cap.copied ? "Copied" : "Copy")
                icon: cap.video ? "play" : (cap.copied ? "check" : "copy")
                onClicked: cap.video ? cap.openIt() : cap.copyIt()
            }
        }
    }

    // Near-square and portrait captures: true-ratio frame left, spacious metadata + actions right
    RowLayout {
        visible: cap.portrait
        Layout.fillWidth: true
        spacing: 14

        Frame {
            id: portFrame
            Layout.alignment: Qt.AlignTop
            Layout.preferredWidth: cap.portW
            Layout.preferredHeight: cap.portH
            source: cap.fileUrl(cap.activePath)
            showPlay: cap.video
            showClose: false
            insetImage: cap.tinyCrop
            badge: cap.video ? cap.duration : ""
            onPlayed: cap.openIt()
        }
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: cap.portH
            spacing: 4
            RowLayout {
                Layout.fillWidth: true
                spacing: 4
                Text {
                    Layout.fillWidth: true; elide: Text.ElideRight; color: cap.t ? cap.t.fg : "#ffffff"
                    text: cap.title
                    font { family: cap.t ? cap.t.font : "sans-serif"; pixelSize: cap.t ? cap.t.tEmph : 14; weight: Font.Bold }
                }
                PkIconButton {
                    sys: cap.sys; icon: "x"; size: 12
                    Layout.rightMargin: cap.t ? Math.max(0, cap.t.rIsland - 14 - cap.t.inset - 6) : 2
                    opacity: capHover.hovered ? 1 : 0.72
                    Behavior on opacity { NumberAnimation { duration: cap.t ? cap.t.dFast : 120 } }
                    onClicked: if (cap.sys) cap.sys.dismissToast()
                }
            }
            Text {
                Layout.fillWidth: true; color: cap.t ? cap.t.muted : Qt.rgba(1, 1, 1, 0.45)
                text: cap.natW > 0 ? (cap.natW + " × " + cap.natH) : ""
                visible: text.length > 0
                font { family: cap.t ? cap.t.font : "sans-serif"; pixelSize: cap.t ? cap.t.tCaption : 11 }
            }
            Text {
                Layout.fillWidth: true; elide: Text.ElideRight; text: cap.fileName
                color: cap.t ? cap.t.soft : Qt.rgba(1, 1, 1, 0.7)
                font { family: cap.t ? cap.t.font : "sans-serif"; pixelSize: cap.t ? cap.t.tCaption : 11 }
            }
            Item { Layout.fillHeight: true }
            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: -8
                spacing: 2
                PkTextButton { sys: cap.sys; text: "Folder"; icon: "folder"; onClicked: cap.folder() }
                PkTextButton { sys: cap.sys; visible: !cap.video; text: "Open"; icon: "arrow-square-out"; onClicked: cap.openIt() }
                PkTextButton { sys: cap.sys; visible: cap.video; text: cap.copied ? "Copied" : "Copy"; icon: cap.copied ? "check" : "copy"; onClicked: cap.copyIt() }
            }
            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: 30
                Layout.rightMargin: cap.t ? (cap.t.rIsland - 15 - cap.t.inset) : 7
                Layout.bottomMargin: cap.t ? (cap.t.rIsland - 15 - cap.t.inset) : 7
                Item { Layout.fillWidth: true }
                PkButton {
                    sys: cap.sys; kind: "primary"; small: true
                    text: cap.video ? "Play" : (cap.copied ? "Copied" : "Copy")
                    icon: cap.video ? "play" : (cap.copied ? "check" : "copy")
                    onClicked: cap.video ? cap.openIt() : cap.copyIt()
                }
            }
        }
    }
}
