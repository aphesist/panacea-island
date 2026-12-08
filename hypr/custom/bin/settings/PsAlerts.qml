pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

// panacea-island settings: notifications and sound - a card drops out of the island the way a real one
// would, and stays as long as you've set.
ColumnLayout {
    id: page
    property var sys
    readonly property var t: sys.pk
    readonly property var cfg: sys.cfg
    spacing: 22
    function set(k, v) { sys.cfg[k] = v; sys.saveCfg(); }
    readonly property var samples: [["Messages", "Lunch tomorrow?", "The usual place, around one.", "chat"],
                                    ["Calendar", "Design review", "Starts in ten minutes.", "calendar"],
                                    ["Downloads", "Finished", "report.pdf is ready.", "download"]]
    PsScreen {
        sys: page.sys
        implicitHeight: 250
        PsNotifDemo {
            anchors.fill: parent
            sys: page.sys; detail: true; stack: !page.cfg.notifSingle
            running: page.cfg.featNotifications; preview: page.cfg.notifPreview
            samples: page.samples
        }
    }

    PsGroup {
        sys: page.sys
        title: "Notifications"
        PsChoice {
            sys: page.sys
            value: page.cfg.notifSingle ? "single" : "stack"
            options: [{ id: "stack", text: "Stacked" }, { id: "single", text: "One at a time" }]
            previewH: 116
            preview: Component {
                // your wallpaper and the island itself, in the style that is on (notch with its shoulders, or the
                // floating one): the notification is the island growing and tucking back. Stacked keeps layers
                // behind it that each move up a place when the front one goes; one at a time grows one, rests,
                // and tucks it away before the next. One clock drives both.
                Item {
                    id: mini
                    property var option: ({})
                    property bool chosen: false
                    PsScreen {
                        sys: page.sys; anchors.fill: parent; dim: 0.15
                        PsNotifDemo { anchors.fill: parent; sys: page.sys; stack: mini.option.id === "stack"; running: mini.chosen }
                    }
                }
            }
            onPicked: id => page.set("notifSingle", id === "single")
        }
        PsSwitch { sys: page.sys; label: "Show notifications"; on: page.cfg.featNotifications; onToggled: v => page.set("featNotifications", v) }
        PsSwitch { sys: page.sys; label: "Show the message text"; on: page.cfg.notifPreview; onToggled: v => page.set("notifPreview", v) }
        SetSlider { sys: page.sys; label: "Stays for"; from: 1000; to: 20000; step: 500; value: page.cfg.notifTimeout
                    valueText: (page.cfg.notifTimeout / 1000).toFixed(1) + " s"; onMoved: v => page.set("notifTimeout", v) }
        SetSlider { sys: page.sys; label: "Urgent ones stay for"; from: 0; to: 60000; step: 1000; value: page.cfg.notifCritTimeout
                    valueText: page.cfg.notifCritTimeout === 0 ? "until answered" : (page.cfg.notifCritTimeout / 1000).toFixed(0) + " s"
                    onMoved: v => page.set("notifCritTimeout", v) }
    }

    PsGroup {
        sys: page.sys
        title: "Sound"
        PsSwitch { sys: page.sys; label: "Volume and devices"; on: page.cfg.featAudio; onToggled: v => page.set("featAudio", v) }
        PsSwitch { sys: page.sys; label: "Pop-up on volume and brightness keys"; on: page.cfg.featOsd; onToggled: v => page.set("featOsd", v) }
        PsSwitch { sys: page.sys; label: "Sound effects"; on: page.cfg.uiSounds !== false
                   onToggled: v => { page.set("uiSounds", v); if (v) page.sys.playSound("connect"); } }
        Flow {
            Layout.fillWidth: true
            spacing: 10
            visible: page.cfg.uiSounds !== false
            Repeater {
                model: [{ id: "charge", text: "Charging" }, { id: "connect", text: "Connect" }, { id: "disconnect", text: "Disconnect" },
                        { id: "screenshot", text: "Screenshot" }, { id: "voice_start", text: "Voice" }]
                PkSquircle {
                    id: snd
                    required property var modelData
                    property bool playing: false
                    width: 92; height: 70; radius: page.t.rControl
                    color: sm.containsMouse ? page.t.hover : page.t.veil(0)
                    Behavior on color { ColorAnimation { duration: PkMotion.hover } }
                    outlined: true; strokeColor: playing ? page.t.fg : page.t.stroke
                    scale: sm.pressed ? 0.95 : 1
                    Behavior on scale { NumberAnimation { duration: 240; easing.type: Easing.OutBack; easing.overshoot: 3 } }
                    Timer { id: done; interval: 900; onTriggered: snd.playing = false }
                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter; y: 16; height: 20; spacing: 3
                        Repeater {
                            model: 5
                            Rectangle {
                                id: bar
                                required property int index
                                readonly property real rest: [6, 10, 16, 10, 6][index]
                                width: 3; radius: 1.5; color: snd.playing ? "white" : page.t.muted; anchors.verticalCenter: parent.verticalCenter
                                height: rest
                                SequentialAnimation on height {
                                    running: snd.playing; loops: Animation.Infinite
                                    onRunningChanged: if (!running) bar.height = Qt.binding(() => bar.rest)
                                    NumberAnimation { to: 20; duration: 110 + bar.index * 35 }
                                    NumberAnimation { to: 4; duration: 150 + bar.index * 20 }
                                }
                            }
                        }
                    }
                    Text { anchors.bottom: parent.bottom; anchors.bottomMargin: 10; anchors.horizontalCenter: parent.horizontalCenter
                           text: snd.modelData.text; color: page.t.muted; font { family: page.t.font; pixelSize: page.t.tCaption } }
                    MouseArea { id: sm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: { page.sys.playSound(snd.modelData.id); snd.playing = true; done.restart(); } }
                }
            }
        }
    }
}
