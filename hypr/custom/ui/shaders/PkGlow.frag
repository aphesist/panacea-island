#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float time;        // seconds since lit
    float lap;         // seconds for the comet to cross
    float intensity;
    float grow;        // 0..1: the light spreading out from the bottom centre
    float flare;
    float closed;
    float count;       // colours in use, 1..4
    vec2 size;
    vec4 box;          // x0 y0 x1 y1
    vec4 radii;        // rTL, rTR, rBR, rBL
    float smoothing;
    vec4 c0;
    vec4 c1;
    vec4 c2;
    vec4 c3;
};

// Fit one G2 corner radius r to budget -> (P = K*r, n = superellipse exponent matching Figma s)
vec2 fitCorner(float r, float bud) {
    float rr = min(r, bud);
    if (rr <= 0.01) return vec2(0.0, 2.0);
    float K = clamp(min(1.0 + smoothing, bud / rr), 1.0, 2.0);
    float n = K > 1.001 ? -0.6931472 / log(1.0 - 0.2928932 / K) : 2.0;
    return vec2(K * rr, n);
}

// Signed distance to a single superellipse corner quadrant (a > 0, P > 0)
float cornerDist(vec2 a, float P, float n) {
    vec2 v = a / P;
    if (n <= 2.02) return (length(v) - 1.0) * P;
    vec2 vs = max(v, vec2(1e-5));
    vec2 vp = pow(vs, vec2(n));
    float lp = pow(vp.x + vp.y, 1.0 / n);
    vec2 g = pow(vs, vec2(n - 1.0));
    float gn = length(g) / max(pow(lp, n - 1.0), 1e-5);
    return (lp - 1.0) * P / max(gn, 1e-4);
}

