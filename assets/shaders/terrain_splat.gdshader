shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Photorealistic AAA v2.0 Indochina / Southwestern Border (Tay Ninh - Vam Co Dong) Terrain Shader
// Real Poly Haven 512px PBR Albedo + Normal + Roughness with anti-tiling dual-scale UV sampling.
// Optimized for Godot 4.7.2 Forward Mobile (60 FPS Metal/Vulkan) with tangent-free world normal perturbation.
// Vertex color channels:
//   COLOR.r = packed dusty border road / boulevard
//   COLOR.g = tropical jungle grass / paddy moss
//   COLOR.b = wet dark riverbank mud / rocky slope / trench floor
//   Base (0,0,0) = Tay Ninh red laterite earth

uniform vec3 laterite_color : source_color = vec3(0.27, 0.135, 0.078);
uniform vec3 grass_color : source_color = vec3(0.135, 0.175, 0.082);
uniform vec3 road_color : source_color = vec3(0.30, 0.245, 0.175);
uniform vec3 mud_color : source_color = vec3(0.13, 0.11, 0.085);

uniform float water_level = -0.35;
uniform float slope_rock_start : hint_range(0.1, 0.9) = 0.55;
uniform float slope_rock_end : hint_range(0.2, 0.99) = 0.85;
uniform float micro_bump_strength : hint_range(0.0, 0.6) = 0.24;
uniform float wetness_boost : hint_range(0.0, 1.0) = 0.0;

// Real Poly Haven PBR Terrain Texture Sets
uniform sampler2D red_dirt_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D red_dirt_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D red_dirt_rough : filter_linear_mipmap, repeat_enable;

uniform sampler2D jungle_grass_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D jungle_grass_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D jungle_grass_rough : filter_linear_mipmap, repeat_enable;

uniform sampler2D mud_road_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D mud_road_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D mud_road_rough : filter_linear_mipmap, repeat_enable;

uniform sampler2D river_mud_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D river_mud_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D river_mud_rough : filter_linear_mipmap, repeat_enable;

uniform float uv_tile_scale = 0.22;
uniform float normal_strength : hint_range(0.0, 2.0) = 1.05;
uniform float use_pbr_textures = 1.0;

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

vec3 sample_pbr_albedo(sampler2D tex, vec2 uv_a, vec2 uv_b, float t_blend) {
	return mix(texture(tex, uv_a).rgb, texture(tex, uv_b).rgb, t_blend);
}

float sample_pbr_rough(sampler2D tex, vec2 uv_a, vec2 uv_b, float t_blend) {
	return mix(texture(tex, uv_a).r, texture(tex, uv_b).r, t_blend);
}

vec2 sample_pbr_normal_xy(sampler2D tex, vec2 uv_a, vec2 uv_b, float t_blend, mat2 inv_rot) {
	vec2 na = texture(tex, uv_a).xy * 2.0 - 1.0;
	vec2 nb = inv_rot * (texture(tex, uv_b).xy * 2.0 - 1.0);
	return mix(na, nb, t_blend);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	v_vert_color = COLOR;
}

