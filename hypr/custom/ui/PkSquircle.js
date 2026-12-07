.pragma library
// Panacea kit - G2 corner geometry for PkSquircle (DESIGN.md, "Corners").
//
// The clothoid corner: straight edge -> Euler spiral (curvature rises linearly from 0 to 1/r) ->
// circular arc of 90 * (1 - s) degrees -> mirrored spiral -> edge. Curvature is continuous
// everywhere (G2) and never exceeds 1/r. A corner of radius r and smoothing s starts K(s) * r
// from the vertex (K(0.6) = 1.5045).
//
// The corner is scale-free, so it is precomputed once (by /tmp/pk/radius-build/gen/gen.py from
// clothoidUnit() in the radius previews): one unit corner (r = 1) per s = 0, 0.05 .. 1.0,
// 16 segments spaced evenly along the curve, from the edge point (0, 0) heading +x to (K, K)
// heading +y. A path is these points scaled by r, rotated per corner. Nothing is integrated
// at run time: a 4-corner path is 68 multiply-adds per corner.
//
// Short sides (the budget rule): along each side a corner may use the whole side if its
// neighbour there is square, else half of it. If K(s) * r doesn't fit, s is lowered until it
// does (s 0 = a circular corner, K 1); if even the circle doesn't fit, r shrinks to the budget.
// So r = h / 2 on all four corners is an exact capsule, like Rectangle.

