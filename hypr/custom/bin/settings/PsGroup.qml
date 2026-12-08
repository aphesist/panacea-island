import QtQuick
import QtQuick.Layouts

// panacea-island settings: one group - a quiet caption, then a hairline surface (the composer's look)
// with air inside.
ColumnLayout {
    id: g
    property var sys
    readonly property var t: sys.pk
    property string title: ""
    default property alias content: inner.data
    property alias spacing2: inner.spacing
    Layout.fillWidth: true
    spacing: 10
    Text {
        visible: g.title.length > 0
        Layout.leftMargin: 16
        text: g.title; color: g.t.muted
        font { family: g.t.font; pixelSize: g.t.tLabel; weight: Font.DemiBold }
    }
    PkSquircle {   // G2 corners, the theme's hairline (DESIGN.md "Corners and insets")
        Layout.fillWidth: true
        implicitHeight: inner.implicitHeight + 2 * g.t.inset + 8
        radius: g.t.rSurface
        outlined: true; strokeColor: g.t.stroke
        ColumnLayout {
            id: inner
            x: g.t.inset + 4; y: g.t.inset + 4; width: parent.width - 2 * (g.t.inset + 4)
            spacing: 20
        }
    }
}
