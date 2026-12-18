shader_type canvas_item;
render_mode unshaded, blend_mix;

// Archival 35mm film grain, warm muted sepia vignette & optional slanted monsoon rain shimmer
// for MotionBriefingPlayer (Tier-2 Call of Duty 2.5D Parallax & Tactical Map Briefings).
// 100% Forward Mobile Vulkan & Apple Metal safe (zero framebuffer reads, zero unguarded atan).

uniform float u_time = 0.0;
uniform float u_grain_strength : hint_range(0.0, 1.0) = 0.16;
uniform float u_vignette_strength : hint_range(0.0, 1.0) = 0.56;
uniform float u_rain_intensity : hint_range(0.0, 1.0) = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(234.34, 435.345));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

float rain_layer(vec2 uv, float cols, float speed, float seed_off) {
	vec2 grid = vec2(uv.x * cols, uv.y * (cols * 0.16) - u_time * speed);
	vec2 cid = floor(grid);
	vec2 f = fract(grid);

	float rnd = hash21(cid + vec2(seed_off, seed_off * 1.7));
	float active = step(0.62, rnd);
	float x_off = 0.18 + 0.64 * hash21(cid + vec2(17.3, seed_off));
	float dx = abs(f.x - x_off);
	float streak_w = mix(0.028, 0.055, rnd);
	float horiz = 1.0 - smoothstep(0.0, streak_w, dx);

	float y_head = smoothstep(0.05, 0.25, f.y) * (1.0 - smoothstep(0.55, 0.96, f.y));
	return active * horiz * y_head * (0.45 + 0.55 * rnd);
}

void fragment() {
	vec2 centered = (UV - vec2(0.5)) * 2.0;
	vec2 oval = vec2(centered.x * 0.92, centered.y * 1.08);
	float rad = length(oval);

	vec3 accum_rgb = vec3(0.0);
	float accum_a = 0.0;

	// 1. Warm muted archival sepia vignette & subtle film gate darkening
	if (u_vignette_strength > 0.001) {
		float outer_vig = smoothstep(0.46, 1.38, rad);
		float warm_rim = smoothstep(0.32, 0.96, rad) * (1.0 - smoothstep(0.96, 1.38, rad));
		vec3 vig_col = mix(vec3(0.14, 0.11, 0.07), vec3(0.03, 0.025, 0.02), outer_vig);
		float vig_a = clamp((outer_vig * 0.74 + warm_rim * 0.12) * u_vignette_strength, 0.0, 0.84);
		accum_rgb = vig_col * vig_a;
		accum_a = vig_a;
	}

	// 2. Stepped 18 fps 35mm archival film grain + subtle vertical projector hairlines
	if (u_grain_strength > 0.001) {
		float frame_step = floor(u_time * 18.0);
		vec2 grain_coord = floor(UV * vec2(420.0, 236.0));
		float g = hash21(grain_coord + vec2(frame_step * 13.7, frame_step * 7.3));
		float grain_delta = (g - 0.5) * 2.0;

		// Rare subtle vertical archival celluloid scratch shimmer
		float col_bucket = floor(UV.x * 260.0);
		float scratch_rnd = hash21(vec2(col_bucket, floor(u_time * 6.0) * 3.1));
		float scratch = step(0.9965, scratch_rnd) * (0.35 + 0.65 * sin(UV.y * 12.0 + u_time * 4.0) * 0.5);

		vec3 grain_col = (grain_delta > 0.0) ? vec3(0.86, 0.80, 0.66) : vec3(0.04, 0.035, 0.028);
		float grain_a = clamp(abs(grain_delta) * 0.20 * u_grain_strength + scratch * 0.14 * u_grain_strength, 0.0, 0.30);

		accum_rgb = grain_col * grain_a + accum_rgb * (1.0 - grain_a);
		accum_a = grain_a + accum_a * (1.0 - grain_a);
	}

	// 3. Optional slanted southwest monsoon rain-streak shimmer (~15 deg slant)
	if (u_rain_intensity > 0.001) {
		vec2 slanted_uv = vec2(
			UV.x * 0.966 + UV.y * 0.259,
			-UV.x * 0.259 + UV.y * 0.966
		);
		float r1 = rain_layer(slanted_uv, 68.0, 3.6, 1.3);
		float r2 = rain_layer(slanted_uv + vec2(0.37, 0.19), 112.0, 5.2, 9.1);
		float rain_mask = clamp(r1 * 0.65 + r2 * 0.45, 0.0, 1.0);
		float rain_a = clamp(rain_mask * 0.32 * u_rain_intensity, 0.0, 0.36);
		vec3 rain_col = vec3(0.72, 0.80, 0.90);

		accum_rgb = rain_col * rain_a + accum_rgb * (1.0 - rain_a);
		accum_a = rain_a + accum_a * (1.0 - rain_a);
	}

	vec3 final_rgb = (accum_a > 0.0001) ? (accum_rgb / accum_a) : vec3(0.0);
	COLOR = vec4(final_rgb, clamp(accum_a, 0.0, 0.90));
}
