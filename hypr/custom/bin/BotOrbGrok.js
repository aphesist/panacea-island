.pragma library
// The Grok avatar engine (our own implementation). The clip + state data (data/grok-clips.json, put in place by install.sh) is loaded at
// runtime from ~/.local/share/panacea-private/grok-clips.json via setData(); without it ready() stays false and BotOrb keeps
// its grammar off. Shape of the engine:
// a sphere with two eye capsules living ON the sphere, a keyframed rotation / offset / squash / zoom per clip, an
// expression machine (eye shapes morph, lids close, blinks), a clip player with 0.35 s bridges between clips, a
// state table (idle thinking streaming working finished ...) that shuffles clips, and a "thinking" morph that turns
// the body into three typing dots. Everything below is a pure function of time; no pointer, no random except the
// seeded clip shuffle.  Units: sphere radius = 1, y up.  Angles in degrees unless named rad.

var HT = 0.26, JT = 0.1305, ST_ = 0.28, CT_ = 0.35, LT_ = 0.26, UT_ = 4.25 / 60, DT_ = 2 / 60, FT_ = 1.06;
var MD = 0.1, REST_ZOOM = 0.6, DEG = Math.PI / 180;
var EASE_A = [0.42, 0, 0.58, 1], EASE_M = [0.4, 0.06, 0.18, 1], EASE_D = [0.4, 0, 0.2, 1];

// ---------------------------------------------------------------- small math
function clamp(x, a, b) { return Math.min(b, Math.max(a, x)); }
function sstep(x) { x = clamp(x, 0, 1); return x * x * (3 - 2 * x); }
function sstep3(a, b, x) { var t = clamp((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t); }
function bezPt(u, a, b) { var r = 1 - u; return 3 * r * r * u * a + 3 * r * u * u * b + u * u * u; }
function bezDer(u, a, b) { var r = 1 - u; return 3 * r * r * a + 6 * r * u * (b - a) + 3 * u * u * (1 - b); }
function bez(x, c) {                      // cubic-bezier easing of x
    var u = x;
    for (var i = 0; i < 8; i++) {
        var e = bezPt(u, c[0], c[2]) - x, d = bezDer(u, c[0], c[2]);
        if (Math.abs(e) < 1e-6 || Math.abs(d) < 1e-6) break;
        u = clamp(u - e / d, 0, 1);
    }
    return bezPt(u, c[1], c[3]);
}
function lerp(a, b, t) { return a + (b - a) * t; }
function lerp2(a, b, t) { return [lerp(a[0], b[0], t), lerp(a[1], b[1], t)]; }
function rng(seed) { var t = seed | 0; return function () { t = (t + 1831565813) | 0; var e = Math.imul(t ^ (t >>> 15), t | 1); e ^= e + Math.imul(e ^ (e >>> 7), e | 61); return ((e ^ (e >>> 14)) >>> 0) / 4294967296; }; }

// 3x3 matrices (row major) for the sphere's pose: R = Rz * Ry * Rx
function rotM(pitch, yaw, roll) {
    var a = pitch * DEG, b = yaw * DEG, c = roll * DEG, sa = Math.sin(a), ca = Math.cos(a), sb = Math.sin(b), cb = Math.cos(b), sc = Math.sin(c), cc = Math.cos(c);
    return [cc * cb, cc * sb * sa - sc * ca, cc * sb * ca + sc * sa,
            sc * cb, sc * sb * sa + cc * ca, sc * sb * ca - cc * sa,
            -sb, cb * sa, cb * ca];
}
function mulV(m, v) { return [m[0] * v[0] + m[1] * v[1] + m[2] * v[2], m[3] * v[0] + m[4] * v[1] + m[5] * v[2], m[6] * v[0] + m[7] * v[1] + m[8] * v[2]]; }
function mulM(a, b) { var r = []; for (var i = 0; i < 3; i++) for (var j = 0; j < 3; j++) r.push(a[3 * i] * b[j] + a[3 * i + 1] * b[3 + j] + a[3 * i + 2] * b[6 + j]); return r; }
function transp(m) { return [m[0], m[3], m[6], m[1], m[4], m[7], m[2], m[5], m[8]]; }
function norm3(v) { var l = Math.hypot(v[0], v[1], v[2]) || 1; return [v[0] / l, v[1] / l, v[2] / l]; }
function cross(a, b) { return [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]]; }
function dot(a, b) { return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]; }
function eulerOf(m) {                      // inverse of rotM -> [pitch, yaw, roll] degrees
    var s = clamp(-m[6], -1, 1), y = Math.asin(s);
    if (Math.abs(s) > 0.999999) return [Math.atan2(-m[5], m[4]) / DEG, y / DEG, 0];
    return [Math.atan2(m[7], m[8]) / DEG, y / DEG, Math.atan2(m[3], m[0]) / DEG];
}
function rotTo(a, b) {                     // rotation taking unit a onto unit b
    var c = cross(a, b), d = dot(a, b), k = 1 / (1 + d);
    return [d + c[0] * c[0] * k, c[0] * c[1] * k - c[2], c[0] * c[2] * k + c[1],
            c[0] * c[1] * k + c[2], d + c[1] * c[1] * k, c[1] * c[2] * k - c[0],
            c[0] * c[2] * k - c[1], c[1] * c[2] * k + c[0], d + c[2] * c[2] * k];
}

// ---------------------------------------------------------------- the eye capsules on the sphere (the face's anchors)
var MT = [{ A: [0.01722, 0.45638, 0.88962], B: [0.186, 0.20949, 0.95996] },
          { A: [0.48863, 0.67924, 0.54762], B: [0.65674, 0.43195, 0.61815] }];
var REST_ROT, EYE_FRAME;
(function () {
    var s = [0, 0, 0];
    MT.forEach(function (c) { var n = norm3([c.A[0] + c.B[0], c.A[1] + c.B[1], c.A[2] + c.B[2]]); s = [s[0] + n[0], s[1] + n[1], s[2] + n[2]]; });
    var m0 = rotTo(norm3(s), [0, 0, 1]);
    var sx = 0, sy = 0;
    MT.forEach(function (c) { var d = mulV(m0, [c.B[0] - c.A[0], c.B[1] - c.A[1], c.B[2] - c.A[2]]); sx += d[0]; sy += d[1]; });
    var ang = ((((Math.PI / 2 - Math.atan2(sy, sx) + Math.PI / 2) % Math.PI) + Math.PI) % Math.PI) - Math.PI / 2;
    var rz = rotM(0, 0, ang / DEG), F = mulM(rz, m0);               // face frame: eyes centred, line horizontal
    REST_ROT = eulerOf(transp(F));                                 // the rest pose turns the face back to where it was modelled
    EYE_FRAME = MT.map(function (c) {
        var A = mulV(F, c.A), B = mulV(F, c.B), M = norm3([A[0] + B[0], A[1] + B[1], A[2] + B[2]]), r = dot(B, M);
        var T = norm3([B[0] - r * M[0], B[1] - r * M[1], B[2] - r * M[2]]);
        if (T[1] < 0) T = [-T[0], -T[1], -T[2]];
        var C = cross(M, T); if (C[0] * M[0] < 0) C = [-C[0], -C[1], -C[2]];
        return { M: M, T: T, C: C, mirror: dot(cross(C, T), M) < 0 };
    });
})();

