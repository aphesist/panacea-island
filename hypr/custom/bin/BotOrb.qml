import QtQuick
import QtQuick.Shapes
import "BotOrbGrok.js" as Gk

// A boopis bot's face: orb2's look and motion (aphesist/orb2), played from recorded vector frames
// (OrbStore). Shape and colour are the bot's; the eyes follow its state (`reaction`, boopis's one
// state map: idle listening thinking working compute speaking needs done error sleeping).
//
//   BotOrb { store: sys.orbs; botId: bot.id; shape: bot.shape; color: bot.color; reaction: bot.reaction }
//
// Smoothness rules (every frame continuous with the one before):
// - Frames are interpolated: the recording is 30 fps (60 for the spin); bodies always lerp point
//   to point, eyes lerp whenever two frames have the same structure.
// - A state change starts from what is on screen, never from a clip's first frame: the body morphs
//   from the current pose (a quintic ease, at rest at both ends), and so do the eyes, point to point,
//   whenever both are drawn alike (one set of eyes, never two faint ones); eyes drawn differently
//   blink (squash to a capsule and open as the new eyes, orb2's own heavy blink) or, on a turn, the
//   new eyes come in over the old, which go once covered. Where the recording's eyes change drawing
//   (the rim clipping them on a turn) the nearer frame shows, as recorded. Into a state from idle and
//   back to idle use orb2's recorded morphs; the loop after
//   them starts at its best-matching frame.
// - The orb draws as one layer: a faded parent (a page fading in) fades it whole, so the body never
//   shows through the eyes and the eyes stay ink.
// - A change that arrives during a morph waits for it (only the latest is kept).
// - A new `botId` plays the 360 degree turntable spin: while the face is at the back the silhouette
//   morphs into the next bot's and the colour blends. A second bot change early in a spin retargets
//   it; later, the next spin follows from the rest pose the spin ends on (spins start and end there).
// - `live: false` holds the current frame (a collapsed island: no loop ticking, so no wakeups);
//   transitions and spins still play.
//
// orb 3 (aphesist/orb2 3.0.x; the data says so with a `rest` clip, older data plays as above):
// - At rest (the idle state, not hovered) the bot holds its home orientation (orb 3's `home`, 38 22 -24),
//   still apart from a blink: the `rest` clip.
// - `hover` (the pointer on it) unlocks it from home and it turns to look at the pointer (`pointer`, a
//   point in the orb's own coordinates), as orb 3's lookAt does: the recorded `look` grid of still poses
//   over look yaw x pitch, blended round the pointer's direction and followed on orb 3's head spring,
//   with its blinks; it eases home when the pointer leaves. Data without the grid turns out into the
//   front-facing lively idle instead (`rest>out`, then `idle`, and `rest>in` home); a turn that is
//   undone half way plays the opposite turn from the same point of the turn.
// - Any other state turns out into that state's front-facing life (orb 3's STATE_LIFE), recorded:
//   `<r>>in` from rest (turn and face together) and `<r>>out` back to rest. Between a hover's idle and
//   a state the face blends as between two states.
// - The recordings carry orb 3's own life, so the synthetic life below stays off. Small orbs don't
//   loop: they hold the rest pose or their state's face (a hovered card looks at the pointer).
Item {
    id: orb
    property var store
    property string botId: ""
    property string shape: "circle"
    property color color: "#4fc9a8"
    property color eyeColor: "#141418"
    property string reaction: "idle"
    property bool hover: false                    // the pointer is on it: orb 3 turns out of its home pose
    property var pointer: null                     // where the pointer is (a point in the orb's coordinates): a hover looks at it
    property bool live: true
    // aliveness by size: big orbs (stage, chat, cards) loop and have orb2's quiet life (breathing,
    // blinks, slow look-arounds, small tilts; fully active only while working); small ones (tab,
    // header, pill) hold still apart from their state's face and colour, and change bot without a spin.
    property int alive: -1                         // -1 by size, 0 static, 1 alive
    property real lifeScale: 1                     // 0: the life eases out (the flying hero)
    // ---- the Grok Bot avatar's engine (BotOrbGrok.js), for every shape and colour -----------------------------------
    // `grammar: true` plays the avatar of the real Grok Bot app: a sphere with two eye capsules on it, the app's own
    // keyframed clips, its expression machine (eye shapes, lids, blinks) and its state table, driven by `reaction`
    // (idle = the still home pose, working = the working clips, answering, done). Each reaction is that state's
    // clip bag, and the engine shuffles it. "thinking" (the chat line) picks one beat at random and moves on:
    // reading, inspecting, curious, searching, scanning, or the dots. The approval card stays on its own bag.
    // The body is the
    // shape's own rest body (so any shape works) moved by the engine's offset / squash / zoom; the eyes are drawn on a
    // sphere of the shape's equal-area radius. On top of the scheduler there are callable states (the vocabulary):
    //   orb.play("reading") / play("spin", { dir: "up" }) / mood("happy") / blink() / spin("left");  orb.vocabulary lists them.
    // A play() runs until the reaction changes (the scheduler then takes over again) or release() is called.
    property bool grammar: false
    property bool _gLoaded: Gk.ready()                // the engine's private clip data is in (GrokData.qml); without it the grammar stays off
    readonly property bool _gOn: grammar && _gLoaded
    // GrokData emits ready() from Component.onCompleted, which is before Loader.onLoaded connects.
    // The first mark used to miss it and stay on the procedural face forever. Ask after the load too.
    function _gDataIn() { if (Gk.ready()) _gLoaded = true; }
    Loader { active: orb.grammar && !orb._gLoaded; source: "GrokData.qml"
             onLoaded: { if (Gk.ready()) orb._gDataIn(); else item.ready.connect(orb._gDataIn); } }
    property real eyeWide: 1.0
    property bool idleBlink: true                  // a blink every 2.8-6.5 s at rest (the app's own blink timer)
    readonly property var vocabulary: Gk.VOCAB
    readonly property var moods: Gk.EXPRESSIONS
    property var _ge: null                         // the engine
    property var _gfr: null                        // its frame
    property var _gPaths: []                       // the eyes on screen (SVG paths in px)
    property bool _gManual: false
    property string _gSeen: ""
    property string _gBeat: ""
    property real _gBeatHold: 0
    property real _gBeatUntil: 0
    property bool _gBodyReady: false
    property real _gBlinkAt: 3
    property real _gSpinMix: 0                     // 1 while orb2's bot-change spin plays (its recorded eyes show then)
    readonly property real _gMorphZoom: _gfr ? _gfr.morph.zoom : 1
    readonly property var _gm: _gOn ? _gMetrics(_data) : ({ kx: 1, ky: 1, kk: 1, ke: 1, dx: 0, dy: 0 })
    readonly property real _gK: size / _unit * _gm.kk       // the sphere's radius in px
    function _gMetrics(d) {
        var m = { kx: 1, ky: 1, kk: 1, ke: 1, dx: 0, dy: 0 };
        var c = _clipOf(d, "rest"); if (!c || !c.f || !c.f.length) return m;
        var f = c.f[0], ar = 0, n = f.b.length / 2;                  // the equal-area circle: a star or cloud gets smaller eyes than a disc
        for (var q = 0; q < n; q++) { var r2 = 2 * ((q + 1) % n); ar += f.b[2 * q] * f.b[r2 + 1] - f.b[r2] * f.b[2 * q + 1]; }
        m.kk = Math.sqrt(Math.abs(ar) / 2 / Math.PI); m.kx = m.kk; m.ky = m.kk;
        var rmin = 1e9; for (var i = 0; i + 1 < f.b.length; i += 2) rmin = Math.min(rmin, Math.hypot(f.b[i], f.b[i + 1]));
        m.ke = Math.min(m.kk, 1.1 * rmin);               // the eye sphere: inside a star's or cloud's notches
        return m;
    }
    function _gEnsure() {
        if (!_ge && _gOn) {
            _ge = Gk.Engine({ state: _gState(reaction), seed: 7, compact: size < 48 || small });
            _gSeen = reaction;
        }
    }
    function _gState(r) {
        // thinking is not this table: _gThinkPick owns it. working stays the shuffled bag (the approval card).
        return ({ idle: "rest", listening: "listening", thinking: "working", working: "working", compute: "working", speaking: "streaming",
                  needs: "blocked", done: "finished", error: "failed", sleeping: "sleeping" })[r] || "rest";
    }
    function _gThinkDue() {
        if (!_gManual) return true;
        if (_clock < _gBeatHold) return false;                 // a failed pick retries, it does not spin every frame
        return _clock >= _gBeatUntil;                          // leave before the clip wraps, so the next beat can bridge
    }
    // one random beat, never the same twice in a row. reading = side to side, inspecting = the bounce,
    // curious and searching = the big eyes, scanning = the look-around, dots = the morph.
    // durations sit under the clip length: play() bridges from the live pose. waiting for the clip to
    // finish lets it snap back to its first frame, which is the hard cut.
    function _gThinkPick() {
        var beats = ["reading", "inspecting", "curious", "searching", "scanning", "dots"];
        var n = beats.length, i = Math.floor(_rand() * n);
        if (beats[i] === _gBeat) i = (i + 1 + Math.floor(_rand() * (n - 1))) % n;
        var pick = beats[i];
        // leave well before the clip ends. the bridge itself uses the first part of this time,
        // and a one-shot holds its last frame instead of jumping back to the first.
        var dur = { reading: 4.0, inspecting: 3.8, curious: 6.8, searching: 3.0, scanning: 4.0, dots: 2.6 };
        // the recorded clips whip (reading's roll snaps back, curious dumps a frame).
        // soften chases that rotation, and slows the dots morph, on this mark only.
        _ge.soften(true);
        if (pick === "dots") _ge.setState("thinking");
        else _ge.play(pick, { loop: false, bridge: 0.75 });
        _gBeat = pick; _gManual = true; _gBeatHold = _clock + 0.4; _gBeatUntil = _clock + dur[pick];
    }
    // the callable states
    function play(name, opts) { _gEnsure(); if (!_ge) return false; _gManual = true; return _ge.play(name, opts || {}); }
    function spin(dir) { return play("spin", { dir: dir || "right" }); }
    function mood(m) { _gEnsure(); if (_ge) _ge.mood(m); }
    function blink() { _gEnsure(); if (_ge) _ge.blink(); }
    function release() {
        _gEnsure(); if (!_ge) return; _ge.mood(null); _gManual = false;
        _ge.setState(_gState(reaction));
    }
    function _gTick(dt) {
        _gEnsure();
        if (!_ge) return;
        if (!_gBodyReady) { _gBodyReady = true; if (_want() !== _shown) reactLater.restart(); }   // drop the procedural clip once
        if (reaction !== _gSeen) {
            _gSeen = reaction; _gManual = false; _ge.mood(null);
            if (reaction !== "thinking") _ge.setState(_gState(reaction));
        }
        if (idleBlink && !_gManual && _ge.state === "rest" && _clock >= _gBlinkAt) { _ge.blink(); _gBlinkAt = _clock + 2.8 + 3.7 * _rand(); }
        _ge.advance(dt);
        if (reaction === "thinking" && _gThinkDue()) _gThinkPick();   // after advance, so a finished beat is replaced before it is drawn
        _gfr = _ge.frame();
        _gPaths = Gk.eyePaths(_gfr, size / _unit * _gm.ke * eyeWide);
        _gSpinMix += ((_spin ? 1 : 0) - _gSpinMix) * Math.min(1, dt * 14);
    }
    property bool still: false                     // Reduce motion
    readonly property bool small: alive === 0 || (alive < 0 && size < 44)
    readonly property bool _loop: live && !small
    property real size: 64
    property real speed: 1
    property int dir: 1
    property bool manualClock: false              // tests: step(dt) drives it instead of the frame clock
    property var clock: null                       // or a shared clock (BotTick): clock.manual + clock.tick(dt)
    Connections { target: orb.clock && orb.clock.manual ? orb.clock : null; function onTick(dt) { orb._tick(dt * orb.speed); } }
    signal cycled()                                // a bot-change spin finished

    width: size; height: size

    readonly property var _kn: ["idle", "listening", "thinking", "working", "compute", "speaking",
                                "needs", "done", "error", "sleeping"]
    function _r(r) { return _kn.indexOf(r) >= 0 ? r : "idle"; }
    function _clipOf(d, n) { return d && d.clips ? d.clips[n] : null; }
    // orb 3 data: a home pose at rest (see the header)
    readonly property bool _v3: !!(_data && _data.clips && _data.clips.rest)
    function _isV3(d) { return !!(d && d.clips && d.clips.rest); }
    // the state to show: idle at rest is the home pose ("rest") unless hovered
    function _hasLook(d) { var c = _clipOf(d, "look"); return !!(c && c.grid); }
    function _wantFor(d) {
        var r = _r(reaction);
        if (_gOn) return _isV3(d) ? "rest" : "idle";      // the grammar plays the face; the body stays at rest
        if (r !== "idle" || !_isV3(d)) return r;
        return !hover ? "rest" : _hasLook(d) ? "look" : "idle";
    }
    function _want() { return _wantFor(_data); }
    function _baseState() { return _v3 ? "rest" : "idle"; }       // what `<r>>in` starts from and `<r>>out` ends in
    // the units drawn across `size`: orb 3's closer camera makes the turned solid larger
    readonly property real _unit: _v3 ? 2.45 : 2.2

    // ---- what plays ---------------------------------------------------------------------------
    property var _data: null
    property string _shapeShown: ""
    property string _bot: ""
    property var _src: null                        // {clip, t}: the stream
    property string _shown: "idle"                 // the state the face is in or heading to
    property var _blend: null                      // {snap, t, T, mode: "fade"|"blink"}
    property string _pending: ""                   // a state change waiting for the morph to end
    property var _spin: null                       // {a, b, ca, cb, shape, reaction, t, d}
    property var _nextSpin: null                   // a bot change waiting for the spin to end
    property color _col: color
    property color _base: color                    // the colour drawn when nothing is changing
    property var _colFade: null                    // {from, t}: the same bot's colour changing
    property var _last: null                       // the frame on screen: {b, g, ec}
    property var _vel: null                        // its velocity per second: {b, ec} (blends carry it)
    property real _dt: 1 / 60

    function _load() {
        if (!store) return;
        _data = store.get(shape); _shapeShown = shape; _bot = botId; _col = color; _base = color;
        _shown = _want();
        _src = { clip: _shown, t: 0 };
        _blend = null; _pending = ""; _spin = null; _nextSpin = null; _colFade = null; _vel = null;
        _render();
    }
    // instantBot: a bot change is a new identity, never animated (the Bots tab's flying orb, the
    // chats' orbs): shape, colour and state are the new bot's from the very next frame
    property bool instantBot: false
    // be the bot the inputs say, now (no deferred sync, no morph): call before taking over a frame
    function jump() { if (store && (_data === null || botId !== _bot || shape !== _shapeShown || !Qt.colorEqual(color, _base))) _load(); }
    // inputs change one by one when the parent switches bots: settle once, after all of them
    function _sync() {
        if (!store) return;
        if (_data === null) { _load(); return; }
        if (botId !== _bot) { if (instantBot) { _load(); return; } _bot = botId; if (small) _swapBot(); else _requestSpin(); return; }
        if (_spin) {
            if (_spin.t < 0.3) { _spin.shape = shape; _spin.b = store.get(shape); _spin.cb = _copy(color); }
            return;
        }
        if (shape !== _shapeShown) {                // the same bot's new look: a blended change
            var snap = _snapshot();
            _data = store.get(shape); _shapeShown = shape;
            if (_shown === "rest" || _shown === "idle" || _shown === "look") _shown = _want();
            _src = { clip: _shown, t: 0 };
            _startBlend(snap, _frameNow(), 0.34);
        }
        if (!Qt.colorEqual(color, _base)) { _colFade = { from: _copy(_col), t: 0 }; _base = color; }
    }
    Component.onCompleted: { _reseed(); _load(); }
    // deferred with child timers, not Qt.callLater: they die with the orb (a card's orb can go
    // before a queued call runs)
    Timer { id: syncLater; interval: 0; onTriggered: orb._sync() }
    Timer { id: reactLater; interval: 0; onTriggered: orb._react() }
    onStoreChanged: syncLater.restart()
    onBotIdChanged: { if (instantBot) jumpLater.restart(); syncLater.restart(); _reseed(); }
    // instant: once this round of input changes (botId, shape, colour) is done, before the next frame
    Timer { id: jumpLater; interval: 0; onTriggered: orb.jump() }
    onShapeChanged: syncLater.restart()
    onColorChanged: syncLater.restart()
    onReactionChanged: reactLater.restart()
    onHoverChanged: reactLater.restart()
    onPointerChanged: if (_shown === "look") _lookWake()

    // ---- state changes ------------------------------------------------------------------------
    function _react() {
        if (!_data) return;
        var to = _want();
        if (_spin) { _spin.reaction = to; return; }
        if (_blend) { _pending = to; return; }       // wait for the morph on screen to end
        _pending = "";
        if (to === _shown) return;
        var from = _shown, snap = _snapshot(), base = _baseState();
        var turning = _src ? _src.clip : "", q = 1 - _progress();
        _shown = to;
        if (to === "look") {                           // hover: out of home, looking at the pointer (orb 3's HOME_TURN)
            _lookStart();
            _src = { clip: "look", t: 0 };
            _startBlend(snap, _frameNow(), hoverTurn);
            return;
        }
        if (from === "look" && to === "rest") {        // the pointer left: home
            _src = { clip: "rest", t: _bestStart("rest", snap) / _fps("rest") };
            _startBlend(snap, _frameNow(), hoverTurn);
            return;
        }
        if (from === "rest" && to === "idle") {        // hover: turn out of home (or undo a turn home)
            _src = { clip: "rest>out", t: turning === "rest>in" ? _tAt("rest>out", q) : 0 };
            if (turning === "rest>in") { _startBlend(snap, _frameNow(), 0.2); return; }
        } else if (from === "idle" && to === "rest") { // the pointer left: turn home
            _src = { clip: "rest>in", t: turning === "rest>out" ? _tAt("rest>in", q) : 0 };
            if (turning === "rest>out") { _startBlend(snap, _frameNow(), 0.2); return; }
        }
        else if (from === base && _clipOf(_data, to + ">in")) _src = { clip: to + ">in", t: 0 };
        else if (to === base && _clipOf(_data, from + ">out")) _src = { clip: from + ">out", t: 0 };
        else _src = { clip: to, t: _bestStart(to, snap) / _fps(to) };
        _startBlend(snap, _frameNow(), 0.34);
    }

    property bool debug: false
    property real _clock: 0
    function _dbg(m) { if (debug) console.log("orbev", Math.round(_clock * 60), botId, m, _spin ? "spin.t=" + _spin.t.toFixed(3) : ""); }
    function _requestSpin() {
        _dbg("requestSpin shape=" + shape + " color=" + color);
        if (_spin) {
            if (_spin.t < 0.3) { _spin.shape = shape; _spin.b = store.get(shape); _spin.cb = _copy(color); _spin.reaction = _wantFor(_spin.b); }
            else _nextSpin = true;
            return;
        }
        _beginSpin();
    }
    // a small orb changes bot in place: one blend into the new face and colour
    function _swapBot() {
        var snap = _snapshot();
        _data = store.get(shape); _shapeShown = shape;
        _shown = _want(); _src = { clip: _shown, t: 0 };
        _colFade = { from: _copy(_col), t: 0 }; _base = color;
        _startBlend(snap, _frameNow(), 0.22);
    }
    // working: now and then a turn on the spot, like orb2 live
    function _selfSpin() {
        var snap = _snapshot();
        _spin = { a: _data, b: _data, ca: _copy(_base), cb: _copy(_base), shape: _shapeShown,
                  reaction: _shown, t: 0, d: 1, self: true };
        _pending = ""; _blend = null;
        _startBlend(snap, _frameNow(), 0.16);
    }
    function _beginSpin() {
        var snap = _snapshot();
        var nb = store.get(shape);
        _spin = { a: _data, b: nb, ca: _copy(_col), cb: _copy(color), shape: shape,
                  reaction: _wantFor(nb), t: 0, d: dir < 0 ? -1 : 1 };
        _pending = ""; _blend = null;
        // from the face on screen into the spin's rest pose: longer from further (a hovered, front-facing bot)
        var tgt = _frameNow();
        _startBlend(snap, tgt, snap && snap.b.length === tgt.b.length ? 0.16 + Math.min(0.2, _dist(snap, tgt) * 0.005) : 0.16);
    }

    // ---- the clock ----------------------------------------------------------------------------
    function step(dt) { _tick(dt); }
    FrameAnimation {
        running: !orb.manualClock && !(orb.clock && orb.clock.manual) && orb.visible && orb._data !== null
                 && (orb._loop || orb._spin !== null || orb._blend !== null || orb._colFade !== null || orb._lookBusy
                     || (orb._src !== null && orb._src.clip.indexOf(">") > 0))
        onTriggered: orb._tick(Math.min(frameTime, 0.05) * orb.speed)
    }

    // the spin's moving part: orb2 stops the turn at speed and the recording holds still after it
    function _spinEnd(c) {
        if (c._end !== undefined) return c._end;
        var last = c.f[c.f.length - 1], end = c.f.length - 1;
        for (var i = c.f.length - 1; i > 0; i--) {
            var d = 0, fr = c.f[i];
            for (var k = 0; k < fr.b.length; k++) d += Math.abs(fr.b[k] - last.b[k]);
            if (d > 0.02 || fr.e.length !== last.e.length || (fr.e.length && fr.e[0][1] !== last.e[0][1])) { end = Math.min(c.f.length - 1, i + 1); break; }
        }
        c._end = end;
        return end;
    }
    // spin time: full speed at the start, easing to rest at the end (f(0)=0, f(1)=1, f'(1)=0)
    function _spinU(t) { return t + t * t - t * t * t; }
    function _fps(clip) { var c = _clipOf(_data, clip); return c ? c.fps : 30; }

    function _tick(dt) {
        if (!_data) return;
        _clock += dt; if (dt > 0) _dt = dt;
        if (_gOn) _gTick(dt);
        if (_lookBusy && !(_src && _src.clip === "look")) _lookBusy = false;   // not looking: no clock for it
        if (_colFade) { _colFade.t += dt / 0.3; if (_colFade.t >= 1) _colFade = null; }
        if (_spin) {
            var sc = _clipOf(_spin.a, "spin");
            _spin.t += dt / (sc ? (_spinEnd(sc) + 1) / sc.fps * 1.12 : 0.8);   // the eased end takes a little longer
            if (_spin.t >= 1) { _endSpin(); return; }
        } else if (_src && _src.clip === "look") {
            _lookTick(dt);
        } else if (_src) {
            var c = _clipOf(_data, _src.clip);
            if (c && _idleHold > 0 && _src.clip === _holdClip) _idleHold -= dt;     // big idle: blinks spaced out
            else if (c) {
                _src.t += dt;
                var len = c.f.length / c.fps * (c.loop ? 1 : 1.12);   // one-shot morphs get the eased end
                if (_src.t >= len) {
                    if (c.loop) { _src.t -= len * Math.floor(_src.t / len); _dbg("wrap " + _src.clip);
                                  if (_src.clip === _holdClip && !small && !still) _idleHold = 1.6 + 2.6 * _rand(); }   // frames lerp across the seam
                    else _afterClip();
                }
            }
        }
        _lifeTick(dt);
        if (_blend) {
            _blend.t += dt;
            if (_blend.t >= _blend.T) {
                _blend = null;
                if (_pending !== "" && !_spin) reactLater.restart();
            }
        }
        _render();
    }

    // the loop whose blinks are spaced out with a hold: orb 3's still rest pose, else orb2's idle
    readonly property string _holdClip: _v3 ? "rest" : "idle"
    // an in/out morph ended: carry on in the loop it leads to, at its best-matching frame
    function _afterClip() {
        var c = _clipOf(_data, _src.clip), last = c.f[c.f.length - 1];
        var to = _src.clip === "rest>out" ? "idle" : _src.clip === "rest>in" ? "rest"
               : _src.clip.indexOf(">out") > 0 ? _baseState() : _src.clip.split(">")[0];
        var snap = _snapshot();
        _src = { clip: to, t: _bestStart(to, _unpack(last)) / _fps(to) };
        var tgt = _frameNow();
        _startBlend(snap, tgt, 0.16 + Math.min(0.24, _dist(snap, tgt) * 0.04));
    }

    function _endSpin() {
        _dbg("endSpin to " + _spin.shape + " next=" + !!_nextSpin);
        var s = _spin, snap = _snapshot();
        _spin = null;
        _data = s.b; _shapeShown = s.shape; _col = s.cb; _base = s.cb;
        if (_nextSpin) { _nextSpin = null; _beginSpin(); _render(); return; }
        _shown = _want();                          // the spin ends in the rest pose (orb 3) or the front idle
        var sbase = _baseState();
        if (_shown === "look") { _lookStart(); _src = { clip: "look", t: 0 }; }
        else if (_shown === "idle" && sbase === "rest") _src = { clip: "rest>out", t: 0 };
        else if (_shown !== sbase && _clipOf(_data, _shown + ">in")) _src = { clip: _shown + ">in", t: 0 };
        else _src = { clip: _shown, t: _bestStart(_shown, snap) / _fps(_shown) };
        _startBlend(snap, _frameNow(), _shown === "look" ? 0.3 : 0.12);   // into a look: a turn, not a snap
        if (!s.self) cycled();
        if (_want() !== _shown) _pending = _want();
        _render();
    }

    // ---- frames -------------------------------------------------------------------------------
    // a frame's eyes as numbers: [{a, subs: [[x, y, x, y, ...], ...]}], kept on the frame
    function _eyeNums(f) {
        if (f._en) return f._en;
        var groups = [];
        for (var g = 0; g < f.e.length; g++) {
            var subs = f.e[g][1].split("Z").filter(function (s) { return s.length > 0; }).map(function (s) {
                return s.replace(/[ML]/g, " ").trim().split(/\s+/).map(Number);
            });
            groups.push({ a: f.e[g][0], subs: subs });
        }
        f._en = groups;
        return groups;
    }
    function _eyeD(subs) {
        var d = "";
        for (var i = 0; i < subs.length; i++) {
            var s = subs[i];
            for (var k = 0; k < s.length; k += 2) d += (k ? "L" : "M") + s[k].toFixed(3) + " " + s[k + 1].toFixed(3);
            d += "Z";
        }
        return d;
    }
    function _sameShape(ga, gb) {
        if (!ga || !gb || ga.length !== gb.length) return false;
        for (var g = 0; g < ga.length; g++) {
            if (ga[g].subs.length !== gb[g].subs.length) return false;
            for (var i = 0; i < ga[g].subs.length; i++) if (ga[g].subs[i].length !== gb[g].subs[i].length) return false;
        }
        return true;
    }
    function _ec(groups) {
        var x = 0, y = 0, n = 0;
        for (var g = 0; g < groups.length; g++) for (var i = 0; i < groups[g].subs.length; i++) {
            var s = groups[g].subs[i];
            for (var k = 0; k < s.length; k += 2) { x += s[k]; y += s[k + 1]; n++; }
        }
        return n ? [x / n, y / n] : [0, -0.1];
    }
    function _unpack(f) { var en = _eyeNums(f); return { b: f.b, g: en, ec: _ec(en) }; }

    // two recorded frames mixed: body always, eyes when alike (else the nearer one)
    function _mixFrames(fa, fb, w) {
        var b = new Array(fa.b.length);
        for (var k = 0; k < fa.b.length; k++) b[k] = fa.b[k] + (fb.b[k] - fa.b[k]) * w;
        var ga = _eyeNums(fa), gb = _eyeNums(fb), g;
        if (_sameShape(ga, gb)) {
            g = ga.map(function (grp, gi) {
                return { a: grp.a + (gb[gi].a - grp.a) * w, subs: grp.subs.map(function (s, si) {
                    var t = gb[gi].subs[si], o = new Array(s.length);
                    for (var j = 0; j < s.length; j++) o[j] = s[j] + (t[j] - s[j]) * w;
                    return o; }) };
            });
        } else g = w < 0.5 ? ga : gb;
        return { b: b, g: g, ec: _ec(g) };
    }
    // the stream's frame now (before any blend)
    function _frameNow() {
        if (_spin) {
            var sa = _clipOf(_spin.a, "spin"), sb = _clipOf(_spin.b, "spin");
            var n = _spinEnd(sa) + 1, u = _spinU(_spin.t);
            var x = Math.min(n - 1.0001, Math.max(0, u * (n - 1)));
            if (_spin.d < 0) x = (n - 1) - x;                         // backwards: the same turn, reversed
            var i = Math.floor(x), w = x - i;
            var fa = _streamAt(sa, x, n, false);
            var fb = _streamAt(sb, Math.min(x, sb.f.length - 1.0001), sb.f.length, false);
            var m = _smooth(0.3, 0.7, u);                             // the morph happens round the back
            var b = new Array(fa.b.length);
            for (var k = 0; k < fa.b.length; k++) b[k] = fa.b[k] + (fb.b[k] - fa.b[k]) * m;
            var al = _smooth(0.42, 0.58, u);                          // the two bots' eyes cross-fade
            if (al <= 0) return { b: b, g: fa.g, ec: fa.ec };
            if (al >= 1) return { b: b, g: fb.g, ec: fb.ec };
            return _eyeUnion(b, fa.g, fb.g, al);
        }
        if (_src && _src.clip === "look" && _hasLook(_data)) return _lookFrame();
        var c = _clipOf(_data, _src ? _src.clip : "idle") || _clipOf(_data, "idle");
        var len = c.f.length, p = (_src ? _src.t : 0) * c.fps;
        if (!c.loop) p = _spinU(Math.min(1, (_src ? _src.t : 0) / (len / c.fps * 1.12))) * (len - 1);   // settle, don't stop dead
        return _streamAt(c, p, len, !!c.loop);
    }
    // a clip at fractional frame p. Eyes whose drawing changes structure between two recorded
    // frames can't be lerped: the nearer frame shows, as recorded. (They change only on a turn, when
    // the rim clips them and orb fades them there; a cross-fade of the two drawings, a frame or so
    // apart on a fast turn, showed as a doubled, see-through flicker of the eyes.)
    function _streamAt(c, p, n, loop) {
        var j = Math.floor(p), wt = p - j, a = Math.min(j, n - 1);
        var nxt = loop ? (a + 1) % n : Math.min(a + 1, n - 1);
        return _mixFrames(c.f[a], c.f[nxt], wt);
    }
    function _eyeUnion(b, go, gn, al) {
        var g = go.map(function (x) { return { a: x.a * (1 - al), subs: x.subs }; })
                  .concat(gn.map(function (x) { return { a: x.a * al, subs: x.subs }; })).slice(0, 6);
        var eo = _ec(go), en = _ec(gn);
        return { b: b, g: g, ec: go.length && gn.length ? [eo[0] + (en[0] - eo[0]) * al, eo[1] + (en[1] - eo[1]) * al] : (go.length ? eo : en) };
    }
    // a turn undone half way: the opposite turn from the same progress (the eased clock inverted)
    function _progress() {
        var c = _clipOf(_data, _src ? _src.clip : "");
        if (!c || c.loop || c.grid) return 1;
        return _spinU(Math.min(1, _src.t / (c.f.length / c.fps * 1.12)));
    }
    function _tAt(clip, q) {
        var c = _clipOf(_data, clip);
        if (!c) return 0;
        var lo = 0, hi = 1, x = Math.max(0, Math.min(1, q));
        for (var it = 0; it < 30; it++) { var m = (lo + hi) / 2; if (_spinU(m) < x) lo = m; else hi = m; }
        return lo * c.f.length / c.fps * 1.12;
    }
    // the loop frame that best continues `f`: same eye structure, nearest body and gaze
    function _bestStart(clip, f) {
        var c = _clipOf(_data, clip);
        if (!c || !f) return 0;
        var best = 1e9, bi = 0;
        var n = c.f.length;
        for (var i = 0; i < n; i++) {
            var fr = c.f[i], d = 0;
            if (f.g.length) {                           // not into (or just before) a turn with the face round the back
                var hidden = false;
                for (var h = -3; h <= 24 && !hidden; h++) hidden = c.f[((i + h) % n + n) % n].e.length === 0;
                if (hidden) continue;
            }
            for (var k = 0; k < fr.b.length; k += 4) d += Math.abs(fr.b[k] - f.b[k]) + Math.abs(fr.b[k + 1] - f.b[k + 1]);
            var en = _eyeNums(fr), e = _ec(en);
            d += 6 * (Math.abs(e[0] - f.ec[0]) + Math.abs(e[1] - f.ec[1])) + (_sameShape(en, f.g) ? 0 : 2);
            if (d < best) { best = d; bi = i; }
        }
        return bi;
    }
    // the frame on screen, with its velocity: a blend's source keeps moving and eases to a stop
    // (tau 70 ms) instead of freezing, so a change never kinks the motion
    function _snapshot() {
        if (!_last) return null;
        var v = _vel && _vel.b.length === _last.b.length ? _vel : { b: new Array(_last.b.length).fill(0), ec: [0, 0] };
        return { b: _last.b.slice(), g: _last.g, ec: _last.ec.slice(), v: v.b.slice(), vec: v.ec.slice() };
    }
    readonly property real _tau: 0.07
    function _carry(t) { return _tau * (1 - Math.exp(-t / _tau)); }
    function _dist(a, b) {
        var d = 0; for (var k = 0; k < a.b.length; k++) d += Math.abs(a.b[k] - b.b[k]);
        return d + 6 * (Math.abs(a.ec[0] - b.ec[0]) + Math.abs(a.ec[1] - b.ec[1]));
    }
    // the body's points turned (cyclically) to start where another body's do: recordings of a turned
    // bot (orb 3's home pose) start their outline elsewhere than front-facing ones (a star's top arm
    // differs), and a morph between them must go arm to arm, not fold the arms in
    function _bodyShift(a, b) {
        var n = Math.floor(Math.min(a.length, b.length) / 2);
        if (a.length !== b.length || n < 8) return 0;
        var best = 1e9, bs = 0, st = Math.max(1, Math.floor(n / 40));
        for (var sh = 0; sh < n; sh++) {
            var d = 0;
            for (var q = 0; q < n && d < best; q += st) { var r = 2 * ((q + sh) % n); d += Math.abs(a[r] - b[2 * q]) + Math.abs(a[r + 1] - b[2 * q + 1]); }
            if (d < best) { best = d; bs = sh; }
        }
        return bs;
    }
    function _rot(a, sh) {
        if (!sh || !a) return a;
        var n = a.length / 2, o = new Array(a.length);
        for (var q = 0; q < n; q++) { var r = 2 * ((q + sh) % n); o[2 * q] = a[r]; o[2 * q + 1] = a[r + 1]; }
        return o;
    }
    function _startBlend(snap, target, T) {
        if (!snap) return;
        var bsh = _bodyShift(snap.b, target.b);
        if (bsh) {                                 // the frame on screen, renumbered like the target
            snap.b = _rot(snap.b, bsh); snap.v = _rot(snap.v, bsh);
            if (_last && _last.b.length === snap.b.length) _last = { b: _rot(_last.b, bsh), g: _last.g, ec: _last.ec };
            if (_vel && _vel.b.length === snap.b.length) _vel = { b: _rot(_vel.b, bsh), ec: _vel.ec };
        }
        _dbg("blend T=" + T + " into " + (_spin ? "spin" : _src.clip));
        var alike = _sameShape(snap.g, target.g)
                    && Math.abs(snap.ec[0] - target.ec[0]) + Math.abs(snap.ec[1] - target.ec[1]) < 0.25;
        // already there (a turn out of the still rest pose): a blend of no length, which still runs the pending change after it
        if (alike && _dist(snap, target) < 0.4) { _blend = { snap: snap, t: 0, T: 0.001, mode: "fade", morph: true }; return; }
        // orb 3 turns without a blink: into a turn (out of home or back) or between eyes drawn alike
        // the eyes glide across (a cross-fade on the move); unlike eyes still blink, which reads
        // better than two faces on top of each other
        var glide = _v3 && !_spin && snap.g.length > 0 && target.g.length > 0
                    && (_sameShape(snap.g, target.g) || (_src && _src.clip.indexOf("rest>") === 0));
        _blend = { snap: snap, t: 0, T: T, mode: alike || glide ? "fade" : "blink", morph: _sameShape(snap.g, target.g) };
        if (alike) _blend.T = Math.min(T, 0.2);
        else if (glide) _blend.T = Math.min(T, 0.26);
    }

    // orb2's curves
    function _smooth5(x) { var t = Math.max(0, Math.min(1, x)); return t * t * t * (t * (t * 6 - 15) + 10); }
    function _easeMorph(x) { var t = Math.max(0, Math.min(1, x)); return 0.45 * _smooth5(t) + 0.55 * (1 - Math.pow(1 - t, 3.4)); }
    function _smooth(e0, e1, x) { var t = Math.max(0, Math.min(1, (x - e0) / (e1 - e0))); return t * t * (3 - 2 * t); }
    // a colour read from a property is a live reference in Qt 6: keep copies, not references
    function _copy(c) { return Qt.rgba(c.r, c.g, c.b, c.a); }
    function _mix(a, b, w) { return Qt.rgba(a.r + (b.r - a.r) * w, a.g + (b.g - a.g) * w, a.b + (b.b - a.b) * w, a.a + (b.a - a.a) * w); }

    // ---- compose what is drawn ---------------------------------------------------------------
    function _render() {
        var cur = _frameNow();
        var shown = { b: cur.b, g: cur.g, ec: cur.ec };
        var layA = { g: [], a: 0, sy: 1, dx: 0, dy: 0, ec: cur.ec }, layB = { g: cur.g, a: 1, sy: 1, dx: 0, dy: 0, ec: cur.ec };
        if (_blend) {
            var s = _blend.snap, e = _smooth5(_blend.t / _blend.T), cw = _carry(_blend.t);
            var b = new Array(cur.b.length);
            for (var k = 0; k < cur.b.length; k++) { var sk = s.b[k] + s.v[k] * cw; b[k] = sk + (cur.b[k] - sk) * e; }
            shown.b = b;
            var sx = s.ec[0] + s.vec[0] * cw, sy = s.ec[1] + s.vec[1] * cw;
            var px = sx + (cur.ec[0] - sx) * e, py = sy + (cur.ec[1] - sy) * e;
            layA = { g: s.g, ec: s.ec, dx: px - s.ec[0], dy: py - s.ec[1], sy: 1, a: 0 };
            layB = { g: cur.g, ec: cur.ec, dx: px - cur.ec[0], dy: py - cur.ec[1], sy: 1, a: 0 };
            if (_sameShape(s.g, cur.g)) {
                // eyes drawn alike morph, point to point: one set, opaque all the way
                var gm = _lerpGroups(s.g, cur.g, e), em = _ec(gm);
                layA = { g: [], ec: em, dx: 0, dy: 0, sy: 1, a: 0 };
                layB = { g: gm, ec: em, dx: px - em[0], dy: py - em[1], sy: 1, a: 1 };
            }
            // a morph whose target changed drawing on the way (a spin's eyes reaching the rim): the new
            // drawing, opaque, where the morph had got to; never the two drawings faint on each other
            else if (_blend.morph) { layA.a = 0; layB.a = 1; }
            // the new eyes come in over the old ones, which stay until covered: no see-through middle
            else if (_blend.mode === "fade") { layA.a = 1 - _smooth5((e - 0.55) / 0.45); layB.a = _smooth5(e / 0.55); }
            else {
                // a heavy blink: the old eyes close to a capsule, the new ones open from it
                var u = _blend.t / _blend.T;
                layA.sy = 1 - 0.86 * _smooth5(u / 0.5);
                layB.sy = 0.14 + 0.86 * _smooth5((u - 0.5) / 0.5);
                layA.a = 1 - _smooth(0.44, 0.56, u);
                layB.a = _smooth(0.44, 0.56, u);
            }
            shown.g = e < 0.5 ? s.g : cur.g;
            shown.ec = [px, py];
        }
        if (_shown === "look" && _lookBlinkAmt > 0) {   // orb 3's blink: a heavy capsule
            layB = Object.assign({}, layB, { sy: layB.sy * (1 - 0.86 * _lookBlinkAmt) });
            layA = Object.assign({}, layA, { sy: layA.sy * (1 - 0.86 * _lookBlinkAmt) });
        }
        if (_last && _last.b.length === shown.b.length && _dt > 0) {
            var vb = new Array(shown.b.length);
            for (var q = 0; q < shown.b.length; q++) vb[q] = (shown.b[q] - _last.b[q]) / _dt;
            _vel = { b: vb, ec: [(shown.ec[0] - _last.ec[0]) / _dt, (shown.ec[1] - _last.ec[1]) / _dt] };
        }
        if (_life.gx !== 0 || _life.gy !== 0) {
            layA = Object.assign({}, layA, { dx: layA.dx + _life.gx, dy: layA.dy + _life.gy });
            layB = Object.assign({}, layB, { dx: layB.dx + _life.gx, dy: layB.dy + _life.gy });
        }
        _last = shown;
        _body = _smoothPath(shown.b, orb.size / orb._unit);
        _layA = layA; _layB = layB;
        _eA = layA.a > 0.003 ? layA.g.map(function (x) { return [x.a, orb._eyeD(x.subs)]; }) : [];
        _eB = layB.a > 0.003 ? layB.g.map(function (x) { return [x.a, orb._eyeD(x.subs)]; }) : [];
        _col = _spin ? _mix(_spin.ca, _spin.cb, _smooth(0.3, 0.7, _spinU(_spin.t)))
             : _colFade ? _mix(_colFade.from, _base, _smooth5(_colFade.t)) : _base;
    }
    // ---- a hover's look at the pointer (orb 3's lookAt) ------------------------------------------
    // the look orb 3 takes toward a point (its _update: ly = atan(dx / D) * 1.25, lp = atan(-dy / D) * 1.22),
    // D scaled to the orb (orb's 250 px floor would leave a small orb nearly still); followed on orb 3's
    // head spring (68, damping 11.5), blinking every few seconds; the pose is the recorded `look` grid
    // blended bilinearly round it
    property var _look: ({ y: 0, p: 0, vy: 0, vp: 0, ty: 0, tp: 0 })
    // the owner found orb 3's 0.4 s turn and stiff head spring too abrupt on the island: a slower,
    // eased turn in and out of hover, and a softer spring while it follows the pointer
    property real hoverTurn: 0.85
    property real lookK: 26
    property real lookDamp: 9
    property bool _lookBusy: false
    property real _lookBlinkAt: -9
    property real _lookNextBlink: 3
    property real _lookBlinkAmt: 0
    function _lookTarget() {
        var g = _clipOf(_data, "look"), ty = 0, tp = 0;
        if (pointer && pointer.x !== undefined) {
            var D = Math.max(8, size * 1.2), dx = pointer.x - width / 2, dy = pointer.y - height / 2;
            ty = Math.atan(dx / D) * 1.25; tp = Math.atan(-dy / D) * 1.22;
        }
        if (g && g.grid) {
            ty = Math.max(g.yaw[0], Math.min(g.yaw[g.yaw.length - 1], ty));
            tp = Math.max(g.pitch[g.pitch.length - 1], Math.min(g.pitch[0], tp));
        }
        return [ty, tp];
    }
    function _lookStart() {
        var t = _lookTarget();
        _look = { y: t[0], p: t[1], vy: 0, vp: 0, ty: t[0], tp: t[1] };
        _lookNextBlink = _clock + 1.6 + 2.4 * _rand(); _lookBlinkAt = -9; _lookBlinkAmt = 0;
        _lookBusy = true;
    }
    function _lookWake() { var t = _lookTarget(); _look.ty = t[0]; _look.tp = t[1]; _lookBusy = true; }
    function _lookTick(dt) {
        var L = _look, n = Math.max(1, Math.ceil(dt / 0.004)), h = dt / n;
        for (var i = 0; i < n; i++) {
            L.vy += (L.ty - L.y) * lookK * h; L.vy *= Math.exp(-lookDamp * h); L.y += L.vy * h;
            L.vp += (L.tp - L.p) * lookK * h; L.vp *= Math.exp(-lookDamp * h); L.p += L.vp * h;
        }
        var settled = Math.abs(L.ty - L.y) < 2e-3 && Math.abs(L.vy) < 2e-2 && Math.abs(L.tp - L.p) < 2e-3 && Math.abs(L.vp) < 2e-2;
        if (settled) { L.y = L.ty; L.p = L.tp; L.vy = 0; L.vp = 0; }
        // blinks: orb 3's envelope (0.2 s, sin^0.82), every 2.1 to 5.7 s; still (Reduce motion): none
        if (!still && _clock >= _lookNextBlink) { _lookBlinkAt = _clock; _lookNextBlink = _clock + 2.1 + 3.6 * _rand(); }
        var bl = (_clock - _lookBlinkAt) / 0.2;
        _lookBlinkAmt = bl >= 0 && bl < 1 ? Math.pow(Math.sin(bl * Math.PI), 0.82) : 0;
        // keep the clock running while it moves or blinks; a big orb's clock runs anyway (_loop)
        _lookBusy = !settled || _lookBlinkAmt > 0 || (!small && live);
        if (settled && _lookBlinkAmt === 0) lookIdle.restart();
    }
    // a still look still blinks: wake for the next one
    Timer { id: lookIdle; interval: Math.max(16, (orb._lookNextBlink - orb._clock) * 1000)
            onTriggered: if (orb._shown === "look") orb._lookBusy = true }
    function _lookFrame() {
        var g = _clipOf(_data, "look"), nx = g.grid[0], ny = g.grid[1];
        var fx = (_look.y - g.yaw[0]) / (g.yaw[1] - g.yaw[0]), fy = (_look.p - g.pitch[0]) / (g.pitch[1] - g.pitch[0]);
        fx = Math.max(0, Math.min(nx - 1, fx)); fy = Math.max(0, Math.min(ny - 1, fy));
        var i = Math.min(nx - 2, Math.floor(fx)), j = Math.min(ny - 2, Math.floor(fy)), wx = fx - i, wy = fy - j;
        var f = g.f;
        var top = _mixUnpacked(_unpack(f[j * nx + i]), _unpack(f[j * nx + i + 1]), wx);
        var bot = _mixUnpacked(_unpack(f[(j + 1) * nx + i]), _unpack(f[(j + 1) * nx + i + 1]), wx);
        return _mixUnpacked(top, bot, wy);
    }
    function _mixUnpacked(a, b, w) {
        var bb = new Array(a.b.length);
        for (var k = 0; k < a.b.length; k++) bb[k] = a.b[k] + (b.b[k] - a.b[k]) * w;
        var g = _sameShape(a.g, b.g) ? _lerpGroups(a.g, b.g, w) : (w < 0.5 ? a.g : b.g);
        return { b: bb, g: g, ec: _ec(g) };
    }
    // two sets of eyes drawn alike, point to point; each outline turned to start where the other's
    // does (the recorder's outlines start anywhere), so a morph never twists
    // (and each eye to the nearer eye: the recorder lists them in any order)
    function _lerpGroups(ga, gb, w) {
        return ga.map(function (grp, gi) {
            var tb = orb._pairSubs(grp.subs, gb[gi].subs);
            return { a: grp.a + (gb[gi].a - grp.a) * w, subs: grp.subs.map(function (s, si) { return orb._lerpRing(s, tb[si], w); }) };
        });
    }
    // one outline into another: its middle moves on a line and its shape (seen from the middle, same
    // winding, turned to start alike) lerps, so an eye keeps its size all the way across the face
    function _lerpRing(s, t, w) {
        var n = s.length / 2, cs = _subC(s), ct = _subC(t), o = new Array(s.length);
        if (n < 3) { for (var k = 0; k < s.length; k++) o[k] = s[k] + (t[k] - s[k]) * w; return o; }
        var rs = new Array(s.length), rt = new Array(s.length);
        for (var q = 0; q < n; q++) { rs[2 * q] = s[2 * q] - cs[0]; rs[2 * q + 1] = s[2 * q + 1] - cs[1]; }
        var rev = (_area(s) > 0) !== (_area(t) > 0);
        for (q = 0; q < n; q++) { var u = rev ? n - 1 - q : q; rt[2 * q] = t[2 * u] - ct[0]; rt[2 * q + 1] = t[2 * u + 1] - ct[1]; }
        var sh = _ringShift(rs, rt), mx = cs[0] + (ct[0] - cs[0]) * w, my = cs[1] + (ct[1] - cs[1]) * w;
        for (q = 0; q < n; q++) {
            var r = 2 * ((q + sh) % n);
            o[2 * q] = mx + rs[2 * q] + (rt[r] - rs[2 * q]) * w; o[2 * q + 1] = my + rs[2 * q + 1] + (rt[r + 1] - rs[2 * q + 1]) * w;
        }
        return o;
    }
    function _area(s) { var a = 0, n = s.length / 2; for (var q = 0; q < n; q++) { var r = 2 * ((q + 1) % n); a += s[2 * q] * s[r + 1] - s[r] * s[2 * q + 1]; } return a; }
    function _subC(s) { var x = 0, y = 0, n = s.length / 2; for (var k = 0; k < s.length; k += 2) { x += s[k]; y += s[k + 1]; } return n ? [x / n, y / n] : [0, 0]; }
    // b's outlines in the order that puts each nearest a's, both seen from their own middle (left eye to
    // left eye however far the gaze moves), greedy, among outlines of the same length
    function _pairSubs(sa, sb) {
        if (sa.length < 2) return sb;
        function rel(cs) { var mx = 0, my = 0; cs.forEach(function (c) { mx += c[0]; my += c[1]; }); mx /= cs.length; my /= cs.length;
                           return cs.map(function (c) { return [c[0] - mx, c[1] - my]; }); }
        var ca = rel(sa.map(_subC)), cb = rel(sb.map(_subC)), used = [], out = new Array(sa.length);
        for (var i = 0; i < sa.length; i++) {
            var best = -1, bd = 1e9;
            for (var j = 0; j < sb.length; j++) {
                if (used[j] || sb[j].length !== sa[i].length) continue;
                var d = Math.abs(ca[i][0] - cb[j][0]) + Math.abs(ca[i][1] - cb[j][1]);
                if (d < bd) { bd = d; best = j; }
            }
            if (best < 0) return sb;
            used[best] = true; out[i] = sb[best];
        }
        return out;
    }
    function _ringShift(s, t) {
        var n = s.length / 2;
        if (n < 4) return 0;
        var best = 1e9, bs = 0, st = Math.max(1, Math.floor(n / 16));
        for (var sh = 0; sh < n; sh++) {
            var d = 0;
            for (var q = 0; q < n && d < best; q += st) { var r = 2 * ((q + sh) % n); d += Math.abs(t[r] - s[2 * q]) + Math.abs(t[r + 1] - s[2 * q + 1]); }
            if (d < best) { best = d; bs = sh; }
        }
        return bs;
    }

    // ---- life ----------------------------------------------------------------------------------
    property real _idleHold: 0
    property real _lifeT: 0
    property real _amp: 0
    property real _nextSelfSpin: 6
    property var _life: ({ tilt: 0, breath: 1, bob: 0, gx: 0, gy: 0 })
    property var _g: ({ x: 0, y: 0, vx: 0, vy: 0, tx: 0, ty: 0, next: 1 })
    property var _bias: null                       // adopted life: {tilt, breath, bob, t}
    property int _seed: 0
    function _reseed() { var h = 2166136261; for (var i = 0; i < botId.length; i++) { h ^= botId.charCodeAt(i); h = Math.imul(h, 16777619) >>> 0; } _seed = h; }
    function _rand() {                             // mulberry32: the same life for the same bot, every run
        _seed = (_seed + 0x6D2B79F5) >>> 0; var t = _seed;
        t = Math.imul(t ^ (t >>> 15), t | 1); t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
        return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
    }
    readonly property var _moodAmp: ({ idle: 1, sleeping: 0.35, working: 2.2, compute: 2.2, thinking: 1.4, speaking: 1.2,
                                       listening: 0.7, needs: 1.3, done: 1.1, error: 0.6 })
    function _lifeTick(dt) {
        if (small && _amp === 0 && !_bias) return;
        _lifeT += dt;
        var target = (small || still || _v3) ? 0 : (_moodAmp[_shown] || 1) * lifeScale;   // orb 3: recorded life
        _amp += (target - _amp) * Math.min(1, dt * 2.2);
        if (Math.abs(_amp) < 0.0005 && target === 0) _amp = 0;
        var a = _amp, t = _lifeT, w = Math.max(0, Math.min(1.2, a - 1));        // w: the working part
        var tilt = a * (1.5 * Math.sin(6.2832 * t / 7.3 + 1.1) + 0.8 * Math.sin(6.2832 * t / 3.1 + 2.3));
        var breath = 1 + 0.011 * Math.min(a, 1.3) * Math.sin(6.2832 * t / 4.4);
        var bob = -0.028 * w * Math.sin(6.2832 * t * 0.85);
        // look-arounds: a new spot every few seconds, reached on a critically damped spring
        var g = _g;
        if (t >= g.next) {
            var r = (0.035 + 0.03 * w) * Math.min(a, 1.6), ang = 6.2832 * _rand();
            g.tx = r * Math.cos(ang) * _rand(); g.ty = r * Math.sin(ang) * _rand() - (_shown === "thinking" ? 0.03 * a : 0);
            if (_rand() < 0.3) { g.tx = 0; g.ty = 0; }                          // back to you
            g.next = t + (w > 0 ? 1.2 + 1.6 * _rand() : 2.8 + 4 * _rand());
        }
        var om = w > 0 ? 11 : 7, n = Math.max(1, Math.ceil(dt / 0.004)), h = dt / n;
        for (var i = 0; i < n; i++) {
            g.vx += (om * om * (g.tx - g.x) - 2 * om * g.vx) * h; g.x += g.vx * h;
            g.vy += (om * om * (g.ty - g.y) - 2 * om * g.vy) * h; g.y += g.vy * h;
        }
        if (_bias) {                                                            // an adopted pose eases into this one
            _bias.t += dt; var k = 1 - _smooth5(_bias.t / 0.6);
            tilt += _bias.tilt * k; breath += _bias.breath * k; bob += _bias.bob * k;
            if (_bias.t >= 0.6) _bias = null;
        }
        _life = { tilt: tilt, breath: breath, bob: bob, gx: g.x, gy: g.y };
        if (!small && !still && w > 0.5 && !_spin && !_blend && t > _nextSelfSpin) {
            _nextSelfSpin = t + 9 + 6 * _rand();
            _selfSpin();
        } else if (w <= 0.5 && _nextSelfSpin < t + 3) _nextSelfSpin = t + 4 + 4 * _rand();
    }
    // hand-offs between two orbs of the same bot (the flying hero of the Bots tab)
    function frameSnapshot() { return _snapshot(); }
    function adoptFrame(snap) { if (snap && _data && _last) _startBlend(snap, _frameNow(), 0.22); }
    function lifeSnapshot() { return { amp: _amp, tilt: _life.tilt, breath: _life.breath, bob: _life.bob, g: Object.assign({}, _g) }; }
    function adoptLife(l) {
        if (!l) return;
        _tick(0);
        _amp = l.amp;
        _bias = { tilt: l.tilt - _life.tilt, breath: l.breath - _life.breath, bob: l.bob - _life.bob, t: 0 };
        _g = Object.assign({}, _g, { x: l.g.x, y: l.g.y, vx: l.g.vx, vy: l.g.vy });
    }
    function resetLife() { _amp = 0; _bias = null; _g = Object.assign({}, _g, { x: 0, y: 0, vx: 0, vy: 0, tx: 0, ty: 0 }); }

    // the body outline as a closed Catmull-Rom spline through the recorded points (80 in orb2 data,
    // 160 in orb 3's), in pixels: straight lines show facets at stage size, and tiny path units (the
    // body is ~2 across, scaled ~30x) made the curve renderer's edges rough
    property string _body: ""
    onSizeChanged: if (_last && _last.b) _body = _smoothPath(_last.b, size / _unit)
    on_UnitChanged: if (_last && _last.b) _body = _smoothPath(_last.b, size / _unit)
    function _smoothPath(b, k) {
        // orb 3's 160 points: the spline goes through every other one (80 segments, as smooth, half
        // the curve renderer's work per frame)
        var st = b.length > 200 ? 2 : 1, n = Math.floor(b.length / 2 / st);
        if (n < 3) return "";
        function X(i) { i = (i + n) % n; return b[2 * i * st] * k; }
        function Y(i) { i = (i + n) % n; return b[2 * i * st + 1] * k; }
        var d = "M" + X(0).toFixed(2) + " " + Y(0).toFixed(2);
        for (var i = 0; i < n; i++) {
            var c1x = X(i) + (X(i + 1) - X(i - 1)) / 6, c1y = Y(i) + (Y(i + 1) - Y(i - 1)) / 6;
            var c2x = X(i + 1) - (X(i + 2) - X(i)) / 6, c2y = Y(i + 1) - (Y(i + 2) - Y(i)) / 6;
            d += "C" + c1x.toFixed(2) + " " + c1y.toFixed(2) + " " + c2x.toFixed(2) + " " + c2y.toFixed(2) + " " + X(i + 1).toFixed(2) + " " + Y(i + 1).toFixed(2);
        }
        return d + "Z";
    }
    property var _layA: ({ a: 0, sy: 1, dx: 0, dy: 0, ec: [0, 0] })
    property var _layB: ({ a: 1, sy: 1, dx: 0, dy: 0, ec: [0, 0] })
    property var _eA: []
    property var _eB: []

    // ---- drawing: orb units around the centre (size = the body, about 2 units, plus a little room),
    // as one layer (see the header): a little larger than the orb, so nothing at the edge is cut
    Item {
        id: canvas
        x: -orb.width * 0.1; y: -orb.height * 0.1; width: orb.width * 1.2; height: orb.height * 1.2
        layer.enabled: orb.width > 0
        layer.smooth: true
        // the grammar face is a few pixels across in the chat. Draw it at 2x and scale down, same as PkIcon,
        // so a spin's edge does not crawl. An empty texture size keeps the default for every other orb.
        layer.textureSize: orb._gOn
            ? Qt.size(Math.max(1, width * Screen.devicePixelRatio * 2), Math.max(1, height * Screen.devicePixelRatio * 2))
            : Qt.size(0, 0)
        Item {
        x: canvas.width / 2; y: canvas.height / 2
        Item {                                          // the morph's zoom (the typing dots grow the whole mark)
            transform: Scale { xScale: orb._gMorphZoom; yScale: orb._gMorphZoom }
        Item {
            id: bd
            readonly property var fr: orb._gOn ? orb._gfr : null
            readonly property real zk: fr ? fr.zoom * fr.morph.core : 1
            opacity: fr ? fr.morph.coreOp : 1
            transform: [
                Rotation { angle: orb._life.tilt },
                Scale { xScale: orb._life.breath * (bd.fr ? bd.fr.scl[0] * bd.zk : 1); yScale: orb._life.breath * (bd.fr ? bd.fr.scl[1] * bd.zk : 1) },
                Translate { x: bd.fr ? bd.fr.pos[0] * orb._gK : 0
                            y: orb._life.bob * orb.size / orb._unit - (bd.fr ? (bd.fr.pos[1] + bd.fr.sa * (1 - bd.fr.scl[1]) + bd.fr.morph.coreDy) * orb._gK : 0) }
            ]
            Shape {                                   // in pixels (see _smoothPath)
                preferredRendererType: Shape.CurveRenderer
                ShapePath { fillColor: orb._col; strokeWidth: -1; strokeColor: "transparent"
                            fillRule: ShapePath.WindingFill    // the star's and cloud's puffs overlap: no seam
                            PathSvg { path: orb._body } }
            }
            Item {
                transform: Scale { xScale: orb.size / orb._unit; yScale: orb.size / orb._unit }
                BotOrbEyes { opacity: orb._gOn ? orb._gSpinMix : 1; eyes: orb._eA; lay: orb._layA; ink: orb.eyeColor; wide: orb.eyeWide }
                BotOrbEyes { opacity: orb._gOn ? orb._gSpinMix : 1; eyes: orb._eB; lay: orb._layB; ink: orb.eyeColor; wide: orb.eyeWide }
            }
            Shape {                                   // the grammar's eyes on the sphere, px
                visible: orb._gOn && orb._gPaths.length > 0
                opacity: 1 - orb._gSpinMix
                preferredRendererType: Shape.CurveRenderer
                ShapePath { strokeWidth: -1; strokeColor: "transparent"; fillColor: orb.eyeColor; fillRule: ShapePath.WindingFill
                            PathSvg { path: orb._gPaths.length > 0 ? orb._gPaths[0] : "" } }
                ShapePath { strokeWidth: -1; strokeColor: "transparent"; fillColor: orb.eyeColor; fillRule: ShapePath.WindingFill
                            PathSvg { path: orb._gPaths.length > 1 ? orb._gPaths[1] : "" } }
            }
        }
        Repeater { model: orb._gOn && orb._gfr ? orb._gfr.morph.dots : []     // the typing dots' two side dots
            Rectangle { required property var modelData
                width: 2 * modelData.r * orb._gK; height: width; radius: width / 2
                color: orb._col; opacity: modelData.op
                x: modelData.x * orb._gK - width / 2; y: -modelData.y * orb._gK - height / 2 }
        }
        }
        }
    }
}
