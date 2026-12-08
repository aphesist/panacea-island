// signed distance to the island's outline: negative inside. Corners are PkSquircle's
// (Figma 0.6) curve exactly: see figCorner. attached = grows from the top edge (no top side), with the two concave flares.
// One corner of a rounded box, as PkSquircle draws it (Figma / Apple corner smoothing 0.6, figma-squircle):
// edge -> cubic Bezier -> circular arc of 90 (1 - s) degrees -> mirrored Bezier -> edge, starting
// P = (1 + s) r from the vertex. Short sides: s drops first (to 0), then r, as in PkSquircle.js.
// w = the point in the box's quadrant (abs of the offset from the centre), hv = the half size;
// negative inside. The distance is taken to a polyline of one half of the corner (the other half is its
// mirror across the diagonal): 8 Bezier + 3 arc segments.
void figSeg(vec2 p, vec2 a, vec2 b, inout float dmin, inout float sg) {
    vec2 e = b - a, w = p - a;
    float dd = length(w - e * clamp(dot(w, e) / max(dot(e, e), 1e-9), 0.0, 1.0));
    if (dd < dmin) { dmin = dd; sg = (e.x * w.y - e.y * w.x) > 0.0 ? -1.0 : 1.0; }
}
float figCorner(vec2 w, vec2 hv, float r) {
    float budget = min(hv.x, hv.y);
    r = min(r, budget);
    float sm = clamp(budget / max(r, 1e-4) - 1.0, 0.0, 0.6), P = (1.0 + sm) * r;
    float a = w.x - (hv.x - P), b = hv.y - w.y;      // along the edge from the corner's start, inward from it
    if (a + b > P) { float t = a; a = P - b; b = P - t; }
    if (a <= 0.0) return -b;
    float arc = radians(90.0 * (1.0 - sm)), al = 0.5 * (1.5707963 - arc);
    float L = sin(0.5 * arc) * 1.4142136 * r, p34 = r * tan(0.5 * al), be = 0.7853982 * sm;
    float c = p34 * cos(be), d = c * tan(be), bb = (P - L - c - d) / 3.0, aa = 2.0 * bb;
    vec2 p1 = vec2(aa, 0.0), p2 = vec2(aa + bb, 0.0), p3 = vec2(aa + bb + c, d);
    vec2 ctr = vec2(p3.x - sin(al) * r, p3.y + cos(al) * r);
    float a0 = atan(p3.y - ctr.y, p3.x - ctr.x);
    vec2 v = vec2(a, b);
    float dmin = 1e9, sg = 1.0;
    vec2 prev = vec2(0.0);
    for (int i = 1; i <= 8; i++) {
        float t = float(i) / 8.0, u = 1.0 - t;
        vec2 q = 3.0 * u * u * t * p1 + 3.0 * u * t * t * p2 + t * t * t * p3;
        figSeg(v, prev, q, dmin, sg);
        prev = q;
    }
    for (int i = 1; i <= 3; i++) {
        float an = a0 + 0.5 * arc * float(i) / 3.0;
        vec2 q = ctr + r * vec2(cos(an), sin(an));
        figSeg(v, prev, q, dmin, sg);
        prev = q;
    }
    return sg * dmin;
}
float islandSdf(vec2 p, vec4 box, vec4 rad, float flare, float closed) {     // rad = tl, tr, br, bl
    vec2 c = 0.5 * (box.xy + box.zw), half_ = 0.5 * (box.zw - box.xy), v = p - c;
    float r = v.x < 0.0 ? (v.y < 0.0 ? rad.x : rad.w) : (v.y < 0.0 ? rad.y : rad.z);
    if (closed < 0.5 && v.y < 0.0) r = 0.0;
    float d;
    if (r < 0.01) {                                                            // a square corner
        vec2 dq = abs(v) - half_;
        if (closed < 0.5 && v.y < 0.0) dq.y = v.y - half_.y;                   // no top side
        d = length(max(dq, 0.0)) + min(max(dq.x, dq.y), 0.0);
    } else {
        d = figCorner(abs(v), half_, r);
    }
    // in the flare band the side IS the concave quarter circle (no straight edge behind it)
    if (closed < 0.5 && flare > 0.5 && p.y >= box.y && p.y <= box.y + flare) {
        if (v.x < 0.0 && p.x >= box.x - flare)
            d = flare - distance(p, vec2(box.x - flare, box.y + flare));
        else if (v.x > 0.0 && p.x <= box.z + flare)
            d = flare - distance(p, vec2(box.z + flare, box.y + flare));
    }
    return d;
}