// ---------------------------------------------------------------- eye shapes (on the sphere's plane, radians)
// shape = { off:[x,y], tilt (rad), wid (half width), lidY, oval:[rx,ry], ovalMix, pts:[[x,y]...21], path:[18] }
function quadPts(p0, p1, p2) {
    var out = [];
    for (var i = 0; i <= 20; i++) { var t = i / 20, r = 1 - t; out.push([r * r * p0[0] + 2 * r * t * p1[0] + t * t * p2[0], r * r * p0[1] + 2 * r * t * p1[1] + t * t * p2[1]]); }
    return out;
}
function arcPts(p0, p1, p2) {            // the circle through three points, p0 -> p2 via p1
    var i = p0[0], a = p0[1], o = p1[0], s = p1[1], c = p2[0], l = p2[1], d = 2 * (i * (s - l) + o * (l - a) + c * (a - s));
    if (Math.abs(d) < 1e-9) return quadPts(p0, [(p0[0] + p2[0]) / 2, (p0[1] + p2[1]) / 2], p2);
    var q0 = i * i + a * a, q1 = o * o + s * s, q2 = c * c + l * l;
    var mx = (q0 * (s - l) + q1 * (l - a) + q2 * (a - s)) / d, my = (q0 * (c - o) + q1 * (i - c) + q2 * (o - i)) / d;
    var R = Math.hypot(i - mx, a - my), A0 = Math.atan2(a - my, i - mx), A2 = Math.atan2(l - my, c - mx), A1 = Math.atan2(s - my, o - mx), TP = Math.PI * 2;
    var x = (A2 - A0 + TP) % TP, sw = ((A1 - A0 + TP) % TP) <= x ? x : x - TP, out = [];
    for (var k = 0; k <= 20; k++) { var an = A0 + sw * k / 20; out.push([mx + R * Math.cos(an), my + R * Math.sin(an)]); }
    return out;
}
function mkShape(off, tilt, wid, pts, oval) { return { off: off, tilt: tilt, wid: wid, lidY: 1, oval: oval, ovalMix: 0, pts: pts, ring: null }; }
function capsule(w, h, deg, offx, tilt) {                 // an upright (or tilted) pill w x h
    var a = Math.max(0, (h - w) / 2), o = deg * DEG, s = Math.sin(o) * a, c = Math.cos(o) * a;
    return mkShape([offx, 0], tilt || 0, w / 2, quadPts([-s, -c], [0, 0], [s, c]), [0, 0]);
}
function oval(rx, ry, offx) { return mkShape([offx, 0], 0, ry, quadPts([-rx, 0], [0, 0], [rx, 0]), [rx, ry]); }
function pair(s) { return [s, s]; }
var EXPR = {
    neutral: pair(capsule(HT, 0.57, 0, 0)),
    happy: pair(mkShape([0.03, 0.03], 0, JT, arcPts([0.16, -0.04], [0, 0.12], [-0.16, -0.04]), [0, 0])),
    surprised: pair(capsule(0.42, 0.86, 0, 0.03)),
    inspecting: [capsule(0.54, 0.54, 0, 0.04), capsule(0.36, 0.36, 0, 0.04)],
    sad: pair(capsule(HT, 0.5, -28, -0.05)),
    sleepy: pair(mkShape([0.01, 0], 0, HT / 2, quadPts([-0.11, 0.025], [0, -0.05], [0.11, 0.025]), [0, 0])),
    squinted: pair(capsule(HT, 0.5, 90, 0.01)),
    calm: pair(oval(0.296, 0.247, 0.05)),
    confused: pair(mkShape([-0.1, 0], 0, JT, quadPts([0.01, 0.16], [-0.17, 0], [0.01, -0.16]), [0, 0]))
};
var LIDLESS = { sad: 1, happy: 1, confused: 1, squinted: 1, sleepy: 1 };       // these close by lid-morph, not by blink
function isOval(e) { return e.oval[0] > 1e-4 && e.oval[1] > 1e-4; }
function curved(e) {
    if (isOval(e) || e.pts.length < 3) return false;
    var a = e.pts[0], b = e.pts[e.pts.length - 1], rx = b[0] - a[0], ry = b[1] - a[1], l2 = rx * rx + ry * ry;
    if (l2 < 1e-8) return false;
    var m = 0;
    e.pts.forEach(function (p) { var u = ((p[0] - a[0]) * rx + (p[1] - a[1]) * ry) / l2, d = Math.hypot(p[0] - (a[0] + u * rx), p[1] - (a[1] + u * ry)); if (d > m) m = d; });
    return m > Math.max(0.012, e.wid * 0.2);
}
function blinkable(name) { return !LIDLESS[name] && !EXPR[name].some(isOval); }
function settled(e) { var r = {}; for (var k in e) r[k] = e[k]; r.ovalMix = 0; return r; }
function copyShape(e) { var r = settled(e); return r; }

