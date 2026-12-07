import QtQuick
import Quickshell
import Quickshell.Io

// written by portal-patch.py (panacea-island) - frames of the boopis bot faces (orb 3, aphesist/orb2),
// recorded as vectors by tools/orb-frames (record.py, then smooth.py): one JSON per body shape,
// {shape, fps, orb: 3, clips: {spin, rest, "rest>out", "rest>in", idle, look, listening, ..., "<r>>in", "<r>>out"}},
// (`look`: a hover's look at the pointer, a grid of still poses {grid: [nx, ny], yaw, pitch, f}),
// a frame = {b: [x0, y0, ... 160 body points from the top], e: [[alpha, "M..Z.."], ...]} in orb units
// (older orb2 data: no rest clips, 80 points; BotOrb plays both).
// Colour is not in the data: one shape's frames serve every bot of that shape. install.sh unpacks
// them into ~/.local/share/panacea-island/orbs. Each shape loads on first use and is kept.
// The shell has one instance (sys.orbs).
Item {
    id: store
    visible: false
    property string dir: (Quickshell.env("XDG_DATA_HOME") || (Quickshell.env("HOME") + "/.local/share")) + "/panacea-island/orbs/"
    property var _cache: ({})
    property int version: 0                    // bumps when a shape arrives: bindings re-read
    readonly property var shapes: ["circle", "squircle", "soft", "wide", "tall", "bean", "drop", "ghost",
                                   "triangle", "hexagon", "diamond", "cloud", "clover", "flower", "star"]
    property bool missing: false               // no frames installed (the orbs draw nothing)

    Component { id: reader; FileView { blockLoading: true; printErrors: false } }

    // the bots' shapes, read ahead one at a time while nothing moves: a shape is ~15 MB of orb 3
    // frames (~130 ms to parse), which read on first use stalled the first spin into that bot
    property var _queue: []
    function preload(list) {
        var q = _queue.slice();
        for (var i = 0; i < list.length; i++) {
            var s = shapes.indexOf(list[i]) >= 0 ? list[i] : "circle";
            if (_cache[s] === undefined && q.indexOf(s) < 0) q.push(s);
        }
        _queue = q;
        if (q.length) ahead.restart();
    }
    Timer { id: ahead; interval: 400
        onTriggered: { var q = store._queue.slice(); var s = q.shift(); store._queue = q;
                       if (s !== undefined) store.get(s); if (q.length) ahead.restart(); } }

    function get(shape) {
        var s = shapes.indexOf(shape) >= 0 ? shape : "circle";
        if (_cache[s] !== undefined) return _cache[s];
        var fv = reader.createObject(store, { path: dir + s + ".json" });
        var d = null;
        try { d = JSON.parse(fv.text()); } catch (e) { missing = true; console.warn("orbs: no frames for", s, "in", dir); }
        fv.destroy();
        _cache[s] = d;
        version++;
        return d;
    }
}
