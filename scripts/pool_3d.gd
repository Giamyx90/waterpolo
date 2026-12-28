class_name Pool3D
extends Node3D

var water_mesh: MeshInstance3D
var highlight_2m_left: MeshInstance3D
var highlight_2m_right: MeshInstance3D
var highlight_5m_left: MeshInstance3D
var highlight_5m_right: MeshInstance3D
var net_left: Node3D
var net_right: Node3D

var _env: Environment
var _key_light: DirectionalLight3D
var _ripple_left: float = 0.0
var _ripple_right: float = 0.0
var _crowd_node: Node3D
var _crowd_cheer: float = 0.0
var _time: float = 0.0

# Physical 3D Scoreboards & Shot Clocks
var _shot_clock_left_lbl: Label3D
var _shot_clock_right_lbl: Label3D
var _jumbo_score_lbl: Label3D
var _jumbo_clock_lbl: Label3D

func _ready() -> void:
	_build_environment()
	_build_basin()
	_build_water()
	_build_deck_and_stadium()
	_build_roof_and_trusses()
	_build_poolside_equipment()
	_build_markings_and_buoys()
	_build_goals()
	_build_zone_highlights()
	_build_reflection_probe()
	apply_graphics_profile(false)

func trigger_net_ripple(side: int) -> void:
	if side < 0:
		_ripple_left = 1.0
	else:
		_ripple_right = 1.0
	_crowd_cheer = 2.8

func set_zone_highlights(h2m: int, h5m: int) -> void:
	highlight_2m_left.visible = (h2m < 0)
	highlight_2m_right.visible = (h2m > 0)
	highlight_5m_left.visible = (h5m < 0)
	highlight_5m_right.visible = (h5m > 0)

func update_scoreboard(blue_score: int, red_score: int, clock_text: String, shot_clock: float) -> void:
	var sc_int := int(ceilf(maxf(0.0, shot_clock)))
	var sc_txt := "%02d" % sc_int
	var sc_col := Color(1.0, 0.24, 0.18) if shot_clock <= 5.0 else Color(1.0, 0.78, 0.18)
	if _shot_clock_left_lbl != null:
		_shot_clock_left_lbl.text = sc_txt
		_shot_clock_left_lbl.modulate = sc_col
	if _shot_clock_right_lbl != null:
		_shot_clock_right_lbl.text = sc_txt
		_shot_clock_right_lbl.modulate = sc_col
	if _jumbo_score_lbl != null:
		_jumbo_score_lbl.text = "%d  -  %d" % [blue_score, red_score]
	if _jumbo_clock_lbl != null:
		_jumbo_clock_lbl.text = clock_text

func apply_graphics_profile(ultra: bool) -> void:
	if _env == null:
		return
	if ultra:
		_env.glow_enabled = true
		_env.glow_intensity = 0.38
		_env.glow_bloom = 0.14
		_env.glow_hdr_threshold = 1.2
		_env.fog_density = 0.0062
		_env.adjustment_contrast = 1.12
		_env.adjustment_saturation = 1.14
		_env.tonemap_exposure = 0.90
		if _key_light != null:
			_key_light.shadow_enabled = true
			_key_light.shadow_opacity = 0.48
	else:
		_env.glow_enabled = false
		_env.fog_density = 0.0048
		_env.adjustment_contrast = 1.08
		_env.adjustment_saturation = 1.10
		_env.tonemap_exposure = 0.86
		if _key_light != null:
			_key_light.shadow_enabled = false

func _process(delta: float) -> void:
	_time += delta
	_ripple_left = maxf(0.0, _ripple_left - delta * 1.4)
	_ripple_right = maxf(0.0, _ripple_right - delta * 1.4)
	if net_left != null:
		var bulge_l := absf(sin(_time * 18.0)) * _ripple_left * 0.48 + _ripple_left * 0.28
		net_left.scale.x = 1.0 + bulge_l
		net_left.position.x = (-13.0 - GameConstants.GOAL_DEPTH * 0.5) - bulge_l * 0.42
	if net_right != null:
		var bulge_r := absf(sin(_time * 18.0)) * _ripple_right * 0.48 + _ripple_right * 0.28
		net_right.scale.x = 1.0 + bulge_r
		net_right.position.x = (13.0 + GameConstants.GOAL_DEPTH * 0.5) + bulge_r * 0.42
	_crowd_cheer = maxf(0.0, _crowd_cheer - delta)
	if _crowd_node != null:
		var bounce := absf(sin(_time * (12.0 if _crowd_cheer > 0.0 else 1.8))) * (0.24 if _crowd_cheer > 0.0 else 0.025)
		_crowd_node.position.y = bounce

