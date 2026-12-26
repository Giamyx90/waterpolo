shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

uniform vec4 deep_color : source_color = vec4(0.02, 0.28, 0.54, 0.80);
uniform vec4 shallow_color : source_color = vec4(0.08, 0.62, 0.88, 0.64);
uniform vec4 foam_color : source_color = vec4(0.90, 0.98, 1.0, 0.92);
uniform float wave_height = 0.075;
uniform float wave_speed = 1.85;
uniform vec2 pool_half_size = vec2(13.0, 8.0);

varying vec3 v_world_pos;
varying float v_wave;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float w1 = sin(wp.x * 0.9 + TIME * wave_speed) * cos(wp.z * 0.7 + TIME * wave_speed * 0.8);
	float w2 = sin((wp.x * 0.5 - wp.z * 1.0) * 1.3 + TIME * wave_speed * 1.2);
	float h = (w1 * 0.6 + w2 * 0.4) * wave_height;
	VERTEX.y += h;
	v_wave = w1 * 0.5 + 0.5;

	float dx = cos(wp.x * 0.9 + TIME * wave_speed) * wave_height * 0.55;
	float dz = -sin(wp.z * 0.7 + TIME * wave_speed * 0.8) * wave_height * 0.55;
	NORMAL = normalize(vec3(-dx, 1.0, -dz));

	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndv, 2.8);

	float edge_x = pool_half_size.x - abs(v_world_pos.x);
	float edge_z = pool_half_size.y - abs(v_world_pos.z);
	float edge_foam = smoothstep(0.50, 0.0, min(edge_x, edge_z));

	// Caustiche analitiche super-veloci (zero noise loops per WebGL2 60fps!)
	float c1 = sin(v_world_pos.x * 1.7 + TIME * 1.4) * sin(v_world_pos.z * 1.9 - TIME * 1.1);
	float c2 = cos((v_world_pos.x - v_world_pos.z) * 1.4 + TIME * 1.3);
	float caustic = smoothstep(0.35, 0.95, abs(c1 + c2) * 0.5);

	vec3 water_col = mix(deep_color.rgb, shallow_color.rgb, fresnel * 0.65 + caustic * 0.30 + v_wave * 0.10);
	float foam = clamp(edge_foam * 0.55 + smoothstep(0.84, 0.98, v_wave) * 0.22, 0.0, 1.0);

	ALBEDO = mix(water_col, foam_color.rgb, foam);
	ALPHA = mix(deep_color.a, 0.94, fresnel * 0.45 + foam * 0.45);
	ROUGHNESS = mix(0.08, 0.45, foam);
	METALLIC = 0.12;
	SPECULAR = 0.7;
}
