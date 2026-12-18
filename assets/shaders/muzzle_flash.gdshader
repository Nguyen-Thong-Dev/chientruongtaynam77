shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, fog_disabled;

// Procedural Volumetric Muzzle Flash Shader (v3.10.3)
// Shared by 1st-Person WeaponSystem and 3rd-Person CombatVFXManager.
// Pure-ALU 2D 3-octave FBM flame turbulence, zero textures, zero screen reads,
// Forward Mobile / Apple Metal iOS safe, zero hard rectangular card borders.

uniform float u_flash_intensity : hint_range(0.0, 2.0) = 1.0;
uniform float u_seed = 0.0;
uniform vec4 u_core_color : source_color = vec4(5.2, 4.5, 2.8, 1.0);
uniform vec4 u_outer_color : source_color = vec4(3.2, 1.15, 0.18, 1.0);

float hash21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float noise2d(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);

	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm2d(vec2 p) {
	float n = noise2d(p) * 0.56;
	n += noise2d(p * 2.07 + vec2(11.3, 5.7)) * 0.29;
	n += noise2d(p * 4.19 + vec2(23.1, 17.9)) * 0.15;
	return n;
}

void fragment() {
	float intensity = clamp(u_flash_intensity, 0.0, 2.0);
	float safe_int = max(intensity, 0.0001);
	float master_gate = smoothstep(0.0, 0.06, intensity);

	// Centered polar coordinates with zero atan seam artifact
	vec2 centered = (UV - vec2(0.5)) * 2.0;
	float r = length(centered);
	vec2 dir = centered / max(r, 0.0001);
	float ang = (r > 0.0001) ? atan(centered.y, centered.x) : 0.0;

	// Deterministic per-shot fiery gas-port petal harmonics & radial flame streaks
	float s1 = u_seed * 6.2831853;
	float s2 = u_seed * 11.4159265;
	float petals = 0.50
			+ 0.26 * sin(ang * 5.0 + s1)
			+ 0.20 * cos(ang * 7.0 - s2)
			+ 0.12 * sin(ang * 11.0 + s1 * 1.7);

	vec2 seed_off = vec2(fract(u_seed * 17.31) * 31.7, fract(u_seed * 29.17) * 27.3);
	float streak_n = fbm2d(dir * 2.65 + vec2(r * 1.55, -r * 0.90) + seed_off);
	float fine_n = fbm2d(centered * 4.35 + seed_off * 1.37);
	float flame_turb = clamp(streak_n * 0.58 + fine_n * 0.22 + petals * 0.28, 0.0, 1.25);

	// Strict edge taper guarantees 0.0 alpha before UV borders (zero hard rectangular edges)
	float radial_bounds = 1.0 - smoothstep(0.66, 0.98, r);
	float uv_edge = smoothstep(0.0, 0.12, UV.x) * smoothstep(0.0, 0.12, 1.0 - UV.x)
			* smoothstep(0.0, 0.12, UV.y) * smoothstep(0.0, 0.12, 1.0 - UV.y);
	float edge_guard = radial_bounds * uv_edge;

	// Fading intensity contracts outer fiery petals faster while retaining brief hot core flash
	float outer_reach = mix(0.22, 0.96, clamp(pow(safe_int, 0.68), 0.0, 1.22));
	float jagged_r = max(outer_reach * mix(0.42, 1.05, clamp(flame_turb, 0.0, 1.0)), 0.02);
	float outer_shape = clamp((1.0 - smoothstep(jagged_r * 0.18, jagged_r, r)) * edge_guard, 0.0, 1.0);
	float outer_flame = outer_shape * pow(max(outer_shape, 0.0001), 0.32) * mix(0.52, 1.38, streak_n);

	// Incandescent white-yellow muzzle core near UV center/base
	float core_reach = mix(0.14, 0.44, clamp(pow(safe_int, 0.38), 0.0, 1.18));
	float core_r = max(core_reach * mix(0.78, 1.20, fine_n), 0.02);
	float core_shape = clamp((1.0 - smoothstep(0.0, core_r, r)) * edge_guard, 0.0, 1.0);
	float core_mask = core_shape * pow(max(core_shape, 0.0001), 0.45);

	float outer_energy = outer_flame * clamp(intensity, 0.0, 1.55) * master_gate;
	float core_energy = core_mask * clamp(pow(safe_int, 0.58), 0.0, 1.55) * master_gate;

	// Blend fiery orange tips -> warm orange flames -> white-yellow incandescent core (fp16 safe)
	float heat = clamp(core_mask * 1.18 + outer_flame * 0.24, 0.0, 1.0);
	vec3 outer_tip_col = u_outer_color.rgb * vec3(1.0, 0.62, 0.42);
	vec3 outer_mid_col = mix(outer_tip_col, u_outer_color.rgb, clamp(outer_flame * 1.35, 0.0, 1.0));
	vec3 flame_rgb = mix(outer_mid_col, u_core_color.rgb, smoothstep(0.18, 0.86, heat));
	vec3 safe_hdr = clamp(flame_rgb * 0.58, vec3(0.0), vec3(18.0));

	float final_alpha = clamp((outer_energy * 0.85 + core_energy * 0.95) * COLOR.a, 0.0, 1.0);

	ALBEDO = safe_hdr * master_gate;
	ALPHA = final_alpha;
}