func _build_environment() -> void:
	_env = Environment.new()
	var sky := Sky.new()
	var hdr_tex := load("res://assets/hdr/indoor_pool_1k.hdr") as Texture2D
	if hdr_tex != null:
		var p_sky := PanoramaSkyMaterial.new()
		p_sky.panorama = hdr_tex
		p_sky.energy_multiplier = 0.56
		sky.sky_material = p_sky
	else:
		var sky_mat := ProceduralSkyMaterial.new()
		sky_mat.sky_top_color = Color(0.08, 0.24, 0.52)
		sky_mat.sky_horizon_color = Color(0.48, 0.72, 0.88)
		sky.sky_material = sky_mat

	_env.background_mode = Environment.BG_SKY
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env.ambient_light_energy = 0.42
	_env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY

	_env.tonemap_mode = Environment.TONE_MAPPER_ACES
	_env.tonemap_exposure = 0.86
	_env.adjustment_enabled = true
	_env.adjustment_contrast = 1.08
	_env.adjustment_saturation = 1.10
	_env.adjustment_brightness = 0.98

	_env.fog_enabled = true
	_env.fog_light_color = Color(0.28, 0.46, 0.66)
	_env.fog_density = 0.0048
	_env.fog_sky_affect = 0.14

	var we := WorldEnvironment.new()
	we.environment = _env
	add_child(we)

	# Illuminazione stadio a 3 punti bilanciata (zero bruciature sulle pelli e sui bordi!)
	_key_light = DirectionalLight3D.new()
	_key_light.rotation_degrees = Vector3(-54.0, -32.0, 0.0)
	_key_light.light_color = Color(1.0, 0.95, 0.88)
	_key_light.light_energy = 1.08
	_key_light.shadow_enabled = false
	add_child(_key_light)

	var fill_light := DirectionalLight3D.new()
	fill_light.rotation_degrees = Vector3(-34.0, 148.0, 0.0)
	fill_light.light_color = Color(0.48, 0.72, 0.96)
	fill_light.light_energy = 0.34
	add_child(fill_light)

	var rim_light := DirectionalLight3D.new()
	rim_light.rotation_degrees = Vector3(-18.0, 178.0, 0.0)
	rim_light.light_color = Color(0.84, 0.92, 1.0)
	rim_light.light_energy = 0.40
	add_child(rim_light)

func _build_reflection_probe() -> void:
	var rp := ReflectionProbe.new()
	rp.position = Vector3(0.0, 3.8, 0.0)
	rp.size = Vector3(44.0, 14.0, 32.0)
	rp.box_projection = true
	rp.intensity = 0.48
	rp.update_mode = ReflectionProbe.UPDATE_ONCE
	add_child(rp)

func _build_basin() -> void:
	var bw := GameConstants.BASIN_HALF_W * 2.0
	var bh := GameConstants.BASIN_HALF_H * 2.0

	var tile_mat := StandardMaterial3D.new()
	tile_mat.albedo_color = Color(0.24, 0.68, 0.90)
	tile_mat.albedo_texture = load("res://assets/pbr/tiles_diff.jpg") as Texture2D
	tile_mat.normal_enabled = true
	tile_mat.normal_texture = load("res://assets/pbr/tiles_nor.jpg") as Texture2D
	tile_mat.normal_scale = 0.85
	tile_mat.roughness_texture = load("res://assets/pbr/tiles_rough.jpg") as Texture2D
	tile_mat.uv1_scale = Vector3(14.0, 9.0, 1.0)

	add_child(_make_box(Vector3(bw, 0.4, bh), Vector3(0.0, -GameConstants.POOL_DEPTH - 0.2, 0.0), tile_mat, false))

	var wall_mat := StandardMaterial3D.new()
	wall_mat.albedo_color = Color(0.32, 0.72, 0.90)
	wall_mat.albedo_texture = load("res://assets/pbr/tiles_diff.jpg") as Texture2D
	wall_mat.normal_enabled = true
	wall_mat.normal_texture = load("res://assets/pbr/tiles_nor.jpg") as Texture2D
	wall_mat.roughness = 0.28
	wall_mat.uv1_scale = Vector3(12.0, 1.5, 1.0)

	add_child(_make_box(Vector3(bw + 0.6, GameConstants.POOL_DEPTH + 0.3, 0.4), Vector3(0.0, -GameConstants.POOL_DEPTH * 0.5, -GameConstants.BASIN_HALF_H - 0.2), wall_mat, false))
	add_child(_make_box(Vector3(bw + 0.6, GameConstants.POOL_DEPTH + 0.3, 0.4), Vector3(0.0, -GameConstants.POOL_DEPTH * 0.5, GameConstants.BASIN_HALF_H + 0.2), wall_mat, false))
	add_child(_make_box(Vector3(0.4, GameConstants.POOL_DEPTH + 0.3, bh + 0.8), Vector3(-GameConstants.BASIN_HALF_W - 0.2, -GameConstants.POOL_DEPTH * 0.5, 0.0), wall_mat, false))
	add_child(_make_box(Vector3(0.4, GameConstants.POOL_DEPTH + 0.3, bh + 0.8), Vector3(GameConstants.BASIN_HALF_W + 0.2, -GameConstants.POOL_DEPTH * 0.5, 0.0), wall_mat, false))

	# Corsie blu scure sul fondo della vasca olimpica
	var lane_mat := StandardMaterial3D.new()
	lane_mat.albedo_color = Color(0.02, 0.14, 0.34)
	for z_off in [-6.0, -3.0, 0.0, 3.0, 6.0]:
		add_child(_make_box(Vector3(28.0, 0.04, 0.28), Vector3(0.0, -GameConstants.POOL_DEPTH + 0.02, z_off), lane_mat, false))

