shader_type spatial;
render_mode blend_mix, specular_schlick_ggx;

// Authentic Vam Co Dong Muddy Emerald-Jade Tropical River Water Shader
// Dual scrolling sine/noise ripples, subtle Fresnel sky reflection, shoreline silt blend.
// Zero depth-resolve stall; optimized for Godot 4.7.2 Forward Mobile (60 FPS Metal/Vulkan).

uniform vec3 deep_color : source_color = vec3(0.08, 0.17, 0.13);
uniform vec3 shallow_color : source_color = vec3(0.24, 0.22, 0.14);
uniform vec3 sky_reflect_color : source_color = vec3(0.52, 0.58, 0.62);
uniform vec2 flow_direction = vec2(0.0, 1.0);
uniform float flow_speed : hint_range(0.0, 3.0) = 0.45;
uniform float ripple_scale : hint_range(0.1, 4.0) = 0.58;
uniform float ripple_strength : hint_range(0.0, 0.8) = 0.24;
uniform float wave_height : hint_range(0.0, 0.2) = 0.035;
uniform float roughness_val : hint_range(0.02, 0.6) = 0.14;
uniform float metallic_val : hint_range(0.0, 0.5) = 0.12;
uniform float water_alpha : hint_range(0.4, 1.0) = 0.92;

varying vec3 v_world_pos;
varying vec2 v_uv;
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

float ripple_field(vec2 xz, vec2 flow_dir, float t) {
	vec2 p1 = xz * ripple_scale + flow_dir * (t * 0.85);
	vec2 p2 = xz * (ripple_scale * 1.72) + vec2(-flow_dir.y, flow_dir.x) * (t * 0.42) + flow_dir * (t * 0.55);

	float s1 = sin(p1.x * 1.7 + p1.y * 2.3 + t * 0.9) * 0.30;
	float s2 = cos(p2.x * 2.6 - p2.y * 1.9 - t * 1.2) * 0.22;
	float n1 = vnoise(p1 * 1.35) * 0.52;
	float n2 = vnoise(p2 * 2.40) * 0.34;
	return s1 + s2 + n1 + n2;
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_uv = UV;
	v_vert_color = COLOR;

	// Subtle live surface undulation
	vec2 dir = normalize(flow_direction + vec2(0.0, 0.0001));
	float t = TIME * flow_speed;
	float swell = sin(dot(v_world_pos.xz, dir) * 0.45 + t * 1.4)
		* cos(v_world_pos.x * 0.32 - t * 0.8);
	VERTEX.y += swell * wave_height;
}

void fragment() {
	vec2 dir = normalize(flow_direction + vec2(0.0, 0.0001));
	float t = TIME * flow_speed;
	vec2 wp = v_world_pos.xz;

	// Dual-layer procedural ripple normal perturbation via finite differences
	float eps = 0.16;
	float h0 = ripple_field(wp, dir, t);
	float hx = ripple_field(wp + vec2(eps, 0.0), dir, t);
	float hz = ripple_field(wp + vec2(0.0, eps), dir, t);

	float dist = length(CAMERA_POSITION_WORLD - v_world_pos);
	float ripple_fade = 1.0 - smoothstep(45.0, 150.0, dist);
	vec3 world_bump = vec3((h0 - hx) * ripple_strength * ripple_fade, 0.0, (h0 - hz) * ripple_strength * ripple_fade);
	vec3 perturbed_normal = normalize(NORMAL + (VIEW_MATRIX * vec4(world_bump, 0.0)).xyz);
	NORMAL = perturbed_normal;

	// Shallow shoreline silt blend (UV bank edges + silt eddy noise + optional vertex shallow hint)
	float bank_dist = min(min(v_uv.x, 1.0 - v_uv.x), min(v_uv.y, 1.0 - v_uv.y));
	float silt_eddy = vnoise(wp * 0.22 + dir * (t * 0.25));
	float shallow_mask = 1.0 - smoothstep(0.01, 0.13 + silt_eddy * 0.08, bank_dist);
	// Support optional vertex color shallow weighting when not default white
	float is_uncolored = step(0.995, v_vert_color.r) * step(0.995, v_vert_color.g) * step(0.995, v_vert_color.b);
	shallow_mask = clamp(max(shallow_mask, mix(v_vert_color.r, 0.0, is_uncolored)), 0.0, 1.0);

	// Blend deep muddy emerald-jade to warm shallow shoreline silt
	vec3 water_body = mix(deep_color, shallow_color, clamp(shallow_mask * 0.88 + silt_eddy * 0.22, 0.0, 1.0));

	// Subtle shoreline silt foam streak
	float foam_band = smoothstep(0.68, 0.94, shallow_mask + (h0 - 0.5) * 0.28);
	water_body = mix(water_body, vec3(0.46, 0.44, 0.36), foam_band * 0.28);

	// Schlick Fresnel sky reflection
	float ndotv = clamp(dot(perturbed_normal, normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 3.6);
	vec3 final_col = mix(water_body, mix(water_body, sky_reflect_color, 0.62), fresnel * 0.72);

	ALBEDO = final_col;
	ROUGHNESS = clamp(roughness_val + shallow_mask * 0.12 - fresnel * 0.04, 0.06, 0.45);
	METALLIC = metallic_val;
	SPECULAR = 0.68;
	ALPHA = clamp(mix(water_alpha - shallow_mask * 0.18, 0.98, fresnel), 0.58, 0.99);
}
