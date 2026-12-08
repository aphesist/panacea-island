#version 440
#extension GL_GOOGLE_include_directive : enable
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float time;
    float level;       // 0..1, the lit part (animated up from 0)
    float flare;
    float closed;
    vec2 size;
    vec4 rad;          // tl tr br bl
    vec4 deep;
    vec4 bright;
};
#include "PkShape.glsl"

void main() {
    vec2 p = qt_TexCoord0 * size;
    vec4 box = vec4(0.0, 0.0, size.x, size.y);
    float mask = 1.0 - smoothstep(-1.0, 0.2, islandSdf(p, box, rad, 0.0, closed));
    float y = p.y / size.y;

    // the leading edge sways like liquid
    float edge = level * size.x + 2.2 * sin(y * 4.2 + time * 2.8) + 0.8 * sin(y * 8.0 - time * 3.7);
    float in_ = 1.0 - smoothstep(-1.2, 1.2, p.x - edge);
    float x = p.x / max(edge, 1.0);

    // body: deep at the left, brightening towards the front, with slow ribbons of light inside
    float ribbons = 0.5 + 0.5 * sin(p.x * 0.045 - time * 2.6 + 2.2 * sin(y * 3.0 + time * 1.3));
    float ribbons2 = 0.5 + 0.5 * sin(p.x * 0.021 - time * 1.5 - y * 4.0);
    float body = in_ * (0.10 + 0.34 * pow(clamp(x, 0.0, 1.0), 2.2) + 0.13 * ribbons * ribbons2);
    // light pooled along the bottom, like Apple's charging glass
    body += in_ * 0.20 * pow(y, 3.0);

    float front = exp(-pow((p.x - edge) / 1.4, 2.0));                      // the crisp bright line
    float spill = exp(-abs(p.x - edge) / (p.x < edge ? 30.0 : 12.0));      // its bloom
    // one flash running ahead of the fill as it arrives
    float sweep = exp(-pow((p.x - (time * 1.25 - 0.12) * size.x) / (0.07 * size.x), 2.0)) * exp(-time * 1.3);

    float a = clamp(body + 0.85 * front + 0.38 * spill + 0.35 * sweep, 0.0, 1.0) * mask;
    vec3 col = mix(deep.rgb, bright.rgb, clamp(pow(clamp(x, 0.0, 1.0), 2.0) + spill * 0.5 + sweep, 0.0, 1.0));
    col = mix(col, vec3(1.0), 0.6 * front);
    a = clamp(a + (fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453) - 0.5) / 255.0 * step(0.004, a), 0.0, 1.0);
    fragColor = vec4(col * a, a) * qt_Opacity;
}