func _build_water() -> void:
	var pm := PlaneMesh.new()
	pm.size = Vector2(GameConstants.BASIN_HALF_W * 2.0, GameConstants.BASIN_HALF_H * 2.0)
	pm.subdivide_width = 28
	pm.subdivide_depth = 18

	water_mesh = MeshInstance3D.new()
	water_mesh.mesh = pm
	water_mesh.position = Vector3(0.0, 0.0, 0.0)
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/water.gdshader")
	sm.set_shader_parameter("pool_half_size", Vector2(GameConstants.BASIN_HALF_W, GameConstants.BASIN_HALF_H))
	sm.set_shader_parameter("normal_map_a", load("res://assets/textures/water_normal_a.png"))
	sm.set_shader_parameter("normal_map_b", load("res://assets/textures/water_normal_b.png"))
	water_mesh.material_override = sm
	water_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water_mesh)

func _build_deck_and_stadium() -> void:
	var deck_mat := StandardMaterial3D.new()
	deck_mat.albedo_color = Color(0.82, 0.86, 0.90)
	deck_mat.albedo_texture = load("res://assets/pbr/deck_diff.jpg") as Texture2D
	deck_mat.normal_enabled = true
	deck_mat.normal_texture = load("res://assets/pbr/deck_nor.jpg") as Texture2D
	deck_mat.normal_scale = 0.72
	deck_mat.roughness_texture = load("res://assets/pbr/deck_rough.jpg") as Texture2D
	deck_mat.clearcoat_enabled = true
	deck_mat.clearcoat = 0.30 # Effetto bordo bagnato realistico
	deck_mat.clearcoat_roughness = 0.22
	deck_mat.uv1_scale = Vector3(12.0, 3.0, 1.0)

	var bw := GameConstants.BASIN_HALF_W
	var bh := GameConstants.BASIN_HALF_H

	# Bordo piscina esterno alla vasca 32x20m (zero gradini dentro le porte!)
	add_child(_make_box(Vector3(48.0, 0.35, 6.2), Vector3(0.0, -0.02, -bh - 3.1), deck_mat))
	add_child(_make_box(Vector3(48.0, 0.35, 6.2), Vector3(0.0, -0.02, bh + 3.1), deck_mat))
	add_child(_make_box(Vector3(8.2, 0.35, bh * 2.0 + 0.4), Vector3(-bw - 4.1, -0.02, 0.0), deck_mat))
	add_child(_make_box(Vector3(8.2, 0.35, bh * 2.0 + 0.4), Vector3(bw + 4.1, -0.02, 0.0), deck_mat))

	# Bordo in marmo bianco perimetrale
	var coping_mat := StandardMaterial3D.new()
	coping_mat.albedo_color = Color(0.92, 0.94, 0.96)
	coping_mat.roughness = 0.38
	add_child(_make_box(Vector3(bw * 2.0 + 1.1, 0.14, 0.55), Vector3(0.0, 0.18, -bh - 0.25), coping_mat))
	add_child(_make_box(Vector3(bw * 2.0 + 1.1, 0.14, 0.55), Vector3(0.0, 0.18, bh + 0.25), coping_mat))
	add_child(_make_box(Vector3(0.55, 0.14, bh * 2.0 + 0.6), Vector3(-bw - 0.25, 0.18, 0.0), coping_mat))
	add_child(_make_box(Vector3(0.55, 0.14, bh * 2.0 + 0.6), Vector3(bw + 0.25, 0.18, 0.0), coping_mat))

	# Pozzetti espulsioni World Aquatics IN ACQUA tra corsia esterna (z=-8) e bordo (z=-10)
	var blue_box := StandardMaterial3D.new()
	blue_box.albedo_color = Color(0.09, 0.52, 0.96, 0.40)
	blue_box.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	add_child(_make_box(Vector3(2.8, 0.03, 1.9), Vector3(-11.6, 0.09, -9.0), blue_box, false))
	var red_box := StandardMaterial3D.new()
	red_box.albedo_color = Color(0.92, 0.20, 0.20, 0.40)
	red_box.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	add_child(_make_box(Vector3(2.8, 0.03, 1.9), Vector3(11.6, 0.09, -9.0), red_box, false))
	var mark_red := StandardMaterial3D.new()
	mark_red.albedo_color = Color(0.95, 0.16, 0.16)
	add_child(_make_box(Vector3(0.12, 0.10, 2.0), Vector3(-10.2, 0.09, -9.0), mark_red, false))
	add_child(_make_box(Vector3(0.12, 0.10, 2.0), Vector3(10.2, 0.09, -9.0), mark_red, false))

	# Materiale cemento architettonico arena chiusa
	var conc_mat := StandardMaterial3D.new()
	conc_mat.albedo_color = Color(0.26, 0.31, 0.38)
	conc_mat.albedo_texture = load("res://assets/pbr/deck_diff.jpg") as Texture2D
	conc_mat.normal_enabled = true
	conc_mat.normal_texture = load("res://assets/pbr/deck_nor.jpg") as Texture2D
	conc_mat.roughness = 0.82
	conc_mat.uv1_scale = Vector3(8.0, 2.0, 1.0)

	# Muri perimetrali dell'arena olimpica (niente vuoto intorno!)
	var arena_wall_mat := StandardMaterial3D.new()
	arena_wall_mat.albedo_color = Color(0.14, 0.20, 0.30)
	arena_wall_mat.roughness = 0.72
	add_child(_make_box(Vector3(54.0, 13.5, 0.8), Vector3(0.0, 6.75, -24.8), arena_wall_mat, false))
	add_child(_make_box(Vector3(54.0, 4.2, 0.8), Vector3(0.0, 2.1, 17.5), arena_wall_mat, false)) # Lato camera basso per non ostruire!
	add_child(_make_box(Vector3(0.8, 13.5, 43.0), Vector3(-24.2, 6.75, -3.5), arena_wall_mat, false))
	add_child(_make_box(Vector3(0.8, 13.5, 43.0), Vector3(24.2, 6.75, -3.5), arena_wall_mat, false))

	# Tribune olimpiche nord (dietro il bordo lontano) + tribune laterali est/ovest
	var seat_cols := [
		Color(0.09, 0.38, 0.74),
		Color(0.14, 0.48, 0.82),
		Color(0.84, 0.90, 0.96),
		Color(0.09, 0.32, 0.64),
		Color(0.86, 0.24, 0.22),
	]
	_crowd_node = Node3D.new()
	add_child(_crowd_node)

	var crowd_tex := load("res://assets/textures/crowd_row.png") as Texture2D
	var crowd_mat := StandardMaterial3D.new()
	crowd_mat.albedo_color = Color(0.66, 0.70, 0.76) # Leggermente piu' in ombra rispetto al campo illuminato!
	crowd_mat.albedo_texture = crowd_tex
	crowd_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	crowd_mat.alpha_scissor_threshold = 0.38
	crowd_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	crowd_mat.roughness = 0.88
	crowd_mat.uv1_scale = Vector3(2.8, 1.0, 1.0)

	var crowd_mat_side := crowd_mat.duplicate() as StandardMaterial3D
	crowd_mat_side.uv1_scale = Vector3(1.6, 1.0, 1.0)

	for step in range(5):
		var y := 0.75 + step * 1.12
		var z := -16.4 - step * 1.68
		add_child(_make_box(Vector3(47.0, 1.0, 1.7), Vector3(0.0, y, z), conc_mat, false))
		var sm := StandardMaterial3D.new()
		sm.albedo_color = seat_cols[step % seat_cols.size()]
		sm.roughness = 0.52
		add_child(_make_box(Vector3(45.5, 0.16, 1.08), Vector3(0.0, y + 0.54, z + 0.10), sm, false))

		# Billboard crowd row proporzionato a scala umana reale
		var cm := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(44.0, 1.38)
		cm.mesh = qm
		cm.material_override = crowd_mat
		cm.position = Vector3(0.0, y + 1.18, z + 0.15)
		cm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_crowd_node.add_child(cm)

	# Gradoni laterali ovest ed est dietro le porte
	for side in [-1.0, 1.0]:
		for step in range(3):
			var sy := 0.9 + step * 1.15
			var sx: float = float(side) * (20.4 + step * 1.45)
			add_child(_make_box(Vector3(1.5, 1.0, 26.0), Vector3(sx, sy, -2.2), conc_mat, false))
			var sm_e := StandardMaterial3D.new()
			sm_e.albedo_color = seat_cols[(step + 1) % seat_cols.size()]
			sm_e.roughness = 0.52
			add_child(_make_box(Vector3(1.0, 0.16, 25.0), Vector3(sx - side * 0.1, sy + 0.54, -2.2), sm_e, false))

			var cm_e := MeshInstance3D.new()
			var qm_e := QuadMesh.new()
			qm_e.size = Vector2(24.0, 1.32)
			cm_e.mesh = qm_e
			cm_e.material_override = crowd_mat_side
			cm_e.position = Vector3(sx - side * 0.18, sy + 1.16, -2.2)
			cm_e.rotation_degrees = Vector3(0.0, 90.0 if side < 0.0 else -90.0, 0.0)
			cm_e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_crowd_node.add_child(cm_e)

	# Pareti LED ad alta risoluzione con texture World Championship
	var led_tex := load("res://assets/textures/led_banner.png") as Texture2D
	var banner_mat := StandardMaterial3D.new()
	banner_mat.albedo_texture = led_tex
	banner_mat.emission_enabled = true
	banner_mat.emission_texture = led_tex
	banner_mat.emission_energy_multiplier = 0.72
	banner_mat.roughness = 0.25
	banner_mat.uv1_scale = Vector3(2.5, 1.0, 1.0)
	add_child(_make_box(Vector3(44.0, 1.15, 0.28), Vector3(0.0, 0.65, -15.35), banner_mat, false))

	var banner_side := banner_mat.duplicate() as StandardMaterial3D
	banner_side.uv1_scale = Vector3(1.6, 1.0, 1.0)
	add_child(_make_box(Vector3(0.28, 1.15, 22.0), Vector3(-19.5, 0.65, -2.0), banner_side, false))
	add_child(_make_box(Vector3(0.28, 1.15, 22.0), Vector3(19.5, 0.65, -2.0), banner_side, false))

