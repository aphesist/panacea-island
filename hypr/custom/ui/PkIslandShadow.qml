// panacea-local motion v1
import QtQuick
import QtQuick.Effects

// Panacea kit - the island's elevation, the way macOS uses shadows: nothing while it is part of the
// screen edge (collapsed notch), a soft two-layer shadow once it lifts over the content: a wide
// ambient one falling down, and a tight contact one that keeps the edge crisp. Light from above, so
// the offset is always downward. An edge the card is attached to gets no corner: the shadow runs off screen.
Item {
    id: sh
    required property Item card
    property real radius: 26
    property real lift: 0            // 0 none ... 1 fully open
    property bool atTop: false
    property bool atBottom: false
    property bool atLeft: false
    property bool atRight: false
    property real dx: 0
    property real dy: 0

    x: card.x + dx
    y: card.y + dy
    width: card.width
    height: card.height
    scale: card.scale
    opacity: card.visible ? lift * card.opacity : 0
    visible: opacity > 0.01
    Behavior on lift { NumberAnimation { duration: 280; easing.type: Easing.BezierSpline; easing.bezierCurve: PkMotion.curve } }

    Item {
        anchors.fill: parent
        anchors.topMargin: sh.atTop ? -sh.radius : 0
        anchors.bottomMargin: sh.atBottom ? -sh.radius : 0
        anchors.leftMargin: sh.atLeft ? -sh.radius : 0
        anchors.rightMargin: sh.atRight ? -sh.radius : 0
        RectangularShadow {          // ambient
            anchors.fill: parent
            radius: sh.radius; blur: 48; offset: Qt.vector2d(0, 14)
            color: Qt.rgba(0, 0, 0, 0.48)
        }
        RectangularShadow {          // contact
            anchors.fill: parent
            radius: sh.radius; blur: 12; offset: Qt.vector2d(0, 3)
            color: Qt.rgba(0, 0, 0, 0.32)
        }
    }
}
