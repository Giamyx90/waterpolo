shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

uniform vec4 shallow_color : source_color = vec4(0.04, 0.44, 0.72, 0.62);
uniform vec4 deep_color : source_color = vec4(0.008, 0.14, 0.36, 0.86);
uniform vec4 sky_reflect_color : source_color = vec4(0.36, 0.64, 0.88, 1.0);
uniform vec4 foam_color : source_color = vec4(0.92, 0.96, 1.0, 0.92);
uniform vec2 pool_half_size = vec2(16.0, 10.0);
uniform float wave_speed = 1.65;
uniform float wave_amp = 0.062;

uniform sampler2D normal_map_a : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D normal_map_b : hint_normal, repeat_enable, filter_linear_mipmap;
uniform float normal_strength = 0.42;
uniform float uv_scale_a = 0.19;
uniform float uv_scale_b = 0.31;

varying vec3 v_world_pos;
varying float v_crest;

vec3 gerstner_offset(vec2 p, vec2 dir, float freq, float amp, float steep, float spd, float t, inout vec3 tangent, inout vec3 binormal) {
	float phase = dot(dir, p) * freq + t * spd;
	float s = sin(phase);
	float c = cos(phase);
	tangent += vec3(
		-dir.x * dir.x * steep * amp * freq * s,
		dir.x * amp * freq * c,
		-dir.x * dir.y * steep * amp * freq * s
	);
	binormal += vec3(
		-dir.x * dir.y * steep * amp * freq * s,
		dir.y * amp * freq * c,
		-dir.y * dir.y * steep * amp * freq * s
	);
	return vec3(dir.x * steep * amp * c, amp * s, dir.y * steep * amp * c);
}

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 t = vec3(1.0, 0.0, 0.0);
	vec3 b = vec3(0.0, 0.0, 1.0);
	vec3 disp = vec3(0.0);

	disp += gerstner_offset(wp.xz, normalize(vec2(0.86, 0.51)), 0.72, wave_amp * 0.62, 0.36, wave_speed, TIME, t, b);
	disp += gerstner_offset(wp.xz, normalize(vec2(-0.42, 0.91)), 1.18, wave_amp * 0.42, 0.28, wave_speed * 1.28, TIME, t, b);
	disp += gerstner_offset(wp.xz, normalize(vec2(0.24, -0.97)), 1.92, wave_amp * 0.22, 0.20, wave_speed * 1.62, TIME, t, b);

	VERTEX += disp;
	NORMAL = normalize(cross(b, t));
	v_crest = clamp((disp.y / max(0.001, wave_amp)) * 0.5 + 0.5, 0.0, 1.0);
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = v_world_pos.xz;

	// Dual scrolling REAL seamless normal maps
	vec2 uv_a = p * uv_scale_a + vec2(TIME * 0.042, TIME * 0.028);
	vec2 uv_b = p * uv_scale_b + vec2(-TIME * 0.036, TIME * 0.048);
	vec3 na = texture(normal_map_a, uv_a).rgb * 2.0 - 1.0;
	vec3 nb = texture(normal_map_b, uv_b).rgb * 2.0 - 1.0;
	vec3 n_detail = normalize(vec3((na.xy + nb.xy) * normal_strength, 1.0));
	vec3 n = normalize(vec3(NORMAL.x + n_detail.x, NORMAL.y, NORMAL.z + n_detail.y));
	NORMAL = n;
	vec3 view_dir = normalize(VIEW);

	// Schlick Fresnel Reflectance (F0 = 0.02 for water)
	float ndv = clamp(dot(n, view_dir), 0.0, 1.0);
	float fresnel = 0.02 + 0.98 * pow(1.0 - ndv, 4.2);

	// Beer-Lambert chromatic absorption (shallow turquoise -> deep Olympic blue)
	float edge_x = pool_half_size.x - abs(p.x);
	float edge_z = pool_half_size.y - abs(p.y);
	float edge_dist = min(edge_x, edge_z);
	float depth_factor = clamp(1.0 - exp(-edge_dist * 0.44), 0.0, 1.0);
	vec3 water_base = mix(shallow_color.rgb, deep_color.rgb, depth_factor);

	// Caustics driven by scrolling normal interference
	float caustic = smoothstep(0.18, 0.72, length(na.xy - nb.xy) * 0.92);
	water_base += vec3(0.08, 0.28, 0.36) * caustic * (1.0 - depth_factor * 0.40);

	// Soft Foam Mask: basin walls, lane ropes (z = ±8), and Gerstner crests
	float wall_foam = smoothstep(0.52, 0.0, edge_dist);
	float lane_rope_foam = smoothstep(0.30, 0.0, abs(abs(p.y) - 8.0)) * 0.46;
	float crest_foam = smoothstep(0.75, 0.97, v_crest) * 0.26;
	float foam_breakup = 0.70 + 0.30 * clamp(na.x + nb.y, -1.0, 1.0);
	float foam = clamp((wall_foam * 0.65 + lane_rope_foam + crest_foam) * foam_breakup, 0.0, 1.0);

	vec3 final_col = mix(water_base, sky_reflect_color.rgb, clamp(fresnel * 0.48, 0.0, 0.56));
	final_col = mix(final_col, foam_color.rgb, foam);

	ALBEDO = final_col;
	ALPHA = clamp(mix(shallow_color.a, deep_color.a, depth_factor) + fresnel * 0.20 + foam * 0.34, 0.58, 0.95);
	ROUGHNESS = mix(0.05, 0.50, foam);
	METALLIC = mix(0.14, 0.0, foam);
	SPECULAR = 0.78;
	EMISSION = vec3(0.015, 0.08, 0.14) * caustic * 0.22;
}
