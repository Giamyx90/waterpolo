class_name Pool3D
extends Node3D

var water_mesh: MeshInstance3D
var highlight_2m_left: MeshInstance3D
var highlight_2m_right: MeshInstance3D
var highlight_5m_left: MeshInstance3D
var highlight_5m_right: MeshInstance3D
var net_left: MeshInstance3D
var net_right: MeshInstance3D

var _ripple_left: float = 0.0
var _ripple_right: float = 0.0
var _crowd_node: Node3D
var _crowd_cheer: float = 0.0
var _time: float = 0.0

func _ready() -> void:
	_build_environment()
	_build_basin()
	_build_water()
	_build_deck_and_stadium()
	_build_markings_and_buoys()
	_build_goals()
	_build_zone_highlights()

func trigger_net_ripple(side: int) -> void:
	if side < 0:
		_ripple_left = 1.0
	else:
		_ripple_right = 1.0
	_crowd_cheer = 2.6

func set_zone_highlights(h2m: int, h5m: int) -> void:
	highlight_2m_left.visible = (h2m < 0)
	highlight_2m_right.visible = (h2m > 0)
	highlight_5m_left.visible = (h5m < 0)
	highlight_5m_right.visible = (h5m > 0)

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
		var bounce := absf(sin(_time * (12.0 if _crowd_cheer > 0.0 else 2.2))) * (0.28 if _crowd_cheer > 0.0 else 0.03)
		_crowd_node.position.y = bounce

func _build_environment() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.08, 0.28, 0.64)
	sky_mat.sky_horizon_color = Color(0.56, 0.78, 0.94)
	sky_mat.ground_bottom_color = Color(0.08, 0.18, 0.30)
	sky_mat.ground_horizon_color = Color(0.46, 0.66, 0.82)
	sky_mat.sun_angle_max = 18.0
	sky.sky_material = sky_mat

	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.62
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY

	# ACES Filmic Tonemapping + Color Grading olimpico TV
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.04
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.12
	env.adjustment_brightness = 1.02

	# Atmospheric Distance Fog leggera per profondita' sulle tribune (WebGL2 friendly!)
	env.fog_enabled = true
	env.fog_light_color = Color(0.56, 0.76, 0.92)
	env.fog_density = 0.0085
	env.fog_sky_affect = 0.18

	env.glow_enabled = false # Mantenuto off su WebGL2 per 60 FPS stabili

	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	# Illuminazione stadio a 3 punti (Key calda + Fill fredda + Rim Light per silhouette!)
	var key_light := DirectionalLight3D.new()
	key_light.rotation_degrees = Vector3(-52.0, -34.0, 0.0)
	key_light.light_color = Color(1.0, 0.96, 0.88)
	key_light.light_energy = 1.55
	key_light.shadow_enabled = false
	add_child(key_light)

	var fill_light := DirectionalLight3D.new()
	fill_light.rotation_degrees = Vector3(-32.0, 148.0, 0.0)
	fill_light.light_color = Color(0.52, 0.78, 1.0)
	fill_light.light_energy = 0.50
	add_child(fill_light)

	var rim_light := DirectionalLight3D.new()
	rim_light.rotation_degrees = Vector3(-20.0, 178.0, 0.0)
	rim_light.light_color = Color(0.86, 0.95, 1.0)
	rim_light.light_energy = 0.65
	add_child(rim_light)

func _make_pbr_tile_textures(base_col: Color, grout_col: Color, tiles: int, base_rough: float, grout_rough: float) -> Dictionary:
	var sz := 128
	var alb := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var nrm := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var rgh := Image.create(sz, sz, false, Image.FORMAT_L8)
	var step := sz / tiles
	for y in range(sz):
		var ly := y % step
		for x in range(sz):
			var lx := x % step
			var is_grout := (lx < 2 or ly < 2)
			var tile_hash := sin(float((x / step) * 37 + (y / step) * 73)) * 0.025
			var c := grout_col if is_grout else Color(
				clampf(base_col.r + tile_hash, 0.0, 1.0),
				clampf(base_col.g + tile_hash, 0.0, 1.0),
				clampf(base_col.b + tile_hash, 0.0, 1.0)
			)
			# Leggera Ambient Occlusion nei bordi delle fughe
			if not is_grout and (lx < 5 or ly < 5):
				c = c.darkened(0.08)
			alb.set_pixel(x, y, c)
			var nx := 0.5
			var ny := 0.5
			if lx == 2: nx = 0.72
			elif lx == step - 1: nx = 0.28
			if ly == 2: ny = 0.72
			elif ly == step - 1: ny = 0.28
			nrm.set_pixel(x, y, Color(nx, ny, 0.96, 1.0))
			var rv := grout_rough if is_grout else clampf(base_rough + tile_hash, 0.05, 0.95)
			rgh.set_pixel(x, y, Color(rv, rv, rv, 1.0))
	return {
		"albedo": ImageTexture.create_from_image(alb),
		"normal": ImageTexture.create_from_image(nrm),
		"roughness": ImageTexture.create_from_image(rgh),
	}

