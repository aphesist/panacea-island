#version 440
// one app icon: the kit's G2 tile (PkSquircle, smoothing 0.6) with a soft shadow, the artwork on it (over the tile's
// colour, casting its own faint shadow), then the glass: a top sheen and a lit rim.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 topC;      // tile colour, top
    vec4 bottomC;   // tile colour, bottom
    float full;     // 1: the artwork brings its own background
};
layout(binding = 1) uniform sampler2D art;

const float N = 512.0, HALF = 232.0;
// The tile is PkSquircle's corner: Figma / Apple corner smoothing 0.6 (PkSquircle.js, figma-squircle),
// radius 22.37 % of the tile (the macOS icon grid). Edge -> Bezier -> 36 degree arc -> Bezier -> edge; it starts
// 1.6 R from the vertex. The distance is taken to a polyline of one half of the corner (the other half is its
// mirror across the diagonal), 8 Bezier + 3 arc segments (sagitta < 0.1 px at this size).
const float R = 2.0 * HALF * 0.2237, P = 1.6 * R;
void seg(vec2 p, vec2 a, vec2 b, inout float dmin, inout float sg) {
    vec2 e = b - a, w = p - a;
    float dd = length(w - e * clamp(dot(w, e) / dot(e, e), 0.0, 1.0));
    if (dd < dmin) { dmin = dd; sg = (e.x * w.y - e.y * w.x) > 0.0 ? -1.0 : 1.0; }
}
float sdf(vec2 p) {                          // p from the centre; negative inside
    vec2 q = abs(p);
    float a = q.x - (HALF - P), b = HALF - q.y;     // along the edge from the corner's start, inward from the edge
    if (a + b > P) { float t = a; a = P - b; b = P - t; }   // the corner's mirror half
    if (a <= 0.0) return -b;
    vec2 v = vec2(a, b) / R;
    float dmin = 1e9, sg = 1.0;
    vec2 prev = vec2(0.0);
    for (int i = 1; i <= 8; i++) {           // Bezier (0,0) (.56005,0) (.84008,0) (1.05399,.10899)
        float t = float(i) / 8.0, u = 1.0 - t;
        vec2 c = vec2(3.0 * u * u * t * 0.5600525 + 3.0 * u * t * t * 0.8400788 + t * t * t * 1.0539905,
                      t * t * t * 0.1089935 + 0.0);
        seg(v, prev, c, dmin, sg);
        prev = c;
    }
    for (int i = 1; i <= 3; i++) {           // arc: centre (.6, 1), radius 1, from -63 to -45 degrees
        float an = radians(-63.0 + 6.0 * float(i));
        vec2 c = vec2(0.6 + cos(an), 1.0 + sin(an));
        seg(v, prev, c, dmin, sg);
        prev = c;
    }
    return sg * dmin * R;
}

void main() {
    vec2 uv = qt_TexCoord0, p = uv * N - N * 0.5;
    float d = sdf(p), inside = clamp(0.5 - d, 0.0, 1.0);
    float y = clamp((p.y + HALF) / (2.0 * HALF), 0.0, 1.0);

    float sh = 0.30 * (1.0 - smoothstep(-22.0, 22.0, sdf(p - vec2(0.0, 11.0))))
             + 0.18 * (1.0 - smoothstep(-5.0, 6.0, sdf(p - vec2(0.0, 4.0))));

    vec3 col = mix(topC.rgb, bottomC.rgb, y);
    vec4 a = texture(art, uv);
    if (full < 0.5) {                        // the artwork floats a little above the tile
        float s = 0.0;
        for (int i = 0; i < 24; i++) {
            float k = (float(i) + 0.5) / 24.0, an = float(i) * 2.39996323;
            s += texture(art, uv - vec2(0.0, 9.0 / N) + sqrt(k) * 13.0 / N * vec2(cos(an), sin(an))).a;
        }
        col *= 1.0 - 0.26 * s / 24.0 * (1.0 - a.a);
    }
    col = col * (1.0 - a.a) + a.rgb * mix(1.05, 0.95, y);

    vec2 e = vec2(1.0, 0.0);
    vec2 n = normalize(vec2(sdf(p + e.xy) - sdf(p - e.xy), sdf(p + e.yx) - sdf(p - e.yx)) + 1e-6);
    float lit = pow(max(dot(n, normalize(vec2(-0.45, -1.0))), 0.0), 2.0)
              + 0.7 * pow(max(dot(n, normalize(vec2(0.45, 1.0))), 0.0), 2.0);
    col += (1.0 - col) * 0.13 * pow(1.0 - clamp(y * 1.9, 0.0, 1.0), 1.6);                  // sheen
    col += (1.0 - col) * 0.20 * lit * (1.0 - smoothstep(0.0, 26.0, -d));                   // inner glow
    float rim = 1.0 - smoothstep(1.5, 5.5, -d);
    col = mix(col, vec3(1.0), rim * clamp(0.10 + 0.75 * lit, 0.0, 0.85));                  // the lit edge
    col *= 1.0 - 0.16 * smoothstep(3.0, 6.0, -d) * (1.0 - smoothstep(6.0, 11.0, -d)) * (1.0 - clamp(lit, 0.0, 1.0));

    float alpha = inside + (1.0 - inside) * sh;
    fragColor = vec4(col * inside, alpha) * qt_Opacity;
}
