pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

// panacea-island settings: what asks first, ONE policy for every model (Claude, Grok, Gemini, ChatGPT, Copilot).
// A tile per level, each a live miniature of what it stops for: four sample actions (read, edit, command, delete)
// and a raised hand on the ones that wait for you. value: everything | changes | risky | never; picked(id).
RowLayout {
    id: ap
    property var sys
    readonly property var t: sys.pk
    property string value: "changes"
    signal picked(string id)
    Layout.fillWidth: true
    spacing: 10
    readonly property var rows: [{ icon: "file-text", w: 0.62 }, { icon: "pencil-simple", w: 0.78 }, { icon: "terminal-window", w: 0.5 }, { icon: "trash", w: 0.68 }]
    readonly property var levels: [
        { id: "everything", text: "Everything", cap: "Reads too", ask: [1, 1, 1, 1] },
        { id: "changes", text: "Changes", cap: "Edits, commands", ask: [0, 1, 1, 1] },
        { id: "risky", text: "Only risky", cap: "Destructive only", ask: [0, 0, 0, 1] },
        { id: "never", text: "Never", cap: "Nothing asks", ask: [0, 0, 0, 0] }]
    Repeater {
        model: ap.levels
        delegate: PkSquircle {
            id: tile
            required property var modelData
            readonly property bool on: ap.value === modelData.id
            Layout.fillWidth: true; Layout.preferredWidth: 1; Layout.preferredHeight: 146
            radius: ap.t.rControl
            color: on ? ap.t.selected : ma.containsMouse ? ap.t.hover : ap.t.veil(0)
            outlined: true; strokeColor: on ? ap.t.fg : ap.t.stroke; strokeWidth: on ? 1.5 : 1
            scale: ma.pressed ? 0.97 : 1
            Behavior on color { ColorAnimation { duration: PkMotion.hover } }
            Behavior on strokeColor { ColorAnimation { duration: 200 } }
            Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutBack; easing.overshoot: 3 } }
            Column {   // the miniature
                x: 12; y: 26; width: parent.width - 24; spacing: 6
                Repeater {
                    model: ap.rows
                    delegate: Item {
                        id: mr
                        required property var modelData
                        required property int index
                        readonly property bool asks: !!tile.modelData.ask[index]
                        width: parent.width; height: 14
                        PkIcon { sys: ap.sys; name: mr.modelData.icon; size: 14; filled: tile.on; color: tile.on ? ap.t.fg : ap.t.muted
                                 anchors.verticalCenter: parent.verticalCenter }
                        Rectangle { x: 22; width: Math.max(10, (parent.width - 50) * mr.modelData.w); height: 4; radius: 2
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: tile.on ? ap.t.soft : ap.t.divider }
                        PkIcon { sys: ap.sys; name: "hand-palm"; size: 14; filled: true; visible: mr.asks
                                 x: parent.width - width; anchors.verticalCenter: parent.verticalCenter
                                 color: tile.on ? ap.t.fg : ap.t.muted }
                        Rectangle { visible: !mr.asks; x: parent.width - 8; width: 5; height: 5; radius: 2.5
                                    anchors.verticalCenter: parent.verticalCenter; color: ap.t.divider }
                    }
                }
            }
            Text {
                x: 12; y: 106; width: parent.width - 24; elide: Text.ElideRight
                text: tile.modelData.text; color: tile.on ? ap.t.fg : ap.t.soft
                font { family: ap.t.font; pixelSize: ap.t.tBody; weight: Font.DemiBold }
            }
            Text {
                x: 12; y: 124; width: parent.width - 24; elide: Text.ElideRight
                text: tile.modelData.cap; color: ap.t.muted
                font { family: ap.t.font; pixelSize: ap.t.tCaption }
            }
            Rectangle {
                x: parent.width - 20; y: 6; width: 14; height: 14; radius: 7; color: ap.t.accentFullOn
                scale: tile.on ? 1 : 0
                Behavior on scale { NumberAnimation { duration: 300; easing.type: Easing.OutBack } }
                PkIcon { sys: ap.sys; anchors.centerIn: parent; name: "check"; size: 10; color: ap.t.onInk }
            }
            MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: ap.picked(tile.modelData.id) }
        }
    }
}
