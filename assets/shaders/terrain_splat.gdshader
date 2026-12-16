shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Procedural AAA Indochina / Southwestern Border (Tay Ninh - Vam Co Dong) Terrain Shader
// Zero external texture dependencies; optimized for Godot 4.7.2 Forward Mobile (60 FPS Metal/Vulkan).
// Vertex color channels:
//   COLOR.r = packed dusty border road / boulevard
//   COLOR.g = tropical jungle grass / paddy moss
//   COLOR.b = wet dark riverbank mud / rocky slope
//   Base (0,0,0) = Tay Ninh red laterite earth

uniform vec3 laterite_color : source_color = vec3(0.32, 0.16, 0.09);
uniform vec3 grass_color : source_color = vec3(0.14, 0.24, 0.09);
uniform vec3 road_color : source_color = vec3(0.34, 0.28, 0.20);
uniform vec3 mud_color : source_color = vec3(0.16, 0.14, 0.11);

uniform float water_level = -0.35;
uniform float slope_rock_start : hint_range(0.1, 0.9) = 0.55;
uniform float slope_rock_end : hint_range(0.2, 0.99) = 0.85;
uniform float micro_bump_strength : hint_range(0.0, 0.6) = 0.24;
uniform float wetness_boost : hint_range(0.0, 1.0) = 0.0;

varying vec3 v_world_pos;
varying vec3 v_world_normal;
varying vec4 v_vert_color;

float hash21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm3(vec2 p) {
	float v = 0.0;
	float amp = 0.5;
	mat2 rot = mat2(vec2(0.80, -0.60), vec2(0.60, 0.80));
	for (int i = 0; i < 3; i++) {
		v += amp * vnoise(p);
		p = rot * p * 2.07 + vec2(13.7, 7.3);
		amp *= 0.5;
	}
	return v;
}

float micro_height(vec2 p) {
	return vnoise(p * 1.15) * 0.58 + vnoise(p * 3.90) * 0.42;
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	v_vert_color = COLOR;
}

