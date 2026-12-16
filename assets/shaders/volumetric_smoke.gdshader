shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;

// Volumetric Fresnel Billowing Smoke & HDR Fireball Shader
// Zero hard sphere edges: Fresnel grazing fade + 3D procedural billow noise + soft camera fade.
// Optimized for Godot 4.7.2 Forward Mobile (60 FPS Metal/Vulkan).

uniform vec4 smoke_color : source_color = vec4(0.68, 0.67, 0.64, 1.0);
uniform vec4 emission_color : source_color = vec4(1.0, 0.48, 0.12, 1.0);
uniform float emission_strength : hint_range(0.0, 12.0) = 0.0;
uniform float opacity : hint_range(0.0, 1.0) = 0.78;
uniform float billow_speed : hint_range(0.0, 5.0) = 0.6;
uniform float edge_softness : hint_range(0.5, 4.0) = 1.75;
uniform float noise_scale : hint_range(0.5, 8.0) = 2.6;
uniform float displace_amount : hint_range(0.0, 0.5) = 0.24;
uniform float phase_offset = 0.0;

varying vec3 v_local_pos;
varying float v_vert_billow;

float hash31(vec3 p) {
	vec3 p3 = fract(p * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float noise3d(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	vec3 u = f * f * (3.0 - 2.0 * f);

	float n000 = hash31(i + vec3(0.0, 0.0, 0.0));
	float n100 = hash31(i + vec3(1.0, 0.0, 0.0));
	float n010 = hash31(i + vec3(0.0, 1.0, 0.0));
	float n110 = hash31(i + vec3(1.0, 1.0, 0.0));
	float n001 = hash31(i + vec3(0.0, 0.0, 1.0));
	float n101 = hash31(i + vec3(1.0, 0.0, 1.0));
	float n011 = hash31(i + vec3(0.0, 1.0, 1.0));
	float n111 = hash31(i + vec3(1.0, 1.0, 1.0));

	float nx00 = mix(n000, n100, u.x);
	float nx10 = mix(n010, n110, u.x);
	float nx01 = mix(n001, n101, u.x);
	float nx11 = mix(n011, n111, u.x);

	float nxy0 = mix(nx00, nx10, u.y);
	float nxy1 = mix(nx01, nx11, u.y);
	return mix(nxy0, nxy1, u.z);
}

float fbm3d_fast(vec3 p) {
	float n = noise3d(p) * 0.65;
	n += noise3d(p * 2.13 + vec3(4.1, 7.7, 2.9)) * 0.35;
	return n;
}

void vertex() {
	v_local_pos = VERTEX;
	float t = TIME * billow_speed;
	vec3 sample_p = VERTEX * noise_scale + vec3(phase_offset, -t * 0.85, phase_offset * 0.7);
	float billow = fbm3d_fast(sample_p);
	v_vert_billow = billow;
	VERTEX += NORMAL * ((billow - 0.48) * displace_amount);
}

void fragment() {
	// Soft Fresnel edge-fading so overlapping puffs dissolve smoothly at grazing angles
	float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(ndotv, edge_softness);

	// Procedural 3D billowing turbulence scrolling upward to break up spherical silhouette
	float t = TIME * billow_speed;
	vec3 drift = vec3(sin(t * 0.4 + phase_offset) * 0.35, -t * 0.85, cos(t * 0.35 + phase_offset) * 0.35);
	float billow_n = fbm3d_fast(v_local_pos * (noise_scale * 1.25) + drift + vec3(phase_offset));
	float wisps = smoothstep(0.14, 0.86, billow_n * 0.76 + v_vert_billow * 0.38);

	// Soft camera near-fade so walking inside smoke never clips abruptly
	float cam_fade = smoothstep(0.32, 1.35, length(VERTEX));

	// Turbulent edge erosion: dissolves outer grazing wisps naturally (zero oval ball outline)
	float density = smoothstep(0.06, 0.82, fresnel * mix(0.42, 1.48, wisps));
	float final_alpha = clamp(density * opacity * smoke_color.a * cam_fade, 0.0, 1.0);

	// Volumetric self-shadowing look: sunlit top-billow lift + dense shadowed inner pockets
	float top_lift = clamp(v_local_pos.y * 0.68 + 0.52, 0.0, 1.0);
	vec3 shaded_smoke = mix(smoke_color.rgb * 0.58, smoke_color.rgb * 1.18, wisps * 0.58 + top_lift * 0.42);

	ALBEDO = shaded_smoke;
	ROUGHNESS = 0.96;
	METALLIC = 0.0;
	SPECULAR = 0.04;

	// HDR fireball incandescent core & glowing ember veins when emission_strength > 0
	if (emission_strength > 0.001) {
		float core_heat = pow(ndotv, 0.85) * mix(0.38, 1.55, wisps);
		vec3 hot_tint = mix(emission_color.rgb, vec3(1.0, 0.92, 0.68), clamp(core_heat * 0.45, 0.0, 0.65));
		EMISSION = hot_tint * emission_strength * core_heat;
	} else {
		EMISSION = vec3(0.0);
	}

	ALPHA = final_alpha;
}
