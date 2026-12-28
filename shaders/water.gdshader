shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

uniform vec4 shallow_color : source_color = vec4(0.08, 0.64, 0.84, 0.60);
uniform vec4 deep_color : source_color = vec4(0.015, 0.22, 0.48, 0.86);
uniform vec4 sky_reflect_color : source_color = vec4(0.56, 0.80, 0.96, 1.0);
uniform vec4 foam_color : source_color = vec4(0.92, 0.98, 1.0, 0.94);
uniform vec2 pool_half_size = vec2(16.0, 10.0);
uniform float wave_speed = 1.65;
uniform float wave_amp = 0.068;

varying vec3 v_world_pos;
varying float v_crest;

// Onda Gerstner analitica singola (super-leggera per WebGL2)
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

	disp += gerstner_offset(wp.xz, normalize(vec2(0.86, 0.51)), 0.72, wave_amp * 0.62, 0.35, wave_speed, TIME, t, b);
	disp += gerstner_offset(wp.xz, normalize(vec2(-0.42, 0.91)), 1.18, wave_amp * 0.42, 0.28, wave_speed * 1.28, TIME, t, b);
	disp += gerstner_offset(wp.xz, normalize(vec2(0.24, -0.97)), 1.92, wave_amp * 0.22, 0.20, wave_speed * 1.62, TIME, t, b);

	VERTEX += disp;
	NORMAL = normalize(cross(b, t));
	v_crest = clamp((disp.y / max(0.001, wave_amp)) * 0.5 + 0.5, 0.0, 1.0);
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Dual Scrolling Analytic Normal Perturbation (micro-increspature leggere senza texture loop!)
	vec2 p = v_world_pos.xz;
	float r1x = cos(p.x * 2.8 + p.y * 1.9 + TIME * 1.9) * 0.085;
	float r1z = sin(p.x * 1.7 - p.y * 2.9 + TIME * 1.7) * 0.085;
	float r2x = cos(p.x * 4.7 - p.y * 3.8 - TIME * 2.4) * 0.045;
	float r2z = sin(p.x * 3.5 + p.y * 4.4 - TIME * 2.1) * 0.045;
	vec3 n = normalize(vec3(NORMAL.x + r1x + r2x, NORMAL.y, NORMAL.z + r1z + r2z));
	vec3 view_dir = normalize(VIEW);

	// Schlick Fresnel Reflectance (F0 = 0.02 per acqua)
	float ndv = clamp(dot(n, view_dir), 0.0, 1.0);
	float fresnel = 0.02 + 0.98 * pow(1.0 - ndv, 4.0);

	// Assorbimento cromatico tipo Beer-Lambert (bordo turchese -> centro blu olimpico profondo)
	float edge_x = pool_half_size.x - abs(p.x);
	float edge_z = pool_half_size.y - abs(p.y);
	float edge_dist = min(edge_x, edge_z);
	float depth_factor = clamp(1.0 - exp(-edge_dist * 0.42), 0.0, 1.0);
	vec3 water_base = mix(shallow_color.rgb, deep_color.rgb, depth_factor);

	// Caustiche animate a doppio strato (analitiche, zero noise loops)
	float c1 = sin(p.x * 1.65 + TIME * 1.35) * cos(p.y * 1.85 - TIME * 1.10);
	float c2 = cos((p.x * 0.8 - p.y * 1.2) * 1.75 + TIME * 1.55);
	float caustic = smoothstep(0.28, 0.96, abs(c1 + c2) * 0.56);
	water_base += vec3(0.10, 0.28, 0.34) * caustic * (1.0 - depth_factor * 0.45);

	// Foam Mask morbida: bordi vasca + linee corsia z=±8 + creste Gerstner
	float wall_foam = smoothstep(0.48, 0.0, edge_dist);
	float lane_rope_foam = smoothstep(0.32, 0.0, abs(abs(p.y) - 8.0)) * 0.42;
	float crest_foam = smoothstep(0.76, 0.97, v_crest) * 0.28;
	float foam = clamp(wall_foam * 0.62 + lane_rope_foam + crest_foam, 0.0, 1.0);

	// Miscela finale con riflesso cielo (IBL / Fresnel)
	vec3 final_col = mix(water_base, sky_reflect_color.rgb, clamp(fresnel * 0.68, 0.0, 0.72));
	final_col = mix(final_col, foam_color.rgb, foam);

	ALBEDO = final_col;
	ALPHA = clamp(mix(shallow_color.a, deep_color.a, depth_factor) + fresnel * 0.22 + foam * 0.35, 0.58, 0.96);
	ROUGHNESS = mix(0.055, 0.48, foam);
	METALLIC = mix(0.14, 0.0, foam);
	SPECULAR = 0.85;
	EMISSION = vec3(0.03, 0.14, 0.22) * caustic * 0.35;
}