// morphs between two eye shapes
function stadiumFrame(e) {                          // centre, axis angle, half length / width of a capsule-or-ellipse
    if (isOval(e)) { var rx = e.oval[0], ry = e.oval[1]; return { cx: e.off[0], cy: e.off[1], ang: rx >= ry ? Math.PI / 2 : 0, hl: Math.max(rx, ry), hw: Math.min(rx, ry) }; }
    var w = e.wid;
    if (e.pts.length < 2) return { cx: e.off[0], cy: e.off[1], ang: e.tilt, hl: w, hw: w };
    var a = e.pts[0], b = e.pts[e.pts.length - 1];
    return { cx: e.off[0] + (a[0] + b[0]) / 2, cy: e.off[1] + (a[1] + b[1]) / 2, ang: Math.atan2(b[0] - a[0], b[1] - a[1]) + e.tilt, hl: Math.hypot(b[0] - a[0], b[1] - a[1]) / 2 + w, hw: w };
}
function angDiff(a, b) { var n = b.ang - a.ang; while (n > Math.PI / 2) n -= Math.PI; while (n < -Math.PI / 2) n += Math.PI; return n; }
function ringOf(hl, hw, mix) {                      // a stadium (mix 0) to an ellipse (mix 1) outline, long axis along y
    var r = Math.max(0, hl - hw), k = clamp(mix, 0, 1), a = [];
    for (var i = 0; i < 48; i++) {
        var o = i / 48 * Math.PI * 2, s = Math.cos(o), c = Math.sin(o), l = hw * s, u = hl * c, d = hw / Math.max(Math.abs(s), 1e-6), f;
        if (d * Math.abs(c) <= r + 1e-6 && isFinite(d)) f = d; else { var e = (c >= 0 ? 1 : -1) * r * c, n = Math.max(0, e * e - r * r + hw * hw); f = e + Math.sqrt(n); }
        var p = f * s, m = f * c;
        a.push([p + (l - p) * k, m + (u - m) * k]);
    }
    return a;
}
function pill(w, h, tilt, off) {                    // like capsule(), the long side along y (or x when h < w)
    return h >= w ? capsule(w, h, 0, 0, tilt) : capsule(h, w, 90, 0, tilt - 0);   // 90 deg spine: horizontal
}
function mkPill(w, h, tilt, c) { var s = Math.max(w, 1e-4), t = Math.max(h, s), r = capsule(s, t, 0, 0, tilt); r.off = [c[0], c[1]]; return r; }
function morphOval(a, b, n) {
    var fa = stadiumFrame(a), fb = stadiumFrame(b), d = angDiff(fa, fb), oB = isOval(b), s = oB ? 1 - Math.pow(1 - n, 3) : n * n * n;
    var ang = fa.ang + d * n, hl = Math.max(fa.hl + (fb.hl - fa.hl) * n, 1e-4), hw = Math.max(fa.hw + (fb.hw - fa.hw) * n, 1e-4), dA = isOval(a) ? 1 : 0, f = dA + ((oB ? 1 : 0) - dA) * s;
    var p = mkPill(2 * hw, 2 * hl, ang, [fa.cx + (fb.cx - fa.cx) * n, fa.cy + (fb.cy - fa.cy) * n]);
    if (f > 1e-4) { p.oval = [hw, hl]; p.ovalMix = f; p.ring = ringOf(hl, hw, f); }
    return p;
}
function morphStadium(a, b, n) {
    if (n >= 0.9999) return settled(b);
    var fa = stadiumFrame(a), fb = stadiumFrame(b), ang = fa.ang + angDiff(fa, fb) * n, hw = Math.max(1e-4, fa.hw + (fb.hw - fa.hw) * n);
    var sp = Math.max(0, fa.hl - fa.hw) * (1 - n) + Math.max(0, fb.hl - fb.hw) * n;
    var p = mkPill(2 * hw, 2 * (sp + hw), ang, [fa.cx + (fb.cx - fa.cx) * n, fa.cy + (fb.cy - fa.cy) * n]);
    return p;
}
function morphSpine(a, b, n) {
    var r = { off: lerp2(a.off, b.off, n), tilt: lerp(a.tilt, b.tilt, n), wid: lerp(a.wid, b.wid, n), lidY: lerp(a.lidY, b.lidY, n), oval: lerp2(a.oval, b.oval, n), ovalMix: 0, ring: null };
    var m = Math.max(a.pts.length, b.pts.length, 2), pts = [];
    function at(p, k) { if (p.length === 1 || m <= 1) return p[0]; var q = k / (m - 1) * (p.length - 1), i = Math.min(Math.floor(q), p.length - 2); return lerp2(p[i], p[i + 1], q - i); }
    for (var k = 0; k < m; k++) pts.push(lerp2(at(a.pts, k), at(b.pts, k), n));
    r.pts = pts; return r;
}
// closing lids: the eye squashes toward its top (40 % down) and shrinks along its axis
function lidTop(e) {
    var t, n;
    if (isOval(e)) { t = -e.oval[1]; n = e.oval[1]; }
    else { var lo = 1e9, hi = -1e9; e.pts.forEach(function (p) { if (p[1] < lo) lo = p[1]; if (p[1] > hi) hi = p[1]; }); t = lo - e.wid; n = hi + e.wid; }
    return t + 0.4 * (n - t);
}
function uprightEye(e) {
    if (e.pts.length < 2) return e;
    var a = e.pts[0], b = e.pts[e.pts.length - 1], rx = b[0] - a[0], ry = b[1] - a[1];
    if (Math.abs(ry) < Math.abs(rx)) return e;
    var ang = Math.atan2(rx, ry); if (Math.abs(ang) < 1e-5) return e;
    var c = Math.cos(ang), s = Math.sin(ang), r = {}; for (var k in e) r[k] = e[k];
    r.tilt = e.tilt + ang; r.pts = e.pts.map(function (p) { return [p[0] * c - p[1] * s, p[0] * s + p[1] * c]; });
    return r;
}
function lidShut(e, t) {
    if (t === 0) return e;
    var n = uprightEye(e), r = Math.max(0.03, 1 - t), i = lidTop(n) * (1 - r), a = Math.cos(-n.tilt), o = Math.sin(-n.tilt), q = {};
    for (var k in n) q[k] = n[k];
    q.off = [n.off[0] - o * i, n.off[1] + a * i]; q.lidY = n.lidY * r; return q;
}
function hidden(e) { var r = settled(e); r.wid = 0; r.oval = [0, 0]; return r; }
function bounds(e) {                                  // width / height / centre of the eye's box
    if (!(e.wid > 0) && !isOval(e)) return { w: HT, h: 0.57, cx: e.off[0], cy: e.off[1] };
    var n = e.lidY, tilt = e.tilt * 180 / Math.PI, wd, ht, cx, cy;
    if (isOval(e)) { wd = 2 * e.oval[0]; ht = 2 * e.oval[1] * n; cx = e.off[0]; cy = e.off[1]; }
    else {
        if (e.pts.length < 2) return { w: HT, h: 0.57, cx: e.off[0], cy: e.off[1] };
        var a = e.pts[0], b = e.pts[e.pts.length - 1], dx = b[0] - a[0], dy = b[1] - a[1], c = Math.hypot(dx, dy), l = 2 * e.wid;
        wd = l; ht = (c + l) * n; tilt = 180 / Math.PI * Math.atan2(dx, dy) + tilt; cx = e.off[0] + (a[0] + b[0]) / 2; cy = e.off[1] + (a[1] + b[1]) / 2 * n;
    }
    var t = tilt * Math.PI / 180, co = Math.abs(Math.cos(t)), si = Math.abs(Math.sin(t));
    return { w: wd * co + ht * si, h: wd * si + ht * co, cx: cx, cy: cy };
}
function blinkShape(e, t) {                           // a closed eye: a flat horizontal pill 0.42 of its width
    if (t <= 0) return e;
    var n = Math.min(1, t), r = bounds(e), w = Math.max(r.w, 1e-4), h = Math.max(r.h, w), hh = h + (w * 0.42 - h) * n, o;
    if (hh >= w) o = mkPill(w, hh, 0, [r.cx, r.cy]);
    else { var s = Math.max(hh, 1e-4), l = Math.max(w, s); o = capsule(s, l, 90, 0, 0); o.off = [r.cx, r.cy]; }
    return o;
}
function pathKind(from, to, curve) {
    var a = from.some(curved) || to.some(curved), anyOval = from.some(isOval) || to.some(isOval);
    return (!a && anyOval) ? "oval" : curve ? "spine" : "stadium";
}
// the inspecting face's two eyes grow / shrink with the turn of the head
function inspectEyes(eyes, w, yawDeg) {
    if (w < 0.001) return eyes;
    var i = clamp(yawDeg / 20, -1, 1), a = EXPR.inspecting[0], b = EXPR.inspecting[1], s = Math.max(1e-4, a.wid), c = Math.max(1e-4, b.wid), l = (1 + i) / 2;
    function sc(e, n) { var r = 1 + (n - 1) * w, q = settled(e); q.wid = e.wid * r; q.pts = e.pts.map(function (p) { return [p[0] * r, p[1] * r]; }); return q; }
    return [sc(eyes[0], Math.pow(c / s, l)), sc(eyes[1], Math.pow(s / c, l))];
}