var K = [1,1.0395,1.0796,1.1201,1.1611,1.2025,1.2444,1.2868,1.3295,1.3727,1.4163,1.4602,1.5045,1.5491,1.5941,1.6394,1.685,1.7309,1.7771,1.8235,1.8701];
var T = [
    [0,0,0.098,0.0048,0.1951,0.0192,0.2903,0.0431,0.3827,0.0761,0.4714,0.1181,0.5556,0.1685,0.6344,0.227,0.7071,0.2929,0.773,0.3656,0.8315,0.4444,0.8819,0.5286,0.9239,0.6173,0.9569,0.7097,0.9808,0.8049,0.9952,0.902,1,1],
    [0,0,0.103,0.0023,0.2054,0.0142,0.306,0.0365,0.4037,0.069,0.4976,0.1115,0.5866,0.1634,0.6699,0.2241,0.7464,0.2932,0.8154,0.3697,0.8762,0.4529,0.928,0.5419,0.9705,0.6358,1.003,0.7335,1.0254,0.8341,1.0372,0.9365,1.0395,1.0395],
    [0,0,0.108,0.0013,0.2155,0.0105,0.3215,0.031,0.4246,0.0628,0.5237,0.1056,0.6177,0.1588,0.7053,0.2218,0.7856,0.2939,0.8577,0.3743,0.9207,0.4619,0.9739,0.5558,1.0167,0.6549,1.0486,0.758,1.0691,0.864,1.0782,0.9716,1.0796,1.0796],
    [0,0,0.1129,0.001,0.2255,0.0081,0.3369,0.0266,0.4454,0.0575,0.5497,0.1004,0.6486,0.1548,0.7407,0.22,0.8249,0.2952,0.9,0.3794,0.9652,0.4715,1.0196,0.5703,1.0626,0.6747,1.0935,0.7832,1.1119,0.8945,1.119,1.0072,1.1201,1.1201],
    [0,0,0.1178,0.0009,0.2354,0.0069,0.352,0.0233,0.466,0.0531,0.5756,0.096,0.6794,0.1515,0.776,0.2188,0.8641,0.297,0.9423,0.385,1.0096,0.4816,1.0651,0.5854,1.108,0.6951,1.1377,0.809,1.1541,0.9256,1.1602,1.0433,1.1611,1.1611],
    [0,0,0.1227,0.0008,0.2453,0.0063,0.3671,0.0211,0.4864,0.0495,0.6013,0.0922,0.7102,0.1487,0.8113,0.2181,0.9032,0.2993,0.9844,0.3912,1.0538,0.4923,1.1103,0.6012,1.153,0.7161,1.1814,0.8355,1.1962,0.9572,1.2017,1.0798,1.2025,1.2025],
    [0,0,0.1276,0.0007,0.2551,0.0059,0.382,0.0198,0.5066,0.0468,0.6269,0.0892,0.7408,0.1465,0.8465,0.2179,0.9423,0.3021,1.0265,0.3979,1.0979,0.5036,1.1553,0.6175,1.1976,0.7378,1.2246,0.8625,1.2385,0.9893,1.2437,1.1168,1.2444,1.2444],
    [0,0,0.1325,0.0007,0.265,0.0056,0.3968,0.019,0.5267,0.045,0.6523,0.0868,0.7714,0.1449,0.8817,0.2182,0.9813,0.3055,1.0685,0.4051,1.1419,0.5154,1.1999,0.6344,1.2418,0.7601,1.2677,0.89,1.2811,1.0218,1.2861,1.1542,1.2868,1.2868],
    [0,0,0.1374,0.0007,0.2748,0.0055,0.4116,0.0186,0.5466,0.0439,0.6776,0.0852,0.8017,0.1439,0.9167,0.2191,1.0202,0.3093,1.1104,0.4128,1.1856,0.5278,1.2443,0.6519,1.2856,0.7829,1.3109,0.9179,1.324,1.0547,1.3288,1.1921,1.3295,1.3295],
    [0,0,0.1424,0.0007,0.2846,0.0054,0.4264,0.0183,0.5664,0.0434,0.7027,0.0842,0.832,0.1435,0.9516,0.2205,1.0591,0.3136,1.1522,0.4211,1.2292,0.5407,1.2884,0.67,1.3293,0.8063,1.3543,0.9463,1.3672,1.0881,1.372,1.2303,1.3727,1.3727],
    [0,0,0.1473,0.0007,0.2944,0.0054,0.4411,0.0183,0.5862,0.0432,0.7276,0.084,0.8621,0.1436,0.9864,0.2224,1.0978,0.3185,1.1939,0.4299,1.2726,0.5542,1.3323,0.6887,1.373,0.8301,1.398,0.9751,1.4108,1.1218,1.4156,1.269,1.4163,1.4163],
    [0,0,0.1522,0.0007,0.3043,0.0054,0.4558,0.0183,0.6059,0.0434,0.7524,0.0843,0.892,0.1444,1.021,0.2248,1.1364,0.3238,1.2354,0.4391,1.3158,0.5682,1.3759,0.7078,1.4168,0.8543,1.4419,1.0043,1.4548,1.1559,1.4595,1.308,1.4602,1.4602],
    [0,0,0.1571,0.0007,0.3141,0.0055,0.4706,0.0185,0.6256,0.0437,0.777,0.085,0.9218,0.1457,1.0556,0.2277,1.1749,0.3296,1.2768,0.4489,1.3588,0.5827,1.4195,0.7275,1.4608,0.8789,1.486,1.0339,1.499,1.1904,1.5038,1.3474,1.5045,1.5045],
    [0,0,0.162,0.0007,0.3239,0.0055,0.4853,0.0187,0.6452,0.0443,0.8016,0.0861,0.9513,0.1476,1.0899,0.2311,1.2132,0.3359,1.318,0.4592,1.4015,0.5978,1.463,0.7475,1.5049,0.9039,1.5304,1.0638,1.5436,1.2252,1.5484,1.3872,1.5491,1.5491],
    [0,0,0.1669,0.0007,0.3337,0.0056,0.5,0.019,0.6649,0.045,0.8262,0.0875,0.9808,0.15,1.1241,0.2351,1.2514,0.3427,1.359,0.47,1.4442,0.6134,1.5067,0.768,1.5492,0.9293,1.5751,1.0941,1.5885,1.2604,1.5934,1.4272,1.5941,1.5941],
    [0,0,0.1718,0.0007,0.3435,0.0057,0.5148,0.0194,0.6845,0.0458,0.8506,0.0891,1.0101,0.1527,1.1581,0.2395,1.2894,0.35,1.3999,0.4813,1.4867,0.6294,1.5504,0.7888,1.5936,0.955,1.6201,1.1247,1.6337,1.2959,1.6387,1.4676,1.6394,1.6394],
    [0,0,0.1767,0.0007,0.3533,0.0059,0.5295,0.0197,0.7041,0.0467,0.8751,0.0909,1.0393,0.1558,1.1919,0.2445,1.3272,0.3578,1.4405,0.4931,1.5292,0.6457,1.5942,0.8099,1.6383,0.9809,1.6653,1.1555,1.6792,1.3317,1.6843,1.5083,1.685,1.685],
    [0,0,0.1816,0.0007,0.3632,0.006,0.5442,0.0202,0.7237,0.0477,0.8995,0.0928,1.0684,0.1593,1.2256,0.2499,1.3649,0.366,1.481,0.5053,1.5716,0.6625,1.6381,0.8314,1.6832,1.0072,1.7107,1.1867,1.7249,1.3677,1.7302,1.5493,1.7309,1.7309],
    [0,0,0.1865,0.0008,0.373,0.0061,0.5589,0.0206,0.7432,0.0488,0.9239,0.095,1.0974,0.163,1.259,0.2557,1.4024,0.3747,1.5213,0.518,1.6141,0.6796,1.6821,0.8532,1.7282,1.0338,1.7564,1.2181,1.7709,1.4041,1.7763,1.5905,1.7771,1.7771],
    [0,0,0.1914,0.0008,0.3828,0.0063,0.5736,0.0211,0.7628,0.05,0.9482,0.0973,1.1264,0.1669,1.2924,0.2619,1.4396,0.3839,1.5615,0.5311,1.6565,0.6971,1.7262,0.8752,1.7734,1.0606,1.8023,1.2498,1.8172,1.4407,1.8227,1.632,1.8235,1.8235],
    [0,0,0.1963,0.0008,0.3926,0.0064,0.5883,0.0217,0.7824,0.0513,0.9725,0.0997,1.1553,0.1711,1.3256,0.2685,1.4766,0.3935,1.6016,0.5445,1.699,0.7148,1.7704,0.8975,1.8188,1.0877,1.8484,1.2818,1.8637,1.4775,1.8693,1.6737,1.8701,1.8701]
];
var STEPS = 20;   // table rows per unit of s

