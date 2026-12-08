import QtQuick
import QtQuick.Effects

// Panacea kit - a translucent capsule on a frosted backdrop (PkBackdrop), the way Launchpad's search field
// sits there: a light tint, a hairline that catches a little more light on top, a soft shadow. Nothing else.
Item {
    id: gl
    property bool lit: false      // typing: a touch brighter
    RectangularShadow {
        anchors.fill: parent; radius: height / 2; blur: 18; offset: Qt.vector2d(0, 4); color: Qt.rgba(0, 0, 0, 0.18)
    }
    Rectangle {
        anchors.fill: parent; radius: height / 2
        color: Qt.rgba(1, 1, 1, gl.lit ? 0.14 : 0.10)
        border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.09)
        Behavior on color { ColorAnimation { duration: 160 } }
    }
    Rectangle {                    // the top edge's light, fading out down the sides
        anchors.fill: parent; radius: height / 2; color: "transparent"
        border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.14)
        layer.enabled: true
        layer.effect: MultiEffect { maskEnabled: true; maskSource: fade; maskThresholdMin: 0.5; maskSpreadAtMin: 1.0 }
    }
    Rectangle {
        id: fade
        anchors.fill: parent; visible: false; layer.enabled: true
        gradient: Gradient { GradientStop { position: 0; color: "white" } GradientStop { position: 0.6; color: "transparent" } }
    }
}
