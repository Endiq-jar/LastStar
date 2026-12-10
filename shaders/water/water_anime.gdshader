shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_toon, specular_toon;

// Stylized Genshin / Makoto Shinkai anime water:
//  * Analytic shoreline-to-abyss depth gradient (zero depth-buffer copy on mobile!)
//  * Translucent aqua shallows -> cerulean mid -> deep sapphire open water
//  * Animated anime shoreline foam bands + dual-layer caustic shimmer web
//  * Analytic wave normals for crisp cel-shaded specular streaks + tiny round glints

uniform vec4 shallow_color : source_color = vec4(0.28, 0.85, 0.86, 1.0);
uniform vec4 mid_color : source_color = vec4(0.08, 0.48, 0.78, 1.0);
uniform vec4 deep_color : source_color = vec4(0.02, 0.16, 0.42, 1.0);
uniform vec4 sky_reflect_color : source_color = vec4(0.62, 0.86, 0.99, 1.0);
uniform vec4 foam_color : source_color = vec4(0.95, 0.99, 1.0, 1.0);

uniform float wave_scale : hint_range(0.01, 0.6) = 0.11;
uniform float wave_speed : hint_range(0.0, 2.0) = 0.55;
uniform float wave_height : hint_range(0.0, 1.0) = 0.05;
uniform float opacity : hint_range(0.0, 1.0) = 0.86;
uniform float foam_scale : hint_range(0.0, 4.0) = 1.4;
uniform float glint_strength : hint_range(0.0, 3.0) = 0.85;

uniform vec2 lake_center = vec2(190.0, 210.0);
uniform float lake_radius = 105.0;
uniform float river_reach = 26.0;

varying vec3 v_world;
varying float v_wave;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float pond_depth(vec2 p, vec2 c, float r) {
	return 1.0 - smoothstep(r * 0.48, r, length(p - c));
}

float compute_basin_depth(vec2 p) {
	float lake_d = 1.0 - smoothstep(lake_radius * 0.46, lake_radius, length(p - lake_center));
	float rx = 150.0 * sin(p.y * 0.0016) + 80.0 * sin(p.y * 0.0041 + 1.1) + 60.0;
	float river_d = (1.0 - smoothstep(river_reach * 0.48, river_reach, abs(p.x - rx))) * step(abs(p.y), 3400.0);

	float p_max = pond_depth(p, vec2(-360.0, 300.0), 34.0);
	p_max = max(p_max, pond_depth(p, vec2(520.0, -260.0), 26.0));
	p_max = max(p_max, pond_depth(p, vec2(-150.0, -520.0), 30.0));
	p_max = max(p_max, pond_depth(p, vec2(760.0, 480.0), 40.0));
	p_max = max(p_max, pond_depth(p, vec2(-640.0, -140.0), 22.0));
	p_max = max(p_max, pond_depth(p, vec2(240.0, 640.0), 30.0));

	float r = length(p);
	float sea_side = (p.x * 0.72 + p.y * 0.69) / max(r, 0.5);
	float sea_d = smoothstep(-0.20, 0.60, sea_side) * smoothstep(1300.0, 2500.0, r);

	return clamp(max(max(lake_d, river_d), max(p_max, sea_d)), 0.0, 1.0);
}

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float w1 = sin(v_world.x * wave_scale * 4.0 + TIME * wave_speed * 1.6) * cos(v_world.z * wave_scale * 3.5 + TIME * wave_speed * 1.3);
	float w2 = sin((v_world.x * 0.7 - v_world.z * 0.7) * wave_scale * 5.0 + TIME * wave_speed * 1.9) * 0.5;
	v_wave = (w1 + w2) * wave_height;
	VERTEX.y += v_wave;
}