func _build_basin() -> void:
	# Vasca olimpica reale 32m x 20m (piu' grande del campo di gioco 26m x 16m!)
	var bw := GameConstants.BASIN_HALF_W * 2.0
	var bh := GameConstants.BASIN_HALF_H * 2.0
	var basin_pbr := _make_pbr_tile_textures(Color(0.08, 0.50, 0.78), Color(0.03, 0.22, 0.38), 4, 0.24, 0.68)
	var tile_mat := StandardMaterial3D.new()
	tile_mat.albedo_texture = basin_pbr["albedo"]
	tile_mat.normal_enabled = true
	tile_mat.normal_texture = basin_pbr["normal"]
	tile_mat.normal_scale = 0.75
	tile_mat.roughness_texture = basin_pbr["roughness"]
	tile_mat.uv1_scale = Vector3(12.0, 8.0, 1.0)

	add_child(_make_box(Vector3(bw, 0.4, bh), Vector3(0.0, -GameConstants.POOL_DEPTH - 0.2, 0.0), tile_mat, false))

	var wall_mat := StandardMaterial3D.new()
	wall_mat.albedo_color = Color(0.18, 0.62, 0.84)
	wall_mat.roughness = 0.28
	# 4 pareti esterne della vera vasca (totalmente lontane dalle porte!)
	add_child(_make_box(Vector3(bw + 0.6, GameConstants.POOL_DEPTH + 0.3, 0.4), Vector3(0.0, -GameConstants.POOL_DEPTH * 0.5, -GameConstants.BASIN_HALF_H - 0.2), wall_mat, false))
	add_child(_make_box(Vector3(bw + 0.6, GameConstants.POOL_DEPTH + 0.3, 0.4), Vector3(0.0, -GameConstants.POOL_DEPTH * 0.5, GameConstants.BASIN_HALF_H + 0.2), wall_mat, false))
	add_child(_make_box(Vector3(0.4, GameConstants.POOL_DEPTH + 0.3, bh + 0.8), Vector3(-GameConstants.BASIN_HALF_W - 0.2, -GameConstants.POOL_DEPTH * 0.5, 0.0), wall_mat, false))
	add_child(_make_box(Vector3(0.4, GameConstants.POOL_DEPTH + 0.3, bh + 0.8), Vector3(GameConstants.BASIN_HALF_W + 0.2, -GameConstants.POOL_DEPTH * 0.5, 0.0), wall_mat, false))

	# Corsie blu scure sul fondo della vasca olimpica
	var lane_mat := StandardMaterial3D.new()
	lane_mat.albedo_color = Color(0.02, 0.16, 0.36)
	for z_off in [-6.0, -3.0, 0.0, 3.0, 6.0]:
		add_child(_make_box(Vector3(28.0, 0.04, 0.28), Vector3(0.0, -GameConstants.POOL_DEPTH + 0.02, z_off), lane_mat, false))

func _build_water() -> void:
	var pm := PlaneMesh.new()
	pm.size = Vector2(GameConstants.BASIN_HALF_W * 2.0, GameConstants.BASIN_HALF_H * 2.0)
	pm.subdivide_width = 26
	pm.subdivide_depth = 16

	water_mesh = MeshInstance3D.new()
	water_mesh.mesh = pm
	water_mesh.position = Vector3(0.0, 0.0, 0.0)
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/water.gdshader")
	sm.set_shader_parameter("pool_half_size", Vector2(GameConstants.BASIN_HALF_W, GameConstants.BASIN_HALF_H))
	water_mesh.material_override = sm
	water_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water_mesh)

