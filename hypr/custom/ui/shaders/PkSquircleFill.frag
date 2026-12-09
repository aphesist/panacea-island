#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;        // logical width, height
    vec4 radii;       // topLeft, topRight, bottomRight, bottomLeft
    vec4 fillColor;   // unpremultiplied RGBA from QML color
    float smoothing;  // 0..1 (Figma/Apple G2 smoothing, default 0.6)
    float inset;      // shrink on all sides in logical px
};

vec2 fitCorner(float r, float bud) {
    float rr = min(r, bud);
    if (rr <= 0.01) return vec2(0.0, 2.0);
    float K = clamp(min(1.0 + smoothing, bud / rr), 1.0, 2.0);
    float n = K > 1.001 ? -0.6931472 / log(1.0 - 0.2928932 / K) : 2.0;
    return vec2(K * rr, n);
}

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

void main() {
    float x0 = inset;
    float y0 = inset;
    float x1 = size.x - inset;
    float y1 = size.y - inset;
    float w = x1 - x0;
    float h = y1 - y0;
    if (w <= 0.0 || h <= 0.0 || fillColor.a <= 0.001) {
        fragColor = vec4(0.0);
        return;
    }

    vec2 p = qt_TexCoord0 * size;
    float rTL = radii.x, rTR = radii.y, rBR = radii.z, rBL = radii.w;

    float bTL = min(w * (rTR > 0.01 ? 0.5 : 1.0), h * (rBL > 0.01 ? 0.5 : 1.0));
    float bTR = min(w * (rTL > 0.01 ? 0.5 : 1.0), h * (rBR > 0.01 ? 0.5 : 1.0));
    float bBR = min(w * (rBL > 0.01 ? 0.5 : 1.0), h * (rTR > 0.01 ? 0.5 : 1.0));
    float bBL = min(w * (rBR > 0.01 ? 0.5 : 1.0), h * (rTL > 0.01 ? 0.5 : 1.0));

    vec2 cTL = fitCorner(rTL, bTL);
    vec2 cTR = fitCorner(rTR, bTR);
    vec2 cBR = fitCorner(rBR, bBR);
    vec2 cBL = fitCorner(rBL, bBL);

    float d = max(max(x0 - p.x, p.x - x1), max(y0 - p.y, p.y - y1));

    if (cTL.x > 0.01) {
        vec2 a = vec2(x0 + cTL.x - p.x, y0 + cTL.x - p.y);
        if (a.x > 0.0 && a.y > 0.0) d = max(d, cornerDist(a, cTL.x, cTL.y));
    }
    if (cTR.x > 0.01) {
        vec2 a = vec2(p.x - (x1 - cTR.x), y0 + cTR.x - p.y);
        if (a.x > 0.0 && a.y > 0.0) d = max(d, cornerDist(a, cTR.x, cTR.y));
    }
    if (cBR.x > 0.01) {
        vec2 a = vec2(p.x - (x1 - cBR.x), p.y - (y1 - cBR.x));
        if (a.x > 0.0 && a.y > 0.0) d = max(d, cornerDist(a, cBR.x, cBR.y));
    }
    if (cBL.x > 0.01) {
        vec2 a = vec2(x0 + cBL.x - p.x, p.y - (y1 - cBL.x));
        if (a.x > 0.0 && a.y > 0.0) d = max(d, cornerDist(a, cBL.x, cBL.y));
    }

    float aa = max(fwidth(d) * 0.55, 0.30);
    float cov = smoothstep(aa, -aa, d);
    fragColor = fillColor * (cov * qt_Opacity);
}
