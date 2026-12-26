shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

uniform vec4 deep_color : source_color = vec4(0.02, 0.24, 0.46, 0.84);
uniform vec4 shallow_color : source_color = vec4(0.06, 0.56, 0.82, 0.68);
uniform vec4 foam_color : source_color = vec4(0.88, 0.97, 1.0, 0.90);
uniform float wave_height = 0.085;
uniform float wave_speed = 1.65;
uniform vec2 pool_half_size = vec2(13.0, 8.0);

varying vec3 v_world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float caustic_pattern(vec2 uv, float t) {
	float n1 = noise2(uv * 0.9 + vec2(t * 0.35, t * 0.22));
	float n2 = noise2(uv * 1.4 - vec2(t * 0.28, -t * 0.31));
	float c = abs(n1 - n2);
	return smoothstep(0.28, 0.02, c);
}

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float w1 = sin(wp.x * 0.85 + TIME * wave_speed) * cos(wp.z * 0.65 + TIME * wave_speed * 0.8);
	float w2 = sin((wp.x * 0.45 - wp.z * 0.95) * 1.35 + TIME * wave_speed * 1.25);
	float w3 = sin((wp.x + wp.z) * 1.9 - TIME * wave_speed * 1.55) * 0.35;
	float h = (w1 * 0.5 + w2 * 0.35 + w3 * 0.25) * wave_height;
	VERTEX.y += h;

	// Normale approssimata per riflessi solari realistici sulle increspature
	float dx = cos(wp.x * 0.85 + TIME * wave_speed) * 0.85 * wave_height * 0.65;
	float dz = -sin(wp.z * 0.65 + TIME * wave_speed * 0.8) * 0.65 * wave_height * 0.65;
	NORMAL = normalize(vec3(-dx, 1.0, -dz));

	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndv, 3.2);

	float edge_x = pool_half_size.x - abs(v_world_pos.x);
	float edge_z = pool_half_size.y - abs(v_world_pos.z);
	float edge_dist = min(edge_x, edge_z);
	float edge_foam = smoothstep(0.55, 0.0, edge_dist);

	float c = caustic_pattern(v_world_pos.xz, TIME);
	vec3 water_col = mix(deep_color.rgb, shallow_color.rgb, fresnel * 0.72 + c * 0.28);

	// Scintillio schiuma morbida sulle creste delle onde
	float crest_foam = smoothstep(wave_height * 0.52, wave_height * 0.98, v_world_pos.y) * 0.32;
	float foam = clamp(edge_foam * 0.65 + crest_foam, 0.0, 1.0);

	ALBEDO = mix(water_col, foam_color.rgb, foam);
	ALPHA = mix(deep_color.a, 0.96, fresnel * 0.55 + foam * 0.5);
	ROUGHNESS = mix(0.07, 0.42, foam);
	METALLIC = mix(0.18, 0.0, foam);
	SPECULAR = 0.75;
	EMISSION = vec3(0.04, 0.20, 0.32) * c * 0.42;
}