func _build_roof_and_trusses() -> void:
	# Tetto curvo olimpico con travature in acciaio inox (MultiMeshInstance3D!)
	var roof_mat := StandardMaterial3D.new()
	roof_mat.albedo_color = Color(0.16, 0.20, 0.28)
	roof_mat.metallic = 0.45
	roof_mat.roughness = 0.48
	add_child(_make_box(Vector3(54.0, 0.45, 44.0), Vector3(0.0, 14.2, -3.5), roof_mat, false))

	var truss_mat := StandardMaterial3D.new()
	truss_mat.albedo_color = Color(0.58, 0.64, 0.72)
	truss_mat.metallic = 0.78
	truss_mat.roughness = 0.28

	var truss_x: Array[float] = [-20.0, -13.5, -7.0, 0.0, 7.0, 13.5, 20.0]
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var bm := BoxMesh.new()
	bm.size = Vector3(0.55, 0.95, 42.0)
	mm.mesh = bm
	mm.instance_count = truss_x.size()
	for i in range(truss_x.size()):
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(truss_x[i], 13.5, -3.5)))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = truss_mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)

	# Barre LED sospese olimpiche (emettono luce per selective bloom su profilo ULTRA!)
	var lamp_mat := StandardMaterial3D.new()
	lamp_mat.albedo_color = Color(1.0, 0.98, 0.94)
	lamp_mat.emission_enabled = true
	lamp_mat.emission = Color(1.0, 0.96, 0.90)
	lamp_mat.emission_energy_multiplier = 2.6
	for lx in [-13.0, -4.5, 4.5, 13.0]:
		for lz in [-9.0, 2.0]:
			add_child(_make_box(Vector3(5.6, 0.26, 0.85), Vector3(lx, 12.6, lz), lamp_mat, false))

	# Maxischermo LED sospeso al centro dell'arena
	var jumbo_body := StandardMaterial3D.new()
	jumbo_body.albedo_color = Color(0.05, 0.08, 0.14)
	jumbo_body.metallic = 0.55
	jumbo_body.roughness = 0.30
	add_child(_make_box(Vector3(8.2, 2.5, 1.4), Vector3(0.0, 9.6, -12.5), jumbo_body, false))
	add_child(_make_box(Vector3(0.18, 4.2, 0.18), Vector3(-3.2, 11.8, -12.5), truss_mat, false))
	add_child(_make_box(Vector3(0.18, 4.2, 0.18), Vector3(3.2, 11.8, -12.5), truss_mat, false))

	var frame_led := StandardMaterial3D.new()
	frame_led.albedo_color = Color(0.10, 0.78, 1.0)
	frame_led.emission_enabled = true
	frame_led.emission = Color(0.10, 0.78, 1.0)
	frame_led.emission_energy_multiplier = 1.6
	add_child(_make_box(Vector3(8.35, 0.12, 1.48), Vector3(0.0, 10.88, -12.5), frame_led, false))
	add_child(_make_box(Vector3(8.35, 0.12, 1.48), Vector3(0.0, 8.32, -12.5), frame_led, false))

	_jumbo_score_lbl = Label3D.new()
	_jumbo_score_lbl.text = "0  -  0"
	_jumbo_score_lbl.font_size = 128
	_jumbo_score_lbl.pixel_size = 0.0085
	_jumbo_score_lbl.modulate = Color(1.0, 0.96, 0.86)
	_jumbo_score_lbl.position = Vector3(0.0, 9.95, -11.72)
	add_child(_jumbo_score_lbl)

	_jumbo_clock_lbl = Label3D.new()
	_jumbo_clock_lbl.text = "Q1  0:45"
	_jumbo_clock_lbl.font_size = 72
	_jumbo_clock_lbl.pixel_size = 0.0075
	_jumbo_clock_lbl.modulate = Color(0.32, 0.90, 1.0)
	_jumbo_clock_lbl.position = Vector3(0.0, 8.95, -11.72)
	add_child(_jumbo_clock_lbl)