// -> [index into the tables (fractional), r] for a corner of radius r, smoothing s, room `budget`
function fit(r, s, budget) {
    if (r > budget) r = budget;
    if (r <= 0.01) return null;
    var fi = Math.max(0, Math.min(STEPS, s * STEPS));
    var i0 = Math.floor(fi), k = i0 >= STEPS ? K[STEPS] : K[i0] + (K[i0 + 1] - K[i0]) * (fi - i0);
    if (k * r > budget) {                 // lower s until the corner fits
        var want = budget / r;            // >= 1, since r <= budget
        fi = 0;
        for (var j = 0; j < STEPS; j++) {
            if (K[j + 1] >= want) { fi = j + (want - K[j]) / (K[j + 1] - K[j]); break; }
        }
    }
    return [fi, r];
}

// unit corner for a fractional table index: the two neighbouring rows blended point by point
function unit(fi) {
    var i0 = Math.floor(fi), f = fi - i0;
    if (i0 >= STEPS) return T[STEPS];
    if (f < 1e-4) return T[i0];
    var a = T[i0], b = T[i0 + 1], o = new Array(a.length);
    for (var n = 0; n < a.length; n++) o[n] = a[n] + (b[n] - a[n]) * f;
    return o;
}

// The four corners of a w x h box (radii tl, tr, br, bl, smoothing s), each as an array of
// Qt.point in clockwise order (a square corner is its one vertex). (x0, y0) offsets it.
function corners(w, h, tl, tr, br, bl, s, x0, y0) {
    x0 = x0 || 0; y0 = y0 || 0;
    function bud(nH, nV) { return Math.min(w * (nH > 0.01 ? 0.5 : 1), h * (nV > 0.01 ? 0.5 : 1)); }
    // the unit corner's (u, v) per corner: TL (v, P - u), TR (w - P + u, v), BR (w - v, h - P + u), BL (P - u, h - v)
    var R = [tl, tr, br, bl];
    var B = [bud(tr, bl), bud(tl, br), bud(bl, tr), bud(br, tl)];
    var C = [];
    for (var c = 0; c < 4; c++) {
        var ft = R[c] > 0.01 ? fit(R[c], s, B[c]) : null, o = [];
        if (!ft) {
            o.push(c === 0 ? Qt.point(x0, y0) : c === 1 ? Qt.point(x0 + w, y0)
                 : c === 2 ? Qt.point(x0 + w, y0 + h) : Qt.point(x0, y0 + h));
        } else {
            var u = unit(ft[0]), r = ft[1], last = u.length - 2, P = u[last] * r;
            for (var n = 0; n <= last; n += 2) {
                var a = u[n] * r, b = u[n + 1] * r;
                if (c === 0) o.push(Qt.point(x0 + b, y0 + P - a));
                else if (c === 1) o.push(Qt.point(x0 + w - P + a, y0 + b));
                else if (c === 2) o.push(Qt.point(x0 + w - b, y0 + h - P + a));
                else o.push(Qt.point(x0 + P - a, y0 + h - b));
            }
        }
        C.push(o);
    }
    return C;
}