// the expression machine: settled face, a morph / lid-morph / blink in progress
function Face() {
    var name = "neutral", base = [settled(EXPR.neutral[0]), settled(EXPR.neutral[1])], baseInsp = 0, st = null;
    function ph() { var u = clamp(st.t / st.dur, 0, 1); return bez(u, EASE_M); }
    function holds(isBlink, dur) { var n = Math.min(0.28, (isBlink ? DT_ : UT_) / Math.max(dur, 0.05)), r = (1 - n) * 0.42; return { u1: r, u2: r + n }; }
    function eyes() {
        if (!st) return base;
        if (st.kind === "blink") return st.from;
        if (st.kind === "morph") {
            var e = clamp(ph(), 0, 1), f = st.from, t = st.to, fn = st.path === "oval" ? morphOval : st.path === "spine" ? morphSpine : morphStadium;
            return [fn(f[0], t[0], e), fn(f[1], t[1], e)];
        }
        var e2 = Math.min(st.t / st.dur, 1), h = holds(false, st.dur);                // lidMorph
        if (e2 < h.u1) return [lidShut(st.from[0], sstep(e2 / h.u1)), lidShut(st.from[1], sstep(e2 / h.u1))];
        if (e2 <= h.u2) return [hidden(st.to[0]), hidden(st.to[1])];
        var q = (e2 - h.u2) / Math.max(1e-6, 1 - h.u2), a = clamp(q, 0, 1), v = a < 0.7 ? (function () { var z = a / 0.7; return (1 - (1 - z) * (1 - z)) * FT_; })() : FT_ - 0.06 * sstep((a - 0.7) / 0.3);
        return [lidShut(st.to[0], 1 - v), lidShut(st.to[1], 1 - v)];
    }
    function inspW() {
        if (!st) return baseInsp;
        if (st.kind === "blink") return st.fi;
        var t = st.toName === "inspecting" ? 1 : 0;
        if (st.kind === "morph") return st.fi + (t - st.fi) * ph();
        var e = Math.min(st.t / st.dur, 1), h = holds(false, st.dur);
        return e <= h.u1 ? st.fi : e < h.u2 ? 0 : t;
    }
    function snap() { var e = eyes(); return [settled(e[0]), settled(e[1])]; }
    function morph(to, dur) {
        var from = snap(), tgt = EXPR[to];
        st = { kind: "morph", path: pathKind(from, tgt, from.some(curved) || tgt.some(curved) || name === "sleepy" || to === "sleepy"), fi: inspW(), toName: to, from: from, to: tgt, t: 0, dur: dur || ST_, held: false };
        name = to;
    }
    function lidMorph(to) { st = { kind: "lidMorph", fi: inspW(), toName: to, from: snap(), to: EXPR[to], t: 0, dur: CT_, held: false }; name = to; }
    function blink() { if (!st || st.held) st = { kind: "blink", fi: baseInsp, toName: name, from: [settled(base[0]), settled(base[1])], to: EXPR[name], t: 0, dur: LT_, held: false }; }
    function finish(s, t) {
        if (t >= s.dur) { base = [settled(s.to[0]), settled(s.to[1])]; baseInsp = s.toName === "inspecting" ? 1 : 0; st = null; }
        else if (t < 0) st = null; else { s.t = t; st = s; }
    }
    return {
        get name() { return name; },
        get morphing() { return !!st && st.kind !== "blink" && !st.held; },
        eyes: eyes, inspect: inspW,
        blinkAmount: function () {
            if (!st || st.kind !== "blink" || st.held) return null;
            var e = Math.min(st.t / st.dur, 1), h = holds(true, st.dur), v;
            if (e < h.u1) v = sstep(e / h.u1); else if (e <= h.u2) v = 1; else v = 1 - sstep((e - h.u2) / Math.max(1e-6, 1 - h.u2));
            return clamp(v, 0, 1);
        },
        morph: morph, lidMorph: lidMorph, blink: blink,
        play: function (ev) {
            if (ev.name !== name || (st && st.toName !== ev.name)) {
                if (ev.through && !LIDLESS[ev.name] && !LIDLESS[name]) lidMorph(ev.name); else morph(ev.name);
            }
        },
        step: function (dt) { if (st && !st.held) finish(st, st.t + dt); },
        release: function () { if (st) st.held = false; },
        seek: function (evs, t) {
            name = "neutral"; base = [settled(EXPR.neutral[0]), settled(EXPR.neutral[1])]; baseInsp = 0; st = null;
            var at = 0;
            function adv(x) { if (st) finish(st, x - at); }
            for (var i = 0; i < evs.length; i++) { var e = evs[i]; if (e.t > t + 1e-9) break; adv(e.t); this.play(e); at = e.t; }
            adv(t); if (st) st.held = true;
        }
    };
}

// ---------------------------------------------------------------- clips
function clipOf(name) {
    var c = D.CLIPS[name], tr = c.tr, lids = (tr.lids || []).map(function (k) { return { t: k[0], v: k[1], ease: k[2] }; }), expr = [];
    (tr.expr || []).forEach(function (e) {
        if (e[1] === "blink") { lids.push({ t: e[0], v: [0], ease: EASE_A }, { t: e[0] + LT_ * 0.45, v: [1], ease: EASE_A }, { t: e[0] + LT_, v: [0], ease: EASE_A }); }
        else expr.push({ t: e[0], name: e[1], through: !!e[2] });
    });
    lids.sort(function (a, b) { return a.t - b.t; });
    function T(k) { return (tr[k] || []).map(function (e) { return { t: e[0], v: e[1], ease: e[2] }; }); }
    return { name: name, duration: c.d, sa: c.sa, rest: c.ws, pos: T("pos"), rot: T("rot"), scl: T("scl"), zoom: T("zoom"), lids: lids, expr: expr };
}
var _clipCache = {};
var _custom = {};
function getClip(n) { return _custom[n] || _clipCache[n] || (_clipCache[n] = clipOf(n)); }
var REST_CLIP = { name: "rest", duration: 10, sa: 0, rest: 0, pos: [], rot: [{ t: 0, v: REST_ROT, ease: EASE_A }], scl: [], zoom: [], lids: [], expr: [] };
function sample(keys, t) {
    if (!keys.length) return null;
    if (t <= keys[0].t) return keys[0].v;
    var last = keys[keys.length - 1]; if (t >= last.t) return last.v;
    var i = 0; while (i < keys.length - 2 && keys[i + 1].t <= t) i++;
    var a = keys[i], b = keys[i + 1], u = bez((t - a.t) / Math.max(b.t - a.t, 1e-9), a.ease);
    return a.v.map(function (x, k) { return x + (b.v[k] - x) * u; });
}
function poseOf(c) {                                // the pose a clip starts its loop from (its workArea start)
    var t = c.rest, r = sample(c.rot, t), p = sample(c.pos, t), s = sample(c.scl, t), z = sample(c.zoom, t), l = sample(c.lids, t), ex = "neutral", first = false;
    c.expr.forEach(function (e) { if (!first) { ex = e.name; first = true; } if (e.t <= t + 1e-9) ex = e.name; });
    return { rot: r ? [r[0], r[1], r[2]] : [0, 0, 0], pos: p ? [p[0], p[1]] : [0, 0], scl: s ? [s[0], s[1]] : [1, 1], zoom: z ? z[0] : REST_ZOOM, lids: l ? clamp(l[0], 0, 1) : 0, expr: ex, sa: c.sa };
}
function unwrap(a, b) { return a + 360 * Math.round((b - a) / 360); }
function angErr(a, b) { return Math.abs(((a - b) % 360 + 540) % 360 - 180); }
function bridgeClip(a, b, dur) {                   // move from pose a to pose b. dur defaults to the 0.35 s card bridge
    dur = dur || CT_;
    function two(x, y) { return [{ t: 0, v: x, ease: EASE_D }, { t: dur, v: y, ease: EASE_A }]; }
    var rot2 = [unwrap(a.rot[0], b.rot[0]), unwrap(a.rot[1], b.rot[1]), unwrap(a.rot[2], b.rot[2])];
    return { name: "bridge", duration: dur, sa: a.sa, rest: 0, pos: two(a.pos, b.pos), rot: two(a.rot, rot2), scl: two(a.scl, b.scl), zoom: two([a.zoom], [b.zoom]),
             lids: (a.lids === 0 && b.lids === 0) ? [] : two([a.lids], [b.lids]), expr: [] };
}
function poseNear(a, b) {
    return angErr(a.rot[0], b.rot[0]) < 4 && angErr(a.rot[1], b.rot[1]) < 4 && angErr(a.rot[2], b.rot[2]) < 4 && Math.abs(a.pos[0] - b.pos[0]) < 0.015 && Math.abs(a.pos[1] - b.pos[1]) < 0.015
        && Math.abs(a.scl[0] - b.scl[0]) < 0.02 && Math.abs(a.scl[1] - b.scl[1]) < 0.02 && Math.abs(a.zoom - b.zoom) < 0.02 && Math.abs(a.lids - b.lids) < 0.05;
}

