import QtQuick

// build 7 (screens-patch): the recording page's round button: red = the shutter (owner, build 8: a red
// disc with a white dot), white = the main action while recording (Stop), else a control veil (Pause).
// Hover: a touch lighter red / a lighter veil / a touch dimmer white; a press only shrinks it to 0.97 (no grey).
Item {
    id: disc
    property var sys
    readonly property var t: sys.pk
    property int size: 44
    property bool white: false
    property bool red: false
    default property alias content: face.data
    signal clicked()
    width: size; height: size
    Rectangle {
        id: face
        anchors.fill: parent; radius: width / 2
        color: disc.red ? (dma.containsMouse ? Qt.lighter(disc.t.accent, 1.12) : disc.t.accent)
             : disc.white ? (dma.containsMouse ? Qt.darker(disc.t.on, 1.05) : disc.t.on)
                          : (dma.containsMouse ? disc.t.controlHover : disc.t.control)
        Behavior on color { ColorAnimation { duration: disc.t.dFast } }
        scale: dma.pressed ? 0.97 : 1
        Behavior on scale { NumberAnimation { duration: disc.t.dFast } }
    }
    MouseArea { id: dma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: disc.clicked() }
}
