import QtQuick

// A line of text that changes without a jump. A new `key` (another bot) slides: the old line
// leaves towards -dir as the new one comes in from +dir. The same key (a state word, a new last
// message) cross-fades in place. A change during a change waits for it (only the latest is kept).
// Each line keeps its own colour while it fades.
Item {
    id: st
    property var sys
    readonly property var t: sys.pk
    property var clock: sys ? sys.clock : null
    property string text: ""
    property string key: ""
    property color color: t.fg
    property int weight: Font.Normal
    property int px: t.tBody
    property int dir: 1
    property int align: Text.AlignHCenter
    // marquee: a line too long to fit scrolls slowly so it can be read: a hold at the start,
    // a slow scroll, a hold at the end, then it fades back to the start. Paused under the mouse.
    property bool marquee: false
    property real speed: 34              // px/s, a reading pace
    implicitHeight: a.implicitHeight

    TextMetrics { id: tm; text: st._cur; font { family: st.t.font; pixelSize: st.px; weight: st.weight } }
    readonly property real _over: Math.max(0, tm.advanceWidth - st.width + 2)
    readonly property bool _scroll: marquee && _over > 0 && _p >= 1
    property real _off: 0                // how far the line has scrolled
    property real _mfade: 1              // the line's own fade when it goes back to the start
    property string _phase: "hold0"
    property real _t: 0
    on_CurChanged: { _off = 0; _mfade = 1; _phase = "hold0"; _t = 0; }
    HoverHandler { id: mHover; enabled: st.marquee }
    BotTick { clock: st.clock; active: st._scroll && !mHover.hovered
              onTick: function (dt) {
                  st._t += dt;
                  if (st._phase === "hold0") { if (st._t > 1.6) { st._phase = "run"; st._t = 0; } }
                  else if (st._phase === "run") {
                      st._off = Math.min(st._over, st._off + st.speed * dt);
                      if (st._off >= st._over) { st._phase = "hold1"; st._t = 0; }
                  } else if (st._phase === "hold1") { if (st._t > 1.3) { st._phase = "out"; st._t = 0; } }
                  else if (st._phase === "out") {
                      st._mfade = Math.max(0, 1 - st._t / 0.32);
                      if (st._t >= 0.32) { st._off = 0; st._phase = "in"; st._t = 0; }
                  } else if (st._phase === "in") {
                      st._mfade = Math.min(1, st._t / 0.32);
                      if (st._t >= 0.32) { st._mfade = 1; st._phase = "hold0"; st._t = 0; }
                  } } }

    property string _old: ""
    property string _cur: ""
    property color _oldCol: color
    property color _curCol: color
    property string _key: ""
    property real _p: 1                  // 0..1 through the change
    property string _mode: "fade"
    property int _dir: 1
    property bool _queued: false
    readonly property real _dur: _mode === "slide" ? 0.34 : 0.24

    function _c(c) { return Qt.rgba(c.r, c.g, c.b, c.a); }
    function _start() {
        _queued = false;
        if (text === _cur && Qt.colorEqual(color, _curCol)) return;
        _mode = key !== _key ? "slide" : "fade"; _dir = dir;
        _old = _cur; _oldCol = _c(_curCol);
        _cur = text; _curCol = _c(color); _key = key;
        _p = t.still ? 1 : 0;
    }
    function _change() { if (_p < 1) _queued = true; else _start(); }
    onTextChanged: Qt.callLater(_change)
    onColorChanged: Qt.callLater(_change)
    onKeyChanged: Qt.callLater(_change)
    Component.onCompleted: { _cur = text; _curCol = _c(color); _key = key; }

    BotTick { clock: st.clock; active: st._p < 1
              onTick: function (dt) { st._p = Math.min(1, st._p + dt / st._dur); if (st._p >= 1 && st._queued) st._start(); } }
    function _e(x) { var q = Math.max(0, Math.min(1, x)); return q * q * q * (q * (q * 6 - 15) + 10); }

    Item {
        id: aBox
        width: st.width; height: a.implicitHeight
        clip: st.marquee && st._over > 0
        Text { id: a
               readonly property bool long: st.marquee && st._over > 0
               width: long ? tm.advanceWidth + 4 : st.width
               horizontalAlignment: long ? Text.AlignLeft : st.align
               elide: long ? Text.ElideNone : Text.ElideRight; maximumLineCount: 1
               text: st._cur; color: st._curCol; font { family: st.t.font; pixelSize: st.px; weight: st.weight }
               opacity: (st._mode === "slide" ? st._e((st._p - 0.15) / 0.85) : st._e(st._p)) * (long ? st._e(st._mfade) : 1)
               x: (st._mode === "slide" ? 26 * st._dir * (1 - st._e(st._p)) : 0) - (long ? st._off : 0) }
        // soft edges while the line is longer than its box (the island is black behind it)
        Rectangle { visible: a.long; width: 22; height: parent.height; anchors.left: parent.left
                    opacity: Math.min(1, st._off / 12)
                    gradient: Gradient { orientation: Gradient.Horizontal
                        GradientStop { position: 0; color: "black" } GradientStop { position: 1; color: "transparent" } } }
        Rectangle { visible: a.long; width: 22; height: parent.height; anchors.right: parent.right
                    opacity: Math.min(1, (st._over - st._off) / 12)
                    gradient: Gradient { orientation: Gradient.Horizontal
                        GradientStop { position: 0; color: "transparent" } GradientStop { position: 1; color: "black" } } }
    }
    Text { width: st.width; horizontalAlignment: st.align; elide: Text.ElideRight; maximumLineCount: 1
           visible: st._p < 1
           text: st._old; color: st._oldCol; font { family: st.t.font; pixelSize: st.px; weight: st.weight }
           opacity: st._mode === "slide" ? 1 - st._e(st._p / 0.6) : 1 - st._e(st._p)
           x: st._mode === "slide" ? -26 * st._dir * st._e(st._p) : 0 }
}