void fragment() {
	vec2 wp = v_world_pos.xz;
	vec3 base_world_n = normalize(v_world_normal);
	float cam_dist = length(CAMERA_POSITION_WORLD - v_world_pos);
	float close_fade = 1.0 - smoothstep(18.0, 76.0, cam_dist);

	// Multi-scale procedural earth strata for splat breakup and anti-tiling modulation
	float macro_n = fbm3(wp * 0.055);
	float mid_n = fbm3(wp * 0.38);
	float fine_n = vnoise(wp * 2.9 + vec2(macro_n * 1.4, mid_n * 1.1));
	float micro_n = vnoise(wp * 11.5);
	float detail_grain = mix(mid_n, mix(fine_n, micro_n, 0.45), close_fade);

	// Slope and elevation cues
	float up_dot = clamp(base_world_n.y, 0.0, 1.0);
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

	float puddle_mask = smoothstep(0.54, 0.78, mid_n) * clamp(w_mud + low_bank_wet + wetness_boost * 0.55, 0.0, 1.0);

	// Auto-detect whether real Poly Haven textures are bound (>= 8px) while respecting use_pbr_textures
	float has_pbr = use_pbr_textures * step(8.0, float(textureSize(red_dirt_albedo, 0).x));

	vec3 final_albedo;
	float final_rough;
	vec2 pbr_normal_xy = vec2(0.0);

	if (has_pbr > 0.5) {
		// Anti-tiling dual-scale UV sampling driven by smooth macro noise
		mat2 uv_rot = mat2(vec2(0.8290, -0.5592), vec2(0.5592, 0.8290));
		mat2 uv_rot_inv = mat2(vec2(0.8290, 0.5592), vec2(-0.5592, 0.8290));
		vec2 uv_a = wp * uv_tile_scale;
		vec2 uv_b = (uv_rot * wp) * (uv_tile_scale * 0.41) + vec2(3.71, 7.19);
		float tile_blend = smoothstep(0.24, 0.76, macro_n);

		vec3 tex_red = sample_pbr_albedo(red_dirt_albedo, uv_a, uv_b, tile_blend);
		vec3 tex_grass_raw = sample_pbr_albedo(jungle_grass_albedo, uv_a, uv_b, tile_blend);
		vec3 tex_grass = mix(tex_grass_raw, vec3(dot(tex_grass_raw, vec3(0.30, 0.59, 0.11))) * vec3(1.04, 0.98, 0.80), 0.30);
		vec3 tex_road = sample_pbr_albedo(mud_road_albedo, uv_a, uv_b, tile_blend);
		vec3 tex_mud = sample_pbr_albedo(river_mud_albedo, uv_a, uv_b, tile_blend);

		// Calibrated per-biome tint multipliers so real Poly Haven textures stay rich and natural
		vec3 col_laterite = tex_red * (laterite_color * 1.90);
		vec3 col_grass = tex_grass * (grass_color * 1.35);
		vec3 col_road = tex_road * (road_color * 1.18);
		vec3 col_mud = tex_mud * (mud_color * 2.15);

		// Subtle sunlit dry vs deep moss lift on grass and wet darkening in puddles
		col_grass = mix(col_grass, col_grass * vec3(1.12, 1.08, 0.90), smoothstep(0.60, 0.90, mid_n) * 0.35);
		col_mud = mix(col_mud, col_mud * 0.72, puddle_mask * 0.55);

		final_albedo = col_laterite * w_laterite
			+ col_grass * w_grass
			+ col_road * w_road
			+ col_mud * w_mud;

		// Macro vista tonal depth and rain-puddle wet darkening
		final_albedo *= mix(0.88, 1.12, macro_n);
		final_albedo *= mix(1.0, 0.74, puddle_mask * 0.55);
		final_albedo = clamp(final_albedo, vec3(0.004), vec3(0.95));

		// Blend real Poly Haven roughness maps + wetness puddle sheen
		float r_laterite = sample_pbr_rough(red_dirt_rough, uv_a, uv_b, tile_blend);
		float r_grass = sample_pbr_rough(jungle_grass_rough, uv_a, uv_b, tile_blend);
		float r_road = sample_pbr_rough(mud_road_rough, uv_a, uv_b, tile_blend);
		float r_mud = sample_pbr_rough(river_mud_rough, uv_a, uv_b, tile_blend);

		final_rough = r_laterite * w_laterite
			+ r_grass * w_grass
			+ r_road * w_road
			+ r_mud * w_mud;
		final_rough = mix(final_rough, 0.22, puddle_mask * 0.72);
		final_rough = clamp(final_rough - wetness_boost * (0.28 + 0.16 * puddle_mask), 0.18, 0.98);

		// Blend tangent-space normal maps in world XZ without requiring mesh tangents
		vec2 n_laterite = sample_pbr_normal_xy(red_dirt_normal, uv_a, uv_b, tile_blend, uv_rot_inv);
		vec2 n_grass = sample_pbr_normal_xy(jungle_grass_normal, uv_a, uv_b, tile_blend, uv_rot_inv);
		vec2 n_road = sample_pbr_normal_xy(mud_road_normal, uv_a, uv_b, tile_blend, uv_rot_inv);
		vec2 n_mud = sample_pbr_normal_xy(river_mud_normal, uv_a, uv_b, tile_blend, uv_rot_inv);

		pbr_normal_xy = (n_laterite * w_laterite
			+ n_grass * w_grass
			+ n_road * w_road
			+ n_mud * w_mud) * normal_strength * close_fade * (1.0 - puddle_mask * 0.78);
	} else {
		// Backward-compatible procedural fallback when no PBR textures are bound
		vec3 col_laterite = laterite_color * mix(0.76, 1.24, detail_grain);
		col_laterite = mix(col_laterite, col_laterite * vec3(1.14, 0.88, 0.72), smoothstep(0.55, 0.88, macro_n));

		vec3 col_grass = grass_color * mix(0.72, 1.24, mix(macro_n, fine_n, 0.55));
		col_grass = mix(col_grass, vec3(0.19, 0.21, 0.09), smoothstep(0.62, 0.92, mid_n) * 0.45);

		float gravel = mix(fine_n, micro_n, 0.65);
		vec3 col_road = road_color * mix(0.82, 1.18, gravel);
		col_road = mix(col_road, laterite_color * 1.08, smoothstep(0.58, 0.90, macro_n) * 0.28);

		vec3 col_mud = mud_color * mix(0.70, 1.15, detail_grain);
		col_mud = mix(col_mud, col_mud * 0.68, puddle_mask * 0.65);

		final_albedo = col_laterite * w_laterite
			+ col_grass * w_grass
			+ col_road * w_road
			+ col_mud * w_mud;
		final_albedo *= mix(0.90, 1.08, macro_n);

		float r_laterite = mix(0.91, 0.97, fine_n);
		float r_grass = mix(0.82, 0.90, fine_n);
		float r_road = mix(0.86, 0.94, gravel);
		float r_mud = mix(0.46, 0.36, puddle_mask);

		final_rough = r_laterite * w_laterite
			+ r_grass * w_grass
			+ r_road * w_road
			+ r_mud * w_mud;
		final_rough = clamp(final_rough - wetness_boost * (0.32 + 0.15 * puddle_mask), 0.24, 0.98);
	}

	// Subtle procedural macro pebble relief layered cleanly with PBR normal perturbation
	vec3 world_bump = vec3(0.0);
	if (close_fade > 0.01 && micro_bump_strength > 0.001) {
		float eps = 0.12;
		float h0 = micro_height(wp);
		float hx = micro_height(wp + vec2(eps, 0.0));
		float hz = micro_height(wp + vec2(0.0, eps));
		float pbr_damp = mix(1.0, 0.45, has_pbr);
		float bump_scale = micro_bump_strength * pbr_damp * close_fade * (1.0 - puddle_mask * 0.75);
		world_bump = vec3((h0 - hx) * bump_scale, 0.0, (h0 - hz) * bump_scale);
	}

	vec3 world_n = normalize(base_world_n + vec3(pbr_normal_xy.x + world_bump.x, 0.0, pbr_normal_xy.y + world_bump.z));
	NORMAL = normalize((VIEW_MATRIX * vec4(world_n, 0.0)).xyz);

	ALBEDO = final_albedo;
	ROUGHNESS = final_rough;
	METALLIC = 0.0;
	SPECULAR = mix(0.28, 0.68, clamp(w_mud * 0.80 + puddle_mask * 0.60 + wetness_boost * 0.40, 0.0, 1.0));
	AO = mix(1.0, 0.80 + 0.20 * detail_grain, close_fade * 0.70);
}
