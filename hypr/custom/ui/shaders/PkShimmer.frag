#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float cx;         // highlight centre in px
    float halfW;      // half band width in px
    float itemW;      // item width in px
    vec4 baseCol;
    vec4 glowCol;
};
layout(binding = 1) uniform sampler2D source;

void main() {
    float a = texture(source, qt_TexCoord0).a;
    if (a < 0.002) { fragColor = vec4(0.0); return; }
    float x = qt_TexCoord0.x * itemW;
    float d = clamp((x - cx) / max(halfW, 1.0), -1.0, 1.0);
    float k = cos(d * 1.5707963);
    k *= k;
    vec4 col = mix(baseCol, glowCol, k);
    fragColor = col * (a * qt_Opacity);
}