func _build_poolside_equipment() -> void:
	var steel_mat := StandardMaterial3D.new()
	steel_mat.albedo_color = Color(0.76, 0.80, 0.86)
	steel_mat.metallic = 0.88
	steel_mat.roughness = 0.20

	var dark_mat := StandardMaterial3D.new()
	dark_mat.albedo_color = Color(0.08, 0.12, 0.18)
	dark_mat.roughness = 0.45

	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.68, 0.88, 1.0, 0.24)
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_mat.roughness = 0.08
	glass_mat.metallic = 0.2

	# Due veri tabelloni fisici 3D dei 30 secondi (Shot Clock) dietro entrambe le porte!
	for side in [-1.0, 1.0]:
		var cx: float = float(side) * 17.6
		var cz := -4.8
		add_child(_make_box(Vector3(0.18, 2.2, 0.18), Vector3(cx, 1.1, cz), steel_mat, false))
		add_child(_make_box(Vector3(0.32, 1.45, 2.1), Vector3(cx, 2.35, cz), dark_mat, false))
		var lbl := Label3D.new()
		lbl.text = "30"
		lbl.font_size = 152
		lbl.pixel_size = 0.0085
		lbl.modulate = Color(1.0, 0.78, 0.18)
		lbl.position = Vector3(cx - side * 0.20, 2.35, cz)
		lbl.rotation_degrees = Vector3(0.0, 90.0 if side < 0.0 else -90.0, 0.0)
		add_child(lbl)
		if side < 0.0:
			_shot_clock_left_lbl = lbl
		else:
			_shot_clock_right_lbl = lbl

		# Blocchi di partenza decorativi sui lati corti
		for bz in [-6.0, -3.0, 3.0, 6.0]:
			var bx: float = float(side) * 16.55
			add_child(_make_box(Vector3(0.68, 0.48, 0.62), Vector3(bx, 0.36, bz), steel_mat, false))
			add_child(_make_box(Vector3(0.72, 0.08, 0.66), Vector3(bx - side * 0.04, 0.62, bz), dark_mat, false))

		# Scalette in acciaio inox sul bordo vicino ai pozzetti
		for dz in [-0.28, 0.28]:
			add_child(_make_box(Vector3(0.06, 0.85, 0.06), Vector3(side * 14.5, 0.52, -10.12 + dz * 0.0), steel_mat, false))

		# Panchine coperte squadre/allenatori ai lati del tavolo giuria
		var bench_x: float = float(side) * 9.8
		add_child(_make_box(Vector3(4.8, 0.16, 1.35), Vector3(bench_x, 0.55, -13.9), dark_mat, false))
		add_child(_make_box(Vector3(4.8, 1.75, 0.12), Vector3(bench_x, 1.25, -14.55), glass_mat, false))
		add_child(_make_box(Vector3(5.0, 0.12, 1.55), Vector3(bench_x, 2.15, -13.9), dark_mat, false))

	# Tavolo giuria centrale con monitor e ringhiera in vetro temperato
	add_child(_make_box(Vector3(7.6, 0.88, 1.15), Vector3(0.0, 0.56, -13.5), dark_mat, false))
	var monitor_mat := StandardMaterial3D.new()
	monitor_mat.albedo_color = Color(0.18, 0.72, 0.96)
	monitor_mat.emission_enabled = true
	monitor_mat.emission = Color(0.12, 0.60, 0.90)
	monitor_mat.emission_energy_multiplier = 0.85
	for mx in [-2.2, 0.0, 2.2]:
		add_child(_make_box(Vector3(0.75, 0.45, 0.08), Vector3(mx, 1.24, -13.28), dark_mat, false))
		add_child(_make_box(Vector3(0.68, 0.38, 0.02), Vector3(mx, 1.24, -13.23), monitor_mat, false))
	add_child(_make_box(Vector3(42.0, 0.92, 0.08), Vector3(0.0, 0.68, -15.18), glass_mat, false))

