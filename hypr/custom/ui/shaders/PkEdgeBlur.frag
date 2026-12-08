#version 440
// the scroll fade as glass, progressive like iOS: the blur and the dissolve both start from nothing
// (zero slope, so there is no line where it begins) and grow towards the edge. A separable gaussian
// whose width follows the position: pass 1 blurs along x, pass 2 along y and dissolves.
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
    float headLen;    // > 0: the thread runs under a header, a longer and stronger ramp
    float second;     // 0: pass 1, 1: pass 2
};
layout(binding = 1) uniform sampler2D source;

void main() {
    vec2 uv = qt_TexCoord0;
    float L = horizontal > 0.5 ? size.x : size.y, x = (horizontal > 0.5 ? uv.x : uv.y) * L;
    float reach = min(len, L * 0.45);
    bool under = headLen > 0.0;
    float h = clamp(1.0 - x / (under ? headLen : reach), 0.0, 1.0) * headA;
    float t = clamp(1.0 - (L - x) / reach, 0.0, 1.0) * tailA;

    // sigma in px, and what is left of the content
    float s = max((under ? 7.0 : blur * 0.55) * h * h, blur * 0.55 * t * t);
    float keep = (under ? 1.0 - pow(h, 3.0) : 1.0 - smoothstep(0.0, 1.0, h)) * (1.0 - smoothstep(0.0, 1.0, t));

    vec4 c = texture(source, uv);
    if (s > 0.05) {
        vec2 stp = (second < 0.5 ? vec2(1.0 / size.x, 0.0) : vec2(0.0, 1.0 / size.y)) * (s * 3.0 / 20.0);
        float total = 1.0;
        for (int i = 1; i <= 20; i++) {
            float d = float(i) * 3.0 / 20.0;
            float w = exp(-0.5 * d * d);
            c += (texture(source, uv + stp * float(i)) + texture(source, uv - stp * float(i))) * w;
            total += 2.0 * w;
        }
        c /= total;
    }
    fragColor = c * (second < 0.5 ? 1.0 : keep * qt_Opacity);
}
