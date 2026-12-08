import QtQuick
import QtQuick.Layouts

// panacea-island settings: the Colour section (SYSTEM.md 10, rounds 3-4): the hero, the Colour level tiles
// (PsTiles style, each holding a live miniature of its level), the Accent row and the Highlight row.
// Writes colourLevel / accentColor / highlightColor through the theme (island-prefs.json).
ColumnLayout {
    id: col
    property var sys
    readonly property var t: sys.pk
    Layout.fillWidth: true
    spacing: 10
    readonly property var levels: [{ id: "monochrome", text: "Monochrome" }, { id: "subtle", text: "Subtle" }, { id: "full", text: "Full" }]
    component Title: Item {
        property string title; property string val
        Layout.fillWidth: true; implicitHeight: 20
        Text { text: parent.title; color: col.t.fg; font { family: col.t.font; pixelSize: col.t.tBody; weight: Font.DemiBold } }
        Text { x: parent.width - implicitWidth; text: parent.val; color: col.t.soft; font { family: col.t.font; pixelSize: col.t.tLabel; weight: Font.Bold } }
    }
    component Card: PkSquircle {
        default property alias content: inner.data
        Layout.fillWidth: true
        implicitHeight: inner.implicitHeight + 2 * col.t.inset + 8
        radius: col.t.rSurface; outlined: true; strokeColor: col.t.stroke   // = PsGroup
        ColumnLayout { id: inner; x: col.t.inset + 4; y: col.t.inset + 4; width: parent.width - 2 * (col.t.inset + 4); spacing: 14 }
    }

    Text { Layout.leftMargin: 16; text: "Colour"; color: col.t.muted; font { family: col.t.font; pixelSize: col.t.tLabel; weight: Font.DemiBold } }
    PsHero { sys: col.sys }

    Card {
        Title { title: "Colour level"; val: col.levels[col.t.levelIndex].text }
        RowLayout {
            Layout.fillWidth: true; spacing: 10
            Repeater {
                model: col.levels
                delegate: PkSquircle {
                    id: tile
                    required property int index
                    required property var modelData
                    readonly property bool on: index === col.t.levelIndex
                    readonly property color acc: col.t.sysAccent
                    readonly property bool sub: index >= 1
                    readonly property bool full: index >= 2
                    Layout.fillWidth: true; Layout.preferredWidth: 100
                    implicitHeight: 90
                    radius: col.t.rControl
                    color: on ? col.t.selected : ma.containsMouse ? col.t.hover : col.t.veil(0)
                    outlined: true; strokeColor: on ? col.t.fg : col.t.stroke; strokeWidth: on ? 1.5 : 1
                    scale: ma.pressed ? 0.95 : 1
                    Behavior on color { ColorAnimation { duration: PkMotion.hover } }
                    Behavior on strokeColor { ColorAnimation { duration: 200 } }
                    Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.BezierSpline; easing.bezierCurve: PkMotion.curve; easing.overshoot: 3 } }
                    // the miniature: toggle + link + bar as this level draws them
                    Item {
                        anchors.horizontalCenter: parent.horizontalCenter; y: 14; width: 120; height: 34
                        PkSquircle { width: 28; height: 16; radius: 8; color: tile.sub ? tile.acc : col.t.on
                            Rectangle { x: 28 - 16 + 2; y: 2; width: 12; height: 12; radius: 6; color: tile.sub ? "#ffffff" : col.t.onInk } }
                        Text { x: 38; y: (16 - implicitHeight) / 2; text: "link"; color: tile.sub ? tile.acc : col.t.fg; font { family: col.t.font; pixelSize: 11; underline: true } }
                        Rectangle { y: 30; width: 120; height: 4; radius: 2; color: col.t.track
                            Rectangle { width: parent.width * 0.45; height: 4; radius: 2; color: tile.full ? tile.acc : col.t.fg } }
                    }
                    Text {
                        anchors.bottom: parent.bottom; anchors.bottomMargin: 12
                        x: 6; width: parent.width - 12; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                        text: tile.modelData.text; color: tile.on ? col.t.fg : col.t.muted
                        font { family: col.t.font; pixelSize: col.t.tLabel; weight: tile.on ? Font.Bold : Font.Normal }
                    }
                    Rectangle {
                        x: parent.width - 20; y: 6; width: 14; height: 14; radius: 7; color: col.t.on
                        scale: tile.on ? 1 : 0
                        Behavior on scale { NumberAnimation { duration: 300; easing.type: Easing.BezierSpline; easing.bezierCurve: PkMotion.curve } }
                        PkIcon { sys: col.sys; anchors.centerIn: parent; name: "check"; size: 10; color: col.t.onInk }
                    }
                    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: col.t.setPref("colourLevel", tile.modelData.id) }
                }
            }
        }
    }

    Card {
        z: acc.picking ? 5 : 0
        Title { title: "Accent colour"; val: acc.name }
        PsSwatches { id: acc; sys: col.sys; key: "accentColor"; value: col.t.prefs.adapter.accentColor }
    }

    Card {
        z: hl.picking ? 5 : 0
        Title { title: "Highlight colour"; val: hl.name }
        PsSwatches { id: hl; sys: col.sys; key: "highlightColor"; value: col.t.prefs.adapter.highlightColor; dim: 0.35 }
        Row {
            Text { text: "Selected text looks "; color: col.t.fg; font { family: col.t.font; pixelSize: col.t.tBody } }
            Rectangle {
                width: sample.implicitWidth; height: 20; y: -1; color: col.t.selectionAccent
                Text { id: sample; anchors.verticalCenter: parent.verticalCenter; text: "like this"; color: col.t.fg; font { family: col.t.font; pixelSize: col.t.tBody } }
            }
        }
    }
}