func _build_deck_and_stadium() -> void:
	var deck_pbr := _make_pbr_tile_textures(Color(0.75, 0.80, 0.86), Color(0.46, 0.52, 0.58), 4, 0.52, 0.85)
	var deck_mat := StandardMaterial3D.new()
	deck_mat.albedo_texture = deck_pbr["albedo"]
	deck_mat.normal_enabled = true
	deck_mat.normal_texture = deck_pbr["normal"]
	deck_mat.normal_scale = 0.65
	deck_mat.roughness_texture = deck_pbr["roughness"]
	deck_mat.clearcoat_enabled = true
	deck_mat.clearcoat = 0.28 # Effetto bordo piscina leggermente bagnato
	deck_mat.clearcoat_roughness = 0.22
	deck_mat.uv1_scale = Vector3(14.0, 3.0, 1.0)

	var bw := GameConstants.BASIN_HALF_W
	var bh := GameConstants.BASIN_HALF_H

	# Bordo piscina piastrellato esterno alla vasca 32x20m (zero gradini dentro le porte!)
	add_child(_make_box(Vector3(44.0, 0.35, 5.2), Vector3(0.0, -0.02, -bh - 2.6), deck_mat))
	add_child(_make_box(Vector3(44.0, 0.35, 5.2), Vector3(0.0, -0.02, bh + 2.6), deck_mat))
	add_child(_make_box(Vector3(5.6, 0.35, bh * 2.0 + 0.4), Vector3(-bw - 2.8, -0.02, 0.0), deck_mat))
	add_child(_make_box(Vector3(5.6, 0.35, bh * 2.0 + 0.4), Vector3(bw + 2.8, -0.02, 0.0), deck_mat))

	# Bordo in marmo bianco perimetrale alla vasca 32x20m
	var coping_mat := StandardMaterial3D.new()
	coping_mat.albedo_color = Color(0.92, 0.94, 0.96)
	coping_mat.roughness = 0.42
	add_child(_make_box(Vector3(bw * 2.0 + 1.1, 0.14, 0.55), Vector3(0.0, 0.18, -bh - 0.25), coping_mat))
	add_child(_make_box(Vector3(bw * 2.0 + 1.1, 0.14, 0.55), Vector3(0.0, 0.18, bh + 0.25), coping_mat))
	add_child(_make_box(Vector3(0.55, 0.14, bh * 2.0 + 0.6), Vector3(-bw - 0.25, 0.18, 0.0), coping_mat))
	add_child(_make_box(Vector3(0.55, 0.14, bh * 2.0 + 0.6), Vector3(bw + 0.25, 0.18, 0.0), coping_mat))

	# Pozzetti espulsioni World Aquatics: IN ACQUA tra la corsia esterna (z=-8.0) e il bordo piscina (z=-10.0)!
	var blue_box := StandardMaterial3D.new()
	blue_box.albedo_color = Color(0.09, 0.52, 0.96, 0.38)
	blue_box.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	add_child(_make_box(Vector3(2.8, 0.03, 1.9), Vector3(-11.6, 0.09, -9.0), blue_box, false))
	var red_box := StandardMaterial3D.new()
	red_box.albedo_color = Color(0.92, 0.20, 0.20, 0.38)
	red_box.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	add_child(_make_box(Vector3(2.8, 0.03, 1.9), Vector3(11.6, 0.09, -9.0), red_box, false))

	# Cordino rosso a 2m dall'angolo che delimita ufficialmente il pozzetto di rientro!
	var mark_red := StandardMaterial3D.new()
	mark_red.albedo_color = Color(0.95, 0.16, 0.16)
	add_child(_make_box(Vector3(0.12, 0.10, 2.0), Vector3(-10.2, 0.09, -9.0), mark_red, false))
	add_child(_make_box(Vector3(0.12, 0.10, 2.0), Vector3(10.2, 0.09, -9.0), mark_red, false))

	# Tribune olimpiche dietro il bordo superiore (z < -15.2)
	var conc_mat := StandardMaterial3D.new()
	conc_mat.albedo_color = Color(0.24, 0.30, 0.38)
	conc_mat.roughness = 0.85

	var seat_cols := [
		Color(0.11, 0.42, 0.78),
		Color(0.16, 0.50, 0.86),
		Color(0.88, 0.92, 0.96),
		Color(0.10, 0.36, 0.68),
		Color(0.92, 0.28, 0.24),
	]
	for step in range(5):
		var y := 0.7 + step * 1.05
		var z := -16.0 - step * 1.65
		add_child(_make_box(Vector3(44.0, 0.95, 1.65), Vector3(0.0, y, z), conc_mat))
		var sm := StandardMaterial3D.new()
		sm.albedo_color = seat_cols[step % seat_cols.size()]
		sm.roughness = 0.55
		add_child(_make_box(Vector3(42.0, 0.18, 1.1), Vector3(0.0, y + 0.52, z + 0.1), sm, false))

	# Pubblico olimpico realistico sugli spalti (4 soli MultiMeshInstance3D: busti, teste, capelli, braccia/gambe!)
	_crowd_node = Node3D.new()
	add_child(_crowd_node)
	var body_pos: Array[Vector3] = []
	var body_cols: Array[Color] = []
	var head_pos: Array[Vector3] = []
	var head_cols: Array[Color] = []
	var hair_pos: Array[Vector3] = []
	var hair_cols: Array[Color] = []
	var limb_pos: Array[Vector3] = []
	var limb_cols: Array[Color] = []

	var fan_jerseys := [
		Color(0.06, 0.42, 0.90),
		Color(0.92, 0.95, 0.98),
		Color(0.86, 0.16, 0.16),
		Color(0.94, 0.78, 0.16),
		Color(0.14, 0.62, 0.38),
		Color(0.24, 0.28, 0.34),
		Color(0.14, 0.22, 0.38),
	]
	var fan_skins := [
		Color(0.90, 0.72, 0.57),
		Color(0.80, 0.60, 0.45),
		Color(0.66, 0.46, 0.33),
		Color(0.94, 0.78, 0.64),
	]
	var fan_hair := [
		Color(0.14, 0.10, 0.08),
		Color(0.32, 0.20, 0.12),
		Color(0.62, 0.48, 0.26),
		Color(0.22, 0.22, 0.24),
		Color(0.48, 0.48, 0.50),
	]
	var fan_pants := [
		Color(0.12, 0.16, 0.26),
		Color(0.20, 0.22, 0.25),
		Color(0.32, 0.28, 0.24),
	]

	for step in range(5):
		var by := 1.56 + step * 1.05
		var bz := -16.0 - step * 1.65
		var sx := -19.5
		while sx <= 19.5:
			if randf() < 0.86:
				var jx := sx + randf_range(-0.16, 0.16)
				var jcol: Color = fan_jerseys[randi() % fan_jerseys.size()]
				var pcol: Color = fan_pants[randi() % fan_pants.size()]
				body_pos.append(Vector3(jx, by, bz))
				body_cols.append(jcol)
				head_pos.append(Vector3(jx, by + 0.48, bz + 0.02))
				head_cols.append(fan_skins[randi() % fan_skins.size()])
				hair_pos.append(Vector3(jx, by + 0.56, bz - 0.02))
				hair_cols.append(fan_hair[randi() % fan_hair.size()])
				# Braccia ai fianchi
				limb_pos.append(Vector3(jx - 0.25, by + 0.02, bz + 0.04))
				limb_cols.append(jcol)
				limb_pos.append(Vector3(jx + 0.25, by + 0.02, bz + 0.04))
				limb_cols.append(jcol)
				# Gambe sedute sul gradone
				limb_pos.append(Vector3(jx - 0.11, by - 0.34, bz + 0.26))
				limb_cols.append(pcol)
				limb_pos.append(Vector3(jx + 0.11, by - 0.34, bz + 0.26))
				limb_cols.append(pcol)
			sx += 1.02

	var bmesh := BoxMesh.new(); bmesh.size = Vector3(0.42, 0.58, 0.26)
	_crowd_node.add_child(_make_crowd_mm(bmesh, body_pos, body_cols, 0.65))

	var hmesh := SphereMesh.new(); hmesh.radius = 0.16; hmesh.height = 0.32; hmesh.radial_segments = 8; hmesh.rings = 5
	_crowd_node.add_child(_make_crowd_mm(hmesh, head_pos, head_cols, 0.55))

	var hair_m := SphereMesh.new(); hair_m.radius = 0.165; hair_m.height = 0.20; hair_m.radial_segments = 8; hair_m.rings = 4
	_crowd_node.add_child(_make_crowd_mm(hair_m, hair_pos, hair_cols, 0.72))

	var limb_m := BoxMesh.new(); limb_m.size = Vector3(0.13, 0.42, 0.15)
	_crowd_node.add_child(_make_crowd_mm(limb_m, limb_pos, limb_cols, 0.65))

	# Muro LED bordo campo lontano
	var banner_mat := StandardMaterial3D.new()
	banner_mat.albedo_color = Color(0.04, 0.18, 0.38)
	banner_mat.roughness = 0.3
	add_child(_make_box(Vector3(40.0, 0.95, 0.25), Vector3(0.0, 0.55, -15.0), banner_mat))

	var led_mat := StandardMaterial3D.new()
	led_mat.albedo_color = GameConstants.GOLD
	led_mat.emission_enabled = true
	led_mat.emission = GameConstants.GOLD
	led_mat.emission_energy_multiplier = 1.4
	add_child(_make_box(Vector3(40.0, 0.12, 0.28), Vector3(0.0, 1.04, -14.98), led_mat, false))

	# 4 torri faro olimpiche
	var pole_mat := StandardMaterial3D.new()
	pole_mat.albedo_color = Color(0.32, 0.36, 0.42)
	pole_mat.metallic = 0.65; pole_mat.roughness = 0.35
	var lamp_mat := StandardMaterial3D.new()
	lamp_mat.albedo_color = Color(1.0, 0.98, 0.92)
	lamp_mat.emission_enabled = true; lamp_mat.emission = Color(1.0, 0.96, 0.88); lamp_mat.emission_energy_multiplier = 3.2
	for ppos in [Vector3(-20.0, 0, -15.2), Vector3(20.0, 0, -15.2), Vector3(-20.0, 0, 14.0), Vector3(20.0, 0, 14.0)]:
		add_child(_make_box(Vector3(0.42, 13.0, 0.42), Vector3(ppos.x, 6.5, ppos.z), pole_mat))
		add_child(_make_box(Vector3(3.4, 0.85, 0.55), Vector3(ppos.x, 12.9, ppos.z), lamp_mat, false))

