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
    ready: true
    // fades from the SAME rgb at alpha 0 (not from "transparent" = black at 0: the blend would pass
    // through dark grey and the pill would trail the text by most of the fade)
    color: hovered || pressed ? tone : Qt.rgba(tone.r, tone.g, tone.b, 0)   // pressed: kept for the API, the same wash
    Behavior on color { ColorAnimation { duration: hw.t.dFast } }   // the one hover timing, same as the text / icon colour
}
