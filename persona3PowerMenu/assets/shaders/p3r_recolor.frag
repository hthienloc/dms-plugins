#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float recolorAmount;
    float transparentWater;
    vec4 primaryColor;
    vec4 darkColor;
    vec4 lightColor;
};

layout(binding = 1) uniform sampler2D source;

void main() {
    vec4 c = texture(source, qt_TexCoord0);
    // Un-premultiply so chroma detection stays accurate on semi-transparent PNG intro frames
    vec3 rgb = c.a > 0.001 ? (c.rgb / c.a) : vec3(0.0);

    // Isolate blue/cyan water regions while keeping black lineart and white background untouched
    float chromaB = clamp(rgb.b - rgb.r, 0.0, 1.0);
    float waterMask = smoothstep(0.08, 0.35, chromaB);

    // Green/red carry the actual depth gradient across the blue water in P3R assets
    float t = clamp(rgb.g * 0.85 + rgb.r * 0.15, 0.0, 1.0);

    vec3 deep = mix(darkColor.rgb, primaryColor.rgb, 0.28);
    vec3 mid = mix(darkColor.rgb, primaryColor.rgb, 0.68);
    vec3 bright = mix(primaryColor.rgb, lightColor.rgb, 0.65);

    vec3 waterColor = (t < 0.45)
        ? mix(deep, mid, t / 0.45)
        : mix(mid, bright, (t - 0.45) / 0.55);

    vec3 outRgb = mix(rgb, waterColor, waterMask * recolorAmount);

    // Optional P3R in-game pause menu effect: solid white/black character, subtle translucent water & hair
    float waterAlpha = mix(1.0, mix(0.92, 0.84, t), transparentWater);
    float outAlpha = c.a * mix(1.0, waterAlpha, waterMask);

    fragColor = vec4(outRgb * outAlpha, outAlpha) * qt_Opacity;
}