// Closed-form distance (negative inside) and normalized perimeter u (0..1)
vec2 outline(vec2 p) {
    float x0 = box.x, y0 = box.y, x1 = box.z, y1 = box.w;
    float w = max(1.0, x1 - x0), h = max(1.0, y1 - y0);
    float cx = 0.5 * (x0 + x1), cy = 0.5 * (y0 + y1);

    float rTL = closed > 0.5 ? radii.x : 0.0;
    float rTR = closed > 0.5 ? radii.y : 0.0;
    float rBR = radii.z;
    float rBL = radii.w;

    float bTL = min(w * (rTR > 0.01 ? 0.5 : 1.0), h * (rBL > 0.01 ? 0.5 : 1.0));
    float bTR = min(w * (rTL > 0.01 ? 0.5 : 1.0), h * (rBR > 0.01 ? 0.5 : 1.0));
    float bBR = min(w * (rBL > 0.01 ? 0.5 : 1.0), h * (rTR > 0.01 ? 0.5 : 1.0));
    float bBL = min(w * (rBR > 0.01 ? 0.5 : 1.0), h * (rTL > 0.01 ? 0.5 : 1.0));

    vec2 cTL = fitCorner(rTL, bTL);
    vec2 cTR = fitCorner(rTR, bTR);
    vec2 cBR = fitCorner(rBR, bBR);
    vec2 cBL = fitCorner(rBL, bBL);

    if (closed < 0.5) {
        // Attached at top edge with quarter-circle flares of radius f
        float f = max(0.0, flare);
        float yF = y0 + f;
        float pBL = min(cBL.x, max(0.0, h - f));
        float pBR = min(cBR.x, max(0.0, h - f));

        // Segment lengths along open path: left flare -> left edge -> BL -> bottom -> BR -> right edge -> right flare
        float lFL = 1.5707963 * f;
        float lSL = max(0.0, (y1 - pBL) - yF);
        float lBL = 1.5707963 * min(rBL, bBL) * (1.0 + 0.16 * max(0.0, cBL.y - 2.0));
        float lBot = max(0.0, (x1 - pBR) - (x0 + pBL));
        float lBR = 1.5707963 * min(rBR, bBR) * (1.0 + 0.16 * max(0.0, cBR.y - 2.0));
        float lSR = max(0.0, (y1 - pBR) - yF);
        float lFR = 1.5707963 * f;
        float total = max(lFL + lSL + lBL + lBot + lBR + lSR + lFR, 1.0);

        float d, along;
        if (p.y < yF) {
            if (p.x < cx) {
                if (f > 0.5) {
                    vec2 v = p - vec2(x0 - f, yF);
                    d = f - length(v);
                    float ang = clamp(atan(v.y, v.x), -1.5707963, 0.0); // -pi/2 at top tip -> 0 at seam
                    along = (ang + 1.5707963) * f;
                } else {
                    d = x0 - p.x;
                    along = 0.0;
                }
            } else {
                if (f > 0.5) {
                    vec2 v = p - vec2(x1 + f, yF);
                    d = f - length(v);
                    float ang = atan(v.y, v.x); // pi at seam -> -pi/2 at top tip
                    if (ang < 0.0) ang += 6.2831853;
                    float frac = clamp((ang - 3.14159265) / 1.5707963, 0.0, 1.0);
                    along = total - (1.0 - frac) * lFR;
                } else {
                    d = p.x - x1;
                    along = total;
                }
            }
            return vec2(d, along / total);
        }

        // Below flares: left side, bottom-left corner, bottom, bottom-right corner, right side
        if (p.x < cx) {
            vec2 a = vec2((x0 + pBL) - p.x, p.y - (y1 - pBL));
            if (a.x > 0.0 && a.y > 0.0 && pBL > 0.01) {
                d = cornerDist(a, pBL, cBL.y);
                float frac = atan(a.y, a.x) / 1.5707963; // 0 at left seam -> 1 at bottom seam
                along = lFL + lSL + frac * lBL;
            } else if (a.y > a.x) {
                d = p.y - y1;
                along = lFL + lSL + lBL + clamp(p.x - (x0 + pBL), 0.0, lBot);
            } else {
                d = x0 - p.x;
                along = lFL + clamp(p.y - yF, 0.0, lSL);
            }
        } else {
            vec2 a = vec2(p.x - (x1 - pBR), p.y - (y1 - pBR));
            if (a.x > 0.0 && a.y > 0.0 && pBR > 0.01) {
                d = cornerDist(a, pBR, cBR.y);
                float frac = atan(a.x, a.y) / 1.5707963; // 0 at bottom seam -> 1 at right seam
                along = lFL + lSL + lBL + lBot + frac * lBR;
            } else if (a.y > a.x) {
                d = p.y - y1;
                along = lFL + lSL + lBL + clamp(p.x - (x0 + pBL), 0.0, lBot);
            } else {
                d = p.x - x1;
                along = lFL + lSL + lBL + lBot + lBR + clamp((y1 - pBR) - p.y, 0.0, lSR);
            }
        }
        return vec2(d, along / total);
    }

    // Detached (closed): clockwise from TL corner start on left edge
    float lTL = 1.5707963 * min(rTL, bTL) * (1.0 + 0.16 * max(0.0, cTL.y - 2.0));
    float lTop = max(0.0, w - cTL.x - cTR.x);
    float lTR = 1.5707963 * min(rTR, bTR) * (1.0 + 0.16 * max(0.0, cTR.y - 2.0));
    float lR  = max(0.0, h - cTR.x - cBR.x);
    float lBR = 1.5707963 * min(rBR, bBR) * (1.0 + 0.16 * max(0.0, cBR.y - 2.0));
    float lBot = max(0.0, w - cBR.x - cBL.x);
    float lBL = 1.5707963 * min(rBL, bBL) * (1.0 + 0.16 * max(0.0, cBL.y - 2.0));
    float lL  = max(0.0, h - cBL.x - cTL.x);
    float total = max(lTL + lTop + lTR + lR + lBR + lBot + lBL + lL, 1.0);

    vec2 q = p - vec2(cx, cy);
    vec2 cn = q.y < 0.0 ? (q.x < 0.0 ? cTL : cTR) : (q.x < 0.0 ? cBL : cBR);
    float P = cn.x, n = cn.y;
    vec2 a = abs(q) - (0.5 * vec2(w, h) - vec2(P));
    float d = (a.x > 0.0 && a.y > 0.0 && P > 0.01)
        ? cornerDist(a, P, n)
        : (min(max(a.x, a.y), 0.0) + length(max(a, 0.0)) - P);

    float along = 0.0;
    if (q.y < 0.0 && q.x < 0.0) {
        if (a.x > 0.0 && a.y > 0.0 && P > 0.01) along = (atan(a.y, a.x) / 1.5707963) * lTL;
        else if (a.y > a.x) along = lTL + clamp(p.x - (x0 + cTL.x), 0.0, lTop);
        else along = total - clamp(p.y - (y0 + cTL.x), 0.0, lL);
    } else if (q.y < 0.0 && q.x >= 0.0) {
        if (a.x > 0.0 && a.y > 0.0 && P > 0.01) along = lTL + lTop + (atan(a.x, a.y) / 1.5707963) * lTR;
        else if (a.y > a.x) along = lTL + clamp(p.x - (x0 + cTL.x), 0.0, lTop);
        else along = lTL + lTop + lTR + clamp(p.y - (y0 + cTR.x), 0.0, lR);
    } else if (q.y >= 0.0 && q.x >= 0.0) {
        if (a.x > 0.0 && a.y > 0.0 && P > 0.01) along = lTL + lTop + lTR + lR + (atan(a.y, a.x) / 1.5707963) * lBR;
        else if (a.x > a.y) along = lTL + lTop + lTR + clamp(p.y - (y0 + cTR.x), 0.0, lR);
        else along = lTL + lTop + lTR + lR + lBR + clamp((x1 - cBR.x) - p.x, 0.0, lBot);
    } else {
        if (a.x > 0.0 && a.y > 0.0 && P > 0.01) along = lTL + lTop + lTR + lR + lBR + lBot + (atan(a.x, a.y) / 1.5707963) * lBL;
        else if (a.y > a.x) along = lTL + lTop + lTR + lR + lBR + clamp((x1 - cBR.x) - p.x, 0.0, lBot);
        else along = lTL + lTop + lTR + lR + lBR + lBot + lBL + clamp((y1 - cBL.x) - p.y, 0.0, lL);
    }
    return vec2(d, along / total);
}

