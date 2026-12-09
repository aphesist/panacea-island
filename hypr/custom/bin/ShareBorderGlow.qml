import QtQuick
import QtQuick.Effects

// Full-screen share glow round the monitor border (SYSTEM.md section 10 O6).
Item {
    id: sb
    property var sys
    readonly property var t: sys.pk
    readonly property bool active: !!sys.privacyShareFull && !sys.wallsOpen
    readonly property color strokeCol: (sys.cfg.shareGlowColor === "red") ? t.accent : t.sysAccent

    anchors.fill: parent
    enabled: false
    opacity: active ? 1 : 0
    visible: opacity > 0.01
    Behavior on opacity { NumberAnimation { duration: sb.t.still ? 0 : 280 } }

    Loader {
        anchors.fill: parent
        active: sb.visible
        sourceComponent: Item {
            anchors.fill: parent
            Item {
                id: ring
                anchors.fill: parent
                visible: false
                layer.enabled: true
                Rectangle {
                    anchors.fill: parent
                    color: "transparent"
                    border { width: 5; color: sb.strokeCol }
                }
            }
            MultiEffect {
                anchors.fill: parent
                source: ring
                blurEnabled: true
                blurMax: 24
                blur: 0.7
                opacity: 0.45
            }
            Rectangle {
                anchors.fill: parent
                color: "transparent"
                border { width: 1.5; color: sb.strokeCol }
                opacity: 0.75
            }
        }
    }
}