// ---------------------------------------------------------------- the "thinking" morph: the body shrinks to a dot, two more dots join
function spring(s, w, dt, target) { s.t = target; var n = Math.max(1, Math.ceil(dt / (1 / 120))), h = dt / n; for (var i = 0; i < n; i++) { s.v += (-2 * w * s.v - w * w * (s.x - s.t)) * h; s.x += s.v * h; } }
function Dots() { return { amt: { x: 0, v: 0, t: 0 }, time: 0, on: false, clock: 0 }; }
function outBack(e) { return 1 + 2.70158 * Math.pow(e - 1, 3) + 1.70158 * Math.pow(e - 1, 2); }
function easeOut3(e) { return 1 - Math.pow(1 - e, 3); }
function dotWave(time, idx, amount) {
    var i = (((time * 1000 / 1400 + 0.119) % 1) + 1) % 1, a = Math.abs(i - idx / 3), o = Math.min(a, 1 - a), s = Math.exp(-(o * o) / 0.045);
    return { lift: s * 9 * amount, pop: 1 + (0.84 + 0.22 * s - 1), tone: 1 - 0.5 * (1 - s) };
}
// the morph as drawn, in sphere radii (114.27 canvas units = 1)
function dotsFrame(m) {
    var a = clamp(m.amt.x, 0, 1), H = 114.27, out = { a: a, core: 1, coreDy: 0, coreOp: 1, zoom: 1, dots: [], faceVisible: a < 0.5 };
    if (a < 0.001) return out;
    var w = dotWave(m.time, 1, a), pop = w.pop;
    out.core = (1 - a) + (22 / H) * pop * a; out.coreDy = w.lift / H; out.coreOp = 1 - (1 - w.tone) * a;
    out.zoom = 1 + (1.5 - 1) * a;
    for (var k = 0; k < 2; k++) {
        var o = clamp((a - k * 0.12) / (1 - k * 0.12), 0, 1); if (o <= 0.004) continue;
        var s = easeOut3(o), c = outBack(o), d = dotWave(m.time, k === 0 ? 0 : 2, a);
        out.dots.push({ x: ((k === 0 ? -62 : 62) * c) / H, y: d.lift / H, r: 22 * s * d.pop * 1.02 / H, op: s * d.tone });
    }
    return out;
}


// ---------------------------------------------------------------- the vocabulary: named, callable animations
// kind: "loop" plays until told otherwise, "once" plays through and returns to the state before, "state" is a scheduler
// state, "mood" holds an eye shape. `src` is the app's own clip (the avatar engine's recorded keyframes).
var VOCAB = [
    { name: "rest", kind: "state", src: "(home pose)", what: "still in the home pose: eyes up and to the right, slanted; the idle of the app" },
    { name: "idle", kind: "state", src: "Idle_B (compact) / Idle_B,B,D,B,A", what: "alive idle: slow zoom breathing, a small look left and right, two blinks per 4 s" },
    { name: "sway", kind: "loop", src: "Idle_B", what: "breathing zoom 0.60-0.64, yaw -9..+6 deg, blinks at 1.5 s and 3.5 s (4 s)" },
    { name: "glance", kind: "once", src: "Idle_A", what: "looks left, up, then right with blinks; ends in a full turn round the vertical axis (6 s)" },
    { name: "lookaround", kind: "loop", src: "Idle_D", what: "face turned aside, looks down-left then right, blinks (6 s)" },
    { name: "reading", kind: "loop", src: "Working_C", what: "big eyes pitched down 23-26 deg; roll sweeps -35 to +36 deg slowly (1.35 s) then jumps back (0.3 s), three times per 5 s" },
    { name: "scanning", kind: "loop", src: "Working_D", what: "calm oval eyes, looks left / down / right / up over 5 s" },
    { name: "inspecting", kind: "loop", src: "Working_B", what: "two uneven round eyes, body shrinks to 0.42 and grows back, a turn round the vertical axis (4.8 s)" },
    { name: "curious", kind: "loop", src: "Working_A", what: "blink, surprised eyes, looks round, the head flips over the top (pitch -360), a squint, back (8 s)" },
    { name: "searching", kind: "loop", src: "Working_E", what: "neutral then surprised eyes, sweeps the gaze from up-left across (4 s)" },
    { name: "working", kind: "state", src: "Working_A..F shuffled", what: "the six working clips in a shuffled bag, bridged by 0.35 s moves" },
    { name: "thinking", kind: "state", src: "Idle_B + dots morph", what: "the body shrinks to a dot and two dots join it, bobbing in a wave (1.4 s per beat)" },
    { name: "answering", kind: "state", src: "Streaming_A,B,C shuffled", what: "quick nods and head wobbles while text streams (2.6 s clips); B surprised, C squinting" },
    { name: "nod", kind: "loop", src: "Streaming_A", what: "pitch -17..+10 deg oscillation, tiny vertical bob, then a look left / right" },
    { name: "wobble", kind: "loop", src: "Streaming_C", what: "squinted eyes, head rocks side to side at 0.7 s, sphere drifts +-0.16" },
    { name: "done", kind: "state", src: "Done_B then Done_A, happy held", what: "^^ eyes; squash-stretch bounce (1.12/0.88), head tips back and bobs, then back to rest" },
    { name: "bounce", kind: "once", src: "Done_B", what: "happy squash and stretch: 1.12x0.88, 0.93x1.09, 1.04x0.97, 1 over 0.92 s" },
    { name: "cheer", kind: "once", src: "Done_A", what: "happy ^^ for 0.6 s then neutral, head tips back, three decaying hops (3.7 s)" },
    { name: "excited", kind: "once", src: "Done_C", what: "happy ^^, looks up-left then up-right, drops and settles (2 s)" },
    { name: "confused", kind: "once", src: "Blocked_A", what: "confused ( eyes, shakes the head left / right fast, shrinks to 0.5 (2.1 s)" },
    { name: "sad", kind: "loop", src: "Blocked_B", what: "sad tilted eyes, head down 22 deg, sphere dropped 0.22 radii" },
    { name: "drowsy", kind: "loop", src: "Blocked_C", what: "sleepy eyes, head down, rocking side to side (1.4 s)" },
    { name: "spin", kind: "once", src: "(synthetic, the app's Working_B / _A / Idle_A turns, any axis)", what: "a full 360 turn in any direction, 1.1 s, eased in and out; the eyes go round behind the rim" },
    { name: "dots", kind: "state", src: "thinking morph", what: "same as thinking" },
    { name: "blink", kind: "fx", src: "lids", what: "lids close 0.117 s, hold 2 frames, open; 0.26 s total" }
];
var VOCAB_CLIP = { sway: "Idle_B", glance: "Idle_A", lookaround: "Idle_D", reading: "Working_C", scanning: "Working_D", inspecting: "Working_B", curious: "Working_A", searching: "Working_E",
                   nod: "Streaming_A", wobble: "Streaming_C", bounce: "Done_B", cheer: "Done_A", excited: "Done_C", confused: "Blocked_A", drowsy: "Blocked_C", sad: "Blocked_B" };