func _build_markings_and_buoys() -> void:
	var red_mat := StandardMaterial3D.new(); red_mat.albedo_color = Color(0.95, 0.16, 0.16)
	var yellow_mat := StandardMaterial3D.new(); yellow_mat.albedo_color = Color(1.0, 0.86, 0.12)
	var white_mat := StandardMaterial3D.new(); white_mat.albedo_color = Color(0.96, 0.98, 1.0)
	var green_mat := StandardMaterial3D.new(); green_mat.albedo_color = Color(0.10, 0.72, 0.36)

	# Coni ufficiali World Aquatics a bordo vasca (bianco=porta/centro, rosso=2m e 5m rigore, giallo=6m!)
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
		line_m.albedo_color = Color(mat.albedo_color.r, mat.albedo_color.g, mat.albedo_color.b, 0.48)
		line_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		add_child(_make_box(Vector3(0.08, 0.02, 16.0), Vector3(mx, 0.08, 0.0), line_m, false))

	# Boe galleggianti ufficiali World Aquatics (z = ±8.0, SEPARANO il campo dal corridoio pozzetto!)
	# 0–2m = ROSSO, 2–6m = GIALLO, 6m–meta' campo = VERDE!
	var buoy_positions: Array[Vector3] = []
	var buoy_colors: Array[Color] = []
	var x := -13.0
	while x <= 13.0:
		var dist_edge := 13.0 - absf(x)
		var bc := Color(0.10, 0.72, 0.36) # Verde 6m-metà campo
		if dist_edge <= 0.4 or absf(x) < 0.35:
			bc = Color(0.96, 0.98, 1.0) # Bianco linea porta / centro
		elif dist_edge <= GameConstants.TWO_M_DIST:
			bc = Color(0.95, 0.16, 0.16) # Rosso 0-2m
		elif dist_edge <= 5.6:
			bc = Color(1.0, 0.86, 0.12) # Giallo 2-6m
		buoy_positions.append(Vector3(x, 0.06, -8.0))
		buoy_colors.append(bc)
		buoy_positions.append(Vector3(x, 0.06, 8.0))
		buoy_colors.append(bc)
		x += 0.65

	# Linee galleggianti di fondo ai lati della porta (tra campo z=±8 e pali porta z=±2.35)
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

