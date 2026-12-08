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
    mat4 m0;           // the island's own outline as 48 points (IslandGlow.qml), 2 per column
    mat4 m1;
    mat4 m2;
    mat4 m3;
    mat4 m4;
    mat4 m5;
    vec4 c0;
    vec4 c1;
    vec4 c2;
    vec4 c3;
};
// distance to that outline (negative inside) and how far along it the nearest point is, 0..1.
// Attached: an open path from the left flare's tip to the right one's (the top edge is not lit).
vec2 outline(vec2 p) {
    vec2 P[48];
    for (int c = 0; c < 4; c++) {
        P[0 + c * 2] = m0[c].xy; P[1 + c * 2] = m0[c].zw;
        P[8 + c * 2] = m1[c].xy; P[9 + c * 2] = m1[c].zw;
        P[16 + c * 2] = m2[c].xy; P[17 + c * 2] = m2[c].zw;
        P[24 + c * 2] = m3[c].xy; P[25 + c * 2] = m3[c].zw;
        P[32 + c * 2] = m4[c].xy; P[33 + c * 2] = m4[c].zw;
        P[40 + c * 2] = m5[c].xy; P[41 + c * 2] = m5[c].zw;
    }
    float best = 1e9, along = 0.0, len = 0.0;
    bool inside = false;
    for (int i = 0; i < 48; i++) {
        vec2 a = P[i], b = i == 47 ? P[0] : P[i + 1], e = b - a;
        if ((a.y > p.y) != (b.y > p.y) && p.x < e.x * (p.y - a.y) / e.y + a.x) inside = !inside;
        if (i == 47 && closed < 0.5) break;
        float l = length(e), t = clamp(dot(p - a, e) / max(dot(e, e), 1e-6), 0.0, 1.0);
        float d = length(p - a - e * t);
        if (d < best) { best = d; along = len + t * l; }
        len += l;
    }
    return vec2(inside ? -best : best, along / max(len, 1.0));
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
