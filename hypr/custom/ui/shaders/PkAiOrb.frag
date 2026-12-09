#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float t;          // continuous smooth animation time
    float orbSize;    // logical orb diameter in px (20..180)
    float pad;        // tiny AA margin (no outer fog/ring)
    float gridN;      // adaptive halftone cells across diameter
    float busy;       // 0..1 thinking/working energy
    float needs;      // 0..1 asking/approval beacon
    float donePop;    // 0..1 done bloom wave
    float errW;       // 0..1 error state
    float onLight;    // 0 = dark surface, 1 = light/white approval card
    float mono;       // 1 = monochrome white, 0 = system accent
    vec2 tilt;        // subtle pointer/hover offset (-1..1)
    vec4 moodW;       // (wCaustic, wLatWave, wOrbit, wBreath)
    vec4 cCore;       // specular highlight core (pure white on dark)
    vec4 cMid;        // primary user accent (or silver-white in mono)
    vec4 cDeep;       // deep shadow accent (or dark grey in mono)
    vec4 cAlt;        // harmonic secondary accent tone
};

mat2 rot2(float a) {
    float c = cos(a), s = sin(a);
    return mat2(c, -s, s, c);
}

// 3D rotation around Y and X so patterns wrap authentically around the sphere
vec3 rotY(vec3 v, float a) {
    float c = cos(a), s = sin(a);
    return vec3(c * v.x + s * v.z, v.y, -s * v.x + c * v.z);
}
vec3 rotX(vec3 v, float a) {
    float c = cos(a), s = sin(a);
    return vec3(v.x, c * v.y - s * v.z, s * v.y + c * v.z);
}

// Smooth 3D caustic fluid evaluated directly on the unit sphere normal N
float fluid3D(vec3 n, float tm, float speed) {
    vec3 p = rotY(n, tm * (0.34 + 0.42 * speed));
    p = rotX(p, 0.35 * sin(tm * 0.27) + 0.18 * speed * cos(tm * 0.45));
    // Domain warp on the 3D sphere surface
    vec3 w = vec3(
        sin(p.y * 3.2 + p.z * 2.4 + tm * 0.85),
        cos(p.z * 3.0 - p.x * 2.6 + tm * 0.72),
        sin(p.x * 2.9 + p.y * 2.5 - tm * 0.78)
    );
    vec3 q = p + (0.36 + 0.12 * speed) * w;
    float f1 = 0.5 + 0.5 * sin(q.x * 3.4 + sin(q.y * 2.9 + q.z * 2.2 + tm * 0.65));
    float f2 = 0.5 + 0.5 * cos(q.y * 3.1 - cos(q.z * 3.2 - q.x * 2.1 - tm * 0.58));
    return clamp(0.60 * f1 + 0.40 * f2, 0.0, 1.0);
}

// 3D latitude bands sweeping cleanly across the curved sphere
float latWave3D(vec3 n, float tm, float speed) {
    vec3 p = rotX(rotY(n, 0.4 * sin(tm * 0.32)), 0.52);
    float band1 = 0.5 + 0.5 * sin(p.y * 6.8 - tm * (1.85 + 1.3 * speed) + 0.55 * sin(p.x * 3.5 + tm * 0.7));
    float band2 = 0.5 + 0.5 * sin(p.z * 4.5 + p.x * 3.2 - tm * (1.1 + 0.8 * speed));
    return clamp(0.72 * band1 + 0.28 * band2, 0.0, 1.0);
}

// Twin 3D glossy lights orbiting the sphere's equator
float orbit3D(vec3 n, float tm, float speed) {
    float a = tm * (1.05 + 1.15 * speed);
    vec3 l1 = normalize(rotX(vec3(cos(a), 0.24 * sin(a * 0.7), sin(a)), 0.32));
    vec3 l2 = normalize(rotX(vec3(cos(a + 3.14159), -0.28 * sin(a * 0.7), sin(a + 3.14159)), -0.25));
    float d1 = pow(max(dot(n, l1), 0.0), 3.0);
    float d2 = pow(max(dot(n, l2), 0.0), 3.4);
    float spec1 = pow(max(dot(n, l1), 0.0), 14.0);
    float spec2 = pow(max(dot(n, l2), 0.0), 14.0);
    return clamp(0.78 * max(d1, d2) + 0.35 * (d1 + d2) * 0.5 + 0.55 * max(spec1, spec2), 0.0, 1.0);
}