var VOCAB_STATE = { rest: "rest", idle: "idle", working: "working", thinking: "thinking", answering: "streaming", done: "finished", dots: "thinking", listening: "listening" };
var SPIN_AXES = { left: [0, -1, 0], right: [0, 1, 0], up: [-1, 0, 0], down: [1, 0, 0], cw: [0, 0, 1], ccw: [0, 0, -1], diag: [-0.7071, 0.7071, 0], diag2: [-0.7071, -0.7071, 0] };
function spinClip(r0, dir, dur) {
    var ax = SPIN_AXES[dir] || SPIN_AXES.right, e = [0.55, 0, 0.2, 1];
    return { name: "spin-" + dir, duration: dur, sa: 0, rest: 0,
             pos: [], scl: [], zoom: [], lids: [], expr: [],
             rot: [{ t: 0, v: r0, ease: e }, { t: dur, v: [r0[0] + 360 * ax[0], r0[1] + 360 * ax[1], r0[2] + 360 * ax[2]], ease: EASE_A }] };
}
var D = { CLIPS: {}, STATES: { idle: { clips: [] } } };      // filled by setData()
var _ready = false;
function ready() { return _ready; }
function setData(o) {
    if (!o || !o.CLIPS || !o.STATES || !o.STATES.idle) return false;
    D = { CLIPS: o.CLIPS, STATES: o.STATES };
    if (D.STATES.finished) D.STATES.finished.next = "rest";
    if (D.STATES.failed) D.STATES.failed.next = "rest";
    _clipCache = {}; _ready = true; return true;
}