// The outline of a w x h box with corner radii tl, tr, br, bl and smoothing s, clockwise from the
// top-left corner's start on the left edge, closed, as an array of Qt.point for PathPolyline.
// inset > 0 draws the box shrunk by `inset` on every side.
function path(w, h, tl, tr, br, bl, s, inset) {
    var d = inset || 0;
    w -= 2 * d; h -= 2 * d;
    if (!(w > 0) || !(h > 0)) return [Qt.point(0, 0)];
    var C = corners(w, h, tl, tr, br, bl, s, d, d);
    var out = C[0].concat(C[1], C[2], C[3]);
    out.push(out[0]);
    return out;
}

// The parallel curve `off` px inside a G2 box: a concentric shape. The box is w x h grown by
// `grow` on every side with every radius + grow (so grow = the inset to an outer shape of radius
// r + grow makes this the exact parallel of that outer corner, `grow` px in), then every point moves
// `grow + off` along its inward normal. An offset of a G2 curve is still G2 (curvature
// k / (1 - d k), continuous), its arc becomes radius r, and it stays the same distance from the
// outer shape all the way round the corner - which a corner of radius r alone does not (it starts
// 1.5 r from its vertex, the outer one 1.5 (r + d) - d). off: half a stroke for an outline that
// lies exactly on the fill's edge, inside it.
function offsetPath(w, h, tl, tr, br, bl, s, grow, off) {
    var g = grow || 0, d = g + (off || 0);
    var W = w + 2 * g, H = h + 2 * g;
    if (!(w - 2 * (off || 0) > 0) || !(h - 2 * (off || 0) > 0)) return [Qt.point(0, 0)];
    function rr(r) { return r > 0.01 ? r + g : 0; }
    var C = corners(W, H, rr(tl), rr(tr), rr(br), rr(bl), s, -g, -g);
    var SQ = [[1, 1], [-1, 1], [-1, -1], [1, -1]];   // a square corner moves along its diagonal
    var out = [];
    for (var c = 0; c < 4; c++) {
        var o = C[c];
        if (o.length === 1) { out.push(Qt.point(o[0].x + SQ[c][0] * d, o[0].y + SQ[c][1] * d)); continue; }
        for (var i = 0; i < o.length; i++) {
            var a = o[Math.max(0, i - 1)], b = o[Math.min(o.length - 1, i + 1)];
            var tx = b.x - a.x, ty = b.y - a.y, l = Math.sqrt(tx * tx + ty * ty) || 1;
            // clockwise on screen (y down): the inside is the tangent turned +90 deg
            out.push(Qt.point(o[i].x - ty / l * d, o[i].y + tx / l * d));
        }
    }
    out.push(out[0]);
    return out;
}

// length of a polyline (array of Qt.point)
function length(pts) {
    var l = 0;
    for (var i = 1; i < pts.length; i++) l += Math.sqrt((pts[i].x - pts[i - 1].x) * (pts[i].x - pts[i - 1].x) + (pts[i].y - pts[i - 1].y) * (pts[i].y - pts[i - 1].y));
    return l;
}

// How far along each edge a corner of radius r reaches (K(s) * r): for laying out content
// that must clear the curve.
function reach(r, s) {
    var fi = Math.max(0, Math.min(STEPS, s * STEPS)), i0 = Math.floor(fi);
    return r * (i0 >= STEPS ? K[STEPS] : K[i0] + (K[i0 + 1] - K[i0]) * (fi - i0));
}
