shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// Organic Tropical Wind Sway Foliage Shader (Dipterocarp Canopy, Palms, Bamboo, Tall Grass)
// Optimized for Godot 4.7.2 Forward Mobile & MultiMeshInstance3D batching.

uniform float wind_strength : hint_range(0.0, 1.5) = 0.18;
uniform float wind_speed : hint_range(0.0, 8.0) = 1.6;
uniform vec2 wind_direction = vec2(0.84, 0.54);
uniform vec3 albedo_color : source_color = vec3(0.13, 0.26, 0.10);
uniform float roughness_val : hint_range(0.0, 1.0) = 0.82;
uniform float height_factor : hint_range(0.05, 2.0) = 0.32;
uniform float color_variation : hint_range(0.0, 0.35) = 0.12;
uniform float backlight_strength : hint_range(0.0, 0.8) = 0.22;

varying float v_height_grad;
varying float v_instance_seed;

float hash13(vec3 p) {
	vec3 p3 = fract(p * 0.1031);
	p3 += dot(p3, p3.zyx + 31.32);
	return fract((p3.x + p3.y) * p3.z);
}

void vertex() {
	vec3 world_origin = MODEL_MATRIX[3].xyz;
	v_instance_seed = hash13(floor(world_origin * 2.0));

	// Smooth height weight: roots/trunks stay anchored while upper fronds & canopy sway
	float h_raw = max(VERTEX.y, 0.0);
	float h_weight = clamp(h_raw * height_factor, 0.0, 1.45);
	float bend_weight = h_weight * h_weight;
	v_height_grad = clamp(h_weight, 0.0, 1.0);

	vec2 dir = normalize(wind_direction + vec2(0.0001, 0.0));
	float spatial_phase = dot(world_origin.xz, dir) * 0.19 + v_instance_seed * 6.28318;
	float t = TIME * wind_speed;

	// Primary rolling tropical breeze + secondary gust envelope
	float gust = 0.65 + 0.35 * sin(t * 0.52 + spatial_phase * 0.65);
	float primary_wave = sin(t + spatial_phase) * gust;
	float cross_wave = cos(t * 1.37 + spatial_phase * 1.25 + 1.1) * 0.42;

	// High-frequency leaf-tip flutter driven by local vertex coordinates
	float flutter_phase = t * 2.65 + VERTEX.x * 1.9 + VERTEX.z * 2.1 + world_origin.x * 0.7;
	float flutter = sin(flutter_phase) * 0.18 * clamp(h_weight, 0.0, 1.0);

	vec2 perp = vec2(-dir.y, dir.x);
	vec2 horiz_disp = (dir * (primary_wave + flutter) + perp * cross_wave) * wind_strength * bend_weight;

	VERTEX.x += horiz_disp.x;
	VERTEX.z += horiz_disp.y;
	// Subtle vertical arc compensation so tall fronds bend rather than stretch
	VERTEX.y -= length(horiz_disp) * 0.09;
}

void fragment() {
	// Per-instance hue/brightness variation + lush canopy sunlit tip lift
	float tint_shift = (v_instance_seed - 0.5) * 2.0 * color_variation;
	vec3 lush_tip = albedo_color * vec3(1.16, 1.22, 0.92);
	vec3 shaded_base = albedo_color * vec3(0.74, 0.80, 0.72);
	vec3 col = mix(shaded_base, lush_tip, v_height_grad);
	col *= (1.0 + tint_shift);

	// Respect optional vertex/instance color tint when authored
	col *= COLOR.rgb;

	ALBEDO = clamp(col, vec3(0.01), vec3(1.0));
	ROUGHNESS = roughness_val;
	METALLIC = 0.0;
	SPECULAR = 0.24;
	BACKLIGHT = col * backlight_strength * (0.55 + 0.45 * v_height_grad);
}
