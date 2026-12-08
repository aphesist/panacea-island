import QtQuick
import "PkNotif.js" as Who

// Panacea kit - a notification: the app's icon (PkAppTile), "App · 14:02" (a red dot when urgent),
// the title, up to three lines of text. A click opens it; the x (on hover) forgets it. G2 corners
// (PkSquircle); the tile sits at the inset, concentric: concentric(radius, inset) (min 6).
// The app's name goes through PkNotif.js: no "Panacea", the Claude logo / critter.
PkSquircle {
    id: nc
    property var sys
    readonly property var t: sys.pk
    property string app: ""
    property string summary: ""
    property string body: ""
    property string image: ""
    property string time: ""
    property string project: ""
    property bool urgent: false
    property int lines: 3
    signal clicked()
    signal closed()

    implicitHeight: Math.max(64, textCol.implicitHeight + 28)
    radius: t.rSurface
    color: ma.containsMouse ? t.surfaceHover : t.surface
    Behavior on color { ColorAnimation { duration: nc.t.dFast } }

    MouseArea {
        id: ma; anchors.fill: parent; z: 2; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: nc.clicked()
        // inside the card's hover area, so pointing at it keeps it shown
        PkIconButton {
            sys: nc.sys
            anchors.right: parent.right; anchors.rightMargin: 8; y: 8
            icon: "x"; size: 13
            opacity: ma.containsMouse ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: nc.t.dFast } }
            onClicked: nc.closed()
        }
    }

    PkAppTile {
        id: tile
        sys: nc.sys
        x: nc.t.inset; y: nc.t.inset; width: 36; height: 36
        radius: nc.t.concentric(nc.radius, nc.t.inset)
        kind: Who.kind(nc.app); lab: Who.lab(nc.app); source: nc.image; urgent: nc.urgent; wave: false
    }

    Column {
        id: textCol
        x: nc.t.inset + 44; y: nc.t.inset; width: parent.width - x - 40   // 36 px tile at the inset + 8
        spacing: 3
        Row {
            spacing: 6
            Rectangle { visible: nc.urgent; anchors.verticalCenter: parent.verticalCenter; width: 6; height: 6; radius: 3; color: nc.t.accent }
            PkText { sys: nc.sys; role: "caption"; text: [Who.caption(nc.app, nc.project), nc.time].filter(x => x).join(" · ") }
        }
        PkText { sys: nc.sys; role: "emph"; width: parent.width; text: nc.summary; visible: text !== "" }
        Text {
            width: parent.width
            visible: nc.body !== ""
            text: nc.body
            color: nc.t.soft
            wrapMode: Text.Wrap
            maximumLineCount: nc.lines
            elide: Text.ElideRight
            textFormat: Text.StyledText      // the spec allows <b>, <i>, <a> in the body
            linkColor: nc.t.fg
            font { family: nc.t.font; pixelSize: nc.t.tLabel }
            lineHeight: 1.1
        }
    }
}