void fragment() {
	vec2 p = v_world.xz;
	float depth = compute_basin_depth(p);

	// Animated stylized surface normal with gentle wave motion.
	float t1 = TIME * wave_speed;
	float a1 = p.x * 0.58 + p.y * 0.28 + t1 * 1.2;
	float a2 = p.x * -0.34 + p.y * 0.72 - t1 * 0.9;
	vec3 wave_n = normalize(vec3(
		-(cos(a1) * 0.055 - cos(a2) * 0.035),
		1.0,
		-(cos(a1) * 0.025 + cos(a2) * 0.065)
	));
	NORMAL = normalize((VIEW_MATRIX * vec4(wave_n, 0.0)).xyz);

	float ndv = clamp(dot(NORMAL, normalize(VIEW)), 0.0, 1.0);
	float fres = pow(1.0 - ndv, 3.0);

	// Layered anime color ramp: crystal aqua shallows -> cerulean -> deep cobalt.
	vec3 base_col = mix(shallow_color.rgb, mid_color.rgb, smoothstep(0.05, 0.42, depth));
	base_col = mix(base_col, deep_color.rgb, smoothstep(0.38, 0.92, depth));

	// Stylized dual-sine caustic web visible in shallow and mid depths, animated smoothly.
	vec2 c_uv1 = p * 0.24 + vec2(t1 * 0.09, t1 * 0.06);
	vec2 c_uv2 = vec2(p.x * 0.20 - p.y * 0.14, p.x * 0.14 + p.y * 0.20) + vec2(-t1 * 0.07, t1 * 0.08);
	float c1 = sin(c_uv1.x * 1.8 + sin(c_uv1.y * 2.1)) + cos(c_uv1.y * 1.9);
	float c2 = sin(c_uv2.x * 2.3 + cos(c_uv2.y * 1.7)) + cos(c_uv2.y * 2.1);
	float caustic = smoothstep(1.38, 1.88, abs(c1 * 0.5) + abs(c2 * 0.5));
	float caustic_vis = (1.0 - smoothstep(0.45, 0.98, depth)) * caustic;
	base_col += vec3(0.18, 0.38, 0.42) * caustic_vis * 0.65;

	// Animated highlight bands across open water.
	float bands = sin(p.x * wave_scale * 5.2 + t1 * 1.1) * 0.55
		+ sin((p.x * -0.45 + p.y * 0.95) * wave_scale * 8.4 - t1 * 1.3) * 0.45;
	float band_hi = smoothstep(0.45, 0.88, bands * 0.5 + 0.5);
	base_col = mix(base_col, base_col + vec3(0.06, 0.15, 0.22), band_hi * 0.55);

	// Fresnel anime sky reflection on grazing angles.
	vec3 col = mix(base_col, sky_reflect_color.rgb, fres * 0.54);

	// Shoreline anime foam rings + surface wave crests animated along the shore.
	float shore_band = smoothstep(0.004, 0.04, depth) * (1.0 - smoothstep(0.06, 0.26, depth));
	float ring_wave = sin(depth * 38.0 - t1 * 2.5 + sin(p.x * 0.3 + p.y * 0.25) * 1.4);
	float shore_foam = shore_band * smoothstep(0.25, 0.75, ring_wave * 0.5 + 0.5);
	float outer_edge = smoothstep(0.002, 0.018, depth) * (1.0 - smoothstep(0.025, 0.08, depth));
	float crest_foam = smoothstep(0.89, 0.99, sin(p.x * foam_scale * 0.65 + t1 * 0.8) * cos(p.y * foam_scale * 0.6 - t1 * 0.7) * 0.5 + 0.5) * band_hi;
	float total_foam = clamp(shore_foam * 0.78 + outer_edge * 0.85 + crest_foam * 0.28, 0.0, 1.0);
	col = mix(col, foam_color.rgb, total_foam);

	// Soft circular star-glints with gentle twinkling animation.
	vec2 gp = p * 0.58;
	vec2 cell_id = floor(gp);
	vec2 cell_uv = fract(gp) - 0.5;
	float tw = hash21(cell_id);
	float dot_mask = 1.0 - smoothstep(0.04, 0.22, length(cell_uv));
	float pulse = 0.55 + 0.45 * sin(tw * 6.283 + TIME * 2.8);
	float sparkle = step(0.965, tw) * dot_mask * pulse * smoothstep(0.08, 0.45, depth);
	col += vec3(0.98, 0.99, 0.90) * sparkle * glint_strength;

	ALBEDO = col;
	// lint:allow-transparent - single world water plane needing translucent depth fade.
	float depth_alpha = mix(0.42, opacity, smoothstep(0.02, 0.52, depth));
	ALPHA = clamp(max(mix(depth_alpha, 0.96, fres), total_foam * 0.92), 0.38, 0.98);
	ROUGHNESS = mix(0.11, 0.03, fres);
	METALLIC = 0.0;
	SPECULAR = 0.78;
	EMISSION = sky_reflect_color.rgb * (total_foam * 0.07 + caustic_vis * 0.04 + sparkle * 0.18);
}
