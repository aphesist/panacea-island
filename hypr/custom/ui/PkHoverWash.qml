import QtQuick

// Panacea kit - the hover wash (BUILD-SPEC "HOVER vs SELECTED"): the subtle veil behind anything
// clickable while the pointer is on it (`hover`); a press adds nothing (no grey flash, owner build 5). G2
// (PkSquircle); radius = the control's (height / 2 for a pill or a round icon button).
// SELECTED never gets it: selected = filled icon + bold label, no pill. Sits behind the content
// (declare it first), fills its parent.
PkSquircle {
    id: hw
    property var sys
    readonly property var t: sys.pk
    property bool hovered: false
    property bool pressed: false
    property color tone: t.hover   // the wash's colour: `hover`; the island's tab strip uses `hoverPill`
    anchors.fill: parent
    color: hovered || pressed ? tone : "transparent"   // pressed: kept for the API, the same wash
    Behavior on color { ColorAnimation { duration: hw.t.dFast } }
}
