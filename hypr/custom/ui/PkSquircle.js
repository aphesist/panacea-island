.pragma library
// Panacea kit - corner geometry for PkSquircle (DESIGN.md, "Corners").
//
// The corner is Figma's / Apple's "corner smoothing": exactly the construction of Figma's article
// "Desperately seeking squircles" as implemented by figma-squircle (phamfoo): straight edge -> cubic
// Bezier easing the curvature in -> circular arc of 90 * (1 - s) degrees (radius r) -> mirrored Bezier
// -> edge. A corner of radius r and smoothing s starts K(s) * r = (1 + s) * r from the vertex
// (s 0.6 -> 1.6 r, arc 36 degrees). Curvature is continuous along it (G2 for practical purposes) and
// never exceeds 1/r. macOS windows, buttons and app icons use this family of shape.
//
// The corner is scale-free, so it is precomputed once (by gen.py, a transcription of
// figma-squircle's getPathParamsForCorner, resampled evenly by arc length): one unit corner
// (r = 1) per s = 0, 0.05 .. 1.0, 16 segments, from the edge point (0, 0) heading +x to (K, K)
// heading +y. A path is these points scaled by r, rotated per corner. Nothing is integrated
// at run time: a 4-corner path is 68 multiply-adds per corner.
//
// Short sides (the budget rule, as Figma): along each side a corner may use the whole side if its
// neighbour there is square, else half of it. If K(s) * r doesn't fit, s is lowered until it
// does (s 0 = a circular corner, K 1); if even the circle doesn't fit, r shrinks to the budget.
// So r = h / 2 on all four corners is an exact capsule, like Rectangle.

