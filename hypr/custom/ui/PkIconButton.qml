import QtQuick

// Panacea kit - an icon you click (bell, power, settings, search...): always white (toolbars never
// dim an icon). Hover: the round wash + a heavier outline; selected: the filled glyph, no wash
// (BUILD-SPEC "HOVER vs SELECTED"); pressed it shrinks a touch. dot: the red dot.
Item {
    id: ib
    property var sys
    readonly property var t: sys.pk
    property string icon: ""
    property int size: t.iMd
    property bool selected: false
    property bool dot: false
    property bool bright: false       // kept for old callers: every icon button is white now
    property color washTone: t.hover   // the hover wash; on a raised surface (a menu, a floating bar) use t.hoverPill
    signal clicked()
    implicitWidth: size + 14; implicitHeight: size + 14
    PkHoverWash { sys: ib.sys; radius: height / 2; tone: ib.washTone; hovered: ma.containsMouse && ib.enabled }
    PkIcon { id: glyph; sys: ib.sys; anchors.centerIn: parent; name: ib.icon; size: ib.size
             filled: ib.selected; active: ma.containsMouse && ib.enabled
             color: ib.t.fg
             opacity: ib.enabled ? 1 : 0.3
             scale: ma.pressed ? 0.97 : 1   // a press: a tiny shrink, no grey
             Behavior on scale { NumberAnimation { duration: ib.t.dFast } } }
    Rectangle { visible: ib.dot; x: glyph.x + glyph.width - width / 2 - 1; y: glyph.y - 1
                width: 7; height: 7; radius: 3.5; color: ib.t.accent }
    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ib.clicked() }
}
