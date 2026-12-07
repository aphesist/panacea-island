pragma ComponentBehavior: Bound
import QtQuick

// panacea-local screens patch (build 7): the recording page, round 2 "B" (screens-r2 rec-idle /
// rec-live): sound sources as white-when-on tiles, frames and folder as pop-up choices and the
// big white shutter straight on black; while recording, one strip: dot-matrix time, the wave, a
// round Pause and the white Stop. Same API as Panacea's RecordView (written over it by
// screens-patch.py; the original stays as RecordView.qml.screens-base).
Item {
    id: view
    property var sys
    readonly property var t: sys.pk

    implicitHeight: col.implicitHeight
    focus: true
    Component.onCompleted: {
        forceActiveFocus();
        if (view.sys.cfg.recMic) view.sys.refreshMics();
    }
    // Esc goes back to the tiles (the page is opened from quick settings); recording goes on
    function goBack() { view.sys.page = "main"; return true; }
    Keys.onEscapePressed: view.goBack()

    property bool showMics: false
    readonly property bool live: view.sys.recActive
    readonly property var fpsOptions: [{ id: "30", text: "30 fps" }, { id: "60", text: "60 fps" }, { id: "120", text: "120 fps" }]
    readonly property var dirOptions: [{ id: "~/Videos", text: "Videos" }, { id: "~/Pictures", text: "Pictures" },
                                       { id: "~/Desktop", text: "Desktop" }, { id: "~/", text: "Home" }]
    readonly property string micName: {
        var d = view.sys.cfg.recMicDevice;
        if (!d) return "Default";
        var m = view.sys.recMics;
        for (var i = 0; m && i < m.count; i++) if (m.get(i).mName === d) return m.get(i).mDesc;
        return d;
    }
    function setCfg(k, v) { view.sys.cfg[k] = v; view.sys.saveCfgNow(); }

    Column {
        id: col
        width: parent.width
        spacing: view.t.groupGap

        // ------------------------------------------------------------ idle
        PkHeader {
            sys: view.sys; width: parent.width; visible: !view.live
            title: "Record"
            sub: view.sys.recError.length ? view.sys.recError : "Saves to " + view.sys.cfg.recDir
            PkIconButton { sys: view.sys; icon: "folder-open"; onClicked: view.sys.openRecordDir() }
        }

        Row {
            width: parent.width; spacing: view.t.gap; visible: !view.live
            PkTile {
                sys: view.sys; width: (parent.width - parent.spacing) / 2
                icon: "speaker-high"; title: "System sound"; sub: view.sys.cfg.recSysAudio ? "On" : "Off"
                on: view.sys.cfg.recSysAudio
                onToggled: view.setCfg("recSysAudio", !view.sys.cfg.recSysAudio)
            }
            PkTile {
                sys: view.sys; width: (parent.width - parent.spacing) / 2
                icon: "microphone"; title: "Microphone"; sub: view.sys.cfg.recMic ? view.micName : "Off"
                on: view.sys.cfg.recMic; hasPage: true
                onToggled: {
                    view.setCfg("recMic", !view.sys.cfg.recMic);
                    if (view.sys.cfg.recMic) view.sys.refreshMics();
                }
                onOpened: {
                    view.showMics = !view.showMics;
                    if (view.showMics) view.sys.refreshMics();
                }
            }
        }

        // the microphones: a pick-list on black, the chosen one bold with the thick check
        Column {
            width: parent.width; visible: !view.live && view.showMics
            Repeater {
                model: [{ mName: "", mDesc: "Default" }].concat(view.micList())
                RecMicRow { sys: view.sys; required property var modelData; width: col.width; device: modelData.mName; label: modelData.mDesc }
            }
        }

        Item {
            width: parent.width; height: 76; visible: !view.live
            Column {
                x: view.t.side - 8; anchors.verticalCenter: parent.verticalCenter; spacing: 4
                Row {
                    spacing: 0
                    PkText { sys: view.sys; role: "sub"; width: 72; leftPadding: 8; text: "Frames"; anchors.verticalCenter: parent.verticalCenter }
                    PkMenuSelect { sys: view.sys; options: view.fpsOptions; value: String(view.sys.cfg.recFps)
                                   onPicked: id => view.setCfg("recFps", Number(id)) }
                }
                Row {
                    spacing: 0
                    PkText { sys: view.sys; role: "sub"; width: 72; leftPadding: 8; text: "Folder"; anchors.verticalCenter: parent.verticalCenter }
                    PkMenuSelect { sys: view.sys; options: view.dirOptions; value: view.sys.cfg.recDir
                                   onPicked: id => view.setCfg("recDir", id) }
                }
            }
            // the shutter: the one white main action, reaching out to the 12 inset
            RecDisc { sys: view.sys;
                anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                size: 76; red: true   // owner, build 8: a red disc with a white dot
                onClicked: view.sys.startRecord()
                Rectangle { anchors.centerIn: parent; width: 26; height: 26; radius: 13; color: view.t.on }
            }
        }

        PkText {
            sys: view.sys; role: "sub"; visible: !view.live; x: view.t.side; width: parent.width - 2 * view.t.side
            color: view.t.faint
            text: view.sys.cfg.recMic ? "Mic: " + view.micName + " · right-click the tile for the list"
                                      : "Esc goes back · recording keeps the island small"
        }

        // ------------------------------------------------------------ live
        Item {
            width: parent.width; height: 56; visible: view.live
            Rectangle {
                id: dot
                x: view.t.side; anchors.verticalCenter: parent.verticalCenter
                width: 8; height: 8; radius: 4
                color: view.sys.recPaused ? view.t.muted : view.t.accent
                SequentialAnimation on opacity {
                    running: view.live && !view.sys.recPaused && !view.t.still
                    loops: Animation.Infinite
                    NumberAnimation { to: 0.35; duration: 700; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 1.0; duration: 700; easing.type: Easing.InOutSine }
                    onStopped: dot.opacity = 1
                }
            }
            DotText {
                id: clock
                x: dot.x + dot.width + 10; anchors.verticalCenter: parent.verticalCenter
                value: view.sys.recTimeText; size: 30
                color: view.sys.recPaused ? view.t.muted : view.t.fg
            }
            PkVoiceWave {
                sys: view.sys
                anchors.left: clock.right; anchors.leftMargin: 16
                anchors.right: pauseBtn.left; anchors.rightMargin: 16
                anchors.verticalCenter: parent.verticalCenter; height: 30
                listening: view.live && !view.sys.recPaused && view.sys.cfg.recMic
            }
            RecDisc { sys: view.sys;
                id: pauseBtn
                anchors.right: stopBtn.left; anchors.rightMargin: view.t.s2; anchors.verticalCenter: parent.verticalCenter
                size: 44
                onClicked: view.sys.pauseRecord()
                PkIcon { sys: view.sys; anchors.centerIn: parent; size: view.t.iMd; filled: true
                         name: view.sys.recPaused ? "play" : "pause"; color: view.t.fg }
            }
            RecDisc { sys: view.sys;
                id: stopBtn
                anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                size: 44; white: true
                onClicked: view.sys.stopRecord()
                PkIcon { sys: view.sys; anchors.centerIn: parent; size: view.t.iMd; filled: true; name: "stop"; color: view.t.onInk }
            }
        }

        Item {
            width: parent.width; height: 18; visible: view.live
            PkText {
                sys: view.sys; role: "sub"; x: view.t.side; width: parent.width - x - srcIcons.width - 2 * view.t.side
                anchors.verticalCenter: parent.verticalCenter
                elide: Text.ElideMiddle
                text: view.sys.recError.length ? view.sys.recError
                    : (view.sys.recFile.split("/").pop() + " · " + view.sys.cfg.recFps + " fps")
                color: view.sys.recError.length ? view.t.accentText : view.t.muted
            }
            Row {
                id: srcIcons
                anchors.right: parent.right; anchors.rightMargin: view.t.side; anchors.verticalCenter: parent.verticalCenter
                spacing: view.t.s2
                PkIcon { sys: view.sys; name: view.sys.cfg.recSysAudio ? "speaker-high" : "speaker-slash"; size: 16
                         filled: view.sys.cfg.recSysAudio; color: view.sys.cfg.recSysAudio ? view.t.soft : view.t.faint }
                PkIcon { sys: view.sys; name: view.sys.cfg.recMic ? "microphone" : "microphone-slash"; size: 16
                         filled: view.sys.cfg.recMic; color: view.sys.cfg.recMic ? view.t.soft : view.t.faint }
            }
        }

        Item {
            width: parent.width; height: 30; visible: view.live
            PkText { sys: view.sys; role: "sub"; x: view.t.side; anchors.verticalCenter: parent.verticalCenter
                     color: view.t.faint; text: "Esc keeps recording" }
            PkTextButton { sys: view.sys; anchors.right: parent.right; anchors.rightMargin: view.t.side - 8
                           anchors.verticalCenter: parent.verticalCenter
                           icon: "folder"; text: "Folder"; onClicked: view.sys.openRecordDir() }
        }
    }

    function micList() {
        var out = [], m = view.sys.recMics;
        for (var i = 0; m && i < m.count; i++) out.push({ mName: m.get(i).mName, mDesc: m.get(i).mDesc });
        return out;
    }
}