// Internal 3D core breathing pulse
float breath3D(vec3 n, float tm, float speed) {
    float ang = acos(clamp(n.z, 0.0, 1.0)); // 0 at center, pi/2 at horizon
    float wave = 0.5 + 0.5 * sin(ang * 5.2 - tm * (1.7 + 1.2 * speed));
    float core = pow(max(n.z, 0.0), 1.6) * (0.65 + 0.35 * sin(tm * (1.5 + 0.9 * speed)));
    return clamp(0.55 * wave + 0.55 * core, 0.0, 1.0);
}

// Subtle 3D pareidolia during thinking: two soft luminous pools emerge on the front hemisphere,
// gently glance around the sphere, occasionally do a soft blink, and dissolve back into fluid.
float gaze3D(vec3 n, float tm, out float faceMask) {
    float emerge = 0.38 + 0.62 * smoothstep(-0.20, 0.65, sin(tm * 0.58 - 0.3));
    float lookX = 0.26 * sin(tm * 0.48) + 0.09 * sin(tm * 1.13);
    float lookY = -0.05 + 0.13 * cos(tm * 0.39);
    // Gentle rare blink (~once every 4.7s)
    float bPhase = fract(tm * 0.21 + 0.18);
    float blink = 1.0 - 0.82 * exp(-pow((bPhase - 0.5) * 32.0, 2.0));

    vec3 eyeL = normalize(rotY(rotX(vec3(-0.37, -0.02, 0.93), lookY), lookX));
    vec3 eyeR = normalize(rotY(rotX(vec3( 0.37, -0.02, 0.93), lookY), lookX));
    // Soft luminous pools separated cleanly so a subtle face peeks out of the halftone matrix
    vec3 dL = n - eyeL; dL.y *= 0.80;
    vec3 dR = n - eyeR; dR.y *= 0.80;
    float pL = exp(-dot(dL, dL) * 21.0);
    float pR = exp(-dot(dR, dR) * 21.0);
    faceMask = emerge * blink;
    return clamp(max(pL, pR), 0.0, 1.0) * faceMask;
}

vec3 palette(float shade, float spec, float harm) {
    vec3 col = mix(cDeep.rgb, cMid.rgb, smoothstep(0.08, 0.62, shade));
    col = mix(col, cAlt.rgb, smoothstep(0.35, 0.85, harm) * (0.36 - 0.28 * mono));
    // Crisp glossy catchlight climbs smoothly to pure white (or dark ink on light card)
    float hi = clamp(smoothstep(0.66, 0.98, shade) * 0.72 + spec * 0.92, 0.0, 1.0);
    col = mix(col, cCore.rgb, hi);
    if (errW > 0.001) {
        vec3 eDeep = vec3(0.38, 0.04, 0.06);
        vec3 eBright = vec3(0.96, 0.28, 0.32);
        vec3 eCol = mix(eDeep, eBright, smoothstep(0.12, 0.92, shade));
        col = mix(col, eCol, errW * 0.88);
    }
    return col;
}