func _create_goal(side: int) -> MeshInstance3D:
	var x_line := GameConstants.POOL_LEFT if side < 0 else GameConstants.POOL_RIGHT
	var x_back := x_line + side * GameConstants.GOAL_DEPTH
	var hw := GameConstants.GOAL_HALF_W
	var h := GameConstants.GOAL_HEIGHT

	var frame_mat := StandardMaterial3D.new()
	frame_mat.albedo_color = Color(0.96, 0.98, 1.0)
	frame_mat.roughness = 0.22; frame_mat.metallic = 0.2

	# Pali e traversa bianchi galleggianti in mezzo all'acqua!
	add_child(_make_box(Vector3(0.16, h + 0.15, 0.16), Vector3(x_line, h * 0.5, -hw), frame_mat))
	add_child(_make_box(Vector3(0.16, h + 0.15, 0.16), Vector3(x_line, h * 0.5, hw), frame_mat))
	add_child(_make_box(Vector3(0.16, 0.16, hw * 2.0 + 0.16), Vector3(x_line, h, 0.0), frame_mat))
	add_child(_make_box(Vector3(GameConstants.GOAL_DEPTH, 0.12, 0.12), Vector3((x_line + x_back) * 0.5, h, -hw), frame_mat))
	add_child(_make_box(Vector3(GameConstants.GOAL_DEPTH, 0.12, 0.12), Vector3((x_line + x_back) * 0.5, h, hw), frame_mat))
	add_child(_make_box(Vector3(0.12, h, 0.12), Vector3(x_back, h * 0.5, -hw), frame_mat))
	add_child(_make_box(Vector3(0.12, h, 0.12), Vector3(x_back, h * 0.5, hw), frame_mat))
	add_child(_make_box(Vector3(0.12, 0.12, hw * 2.0), Vector3(x_back, h, 0.0), frame_mat))

	var net_bg := StandardMaterial3D.new()
	net_bg.albedo_color = Color(0.92, 0.96, 1.0, 0.16)
	net_bg.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	net_bg.cull_mode = BaseMaterial3D.CULL_DISABLED

	var net_origin := Vector3((x_line + x_back) * 0.5, h * 0.5, 0.0)
	var net_mesh_bg := _make_box(Vector3(GameConstants.GOAL_DEPTH, h, hw * 2.0), net_origin, net_bg, false)
	add_child(net_mesh_bg)

	var cord_transforms: Array[Transform3D] = []
	var thick := 0.024
	for i in range(1, 13):
		var z := lerpf(-hw, hw, float(i) / 13.0)
		cord_transforms.append(Transform3D(Basis.from_scale(Vector3(thick, h, thick)), Vector3(x_back, h * 0.5, z) - net_origin))
		cord_transforms.append(Transform3D(Basis.from_scale(Vector3(GameConstants.GOAL_DEPTH, thick, thick)), Vector3((x_line + x_back) * 0.5, h, z) - net_origin))
	for j in range(1, 5):
		var y := lerpf(0.0, h, float(j) / 5.0)
		cord_transforms.append(Transform3D(Basis.from_scale(Vector3(thick, thick, hw * 2.0)), Vector3(x_back, y, 0.0) - net_origin))
		for sz in [-hw, hw]:
			cord_transforms.append(Transform3D(Basis.from_scale(Vector3(GameConstants.GOAL_DEPTH, thick, thick)), Vector3((x_line + x_back) * 0.5, y, sz) - net_origin))
	for k in range(1, 5):
		var x := lerpf(x_line, x_back, float(k) / 5.0)
		cord_transforms.append(Transform3D(Basis.from_scale(Vector3(thick, thick, hw * 2.0)), Vector3(x, h, 0.0) - net_origin))
		for sz in [-hw, hw]:
			cord_transforms.append(Transform3D(Basis.from_scale(Vector3(thick, h, thick)), Vector3(x, h * 0.5, sz) - net_origin))

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var unit_box := BoxMesh.new(); unit_box.size = Vector3.ONE
	mm.mesh = unit_box
	mm.instance_count = cord_transforms.size()
	for ci in range(cord_transforms.size()):
		mm.set_instance_transform(ci, cord_transforms[ci])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	var cord_mat := StandardMaterial3D.new()
	cord_mat.albedo_color = Color(0.96, 0.98, 1.0, 0.90)
	cord_mat.roughness = 0.45
	mmi.material_override = cord_mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	net_mesh_bg.add_child(mmi)

	return net_mesh_bg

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

func _make_crowd_mm(mesh: Mesh, positions: Array[Vector3], colors: Array[Color], rough: float) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = positions.size()
	for i in range(positions.size()):
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, positions[i]))
		mm.set_instance_color(i, colors[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = rough
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mmi

func _make_box(sz: Vector3, pos: Vector3, mat: Material, cast_shadow: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	if not cast_shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
