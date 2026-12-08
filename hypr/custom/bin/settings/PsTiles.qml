pragma ComponentBehavior: Bound
import QtQuick

// panacea-island settings: on/off things you can see - a tile per thing: its icon (filled when on),
// its name, a check that pops in. items: [{ key, text, icon, on }]; flipped(key, value).
Flow {
    id: ft
    property var sys
    readonly property var t: sys.pk
    property var items: []
    property int tileW: 100
    signal flipped(string key, bool value)
    spacing: 10
    Repeater {
        model: ft.items.length
        delegate: PkSquircle {
            id: tile
            required property int index
            readonly property var it: ft.items[index]
            readonly property bool on: !!it.on
            width: ft.tileW; height: 82
            radius: ft.t.rControl
            color: on ? ft.t.selected : ma.containsMouse ? ft.t.hover : ft.t.veil(0)
            outlined: true; strokeColor: on ? ft.t.fg : ft.t.stroke; strokeWidth: on ? 1.5 : 1
            scale: ma.pressed ? 0.95 : 1
            Behavior on color { ColorAnimation { duration: PkMotion.hover } }
            Behavior on strokeColor { ColorAnimation { duration: 200 } }
            Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutBack; easing.overshoot: 3 } }
            onOnChanged: if (!ft.sys.noMotion) pop.restart()
            PkIcon {
                id: ic
                sys: ft.sys; anchors.horizontalCenter: parent.horizontalCenter; y: 17
                name: tile.it.icon; size: 24; filled: tile.on
                color: tile.on ? ft.t.fg : ft.t.muted
            }
            SequentialAnimation {
                id: pop
                NumberAnimation { target: ic; property: "scale"; to: 1.28; duration: 120; easing.type: Easing.OutCubic }
                NumberAnimation { target: ic; property: "scale"; to: 1; duration: 320; easing.type: Easing.OutBack; easing.overshoot: 3.2 }
            }
            Text {
                anchors.bottom: parent.bottom; anchors.bottomMargin: 12
                x: 6; width: parent.width - 12; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                text: tile.it.text; color: tile.on ? ft.t.fg : ft.t.muted
                font { family: ft.t.font; pixelSize: ft.t.tCaption }
            }
            Rectangle {
                x: parent.width - 20; y: 6; width: 14; height: 14; radius: 7; color: ft.t.accentFullOn
                scale: tile.on ? 1 : 0
                Behavior on scale { NumberAnimation { duration: 300; easing.type: Easing.OutBack } }
                PkIcon { sys: ft.sys; anchors.centerIn: parent; name: "check"; size: 10; color: ft.t.onInk }
            }
            MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: ft.flipped(tile.it.key, !tile.on) }
        }
    }
}
