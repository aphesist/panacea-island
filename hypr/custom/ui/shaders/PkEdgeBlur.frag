#version 440
// the scroll fade as glass: near an edge the content blurs more and more, then dissolves.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float len;        // how far the effect reaches in, px
    float blur;       // radius at the very edge, px
    float headA;      // 0..1: top / left edge on
    float tailA;      // 0..1: bottom / right edge on
    float horizontal;
    vec2 size;
    float headLen;    // > 0: frosted glass under a header, this tall
};
layout(binding = 1) uniform sampler2D source;

void main() {
    vec2 uv = qt_TexCoord0;
    float L = horizontal > 0.5 ? size.x : size.y, x = (horizontal > 0.5 ? uv.x : uv.y) * L;
    float reach = min(len, L * 0.45);
    float g = headLen > 0.0 ? clamp(1.0 - x / headLen, 0.0, 1.0) * headA : 0.0;
    if (g > 0.001) {
        float gr = 8.0 * smoothstep(0.0, 0.5, g);
        vec4 s = vec4(0.0);
        float n = 0.0;
        for (int i = 0; i < 48; i++) {
            float k = (float(i) + 0.5) / 48.0, ang = float(i) * 2.39996323;
            float w = exp(-2.0 * k);
            s += texture(source, uv + sqrt(k) * gr * vec2(cos(ang), sin(ang)) / size) * w;
            n += w;
        }
        fragColor = s / n * pow(1.0 - smoothstep(0.0, 1.0, g), 0.8) * qt_Opacity;
        return;
    }
    float e = max(clamp(1.0 - x / reach, 0.0, 1.0) * (headLen > 0.0 ? 0.0 : headA), clamp(1.0 - (L - x) / reach, 0.0, 1.0) * tailA);
    if (e <= 0.001) { fragColor = texture(source, uv) * qt_Opacity; return; }
    float r = blur * e * e;
    vec4 sum = vec4(0.0);
    float total = 0.0;
    for (int i = 0; i < 32; i++) {
        float k = (float(i) + 0.5) / 32.0, ang = float(i) * 2.39996323;
        vec2 o = sqrt(k) * r * vec2(cos(ang), sin(ang));
        float w = exp(-2.0 * k);
        sum += texture(source, uv + o / size) * w;
        total += w;
    }
    fragColor = sum / total * (1.0 - smoothstep(0.2, 1.0, e)) * qt_Opacity;
}
