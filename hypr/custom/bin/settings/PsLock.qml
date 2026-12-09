import QtQuick
import QtQuick.Layouts

// panacea-island settings: the lock screen, in miniature.
ColumnLayout {
    id: page
    property var sys
    readonly property var t: sys.pk
    readonly property var cfg: sys.cfg
    spacing: 22
    function set(k, v) { sys.cfg[k] = v; sys.saveCfg(); }
    property int dots: 0
    Timer { interval: 220; running: page.visible && !page.sys.noMotion; repeat: true; onTriggered: page.dots = (page.dots + 1) % 16 }

    PsScreen {
        sys: page.sys
        implicitHeight: 220
        blur: page.cfg.lockBlur / 96
        dim: 0.3
        Column {
            anchors.centerIn: parent
            spacing: 14
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: Qt.formatTime(new Date(), page.cfg.clock12 ? "h:mm" : "hh:mm"); color: "white"
                   font { family: page.cfg.fontDisplay || page.t.font; pixelSize: 54; weight: Font.Bold } }
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 180; height: 32; radius: 16; color: "#66000000"; border.width: 1; border.color: page.t.veil(0.2)
                Row {
                    anchors.centerIn: parent; spacing: 6
                    Repeater { model: Math.min(page.dots, 8)
                        Rectangle { width: 7; height: 7; radius: 3.5; color: "white"; scale: 0; Component.onCompleted: scale = 1
                                    Behavior on scale { NumberAnimation { duration: 240; easing.type: Easing.OutBack; easing.overshoot: 4 } } } }
                }
            }
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: page.cfg.lockHint; color: page.t.soft; font { family: page.t.font; pixelSize: 11 } }
        }
    }

    PsGroup {
        sys: page.sys
        PsSwitch { sys: page.sys; label: "Lock screen"; on: page.cfg.featLock; onToggled: v => page.set("featLock", v) }
        SetSlider { sys: page.sys; label: "Wallpaper blur"; from: 0; to: 96; step: 2; value: page.cfg.lockBlur; onMoved: v => page.set("lockBlur", v) }
        PkField { sys: page.sys; Layout.fillWidth: true; placeholder: "A line under the password box"
                  Component.onCompleted: text = page.cfg.lockHint
                  input.onTextEdited: page.set("lockHint", text) }
    }
}