vec3 palette(float v) {
    float n = max(count, 1.0), x = fract(v) * n, i = floor(x), f = smoothstep(0.0, 1.0, x - i);
    vec3 cs[4] = vec3[4](c0.rgb, c1.rgb, c2.rgb, c3.rgb);
    int a = int(mod(i, n)), b = int(mod(i + 1.0, n));
    return mix(cs[a], cs[b], f);
}
float lobe(float d, float w) { return exp(-(d * d) / (w * w)); }
float wrapd(float d) { return closed > 0.5 ? d - floor(d + 0.5) : d; }

void main() {
    vec2 p = qt_TexCoord0 * size;
    // most of the item is the island's inside: leave early
    if (p.x > box.x + 28.0 && p.x < box.z - 28.0 && p.y < box.w - 28.0 && (closed < 0.5 || p.y > box.y + 28.0)) { fragColor = vec4(0.0); return; }
    vec2 o = outline(p);
    float d = o.x, u = o.y;
    if (d > 15.0 || d < -8.0) { fragColor = vec4(0.0); return; }

    // the comet: gathers speed, glides, slows (long tail, short nose)
    float t = time / max(lap, 0.2);
    float ph = fract(t);
    float eased = mix(ph, ph * ph * (3.0 - 2.0 * ph), 0.7);
    float head = closed > 0.5 ? fract(t + 0.09 * sin(6.2831853 * t)) : mix(-0.04, 1.22, eased);
    float dh = wrapd(u - head);
    float comet = dh < 0.0 ? exp(dh / 0.2) : exp(-(dh * dh) / 0.0042);

    // two slow currents under it, so the whole edge is never still
    float cur = 0.30 * lobe(wrapd(u - (0.5 + 0.42 * sin(time * 1.7))), 0.22)
              + 0.24 * lobe(wrapd(u - (0.5 + 0.48 * sin(time * 1.05 + 2.1))), 0.15);
    float breath = 1.0 + 0.07 * sin(time * 2.3);
    float e = clamp((0.34 + cur + 0.95 * comet) * breath, 0.0, 1.4);

    float rim   = exp(-pow(d / 0.95, 2.0));
    float halo  = exp(-abs(d) / (1.2 + 1.2 * e));
    float bloom = d > 0.0 ? exp(-d / (2.6 + 2.2 * e)) : exp(d / 1.5);
    float a = rim * (0.6 + 0.4 * e) + halo * 0.28 * e + bloom * 0.12 * e;
    a *= 0.5 + 0.6 * intensity;

    // the light opens from the bottom centre
    float g = grow * 0.75;
    a *= 1.0 - smoothstep(g - 0.18, g, abs(u - 0.5));
    // attached: it fades in down the left curve of the notch and out up the right one
    if (closed < 0.5) {
        float w = box.z - box.x, h = box.w - box.y;
        float ends = max(flare, 8.0) * 1.5707963 * 1.15 / max(w + 2.0 * h, 1.0);
        a *= smoothstep(0.0, ends, u) * smoothstep(0.0, ends, 1.0 - u);
    }
    a *= 1.0 - smoothstep(10.0, 15.0, d);
    a = clamp(a, 0.0, 1.0);

    // colours flow round the edge; the comet's nose burns towards white
    vec3 col = palette(u * (closed > 0.5 ? 1.0 : 0.85) - time * 0.22);
    col = mix(col, vec3(1.0), 0.55 * pow(comet, 3.0) * rim);
    a = clamp(a + (fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453) - 0.5) / 255.0 * step(0.004, a), 0.0, 1.0);   // no banding on OLED
    fragColor = vec4(col * a, a) * qt_Opacity;
}
