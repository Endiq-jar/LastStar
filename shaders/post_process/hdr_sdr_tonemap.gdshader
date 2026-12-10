shader_type canvas_item;

// BetterGI-inspired HDR-to-SDR Tonemap & Anime Color Grading Shader
// Based on Fischless.GameCapture/Graphics/Helpers/HdrToSdrShader.cs (LinearToSRGB)

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
uniform float exposure : hint_range(0.5, 2.5) = 1.05;
uniform float vibrance : hint_range(0.0, 2.0) = 1.15;
uniform float contrast : hint_range(0.5, 1.5) = 1.08;
uniform bool enabled = true;

// Polynomial fast sRGB approximation from BetterGI HdrToSdrShader
vec3 linear_to_srgb(vec3 c) {
    vec3 S1 = sqrt(clamp(c, vec3(0.0), vec3(1.0)));
    vec3 S2 = sqrt(S1);
    vec3 S3 = sqrt(S2);
    return 0.662002687 * S1 + 0.684122060 * S2 - 0.323583601 * S3 - 0.022541147 * c;
}

vec3 apply_vibrance(vec3 color, float vib) {
    float luma = dot(color, vec3(0.2126, 0.7152, 0.0722));
    float max_c = max(color.r, max(color.g, color.b));
    float min_c = min(color.r, min(color.g, color.b));
    float sat = max_c - min_c;
    return mix(vec3(luma), color, 1.0 + (vib - 1.0) * (1.0 - sat));
}

void fragment() {
    vec4 src = texture(screen_texture, SCREEN_UV);
    if (!enabled) {
        COLOR = src;
    } else {
        vec3 col = src.rgb * exposure;
        col = (col - vec3(0.5)) * contrast + vec3(0.5);
        col = clamp(col, vec3(0.0), vec3(1.0));
        col = apply_vibrance(col, vibrance);
        col = linear_to_srgb(col);
        COLOR = vec4(col, src.a); // lint:allow-transparent
    }
}
