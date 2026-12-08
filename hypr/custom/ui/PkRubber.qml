import QtQuick

// Panacea kit - Apple's scroll resistance. Declare one inside any Flickable / ListView / GridView:
//
//   ListView { boundsBehavior: Flickable.DragAndOvershootBounds; PkRubber {} }
//
// On a touchpad, pulling past an end gets harder the further you go (the content follows the fingers by
// d = (1 - 1/(x*0.55/D + 1)) * D, D = the view's height, as UIScrollView) and settles back smoothly
// when you let go. A mouse wheel stops dead at the ends, as on a Mac. Touch / mouse dragging uses the
// Flickable's own overshoot. A view that can't scroll is left alone (the event passes up).
WheelHandler {
    id: rb
    property Flickable view: parent && parent.parent instanceof Flickable ? parent.parent : parent
    property real over: 0                        // finger-space distance past an end (< 0 top, > 0 bottom)
    readonly property real lo: view ? view.originY - view.topMargin : 0
    readonly property real hi: view ? view.originY + view.contentHeight + view.bottomMargin - view.height : 0
    enabled: view && hi > lo + 1
    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad

    function shown(o) {   // what the content shows for a finger distance o
        var D = Math.max(120, view.height), a = Math.abs(o);
        return (o < 0 ? -1 : 1) * (1 - 1 / (a * 0.55 / D + 1)) * D;
    }
    function bound() { return view.contentY < (lo + hi) / 2 ? lo : hi; }

    onWheel: event => {
        var touch = event.pixelDelta.y !== 0;
        var d = touch ? -event.pixelDelta.y : -event.angleDelta.y * 0.5;   // + = further down
        if (d === 0) return;
        back.stop();
        var p;
        if (over !== 0) {
            var n = over + d;
            if (n * over <= 0) { p = bound() + n; over = 0; }   // came back across the end: scrolls on from it
            else { over = n; p = NaN; }
        } else p = view.contentY + d;
        if (!isNaN(p)) {
            if (p < lo) { if (touch) over = p - lo; p = lo; }
            else if (p > hi) { if (touch) over = p - hi; p = hi; }
            view.contentY = over !== 0 ? (over < 0 ? lo : hi) + shown(over) : p;
        } else view.contentY = (over < 0 ? lo : hi) + shown(over);
        settle.restart();
    }
    property Timer settle: Timer {   // the fingers (and their momentum) have gone: spring back
        interval: 80
        onTriggered: {
            rb.over = 0;
            if (rb.view.contentY < rb.lo - 0.5 || rb.view.contentY > rb.hi + 0.5) {
                back.to = rb.bound(); back.restart();
            }
        }
    }
    property NumberAnimation back: NumberAnimation {
        target: rb.view; property: "contentY"; duration: 520
        easing.type: Easing.BezierSpline; easing.bezierCurve: [0.22, 1, 0.36, 1, 1, 1]
    }
}