func _build_markings_and_buoys() -> void:
	var red_mat := StandardMaterial3D.new(); red_mat.albedo_color = Color(0.95, 0.16, 0.16)
	var yellow_mat := StandardMaterial3D.new(); yellow_mat.albedo_color = Color(1.0, 0.86, 0.12)
	var white_mat := StandardMaterial3D.new(); white_mat.albedo_color = Color(0.96, 0.98, 1.0)

	var marks := [
		[-13.0, white_mat],
		[13.0, white_mat],
		[-13.0 + GameConstants.TWO_M_DIST, red_mat],
		[13.0 - GameConstants.TWO_M_DIST, red_mat],
		[-13.0 + GameConstants.FIVE_M_DIST, red_mat],
		[13.0 - GameConstants.FIVE_M_DIST, red_mat],
		[-13.0 + 5.6, yellow_mat],
		[13.0 - 5.6, yellow_mat],
		[0.0, white_mat],
	]
	for m in marks:
		var mx: float = m[0]
		var mat: StandardMaterial3D = m[1]
		add_child(_make_box(Vector3(0.28, 0.38, 0.28), Vector3(mx, 0.42, -GameConstants.BASIN_HALF_H - 0.35), mat))
		add_child(_make_box(Vector3(0.28, 0.38, 0.28), Vector3(mx, 0.42, GameConstants.BASIN_HALF_H + 0.35), mat))
		var line_m := StandardMaterial3D.new()
		line_m.albedo_color = Color(mat.albedo_color.r, mat.albedo_color.g, mat.albedo_color.b, 0.46)
		line_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		add_child(_make_box(Vector3(0.08, 0.02, 16.0), Vector3(mx, 0.08, 0.0), line_m, false))

	var buoy_positions: Array[Vector3] = []
	var buoy_colors: Array[Color] = []
	var x := -13.0
	while x <= 13.0:
		var dist_edge := 13.0 - absf(x)
		var bc := Color(0.10, 0.72, 0.36)
		if dist_edge <= 0.4 or absf(x) < 0.35:
			bc = Color(0.96, 0.98, 1.0)
		elif dist_edge <= GameConstants.TWO_M_DIST:
			bc = Color(0.95, 0.16, 0.16)
		elif dist_edge <= 5.6:
			bc = Color(1.0, 0.86, 0.12)
		buoy_positions.append(Vector3(x, 0.06, -8.0))
		buoy_colors.append(bc)
		buoy_positions.append(Vector3(x, 0.06, 8.0))
		buoy_colors.append(bc)
		x += 0.65

	for sx in [-13.0, 13.0]:
		var z := GameConstants.GOAL_HALF_W + 0.3
		while z <= 8.0:
			buoy_positions.append(Vector3(sx, 0.06, -z))
			buoy_colors.append(Color(0.96, 0.98, 1.0))
			buoy_positions.append(Vector3(sx, 0.06, z))
			buoy_colors.append(Color(0.96, 0.98, 1.0))
			z += 0.68

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var sph := SphereMesh.new()
	sph.radius = 0.13; sph.height = 0.24; sph.radial_segments = 8; sph.rings = 6
	mm.mesh = sph
	mm.instance_count = buoy_positions.size()
	for i in range(buoy_positions.size()):
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, buoy_positions[i]))
		mm.set_instance_color(i, buoy_colors[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	var mm_mat := StandardMaterial3D.new()
	mm_mat.vertex_color_use_as_albedo = true
	mm_mat.roughness = 0.35
	mmi.material_override = mm_mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)

func _build_goals() -> void:
	net_left = _create_goal(-1)
	net_right = _create_goal(1)

func _create_goal(side: int) -> Node3D:
	var x_line := GameConstants.POOL_LEFT if side < 0 else GameConstants.POOL_RIGHT
	var x_back := x_line + side * GameConstants.GOAL_DEPTH
	var hw := GameConstants.GOAL_HALF_W
	var h := GameConstants.GOAL_HEIGHT

	var frame_mat := StandardMaterial3D.new()
	frame_mat.albedo_color = Color(0.96, 0.98, 1.0)
	frame_mat.roughness = 0.22; frame_mat.metallic = 0.25

	add_child(_make_box(Vector3(0.16, h + 0.15, 0.16), Vector3(x_line, h * 0.5, -hw), frame_mat))
	add_child(_make_box(Vector3(0.16, h + 0.15, 0.16), Vector3(x_line, h * 0.5, hw), frame_mat))
	add_child(_make_box(Vector3(0.16, 0.16, hw * 2.0 + 0.16), Vector3(x_line, h, 0.0), frame_mat))
	add_child(_make_box(Vector3(GameConstants.GOAL_DEPTH, 0.12, 0.12), Vector3((x_line + x_back) * 0.5, h, -hw), frame_mat))
	add_child(_make_box(Vector3(GameConstants.GOAL_DEPTH, 0.12, 0.12), Vector3((x_line + x_back) * 0.5, h, hw), frame_mat))
	add_child(_make_box(Vector3(0.12, h, 0.12), Vector3(x_back, h * 0.5, -hw), frame_mat))
	add_child(_make_box(Vector3(0.12, h, 0.12), Vector3(x_back, h * 0.5, hw), frame_mat))
	add_child(_make_box(Vector3(0.12, 0.12, hw * 2.0), Vector3(x_back, h, 0.0), frame_mat))

	# Vera rete intrecciata Alpha-Cutout + Normal Map (niente cubi/barre finte!)
	var net_mat := StandardMaterial3D.new()
	net_mat.albedo_texture = load("res://assets/textures/goal_net_alpha.png") as Texture2D
	net_mat.normal_enabled = true
	net_mat.normal_texture = load("res://assets/textures/goal_net_normal.png") as Texture2D
	net_mat.normal_scale = 0.85
	net_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	net_mat.alpha_scissor_threshold = 0.35
	net_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	net_mat.roughness = 0.62

	var net_mat_back := net_mat.duplicate() as StandardMaterial3D
	net_mat_back.uv1_scale = Vector3(3.2, 1.4, 1.0)
	var net_mat_top := net_mat.duplicate() as StandardMaterial3D
	net_mat_top.uv1_scale = Vector3(1.2, 3.2, 1.0)
	var net_mat_side := net_mat.duplicate() as StandardMaterial3D
	net_mat_side.uv1_scale = Vector3(1.2, 1.4, 1.0)

	var net_root := Node3D.new()
	net_root.position = Vector3((x_line + x_back) * 0.5, h * 0.5, 0.0)
	add_child(net_root)

	# Pannello posteriore
	var back_q := MeshInstance3D.new()
	var bqm := QuadMesh.new(); bqm.size = Vector2(hw * 2.0, h)
	back_q.mesh = bqm
	back_q.material_override = net_mat_back
	back_q.position = Vector3(side * GameConstants.GOAL_DEPTH * 0.5, 0.0, 0.0)
	back_q.rotation_degrees = Vector3(0.0, 90.0 if side > 0 else -90.0, 0.0)
	back_q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	net_root.add_child(back_q)

	# Pannello superiore
	var top_q := MeshInstance3D.new()
	var tqm := QuadMesh.new(); tqm.size = Vector2(GameConstants.GOAL_DEPTH, hw * 2.0)
	top_q.mesh = tqm
	top_q.material_override = net_mat_top
	top_q.position = Vector3(0.0, h * 0.5, 0.0)
	top_q.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	top_q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	net_root.add_child(top_q)

	# Pannelli laterali (sinistro e destro)
	for sz in [-1.0, 1.0]:
		var side_q := MeshInstance3D.new()
		var sqm := QuadMesh.new(); sqm.size = Vector2(GameConstants.GOAL_DEPTH, h)
		side_q.mesh = sqm
		side_q.material_override = net_mat_side
		side_q.position = Vector3(0.0, 0.0, sz * hw)
		side_q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		net_root.add_child(side_q)

	return net_root

func _build_zone_highlights() -> void:
	var m2 := StandardMaterial3D.new()
	m2.albedo_color = Color(1.0, 0.18, 0.18, 0.24)
	m2.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m2.emission_enabled = true; m2.emission = Color(1.0, 0.18, 0.18); m2.emission_energy_multiplier = 0.6

	highlight_2m_left = _make_box(Vector3(GameConstants.TWO_M_DIST, 0.04, 15.8), Vector3(-13.0 + GameConstants.TWO_M_DIST * 0.5, 0.09, 0.0), m2, false)
	highlight_2m_right = _make_box(Vector3(GameConstants.TWO_M_DIST, 0.04, 15.8), Vector3(13.0 - GameConstants.TWO_M_DIST * 0.5, 0.09, 0.0), m2, false)
	highlight_2m_left.visible = false; highlight_2m_right.visible = false
	add_child(highlight_2m_left); add_child(highlight_2m_right)

	var m5 := StandardMaterial3D.new()
	m5.albedo_color = Color(1.0, 0.86, 0.18, 0.18)
	m5.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m5.emission_enabled = true; m5.emission = Color(1.0, 0.86, 0.18); m5.emission_energy_multiplier = 0.55

	highlight_5m_left = _make_box(Vector3(GameConstants.FIVE_M_DIST, 0.04, 15.8), Vector3(-13.0 + GameConstants.FIVE_M_DIST * 0.5, 0.08, 0.0), m5, false)
	highlight_5m_right = _make_box(Vector3(GameConstants.FIVE_M_DIST, 0.04, 15.8), Vector3(13.0 - GameConstants.FIVE_M_DIST * 0.5, 0.08, 0.0), m5, false)
	highlight_5m_left.visible = false; highlight_5m_right.visible = false
	add_child(highlight_5m_left); add_child(highlight_5m_right)

func _make_box(sz: Vector3, pos: Vector3, mat: Material, cast_shadow: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	if not cast_shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