void fragment() {
	vec2 wp = v_world_pos.xz;
	float cam_dist = length(CAMERA_POSITION_WORLD - v_world_pos);
	float close_fade = 1.0 - smoothstep(18.0, 72.0, cam_dist);

	// Multi-scale procedural earth, strata, and pebble grain
	float macro_n = fbm3(wp * 0.055);
	float mid_n = fbm3(wp * 0.38);
	float fine_n = vnoise(wp * 2.9 + vec2(macro_n * 1.4, mid_n * 1.1));
	float micro_n = vnoise(wp * 11.5);
	float detail_grain = mix(mid_n, mix(fine_n, micro_n, 0.45), close_fade);

	// Slope and elevation cues
	float up_dot = clamp(normalize(v_world_normal).y, 0.0, 1.0);
	float slope = 1.0 - up_dot;
	float steep_factor = smoothstep(slope_rock_start, slope_rock_end, slope + (mid_n - 0.5) * 0.14);
	float low_bank_wet = 1.0 - smoothstep(water_level - 0.1, water_level + 1.15, v_world_pos.y + (macro_n - 0.5) * 0.45);

	// Detect default uncolored meshes (COLOR == vec3(1,1,1)) vs vertex-painted terrain
	float is_uncolored = step(0.995, v_vert_color.r) * step(0.995, v_vert_color.g) * step(0.995, v_vert_color.b);

	float w_road = mix(v_vert_color.r, 0.0, is_uncolored);
	float w_grass = mix(v_vert_color.g, smoothstep(0.36, 0.68, macro_n) * (1.0 - steep_factor), is_uncolored);
	float w_mud = mix(v_vert_color.b, clamp(low_bank_wet * 0.85 + steep_factor * 0.65, 0.0, 1.0), is_uncolored);

	// Natural edge breakup on vertex splats using mid-frequency noise
	float breakup = (mid_n - 0.5) * 0.28 + (fine_n - 0.5) * 0.10;
	w_road = clamp(w_road + breakup * step(0.02, w_road) * (1.0 - step(0.98, w_road)), 0.0, 1.0);
	w_grass = clamp(w_grass + breakup * 0.85 * step(0.02, w_grass), 0.0, 1.0);
	w_mud = clamp(max(w_mud, max(steep_factor * 0.78, low_bank_wet * 0.90)) + breakup * 0.4, 0.0, 1.0);

	// Suppress grass on steep cliffs and packed roads
	w_grass *= (1.0 - w_road * 0.85) * (1.0 - steep_factor * 0.8);

	// Remaining weight belongs to Tay Ninh red laterite earth
	float w_laterite = max(0.0, 1.0 - clamp(w_road + w_grass + w_mud, 0.0, 1.0));
	float w_sum = max(w_laterite + w_grass + w_road + w_mud, 0.001);
	w_laterite /= w_sum;
	w_grass /= w_sum;
	w_road /= w_sum;
	w_mud /= w_sum;

	// Rich per-material procedural micro-albedo variation
	vec3 col_laterite = laterite_color * mix(0.76, 1.24, detail_grain);
	col_laterite = mix(col_laterite, col_laterite * vec3(1.14, 0.88, 0.72), smoothstep(0.55, 0.88, macro_n));

	vec3 col_grass = grass_color * mix(0.72, 1.26, mix(macro_n, fine_n, 0.55));
	// Sunlit dry tropical blades vs deep lush moss pockets
	col_grass = mix(col_grass, vec3(0.22, 0.28, 0.10), smoothstep(0.62, 0.92, mid_n) * 0.45);

	// Packed border road with subtle tire-rut / gravel tonal variation
	float gravel = mix(fine_n, micro_n, 0.65);
	vec3 col_road = road_color * mix(0.82, 1.18, gravel);
	col_road = mix(col_road, laterite_color * 1.08, smoothstep(0.58, 0.90, macro_n) * 0.28);

	// Wet dark riverbank mud and damp rocky outcrops
	float puddle_mask = smoothstep(0.56, 0.78, mid_n) * clamp(w_mud + low_bank_wet, 0.0, 1.0);
	vec3 col_mud = mud_color * mix(0.70, 1.15, detail_grain);
	col_mud = mix(col_mud, col_mud * 0.68, puddle_mask * 0.65);

	vec3 final_albedo = col_laterite * w_laterite
		+ col_grass * w_grass
		+ col_road * w_road
		+ col_mud * w_mud;

	// Subtle macro tonal variation so broad vistas never look flat
	final_albedo *= mix(0.90, 1.08, macro_n);

	// Per-material roughness modulation (wet mud shinier 0.42, dry dirt 0.94, grass 0.86, road 0.90)
	float r_laterite = mix(0.91, 0.97, fine_n);
	float r_grass = mix(0.82, 0.90, fine_n);
	float r_road = mix(0.86, 0.94, gravel);
	float r_mud = mix(0.46, 0.36, puddle_mask);

	float final_rough = r_laterite * w_laterite
		+ r_grass * w_grass
		+ r_road * w_road
		+ r_mud * w_mud;
	final_rough = clamp(final_rough - wetness_boost * (0.32 + 0.15 * puddle_mask), 0.24, 0.98);

	// Cheap world-space procedural micro-bump normal perturbation using exact matched finite differences
	if (close_fade > 0.01 && micro_bump_strength > 0.001) {
		float eps = 0.12;
		float h0 = micro_height(wp);
		float hx = micro_height(wp + vec2(eps, 0.0));
		float hz = micro_height(wp + vec2(0.0, eps));
		float bump_scale = micro_bump_strength * close_fade * (1.0 - puddle_mask * 0.75);
		vec3 world_bump = vec3((h0 - hx) * bump_scale, 0.0, (h0 - hz) * bump_scale);
		vec3 view_bump = (VIEW_MATRIX * vec4(world_bump, 0.0)).xyz;
		NORMAL = normalize(NORMAL + view_bump);
	}

	ALBEDO = final_albedo;
	ROUGHNESS = final_rough;
	METALLIC = 0.0;
	SPECULAR = mix(0.28, 0.62, clamp(w_mud * 0.85 + puddle_mask * 0.5 + wetness_boost * 0.4, 0.0, 1.0));
	AO = mix(1.0, 0.78 + 0.22 * detail_grain, close_fade * 0.75);
}
