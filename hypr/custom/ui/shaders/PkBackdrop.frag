#version 440
// a full-screen frosted backdrop: a separable gaussian on a downsampled copy (mode 0), then drawn up
// with its colour lifted, dimmed and dithered (mode 1). Edges clamp, so there is no dark border.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 stp;       // one texel along the pass
    float mode;
    float dim;
};
layout(binding = 1) uniform sampler2D source;

void main() {
    vec2 uv = qt_TexCoord0;
    if (mode < 0.5) {
        vec3 c = texture(source, uv).rgb;
        float total = 1.0;
        for (int i = 1; i <= 21; i++) {
            float w = exp(-0.5 * float(i * i) / 49.0);
            c += (texture(source, uv + stp * float(i)).rgb + texture(source, uv - stp * float(i)).rgb) * w;
            total += 2.0 * w;
        }
        fragColor = vec4(c / total, 1.0);
        return;
    }
    vec3 c = texture(source, uv).rgb;
    float l = dot(c, vec3(0.2126, 0.7152, 0.0722));
    c = clamp(mix(vec3(l), c, 1.25), 0.0, 1.0) * (1.0 - dim);
    c += (fract(sin(dot(gl_FragCoord.xy, vec2(12.9898, 78.233))) * 43758.5453) - 0.5) / 255.0;
    fragColor = vec4(c, 1.0) * qt_Opacity;
}
