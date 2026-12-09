#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float ww;          // working weight 0..1
    float swT;         // blob drift time
    float angle;       // star rotation (radians)
    float sc;          // star scale
    float breath;      // 0..1
    float gemPulse;    // 0..1
    float gs;          // logical star diameter (e.g. 18 or 30)
    float pad;         // logical padding around star
};

// Exact 2025 Google Gemini 4-point star SDF in 65x65 viewBox coords centered at (0,0)
float starSDF(vec2 q) {
    vec2 p = abs(q);
    if (p.x > p.y) p = p.yx;
    // Exact center-to-center line from concave arc (41.638,41.638) r=41.502 to tip cap (0,30.962) r=1.485
    vec2 v = p - vec2(41.638, 41.638);
    if (dot(v, vec2(-10.676, 41.638)) > 0.0) {
        return length(p - vec2(0.0, 30.962)) - 1.485;
    }
    return 41.502 - length(v);
}

vec4 addBlob(vec4 dst, vec2 pt, vec3 col, vec2 ctr, vec2 ax, float rotDeg, float peakA, float falloff) {
    float rad = radians(-rotDeg);
    float cs = cos(rad), sn = sin(rad);
    vec2 d = pt - ctr;
    vec2 r = vec2(d.x * cs - d.y * sn, d.x * sn + d.y * cs) / ax;
    float a = peakA * exp(-falloff * dot(r, r));
    return vec4(col * a + dst.rgb * (1.0 - a), a + dst.a * (1.0 - a));
}

vec3 geminiField(vec2 p65) {
    float swAng = radians(ww * 22.0 * sin(0.65 * swT));
    float cs = cos(-swAng), sn = sin(-swAng);
    vec2 c = p65 - vec2(32.5);
    vec2 pt = vec2(c.x * cs - c.y * sn, c.x * sn + c.y * cs) + vec2(32.5);
    float amp = ww * 5.5;

    vec4 col = vec4(0.0);
    col = addBlob(col, pt, vec3(1.000, 0.894, 0.196), vec2(-0.2, 34.8) + amp * vec2(sin(0.72*swT + 0.0),  cos(0.54*swT + 0.0)),   vec2(24.5, 20.7), -70.0, 1.000, 2.2);
    col = addBlob(col, pt, vec3(0.988, 0.255, 0.239), vec2(27.4,  2.6) + amp * vec2(sin(0.72*swT + 1.7),  cos(0.54*swT + 2.21)),  vec2(52.7, 51.6), -90.0, 0.717, 4.8);
    col = addBlob(col, pt, vec3(0.000, 0.725, 0.361), vec2(19.0, 57.4) + amp * vec2(sin(0.72*swT + 3.4),  cos(0.54*swT + 4.42)),  vec2(57.5, 44.3),  87.0, 0.911, 4.0);
    col = addBlob(col, pt, vec3(0.000, 0.725, 0.361), vec2(19.0, 57.4) + amp * vec2(sin(0.72*swT + 5.1),  cos(0.54*swT + 6.63)),  vec2(57.5, 44.3),  87.0, 0.911, 4.0);
    col = addBlob(col, pt, vec3(0.000, 0.725, 0.361), vec2(20.0, 56.2) + amp * vec2(sin(0.72*swT + 6.8),  cos(0.54*swT + 8.84)),  vec2(50.7, 46.1),  59.0, 0.859, 4.3);
    col = addBlob(col, pt, vec3(0.192, 0.525, 1.000), vec2(67.4, 25.3) + amp * vec2(sin(0.72*swT + 8.5),  cos(0.54*swT + 11.05)), vec2(45.6, 44.2),   0.0, 0.827, 4.5);
    col = addBlob(col, pt, vec3(0.984, 0.737, 0.016), vec2( 0.5, 23.1) + amp * vec2(sin(0.72*swT + 10.2), cos(0.54*swT + 13.26)), vec2(47.5, 44.9), -53.0, 0.956, 3.6);
    col = addBlob(col, pt, vec3(0.192, 0.525, 1.000), vec2(47.5, 32.8) + amp * vec2(sin(0.72*swT + 11.9), cos(0.54*swT + 15.47)), vec2(47.2, 43.5),  35.0, 0.990, 2.9);
    col = addBlob(col, pt, vec3(0.455, 0.608, 1.000), vec2(41.7,  7.4) + amp * vec2(sin(0.72*swT + 13.6), cos(0.54*swT + 17.68)), vec2(43.3, 22.8), -36.0, 0.773, 4.7);
    col = addBlob(col, pt, vec3(0.988, 0.255, 0.239), vec2(19.9,  3.4) + amp * vec2(sin(0.72*swT + 15.3), cos(0.54*swT + 19.89)), vec2(48.9, 30.4), -43.0, 0.999, 2.4);
    col = addBlob(col, pt, vec3(1.000, 0.933, 0.282), vec2(13.6, 46.8) + amp * vec2(sin(0.72*swT + 17.0), cos(0.54*swT + 22.10)), vec2(41.7, 24.2),  36.0, 0.709, 4.8);
    return col.rgb / max(col.a, 1e-4);
}

void main() {
    float full = gs + 2.0 * pad;
    vec2 pPx = (qt_TexCoord0 - 0.5) * full;
    float invSc = 1.0 / max(sc, 0.01);
    float cs = cos(-angle), sn = sin(-angle);
    vec2 pr = vec2(pPx.x * cs - pPx.y * sn, pPx.x * sn + pPx.y * cs) * invSc;
    vec2 q65 = pr * (65.0 / max(gs, 1.0));
    float d = starSDF(q65);

    float maxReach = ww > 0.001 ? 36.0 : 3.5;
    if (d > maxReach) { fragColor = vec4(0.0); return; }

    vec3 rgb = geminiField(q65 + vec2(32.5));
    // Exact subpixel AA width without fwidth branch spikes
    float aa = 0.55 * (65.0 / max(gs * sc, 1.0));
    float starA = 1.0 - smoothstep(-aa, aa, d);

    float glowA = 0.0;
    vec3 glowRgb = rgb;
    if (ww > 0.001 && d > -aa) {
        float dp = max(d, 0.0);
        // Tight soft coloured rim + airy bloom that keeps the star silhouette sharp
        float inner = exp(-dp / (3.2 + 0.8 * gemPulse)) * (0.34 + 0.12 * breath + 0.16 * gemPulse);
        float outer = exp(-(dp * dp) / (150.0 + 60.0 * gemPulse)) * (0.24 + 0.10 * breath + 0.18 * gemPulse);
        float reachFade = 1.0 - smoothstep(18.0, 35.0, dp);
        float edgeDist = 0.5 * full - max(abs(pPx.x), abs(pPx.y));
        float edgeFade = smoothstep(0.0, 5.0, edgeDist);
        glowA = clamp((inner + outer) * ww * reachFade * edgeFade, 0.0, 0.78);
        float lum = dot(rgb, vec3(0.299, 0.587, 0.114));
        glowRgb = clamp(mix(vec3(lum), rgb, 1.25) * 1.15, 0.0, 1.0);
    }

    vec3 outRgb = rgb * starA + glowRgb * glowA * (1.0 - starA);
    float outA = starA + glowA * (1.0 - starA);
    fragColor = vec4(outRgb, outA) * qt_Opacity;
}
