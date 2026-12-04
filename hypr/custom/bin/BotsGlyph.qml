import QtQuick

// written by portal-patch.py (panacea-island) - boopis's mark (two rounded eyes), as in its app icon,
// recoloured to the island theme. boopis: Apache License 2.0, (c) aphesist.
Item {
    id: g
    property real size: 17
    property color color: "white"
    width: size; height: size
    readonly property real ew: size * 0.41          // one eye; the pair spans ~90% of the box
    readonly property real eh: size * 0.43
    readonly property real gap: size * 0.08
    Repeater {
        model: 2
        Rectangle {
            required property int index
            x: (g.size - 2 * g.ew - g.gap) / 2 + index * (g.ew + g.gap)
            y: (g.size - g.eh) / 2
            width: g.ew; height: g.eh; radius: g.ew * 0.42
            color: g.color; antialiasing: true
        }
    }
}
