#version 440
// the scroll fade as glass, progressive like iOS: the blur and the dissolve both start from nothing
// (zero slope, so there is no line where it begins) and grow towards the edge. A separable gaussian
// whose width follows the position: pass 1 blurs along x, pass 2 along y and dissolves.
// Uses precomputed hardware-bilinear tap pairs (10 pairs covering 3 sigma = identical gaussian, half the fetches, zero exp()).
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

// Precomputed paired bilinear offsets (in units of 3*sigma/20) and combined gaussian weights for i=1..20
const vec2 TAPS[10] = vec2[10](
    vec2( 1.491581, 1.944845),
    vec2( 3.474863, 1.720476),
    vec2( 5.458195, 1.375231),
    vec2( 7.441628, 0.993524),
    vec2( 9.425210, 0.648604),
    vec2(11.408991, 0.382745),
    vec2(13.393020, 0.204109),
    vec2(15.377341, 0.098386),
    vec2(17.361997, 0.042862),
    vec2(19.347028, 0.016879)
);
const float NORM = 1.0 / (1.0 + 2.0 * (1.944845 + 1.720476 + 1.375231 + 0.993524 + 0.648604 + 0.382745 + 0.204109 + 0.098386 + 0.042862 + 0.016879));

void main() {
    vec2 uv = qt_TexCoord0;
    float L = horizontal > 0.5 ? size.x : size.y, x = (horizontal > 0.5 ? uv.x : uv.y) * L;
    float reach = min(len, L * 0.45);
    bool under = headLen > 0.0;
    float h = clamp(1.0 - x / (under ? headLen : reach), 0.0, 1.0) * headA;
    float t = clamp(1.0 - (L - x) / reach, 0.0, 1.0) * tailA;

    float s = max((under ? 7.0 : blur * 0.55) * h * h, blur * 0.55 * t * t);
    float keep = (under ? 1.0 - pow(h, 3.0) : 1.0 - smoothstep(0.0, 1.0, h)) * (1.0 - smoothstep(0.0, 1.0, t));

    vec4 c = texture(source, uv);
    if (s > 0.05) {
        vec2 stp = (second < 0.5 ? vec2(1.0 / size.x, 0.0) : vec2(0.0, 1.0 / size.y)) * (s * 0.15);
        for (int k = 0; k < 10; k++) {
            vec2 off = stp * TAPS[k].x;
            c += (texture(source, uv + off) + texture(source, uv - off)) * TAPS[k].y;
        }
        c *= NORM;
    }
    fragColor = c * (second < 0.5 ? 1.0 : keep * qt_Opacity);
}