// ---------------------------------------------------------------- the engine: clip player + state controller
var EXPRESSIONS = ["neutral", "happy", "surprised", "sad", "sleepy", "squinted", "calm", "inspecting", "confused"];
function Engine(opt) {
    opt = opt || {};
    var rand = rng(opt.seed === undefined ? 2654435769 : opt.seed), compact = opt.compact !== false;
    var face = Face(), dots = Dots();
    var cur = REST_CLIP, v = 0, playing = false, looping = true, pending = null, last = null, held = null, deferred = null, hideLids = false;
    var nextBridge = 0, nextLoop = true;             // the next load() only: a thinking beat asks for a longer bridge and no loop-back snap
    var gentle = false, visRot = null;               // thinking mark only: drawn rotation chases the clip instead of taking its whips
    var rot = [0, 0, 0], pos = [0, 0], scl = [1, 1], zoom = REST_ZOOM, sa = 0, loops = 0;
    var applyHold; var state = "idle", def = D.STATES.idle, stateT = 0, seqI = 0, lastLoops = 0, bags = {}, lastClip = null, started = false, emphasis = false;
    function resample() {
        var p = sample(cur.pos, v), r = sample(cur.rot, v), s = sample(cur.scl, v), z = sample(cur.zoom, v);
        pos = p ? [p[0], p[1]] : [0, 0]; rot = r ? [r[0], r[1], r[2]] : [0, 0, 0]; scl = s ? [s[0], s[1]] : [1, 1];
        if (z) zoom = clamp(z[0], 0.25, 2.5);
    }
    function clipLid() { var l = sample(cur.lids, v); return l ? clamp(l[0], 0, 1) : 0; }
    function lid() { return hideLids ? 0 : clipLid(); }
    function blinkNow() { var b = face.blinkAmount(); return b === null ? lid() : b; }
    function updHide() { if (LIDLESS[face.name] || !blinkable(face.name) || face.morphing) hideLids = true; else if (hideLids && clipLid() === 0) hideLids = false; }
    function now(fn) { if (blinkNow() > 0) deferred = fn; else { fn(); updHide(); } }
    function fire(a, b) { if (held !== null) return; cur.expr.forEach(function (e) { if (e.t > a && e.t <= b) now(function () { face.play(e); }); }); }
    function seekTo(t) { v = t; deferred = null; resample(); face.seek(cur.expr, t); if (held !== null) face.seek([{ t: 0, name: held, through: false }], 99); }   // a held mood is settled, not frozen at its first frame (it was lost after a spin returned to rest)
    function snapshot() {
        var rr = (gentle && visRot) ? visRot : rot;   // bridge from the pose on screen, not the clip pose the slew has not reached
        return { rot: rr.slice(), pos: pos.slice(), scl: scl.slice(), zoom: zoom, lids: lid(), expr: face.name, sa: sa };
    }
    function slew(dt) {
        // reading rolls back 71 deg in 0.28 s and curious dumps ~60 deg in one frame. at 24 px that is a cut.
        // chase the clip at 160 deg/s. the approval card never sets gentle, so its clips stay as recorded.
        if (!gentle) { visRot = null; return; }
        if (!visRot) { visRot = rot.slice(); return; }
        var cap = 160 * dt;
        for (var i = 0; i < 3; i++) {
            var d = rot[i] - visRot[i];
            if (d > cap) d = cap; else if (d < -cap) d = -cap;
            visRot[i] += d;
        }
    }
    function setClip(c) { looping = false; cur = c; v = 0; sa = c.sa; }
    function startClip(req) {                          // se()
        pending = null; setClip(req.clip); last = { clip: req.clip, name: req.name }; looping = req.loop !== false;
        if (req.playing) { playing = true; if (req.phase > 0) seekTo(req.phase * req.clip.duration); face.release(); if (req.phase <= 0) fire(-1e-9, 0); }
        else { seekTo(0); }
        resample();
    }
    function bridgeTo(req) {                           // ce()
        var snap = snapshot(), tgt = poseOf(req.clip);
        pending = req; setClip(bridgeClip(snap, tgt, req.bridge)); looping = false; playing = true;
        if (held === null && snap.expr !== tgt.expr) {
            var md = (req.bridge && req.bridge > CT_) ? req.bridge : 0;   // eyes travel with the head, not in the 0.28 s snap
            now(function () { face.morph(tgt.expr, md || undefined); });
        }
    }
    function reBridge() { if (pending !== null || last === null || poseNear(snapshot(), poseOf(last.clip))) return false; bridgeTo({ clip: last.clip, name: last.name, playing: true, phase: 0 }); return true; }
    function stepClip(dt) {
        var t = v, n = t + dt;
        if (n >= cur.duration) {
            fire(t, cur.duration);
            if (looping) { loops++; if (reBridge()) { resample(); return; } n -= cur.duration; if (n >= cur.duration) n = 0; fire(-1e-9, n); v = n; }
            else { v = cur.duration; playing = false; if (pending !== null) startClip(pending); }
        } else { fire(t, n); v = n; }
        resample();
    }
    function load(name, phase) {
        var clip = getClip(name), req = { clip: clip, name: name, playing: true, phase: phase, bridge: nextBridge || CT_, loop: nextLoop };
        nextBridge = 0; nextLoop = true;
        if (last !== null && (pending !== null || last.name !== name)) bridgeTo(req); else startClip(req);
    }
    function holdFace(name) {
        if (name === held) return; held = name;
        now(function () {
            var e = held !== null ? held : (pending === null ? zoneExpr(cur.expr, v) : zoneExpr(pending.clip.expr, 0));
            if (e !== face.name) face.morph(e);
        });
    }
    function zoneExpr(list, t) { var n = "neutral"; for (var i = 0; i < list.length; i++) { if (list[i].t > t + 1e-9) break; n = list[i].name; } return n; }
    function clipsOf() { return compact && def.compactClips ? def.compactClips : def.clips; }
    function sequential() { return def.next && def.holdSeconds === undefined; }
    function shuffled(list, prev) {
        var r = list.slice();
        for (var i = r.length - 1; i > 0; --i) { var j = Math.floor(rand() * (i + 1)), x = r[i]; r[i] = r[j]; r[j] = x; }
        var k = -1; for (var q = 0; q < r.length; q++) if (r[q] !== prev) { k = q; break; }
        if (k > 0) { var y = r[0]; r[0] = r[k]; r[k] = y; }
        return r;
    }
    function nextClip() {
        var list = clipsOf(), key = list.join(","), bag = bags[key] || [];
        if (!bag.length) bag.push.apply(bag, shuffled(list, lastClip));
        bags[key] = bag; return bag.shift();
    }
    function playState() {
        var n = sequential() ? clipsOf()[seqI] : nextClip();
        lastLoops = loops;
        if (n === undefined || n === lastClip) return;
        load(n, (started || sequential()) ? 0 : (opt.firstPhase !== undefined ? opt.firstPhase : rand()));
        started = true; lastClip = n; lastLoops = loops;
    }
    applyHold = function () { holdFace(def.face ? def.face : (emphasis ? "surprised" : null)); };
    var resting = false;
    function setState(s) {
        var dotBeat = s === "thinking" && gentle;
        if (!dotBeat) { gentle = false; visRot = null; }   // leaving the thinking mark: the card's clips are not slowed
        if (s === "rest") {                              // the avatar not playing: the home pose, still (the app's rest())
            state = s; def = { clips: [] }; stateT = 0; dots.on = false; resting = true; applyHold();
            if (last === null || last.name !== "rest" || pending !== null) bridgeTo({ clip: REST_CLIP, name: "rest", playing: false, phase: 0 });
            lastLoops = loops; return;
        }
        if (!D.STATES[s]) s = "idle";
        state = s; def = D.STATES[s]; stateT = 0; seqI = 0; dots.on = (def.morph === "thinking"); resting = false;
        if (dotBeat) nextBridge = Math.max(nextBridge, 0.75);   // the dots beat is a state, not a play(), so it still bridges
        applyHold(); playState();
    }
    // start in the rest clip, then the first state
    cur = REST_CLIP; seekTo(0); last = { clip: REST_CLIP, name: "rest" }; resample();
    setState(opt.state || "idle");
    var moodName = null, prevState = "rest";
    function applyHold2() { holdFace(moodName !== null ? moodName : (def.face ? def.face : (emphasis ? "surprised" : null))); }
    applyHold = applyHold2;
    function playCustom(clipName, loop, next) {
        state = (loop ? "loop:" : "once:") + clipName; def = loop ? { clips: [clipName] } : { clips: [clipName], next: next || "rest" };
        stateT = 0; seqI = 0; dots.on = false; resting = false; lastClip = null; applyHold(); playState();
    }
    return {
        play: function (name, o) {
            o = o || {};
            if (name === "spin") {
                var cl = spinClip(rot.slice(), o.dir || "right", o.dur || 1.1); _custom[cl.name] = cl;
                var back = (state.indexOf("once:") === 0 || state === "finished") ? prevState : state;
                if (state.indexOf("once:") !== 0) prevState = state;
                playCustom(cl.name, false, prevState); return true;
            }
            if (VOCAB_STATE[name] !== undefined) { setState(VOCAB_STATE[name]); return true; }
            var c = VOCAB_CLIP[name];
            if (!c) return false;
            var loop = o.loop !== undefined ? o.loop : VOCAB.filter(function (v) { return v.name === name; })[0].kind === "loop";
            if (typeof o.bridge === "number" && o.bridge > 0) nextBridge = o.bridge;
            if (typeof o.bridge === "number" && o.bridge > CT_) gentle = true;
            if (loop === false) nextLoop = false;
            if (state.indexOf("once:") !== 0 && state.indexOf("loop:") !== 0) prevState = state;
            playCustom(c, loop, prevState); return true;
        },
        mood: function (m) { moodName = (m && EXPR[m]) ? m : null; applyHold(); },
        setState: function (s) { if (s !== state) setState(s); },
        soften: function (on) { gentle = !!on; if (!gentle) visRot = null; },
        get state() { return state; },
        get clipName() { return lastClip; },
        advance: function (dtIn) {
            var dt = Math.min(Math.max(dtIn, 0), MD);
            stateT += dt;
            if (resting) { /* nothing is played */ }
            else if (def.next && def.holdSeconds !== undefined && stateT >= def.holdSeconds) { setState(def.next); }
            else if (loops !== lastLoops) {
                if (def.next && def.holdSeconds === undefined && (seqI += 1, seqI >= clipsOf().length)) setState(def.next); else playState();
            }
            var r = 1 - clamp(dots.amt.x, 0, 1);
            if (playing) stepClip(dt * r);
            face.step(dt);
            if (deferred && blinkNow() === 0) { var f = deferred; deferred = null; f(); }
            updHide();
            dots.time += dt; spring(dots.amt, gentle ? 4.2 : 14, dt, dots.on ? 1 : 0);
            slew(dt);
        },
        // blink on demand (not used by the avatar's own clips, which carry their blinks)
        blink: function () { face.blink(); },
        frame: function () {
            var rr = (gentle && visRot) ? visRot : rot;
            var R = rotM(rr[0], rr[1], rr[2]), mo = dotsFrame(dots), eyes = null;
            // the dots used to delete the eyes at the halfway point of a 0.12 s spring. keep them on the shrinking head.
            if (dots.amt.x < (gentle ? 0.9 : 0.5)) {
                var e = inspectEyes(face.eyes(), face.inspect(), rr[1]), b = blinkNow();
                eyes = [b > 1e-4 ? blinkShape(e[0], b) : e[0], b > 1e-4 ? blinkShape(e[1], b) : e[1]];
            }
            return { R: R, eyes: eyes, pos: pos, scl: scl, zoom: zoom / REST_ZOOM, sa: sa, morph: mo, expr: face.name, clip: lastClip, state: state };
        }
    };
}

