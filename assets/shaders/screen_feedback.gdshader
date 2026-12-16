shader_type canvas_item;
render_mode unshaded, blend_mix;

// Fullscreen Battlefield-style combat feedback overlay shader (Forward Mobile safe).
// Renders over 3D viewport below HUD without screen-reading framebuffer copies.

uniform float damage_alpha : hint_range(0.0, 1.0) = 0.0;
uniform float suppression_alpha : hint_range(0.0, 1.0) = 0.0;
uniform float flash_alpha : hint_range(0.0, 1.0) = 0.0;
uniform float heal_alpha : hint_range(0.0, 1.0) = 0.0;
uniform float ads_vignette : hint_range(0.0, 1.0) = 0.0;
uniform float hit_dir_angle : hint_range(-3.14159, 3.14159) = 0.0;
uniform float hit_dir_alpha : hint_range(0.0, 1.0) = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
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

void layer_over(inout vec3 dst_premul, inout float dst_a, vec3 src_col, float src_a) {
	float a = clamp(src_a, 0.0, 1.0);
	dst_premul = src_col * a + dst_premul * (1.0 - a);
	dst_a = a + dst_a * (1.0 - a);
}

void fragment() {
	float total_signal = damage_alpha + suppression_alpha + flash_alpha + heal_alpha + ads_vignette + hit_dir_alpha;
	if (total_signal <= 0.0005) {
		COLOR = vec4(0.0);
	} else {
		// Centered normalized coordinates: (-1, -1) top-left to (+1, +1) bottom-right
		vec2 centered = (UV - vec2(0.5)) * 2.0;
		// Gentle horizontal compensation for landscape widescreen oval vignette
		vec2 oval = vec2(centered.x * 0.92, centered.y * 1.04);
		float rad = length(oval);

		vec3 accum_rgb = vec3(0.0);
		float accum_a = 0.0;

		// 1. Subtle tactical ADS focus rim
		if (ads_vignette > 0.001) {
			float rim = smoothstep(0.56, 1.36, rad);
			float a_ads = rim * 0.44 * ads_vignette;
			layer_over(accum_rgb, accum_a, vec3(0.02, 0.025, 0.03), a_ads);
		}

		// 2. Battlefield 6 peripheral suppression darkening + chromatic edge tension
		if (suppression_alpha > 0.001) {
			float inner_edge = mix(0.84, 0.28, suppression_alpha);
			float sup_rim = smoothstep(inner_edge, 1.32, rad);
			float tension_wave = 0.93 + 0.07 * sin(TIME * 26.0 + rad * 10.0);
			float edge_band = smoothstep(inner_edge - 0.06, inner_edge + 0.24, rad) * (1.0 - smoothstep(inner_edge + 0.24, 1.18, rad));

			// Chromatic tension fringe along outer suppression band (cool steel vs tense crimson)
			float chroma_bias = clamp(centered.x * 0.5 + 0.5, 0.0, 1.0);
			vec3 fringe_col = mix(vec3(0.06, 0.14, 0.22), vec3(0.24, 0.07, 0.05), chroma_bias);
			vec3 sup_col = mix(vec3(0.02, 0.025, 0.035), fringe_col, edge_band * 0.55);
			float sup_a = clamp(sup_rim * 0.78 * suppression_alpha * tension_wave, 0.0, 0.82);
			layer_over(accum_rgb, accum_a, sup_col, sup_a);
		}

		// 3. Visceral crimson radial damage pulse + procedural vein/splatter noise
		if (damage_alpha > 0.001) {
			float n1 = vnoise(UV * 10.5 + vec2(0.0, TIME * 0.10));
			float n2 = vnoise(UV * 24.0 - vec2(TIME * 0.07, TIME * 0.05));
			float vein = pow(1.0 - abs(n1 * 2.0 - 1.0), 3.0);
			float splatter = smoothstep(0.42, 0.88, n2);

			float pulse_amp = smoothstep(0.18, 0.75, damage_alpha);
			float heartbeat = 0.87 + 0.13 * (0.5 + 0.5 * sin(TIME * 6.2)) * pulse_amp;

			float dmg_edge = smoothstep(mix(0.72, 0.34, damage_alpha), 1.26, rad);
			float organic = clamp(0.62 + 0.44 * vein + 0.24 * splatter, 0.0, 1.35);
			float dmg_a = clamp(dmg_edge * organic * 0.82 * damage_alpha * heartbeat, 0.0, 0.86);

			vec3 deep_blood = vec3(0.38, 0.015, 0.015);
			vec3 bright_crimson = vec3(0.78, 0.05, 0.04);
			vec3 dmg_col = mix(deep_blood, bright_crimson, clamp(vein * 0.85 + splatter * 0.35, 0.0, 1.0));
			layer_over(accum_rgb, accum_a, dmg_col, dmg_a);
		}

		// 4. Directional incoming hit arc indicator
		if (hit_dir_alpha > 0.001) {
			float px_angle = atan(centered.x, -centered.y);
			float ang_diff = abs(atan(sin(px_angle - hit_dir_angle), cos(px_angle - hit_dir_angle)));
			float arc_ang = smoothstep(0.66, 0.12, ang_diff);
			float arc_rad = smoothstep(0.56, 0.90, rad) * (1.0 - smoothstep(1.16, 1.44, rad));
			float dir_a = clamp(arc_ang * arc_rad * 0.88 * hit_dir_alpha, 0.0, 0.90);
			vec3 dir_col = mix(vec3(0.86, 0.06, 0.04), vec3(1.0, 0.48, 0.18), smoothstep(0.40, 0.0, ang_diff));
			layer_over(accum_rgb, accum_a, dir_col, dir_a);
		}

		// 5. Crisp emerald-gold edge glow on successful revive / heal
		if (heal_alpha > 0.001) {
			float shimmer = vnoise(UV * 8.0 + vec2(0.0, -TIME * 1.4));
			float heal_rim = smoothstep(0.46, 1.30, rad);
			vec3 heal_col = mix(vec3(0.14, 0.88, 0.48), vec3(0.98, 0.82, 0.28), shimmer * 0.65);
			float h_a = clamp(heal_rim * (0.58 + 0.22 * shimmer) * heal_alpha, 0.0, 0.68);
			layer_over(accum_rgb, accum_a, heal_col, h_a);
		}

		// 6. Warm amber-white explosive blast flash
		if (flash_alpha > 0.001) {
			float core = clamp(1.0 - rad * 0.52, 0.0, 1.0);
			vec3 blast_col = mix(vec3(1.0, 0.72, 0.32), vec3(1.0, 0.97, 0.88), core);
			float f_a = clamp(flash_alpha * (0.72 + 0.26 * core), 0.0, 0.94);
			layer_over(accum_rgb, accum_a, blast_col, f_a);
		}

		vec3 final_rgb = (accum_a > 0.0001) ? (accum_rgb / accum_a) : vec3(0.0);
		COLOR = vec4(final_rgb, clamp(accum_a, 0.0, 0.96));
	}
}