void main() {
    float full = orbSize + 2.0 * pad;
    vec2 pPx = (qt_TexCoord0 - 0.5) * full;

    // Gentle organic scale breath + done bloom pop
    float sc = 1.0 + 0.015 * sin(t * (1.35 + 0.8 * busy)) + 0.06 * donePop;
    float R = max(orbSize * 0.5 * sc, 2.0);
    vec2 p = pPx / R;

    // Crisp halftone grid — NO stroke, NO ring, NO outer fog: pure 3D sphere of dots
    float pitch = 2.0 / max(gridN, 6.0);
    vec2 cellIdx = floor((p + 0.5 * pitch) / pitch);
    vec2 c = cellIdx * pitch;
    float cr2 = dot(c, c);

    // Discard cells outside the unit sphere silhouette
    if (cr2 >= 0.985) {
        fragColor = vec4(0.0);
        return;
    }

    // Exact 3D hemisphere normal at dot center
    float nz = sqrt(max(0.0, 1.0 - cr2));
    vec3 N = vec3(c.x, c.y, nz);
    // Subtle 3D tilt toward pointer when interactive
    vec3 Nt = normalize(rotY(rotX(N, -tilt.y * 0.32), tilt.x * 0.32));

    // Blend the 4 distinct 3D surface animations smoothly
    float fCaustic = fluid3D(Nt, t, busy);
    float fWave    = latWave3D(Nt, t, busy);
    float fOrbit   = orbit3D(Nt, t, busy);
    float fBreath  = breath3D(Nt, t, busy);
    float wSum = max(moodW.x + moodW.y + moodW.z + moodW.w, 1e-4);
    float surf = (moodW.x * fCaustic + moodW.y * fWave + moodW.z * fOrbit + moodW.w * fBreath) / wSum;

    float harm = fluid3D(rotY(Nt, 1.4), t * 0.72 + 1.9, busy);

    // 3D studio key light (upper-right, drifting gently like Option A preview) + soft bottom bounce
    vec3 keyL = normalize(vec3(
        0.46 + 0.16 * sin(t * 0.42) + tilt.x * 0.35,
        -0.54 + 0.14 * cos(t * 0.36) + tilt.y * 0.35,
        0.72
    ));
    vec3 rimFill = normalize(vec3(-0.35, 0.65, 0.55));
    float ndl = max(dot(N, keyL), 0.0);
    float diffuse = pow(ndl, 1.35);
    float spec = pow(max(dot(N, normalize(keyL + vec3(0.0, 0.0, 1.0))), 0.0), 16.0) * (0.72 + 0.28 * fCaustic);
    float bounce = pow(max(dot(N, rimFill), 0.0), 2.4) * (0.28 + 0.38 * surf);

    // Combine 3D lighting + fluid caustics so the dark hemisphere recedes naturally into shadow
    float smallBoost = clamp((36.0 - orbSize) / 18.0, 0.0, 1.0);
    float shade = clamp(0.10 + 0.42 * diffuse * (0.45 + 0.75 * surf) + 0.46 * surf * pow(nz, 0.55) + bounce + 0.68 * spec, 0.0, 1.0);

    // Subtle thinking pareidolia: faint twin luminous lobes emerge from the 3D fluid
    if (busy > 0.001) {
        float faceMask = 0.0;
        float gaze = gaze3D(N, t, faceMask);
        float fw = busy * faceMask;
        // Gently hush the surrounding surface slightly so the twin glow whispers through
        shade = mix(shade, shade * 0.62, 0.48 * fw * (1.0 - gaze));
        shade = clamp(shade + busy * gaze * 0.68, 0.0, 1.0);
        spec = clamp(spec + busy * gaze * 0.42, 0.0, 1.0);
    }

    // Asking / approval beacon: clean 3D ripple crest sweeping across the sphere
    if (needs > 0.001) {
        float pingR = fract(t * 0.56) * 1.15;
        float ring = exp(-pow((length(c) - pingR) * 5.0, 2.0)) * (1.0 - smoothstep(0.75, 1.12, pingR));
        shade = clamp(shade + needs * (0.48 * ring + 0.10 * (0.5 + 0.5 * sin(t * 3.0))), 0.0, 1.0);
        spec = clamp(spec + needs * 0.35 * ring, 0.0, 1.0);
    }

    // Done bloom: crisp 3D luminous sweep
    if (donePop > 0.001) {
        float waveR = (1.0 - donePop) * 1.1;
        float wave = exp(-pow((length(c) - waveR) * 4.5, 2.0));
        shade = clamp(shade + donePop * (0.38 + 0.45 * wave), 0.0, 1.0);
        spec = clamp(spec + donePop * 0.55 * wave, 0.0, 1.0);
    }

    // Spherical horizon perspective: dots naturally taper & dim as the 3D sphere curves away
    float horizon = smoothstep(0.0, 0.38, nz);
    float horizonAlpha = mix(0.28 + 0.18 * smallBoost, 1.0, smoothstep(0.0, 0.55, nz));

    // Dot radius driven by 3D luminance — tiny pinpoints in shadow, full luminous dots in catchlight
    float minR = mix(0.11, 0.19, smallBoost);
    float maxR = mix(0.435, 0.465, smallBoost);
    float dotR = pitch * mix(minR, maxR, pow(shade, 0.92)) * mix(0.52, 1.0, horizon);

    // Crisp anti-aliased circle per dot
    float dDot = length(p - c) - dotR;
    float aa = max(1.05 / R, 0.010);
    float dotMask = 1.0 - smoothstep(-aa, aa, dDot);

    // Dot opacity also follows 3D shading so shadowed side melts gracefully into pure OLED black
    float dotAlpha = dotMask * horizonAlpha * clamp(0.22 + 0.78 * pow(shade, 0.75) + 0.16 * smallBoost, 0.0, 1.0);
    float errMul = 1.0 - 0.22 * errW * (0.5 + 0.5 * sin(t * 2.0));

    vec3 dotCol = palette(shade, spec, harm);
    float outA = clamp(dotAlpha * errMul, 0.0, 1.0);
    fragColor = vec4(dotCol * outA, outA) * qt_Opacity;
}