var K = [1,1.05,1.1,1.15,1.2,1.25,1.3,1.35,1.4,1.45,1.5,1.55,1.6,1.65,1.7,1.75,1.8,1.85,1.9,1.95,2];
var T = [
    [0,0,0.098,0.0048,0.1951,0.0192,0.2903,0.0431,0.3827,0.0761,0.4714,0.1181,0.5556,0.1685,0.6344,0.227,0.7071,0.2929,0.773,0.3656,0.8315,0.4444,0.8819,0.5286,0.9239,0.6173,0.9569,0.7097,0.9808,0.8049,0.9952,0.902,1,1],
    [0,0,0.1044,0.0015,0.2082,0.0126,0.3102,0.0345,0.4095,0.0668,0.5048,0.1094,0.5951,0.1617,0.6795,0.223,0.7571,0.2929,0.827,0.3705,0.8883,0.4549,0.9406,0.5452,0.9832,0.6405,1.0155,0.7398,1.0374,0.8418,1.0485,0.9456,1.05,1.05],
    [0,0,0.1107,0.0004,0.2211,0.0074,0.33,0.0268,0.436,0.0582,0.538,0.101,0.6346,0.1549,0.7247,0.2191,0.8071,0.2929,0.8809,0.3753,0.9451,0.4654,0.999,0.562,1.0418,0.664,1.0732,0.77,1.0926,0.8789,1.0996,0.9893,1.1,1.1],
    [0,0,0.1169,0.0002,0.2338,0.0038,0.3495,0.0201,0.4624,0.0501,0.5711,0.093,0.674,0.1483,0.7698,0.2152,0.8571,0.2929,0.9348,0.3802,1.0017,0.476,1.057,0.5789,1.0999,0.6876,1.1299,0.8005,1.1462,0.9162,1.1498,1.0331,1.15,1.15],
    [0,0,0.1232,0.0002,0.2463,0.0025,0.3688,0.0143,0.4886,0.0425,0.604,0.0853,0.7133,0.1418,0.8149,0.2114,0.9071,0.2929,0.9886,0.3851,1.0582,0.4867,1.1147,0.596,1.1575,0.7114,1.1857,0.8312,1.1975,0.9537,1.1998,1.0768,1.2,1.2],
    [0,0,0.1294,0.0002,0.2588,0.0019,0.3879,0.0103,0.5146,0.0356,0.6368,0.0779,0.7526,0.1355,0.86,0.2076,0.9571,0.2929,1.0424,0.39,1.1145,0.4974,1.1721,0.6132,1.2144,0.7354,1.2397,0.8621,1.2481,0.9912,1.2498,1.1206,1.25,1.25],
    [0,0,0.1356,0.0002,0.2712,0.0017,0.4067,0.0082,0.5405,0.0294,0.6695,0.0708,0.7918,0.1293,0.905,0.2038,1.0071,0.2929,1.0962,0.395,1.1707,0.5082,1.2292,0.6305,1.2706,0.7595,1.2918,0.8933,1.2983,1.0288,1.2998,1.1644,1.3,1.3],
    [0,0,0.1418,0.0001,0.2837,0.0015,0.4254,0.0071,0.5661,0.0244,0.7021,0.0641,0.8309,0.1232,0.95,0.2,1.0571,0.2929,1.15,0.4,1.2268,0.5191,1.2859,0.6479,1.3256,0.7839,1.3429,0.9246,1.3485,1.0663,1.3499,1.2082,1.35,1.35],
    [0,0,0.1481,0.0001,0.2961,0.0014,0.4441,0.0065,0.5913,0.0213,0.7346,0.0577,0.87,0.1173,0.9951,0.1963,1.1071,0.2929,1.2037,0.4049,1.2827,0.53,1.3423,0.6654,1.3787,0.8087,1.3935,0.9559,1.3986,1.1039,1.3999,1.2519,1.4,1.4],
    [0,0,0.1543,0.0001,0.3085,0.0014,0.4627,0.0061,0.6164,0.0194,0.767,0.0518,0.909,0.1116,1.0401,0.1926,1.1571,0.2929,1.2574,0.4099,1.3384,0.541,1.3982,0.683,1.4306,0.8336,1.4439,0.9873,1.4486,1.1415,1.4499,1.2957,1.45,1.45],
    [0,0,0.1605,0.0001,0.3209,0.0014,0.4813,0.0058,0.6412,0.0181,0.7988,0.0475,0.948,0.1059,1.0851,0.189,1.2071,0.2929,1.311,0.4149,1.3941,0.552,1.4525,0.7012,1.4819,0.8588,1.4942,1.0187,1.4986,1.1791,1.4999,1.3395,1.5,1.5],
    [0,0,0.1666,0.0001,0.3333,0.0013,0.4998,0.0057,0.666,0.0172,0.8303,0.0445,0.9869,0.1005,1.13,0.1854,1.2571,0.2929,1.3646,0.42,1.4495,0.5631,1.5055,0.7197,1.5328,0.884,1.5443,1.0502,1.5487,1.2167,1.5499,1.3834,1.55,1.55],
    [0,0,0.1728,0.0001,0.3456,0.0013,0.5183,0.0056,0.6908,0.0166,0.8615,0.0423,1.0257,0.0954,1.175,0.1818,1.3071,0.2929,1.4182,0.425,1.5046,0.5743,1.5577,0.7385,1.5834,0.9092,1.5944,1.0817,1.5987,1.2544,1.5999,1.4272,1.6,1.6],
    [0,0,0.179,0.0001,0.3579,0.0013,0.5368,0.0055,0.7154,0.0163,0.8926,0.0408,1.0639,0.0913,1.2199,0.1783,1.3571,0.2929,1.4717,0.4301,1.5587,0.5861,1.6092,0.7574,1.6337,0.9346,1.6445,1.1132,1.6487,1.2921,1.6499,1.471,1.65,1.65],
    [0,0,0.1851,0.0001,0.3702,0.0014,0.5552,0.0055,0.74,0.016,0.9235,0.0397,1.1018,0.0883,1.2649,0.1748,1.4071,0.2929,1.5252,0.4351,1.6117,0.5982,1.6603,0.7765,1.684,0.96,1.6945,1.1448,1.6986,1.3298,1.6999,1.5149,1.7,1.7],
    [0,0,0.1912,0.0001,0.3824,0.0014,0.5736,0.0055,0.7645,0.0159,0.9543,0.0389,1.1394,0.0859,1.3098,0.1714,1.4571,0.2929,1.5786,0.4402,1.6641,0.6106,1.7111,0.7957,1.7341,0.9855,1.7445,1.1764,1.7486,1.3676,1.7499,1.5588,1.75,1.75],
    [0,0,0.1973,0.0001,0.3946,0.0014,0.5919,0.0055,0.7889,0.0158,0.9849,0.0384,1.1766,0.0842,1.3546,0.1683,1.5071,0.2929,1.6317,0.4454,1.7158,0.6234,1.7616,0.8151,1.7842,1.0111,1.7945,1.2081,1.7986,1.4054,1.7999,1.6027,1.8,1.8],
    [0,0,0.2034,0.0002,0.4068,0.0014,0.6102,0.0056,0.8133,0.0158,1.0155,0.0381,1.2137,0.0829,1.3989,0.1658,1.5571,0.2929,1.6842,0.4511,1.7671,0.6363,1.8119,0.8345,1.8342,1.0367,1.8444,1.2398,1.8486,1.4432,1.8498,1.6466,1.85,1.85],
    [0,0,0.2095,0.0002,0.419,0.0014,0.6284,0.0056,0.8376,0.0159,1.0459,0.0379,1.2505,0.0821,1.4428,0.1639,1.6071,0.2929,1.7361,0.4572,1.8179,0.6495,1.8621,0.8541,1.8841,1.0624,1.8944,1.2716,1.8986,1.481,1.8998,1.6905,1.9,1.9],
    [0,0,0.2155,0.0002,0.4311,0.0014,0.6466,0.0057,0.8619,0.0159,1.0763,0.0379,1.2872,0.0814,1.4864,0.1624,1.6571,0.2929,1.7876,0.4636,1.8686,0.6628,1.9121,0.8737,1.9341,1.0881,1.9443,1.3034,1.9486,1.5189,1.9498,1.7345,1.95,1.95],
    [0,0,0.2216,0.0002,0.4432,0.0015,0.6647,0.0057,0.8861,0.016,1.1065,0.0379,1.3237,0.0811,1.5297,0.1614,1.7071,0.2929,1.8386,0.4703,1.9189,0.6763,1.9621,0.8935,1.984,1.1139,1.9943,1.3353,1.9985,1.5568,1.9998,1.7784,2,2]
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
    var c0 = C[0], c1 = C[1], c2 = C[2], c3 = C[3];
    var total = c0.length + c1.length + c2.length + c3.length + 1;
    var out = new Array(total), k = 0, i;
    for (i = 0; i < c0.length; i++) out[k++] = c0[i];
    for (i = 0; i < c1.length; i++) out[k++] = c1[i];
    for (i = 0; i < c2.length; i++) out[k++] = c2[i];
    for (i = 0; i < c3.length; i++) out[k++] = c3[i];
    out[k] = out[0];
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