// ---------------------------------------------------------------- an eye shape -> the polygon seen on the sphere
function dist2seg(pts, x, y) {
    var best = 1e9;
    for (var i = 0; i + 1 < pts.length; i++) {
        var ax = pts[i][0], ay = pts[i][1], bx = pts[i + 1][0] - ax, by = pts[i + 1][1] - ay, l2 = bx * bx + by * by, t = l2 > 0 ? clamp(((x - ax) * bx + (y - ay) * by) / l2, 0, 1) : 0, dx = x - ax - bx * t, dy = y - ay - by * t, d = dx * dx + dy * dy;
        if (d < best) best = d;
    }
    return Math.sqrt(best);
}
function outlineOf(e) {                              // the eye's contour in its own plane (origin = eye offset)
    var mix = 0;
    if (isOval(e)) mix = e.ovalMix > 1e-4 ? Math.min(1, e.ovalMix) : sstep3(0, 0.08, Math.min(e.oval[0], e.oval[1]));
    var out = [], N = 48;
    if (mix >= 0.9999) { for (var i = 0; i < N; i++) { var a = i / N * Math.PI * 2; out.push([e.oval[0] * Math.cos(a), e.oval[1] * Math.sin(a)]); } return out; }
    if (mix > 0 || e.wid <= 0) {                     // polar blend (the capsule is star shaped about its centre)
        var cx = 0, cy = 0; e.pts.forEach(function (p) { cx += p[0]; cy += p[1]; }); cx /= e.pts.length; cy /= e.pts.length;
        for (var k = 0; k < N; k++) {
            var an = k / N * Math.PI * 2, ux = Math.cos(an), uy = Math.sin(an), lo = 0, hi = 2;
            for (var it = 0; it < 18; it++) { var mid = (lo + hi) / 2; if (dist2seg(e.pts, cx + ux * mid, cy + uy * mid) <= e.wid) lo = mid; else hi = mid; }
            var rc = lo, re = mix > 0 ? 1 / Math.sqrt(Math.pow(ux / e.oval[0], 2) + Math.pow(uy / e.oval[1], 2)) : rc, r = rc + (re - rc) * mix;
            out.push([cx + ux * r, cy + uy * r]);
        }
        return out;
    }
    // offset curve of the spine with round caps; a blob when the width swallows the curve
    var pts = e.pts, n = pts.length, w = e.wid, mx = 0, my = 0, i2;
    var P = []; pts.forEach(function (p) { var l = P[P.length - 1]; if (!l || Math.hypot(p[0] - l[0], p[1] - l[1]) > 1e-6) P.push(p); });
    n = P.length; if (n < 2) { for (i2 = 0; i2 < N; i2++) { var a2 = i2 / N * Math.PI * 2; out.push([pts[0][0] + w * Math.cos(a2), pts[0][1] + w * Math.sin(a2)]); } return out; }
    P.forEach(function (p) { mx += p[0]; my += p[1]; }); mx /= n; my /= n;
    var far = 0; P.forEach(function (p) { far = Math.max(far, Math.hypot(p[0] - mx, p[1] - my)); });
    if (w > far * 1.05) {                           // support function of the spine, dilated by w
        for (var q = 0; q < N; q++) { var t = q / N * Math.PI * 2, cc = Math.cos(t), ss = Math.sin(t), bs = -1e9, bx = 0, by = 0; P.forEach(function (p) { var d = p[0] * cc + p[1] * ss; if (d > bs) { bs = d; bx = p[0]; by = p[1]; } }); out.push([bx + cc * w, by + ss * w]); }
        return out;
    }
    var nx = [], ny = [];
    for (var j = 0; j < n; j++) {
        var a0 = P[Math.max(0, j - 1)], b0 = P[Math.min(n - 1, j + 1)], l = Math.hypot(b0[0] - a0[0], b0[1] - a0[1]) || 1, ux2 = -(b0[1] - a0[1]) / l, uy2 = (b0[0] - a0[0]) / l;
        nx.push(ux2); ny.push(uy2);
    }
    var left = [], right = [];
    for (var j2 = 0; j2 < n; j2++) { left.push([P[j2][0] + nx[j2] * w, P[j2][1] + ny[j2] * w]); right.push([P[j2][0] - nx[j2] * w, P[j2][1] - ny[j2] * w]); }
    function cap(c, from, to, dir) {                 // half circle round c from point `from` to `to`
        var a1 = Math.atan2(from[1] - c[1], from[0] - c[0]), res = [], K = 10; for (var k2 = 1; k2 < K; k2++) { var an2 = a1 + dir * Math.PI * k2 / K; res.push([c[0] + w * Math.cos(an2), c[1] + w * Math.sin(an2)]); }
        return res;
    }
    // the end cap goes round the far end: from left[n-1] to right[n-1]; orientation chosen by the side of the tangent
    var tEnd = [P[n - 1][0] - P[n - 2][0], P[n - 1][1] - P[n - 2][1]], tStart = [P[1][0] - P[0][0], P[1][1] - P[0][1]];
    function capDir(c, from, tan) { var a1 = Math.atan2(from[1] - c[1], from[0] - c[0]), m = a1 + Math.PI / 2, tx = Math.cos(m), ty = Math.sin(m); return (tx * tan[0] + ty * tan[1]) >= 0 ? 1 : -1; }
    var res2 = left.slice();
    cap(P[n - 1], left[n - 1], right[n - 1], capDir(P[n - 1], left[n - 1], tEnd)).forEach(function (p) { res2.push(p); });
    for (var j3 = n - 1; j3 >= 0; j3--) res2.push(right[j3]);
    cap(P[0], right[0], left[0], capDir(P[0], right[0], [-tStart[0], -tStart[1]])).forEach(function (p) { res2.push(p); });
    return res2;
}
// sphere projection of both eyes: SVG path in sphere radii (x right, y DOWN, so ready to draw), with the pose's rotation
function eyePaths(fr, k) {                           // k scales sphere radius -> drawing units
    if (!fr.eyes) return [];
    var out = [];
    for (var i = 0; i < 2; i++) {
        var e = fr.eyes[i]; if (!(e.wid > 0) && !isOval(e)) continue;
        var F = EYE_FRAME[i], M = mulV(fr.R, F.M), C = mulV(fr.R, F.C), T = mulV(fr.R, F.T), cs = Math.cos(e.tilt), sn = Math.sin(e.tilt);
        var loop = outlineOf(e), pts = [], front = 0;
        for (var j = 0; j < loop.length; j++) {
            var t = loop[j][0], r = loop[j][1] * e.lidY, x = e.off[0] + cs * t + sn * r, y = e.off[1] - sn * t + cs * r, l = Math.hypot(x, y), m = l > 1e-12 ? Math.sin(l) / l : 1, h = Math.cos(l);
            var p = [h * M[0] + m * (x * C[0] + y * T[0]), h * M[1] + m * (x * C[1] + y * T[1]), h * M[2] + m * (x * C[2] + y * T[2])];
            if (p[2] > 0) front++;
            else { var q = Math.hypot(p[0], p[1]) || 1; p = [p[0] / q, p[1] / q, 0]; }   // behind the rim: pressed onto it
            pts.push(p);
        }
        if (front === 0) continue;
        out.push(eyeSpline(pts, k));
    }
    return out;
}
// closed Catmull-Rom through the projected outline. Straight segments facet a few-pixel eye, and the
// curve renderer crawls on them while the face turns.
function eyeSpline(pts, k) {
    var n = pts.length;
    if (n < 3) return "";
    function X(i) { i = (i % n + n) % n; return pts[i][0] * k; }
    function Y(i) { i = (i % n + n) % n; return -pts[i][1] * k; }
    var d = "M" + X(0).toFixed(2) + " " + Y(0).toFixed(2);
    for (var i = 0; i < n; i++) {
        var c1x = X(i) + (X(i + 1) - X(i - 1)) / 6, c1y = Y(i) + (Y(i + 1) - Y(i - 1)) / 6;
        var c2x = X(i + 1) - (X(i + 2) - X(i)) / 6, c2y = Y(i + 1) - (Y(i + 2) - Y(i)) / 6;
        d += "C" + c1x.toFixed(2) + " " + c1y.toFixed(2) + " " + c2x.toFixed(2) + " " + c2y.toFixed(2) + " " + X(i + 1).toFixed(2) + " " + Y(i + 1).toFixed(2);
    }
    return d + "Z";
}
