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
	sky_mat.sky_top_color = Color(0.11, 0.34, 0.68)
	sky_mat.sky_horizon_color = Color(0.58, 0.78, 0.94)
	sky_mat.ground_bottom_color = Color(0.10, 0.22, 0.34)
	sky_mat.ground_horizon_color = Color(0.45, 0.65, 0.80)
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.65
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = false

	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52.0, -32.0, 0.0)
	sun.light_color = Color(1.0, 0.97, 0.90)
	sun.light_energy = 1.45
	sun.shadow_enabled = false
	add_child(sun)

	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-35.0, 145.0, 0.0)
	fill.light_color = Color(0.55, 0.78, 1.0)
	fill.light_energy = 0.42
	add_child(fill)

func _build_basin() -> void:
	var tile_mat := StandardMaterial3D.new()
	tile_mat.albedo_color = Color(0.08, 0.48, 0.74)
	if ResourceLoader.exists("res://assets/water/textureWater.png"):
		tile_mat.albedo_texture = load("res://assets/water/textureWater.png")
		tile_mat.uv1_scale = Vector3(14.0, 9.0, 1.0)
	tile_mat.roughness = 0.35

	var floor_mesh := _make_box(Vector3(26.0, 0.4, 16.0), Vector3(0.0, -GameConstants.POOL_DEPTH - 0.2, 0.0), tile_mat, false)
	add_child(floor_mesh)

	var wall_mat := StandardMaterial3D.new()
	wall_mat.albedo_color = Color(0.18, 0.62, 0.84)
	wall_mat.roughness = 0.28

	# 4 pareti interne della vasca (pareti di fondo aperte dietro le porte!)
	var end_side_len := 8.2 - GameConstants.GOAL_HALF_W
	var end_side_z := GameConstants.GOAL_HALF_W + end_side_len * 0.5
	add_child(_make_box(Vector3(26.6, GameConstants.POOL_DEPTH + 0.3, 0.4), Vector3(0.0, -GameConstants.POOL_DEPTH * 0.5, -8.2), wall_mat, false))
	add_child(_make_box(Vector3(26.6, GameConstants.POOL_DEPTH + 0.3, 0.4), Vector3(0.0, -GameConstants.POOL_DEPTH * 0.5, 8.2), wall_mat, false))
	for sx in [-13.2, 13.2]:
		add_child(_make_box(Vector3(0.4, GameConstants.POOL_DEPTH + 0.3, end_side_len), Vector3(sx, -GameConstants.POOL_DEPTH * 0.5, -end_side_z), wall_mat, false))
		add_child(_make_box(Vector3(0.4, GameConstants.POOL_DEPTH + 0.3, end_side_len), Vector3(sx, -GameConstants.POOL_DEPTH * 0.5, end_side_z), wall_mat, false))
	# Prolungamento vasca dietro la linea di porta (acqua aperta fin dentro la rete!)
	add_child(_make_box(Vector3(1.8, 0.4, GameConstants.GOAL_HALF_W * 2.0 + 0.4), Vector3(-13.8, -GameConstants.POOL_DEPTH - 0.2, 0.0), tile_mat, false))
	add_child(_make_box(Vector3(1.8, 0.4, GameConstants.GOAL_HALF_W * 2.0 + 0.4), Vector3(13.8, -GameConstants.POOL_DEPTH - 0.2, 0.0), tile_mat, false))

	# Corsie blu scure sul fondo
	var lane_mat := StandardMaterial3D.new()
	lane_mat.albedo_color = Color(0.02, 0.16, 0.36)
	for z_off in [-5.0, -2.5, 0.0, 2.5, 5.0]:
		add_child(_make_box(Vector3(23.6, 0.04, 0.28), Vector3(0.0, -GameConstants.POOL_DEPTH + 0.02, z_off), lane_mat, false))

func _build_water() -> void:
	var pm := PlaneMesh.new()
	pm.size = Vector2(26.0, 16.0)
	pm.subdivide_width = 24
	pm.subdivide_depth = 14

	water_mesh = MeshInstance3D.new()
	water_mesh.mesh = pm
	water_mesh.position = Vector3(0.0, 0.0, 0.0)
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/water.gdshader")
	water_mesh.material_override = sm
	water_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water_mesh)

func _build_deck_and_stadium() -> void:
	var deck_mat := StandardMaterial3D.new()
	deck_mat.albedo_color = Color(0.76, 0.81, 0.86)
	deck_mat.roughness = 0.72

	# Bordo piscina piastrellato (aperto dentro le porte: NESSUN gradino davanti o dentro la rete!)
	add_child(_make_box(Vector3(38.0, 0.35, 5.5), Vector3(0.0, -0.02, -10.85), deck_mat))
	add_child(_make_box(Vector3(38.0, 0.35, 5.5), Vector3(0.0, -0.02, 10.85), deck_mat))
	var deck_side_len := 8.5 - GameConstants.GOAL_HALF_W
	var deck_side_z := GameConstants.GOAL_HALF_W + deck_side_len * 0.5
	for sx in [-16.1, 16.1]:
		add_child(_make_box(Vector3(6.0, 0.35, deck_side_len), Vector3(sx, -0.02, -deck_side_z), deck_mat))
		add_child(_make_box(Vector3(6.0, 0.35, deck_side_len), Vector3(sx, -0.02, deck_side_z), deck_mat))
	# Deck dietro la rete della porta (lasciando libero x in [-14.4, 14.4])
	add_child(_make_box(Vector3(4.6, 0.35, GameConstants.GOAL_HALF_W * 2.0 + 0.2), Vector3(-16.8, -0.02, 0.0), deck_mat))
	add_child(_make_box(Vector3(4.6, 0.35, GameConstants.GOAL_HALF_W * 2.0 + 0.2), Vector3(16.8, -0.02, 0.0), deck_mat))

	# Bordo in marmo bianco attorno alla vasca (interrotto sulla bocca della porta!)
	var coping_mat := StandardMaterial3D.new()
	coping_mat.albedo_color = Color(0.92, 0.94, 0.96)
	coping_mat.roughness = 0.42
	add_child(_make_box(Vector3(27.0, 0.14, 0.55), Vector3(0.0, 0.18, -8.25), coping_mat))
	add_child(_make_box(Vector3(27.0, 0.14, 0.55), Vector3(0.0, 0.18, 8.25), coping_mat))
	for sx in [-13.25, 13.25]:
		add_child(_make_box(Vector3(0.55, 0.14, deck_side_len), Vector3(sx, 0.18, -deck_side_z), coping_mat))
		add_child(_make_box(Vector3(0.55, 0.14, deck_side_len), Vector3(sx, 0.18, deck_side_z), coping_mat))

	# Pozzetti espulsioni REALI IN ACQUA negli angoli della vasca (delimitati da corda galleggiante!)
	var blue_box := StandardMaterial3D.new()
	blue_box.albedo_color = Color(0.09, 0.52, 0.96, 0.34)
	blue_box.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	add_child(_make_box(Vector3(2.8, 0.03, 1.8), Vector3(-11.4, 0.09, -6.95), blue_box, false))
	var blue_rope := StandardMaterial3D.new()
	blue_rope.albedo_color = GameConstants.BLUE_MAIN
	add_child(_make_box(Vector3(2.8, 0.09, 0.10), Vector3(-11.4, 0.09, -6.05), blue_rope, false))
	add_child(_make_box(Vector3(0.10, 0.09, 1.8), Vector3(-10.0, 0.09, -6.95), blue_rope, false))

	var red_box := StandardMaterial3D.new()
	red_box.albedo_color = Color(0.92, 0.20, 0.20, 0.34)
	red_box.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	add_child(_make_box(Vector3(2.8, 0.03, 1.8), Vector3(11.4, 0.09, -6.95), red_box, false))
	var red_rope := StandardMaterial3D.new()
	red_rope.albedo_color = GameConstants.RED_MAIN
	add_child(_make_box(Vector3(2.8, 0.09, 0.10), Vector3(11.4, 0.09, -6.05), red_rope, false))
	add_child(_make_box(Vector3(0.10, 0.09, 1.8), Vector3(10.0, 0.09, -6.95), red_rope, false))

	# Tribune olimpiche sul lato lontano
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
		var z := -14.2 - step * 1.65
		add_child(_make_box(Vector3(38.0, 0.95, 1.65), Vector3(0.0, y, z), conc_mat))
		var sm := StandardMaterial3D.new()
		sm.albedo_color = seat_cols[step % seat_cols.size()]
		sm.roughness = 0.55
		add_child(_make_box(Vector3(36.0, 0.18, 1.1), Vector3(0.0, y + 0.52, z + 0.1), sm, false))

	# Pubblico olimpico animato sugli spalti (2 soli MultiMeshInstance3D -> 60fps WebGL2!)
	_crowd_node = Node3D.new()
	add_child(_crowd_node)
	var body_pos: Array[Vector3] = []
	var body_cols: Array[Color] = []
	var head_pos: Array[Vector3] = []
	var head_cols: Array[Color] = []
	var fan_jerseys := [
		Color(0.06, 0.44, 0.94),
		Color(0.95, 0.97, 1.0),
		Color(0.90, 0.16, 0.16),
		Color(1.0, 0.84, 0.18),
		Color(0.14, 0.68, 0.42),
		Color(0.24, 0.28, 0.36),
	]
	var fan_skins := [
		Color(0.90, 0.72, 0.57),
		Color(0.80, 0.60, 0.45),
		Color(0.66, 0.46, 0.33),
		Color(0.94, 0.78, 0.64),
	]
	for step in range(5):
		var by := 1.62 + step * 1.05
		var bz := -14.2 - step * 1.65
		var sx := -17.0
		while sx <= 17.0:
			if randf() < 0.84:
				var jx := sx + randf_range(-0.18, 0.18)
				body_pos.append(Vector3(jx, by, bz))
				body_cols.append(fan_jerseys[randi() % fan_jerseys.size()])
				head_pos.append(Vector3(jx, by + 0.48, bz))
				head_cols.append(fan_skins[randi() % fan_skins.size()])
			sx += 1.02

	var bmm := MultiMesh.new()
	bmm.transform_format = MultiMesh.TRANSFORM_3D
	bmm.use_colors = true
	var tmesh := CylinderMesh.new()
	tmesh.top_radius = 0.20; tmesh.bottom_radius = 0.24; tmesh.height = 0.68; tmesh.radial_segments = 6
	bmm.mesh = tmesh
	bmm.instance_count = body_pos.size()
	for i in range(body_pos.size()):
		bmm.set_instance_transform(i, Transform3D(Basis.IDENTITY, body_pos[i]))
		bmm.set_instance_color(i, body_cols[i])
	var bmmi := MultiMeshInstance3D.new()
	bmmi.multimesh = bmm
	var bm_mat := StandardMaterial3D.new()
	bm_mat.vertex_color_use_as_albedo = true
	bm_mat.roughness = 0.6
	bmmi.material_override = bm_mat
	bmmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_crowd_node.add_child(bmmi)

	var hmm := MultiMesh.new()
	hmm.transform_format = MultiMesh.TRANSFORM_3D
	hmm.use_colors = true
	var hmesh := SphereMesh.new()
	hmesh.radius = 0.17; hmesh.height = 0.34; hmesh.radial_segments = 6; hmesh.rings = 4
	hmm.mesh = hmesh
	hmm.instance_count = head_pos.size()
	for i in range(head_pos.size()):
		hmm.set_instance_transform(i, Transform3D(Basis.IDENTITY, head_pos[i]))
		hmm.set_instance_color(i, head_cols[i])
	var hmmi := MultiMeshInstance3D.new()
	hmmi.multimesh = hmm
	var hm_mat := StandardMaterial3D.new()
	hm_mat.vertex_color_use_as_albedo = true
	hm_mat.roughness = 0.55
	hmmi.material_override = hm_mat
	hmmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_crowd_node.add_child(hmmi)

	# Muro pubblicitario stile campionato mondiale a bordo vasca lontano
	var banner_mat := StandardMaterial3D.new()
	banner_mat.albedo_color = Color(0.04, 0.18, 0.38)
	banner_mat.roughness = 0.3
	add_child(_make_box(Vector3(34.0, 0.95, 0.25), Vector3(0.0, 0.55, -13.1), banner_mat))

	var led_mat := StandardMaterial3D.new()
	led_mat.albedo_color = GameConstants.GOLD
	led_mat.emission_enabled = true
	led_mat.emission = GameConstants.GOLD
	led_mat.emission_energy_multiplier = 1.4
	add_child(_make_box(Vector3(34.0, 0.12, 0.28), Vector3(0.0, 1.04, -13.08), led_mat, false))

	# 4 torri faro olimpiche
	var pole_mat := StandardMaterial3D.new()
	pole_mat.albedo_color = Color(0.32, 0.36, 0.42)
	pole_mat.metallic = 0.65
	pole_mat.roughness = 0.35

	var lamp_mat := StandardMaterial3D.new()
	lamp_mat.albedo_color = Color(1.0, 0.98, 0.92)
	lamp_mat.emission_enabled = true
	lamp_mat.emission = Color(1.0, 0.96, 0.88)
	lamp_mat.emission_energy_multiplier = 3.2

	for ppos in [Vector3(-17.5, 0, -13.5), Vector3(17.5, 0, -13.5), Vector3(-17.5, 0, 12.2), Vector3(17.5, 0, 12.2)]:
		add_child(_make_box(Vector3(0.42, 12.5, 0.42), Vector3(ppos.x, 6.25, ppos.z), pole_mat))
		add_child(_make_box(Vector3(3.4, 0.85, 0.55), Vector3(ppos.x, 12.4, ppos.z), lamp_mat, false))

func _build_markings_and_buoys() -> void:
	var red_mat := StandardMaterial3D.new()
	red_mat.albedo_color = Color(0.95, 0.16, 0.16)
	var yellow_mat := StandardMaterial3D.new()
	yellow_mat.albedo_color = Color(1.0, 0.86, 0.12)
	var white_mat := StandardMaterial3D.new()
	white_mat.albedo_color = Color(0.96, 0.98, 1.0)
	var blue_mat := StandardMaterial3D.new()
	blue_mat.albedo_color = Color(0.10, 0.48, 0.95)

	# Coni segnacampo regolamentari (2m rosso, 5m giallo, meta campo bianco)
	var marks := [
		[-13.0 + GameConstants.TWO_M_DIST, red_mat],
		[13.0 - GameConstants.TWO_M_DIST, red_mat],
		[-13.0 + GameConstants.FIVE_M_DIST, yellow_mat],
		[13.0 - GameConstants.FIVE_M_DIST, yellow_mat],
		[0.0, white_mat],
	]
	for m in marks:
		var mx: float = m[0]
		var mat: StandardMaterial3D = m[1]
		add_child(_make_box(Vector3(0.28, 0.36, 0.28), Vector3(mx, 0.38, -8.38), mat))
		add_child(_make_box(Vector3(0.28, 0.36, 0.28), Vector3(mx, 0.38, 8.38), mat))
		# Linea sottile sulla superficie dell'acqua
		var line_m := StandardMaterial3D.new()
		line_m.albedo_color = Color(mat.albedo_color.r, mat.albedo_color.g, mat.albedo_color.b, 0.55)
		line_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		add_child(_make_box(Vector3(0.08, 0.02, 16.0), Vector3(mx, 0.08, 0.0), line_m, false))

	# Boe galleggianti raggruppate in un UNICO MultiMeshInstance3D (1 draw call -> 60fps WebGL2!)
	var buoy_positions: Array[Vector3] = []
	var buoy_colors: Array[Color] = []
	var x := -12.6
	var idx := 0
	while x <= 12.6:
		var dist_edge := 13.0 - absf(x)
		var bc := Color(0.96, 0.98, 1.0)
		if dist_edge < GameConstants.TWO_M_DIST:
			bc = Color(0.95, 0.16, 0.16) if idx % 2 == 0 else Color(0.96, 0.98, 1.0)
		elif dist_edge < GameConstants.FIVE_M_DIST:
			bc = Color(1.0, 0.86, 0.12) if idx % 2 == 0 else Color(0.10, 0.48, 0.95)
		else:
			bc = Color(0.10, 0.48, 0.95) if idx % 2 == 0 else Color(0.96, 0.98, 1.0)
		buoy_positions.append(Vector3(x, 0.04, -7.85))
		buoy_colors.append(bc)
		buoy_positions.append(Vector3(x, 0.04, 7.85))
		buoy_colors.append(bc)
		x += 0.72
		idx += 1

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var sph := SphereMesh.new()
	sph.radius = 0.14
	sph.height = 0.26
	sph.radial_segments = 8
	sph.rings = 6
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
	frame_mat.roughness = 0.22
	frame_mat.metallic = 0.2

	# Pali e traversa bianchi olimpici
	add_child(_make_box(Vector3(0.16, h + 0.15, 0.16), Vector3(x_line, h * 0.5, -hw), frame_mat))
	add_child(_make_box(Vector3(0.16, h + 0.15, 0.16), Vector3(x_line, h * 0.5, hw), frame_mat))
	add_child(_make_box(Vector3(0.16, 0.16, hw * 2.0 + 0.16), Vector3(x_line, h, 0.0), frame_mat))
	# Telaio posteriore
	add_child(_make_box(Vector3(GameConstants.GOAL_DEPTH, 0.12, 0.12), Vector3((x_line + x_back) * 0.5, h, -hw), frame_mat))
	add_child(_make_box(Vector3(GameConstants.GOAL_DEPTH, 0.12, 0.12), Vector3((x_line + x_back) * 0.5, h, hw), frame_mat))
	add_child(_make_box(Vector3(0.12, h, 0.12), Vector3(x_back, h * 0.5, -hw), frame_mat))
	add_child(_make_box(Vector3(0.12, h, 0.12), Vector3(x_back, h * 0.5, hw), frame_mat))
	add_child(_make_box(Vector3(0.12, 0.12, hw * 2.0), Vector3(x_back, h, 0.0), frame_mat))

	# Rete 3D vera a maglie bianche (MultiMeshInstance3D: nitida e leggerissima su WebGL2!)
	var net_node := Node3D.new()
	var net_bg := StandardMaterial3D.new()
	net_bg.albedo_color = Color(0.92, 0.96, 1.0, 0.16)
	net_bg.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	net_bg.cull_mode = BaseMaterial3D.CULL_DISABLED

	var net_origin := Vector3((x_line + x_back) * 0.5, h * 0.5, 0.0)
	var net_mesh_bg := _make_box(Vector3(GameConstants.GOAL_DEPTH, h, hw * 2.0), net_origin, net_bg, false)
	add_child(net_mesh_bg)

	var cord_transforms: Array[Transform3D] = []
	var thick := 0.024
	# Maglie posteriori (verticali + orizzontali)
	for i in range(1, 13):
		var z := lerpf(-hw, hw, float(i) / 13.0)
		cord_transforms.append(Transform3D(Basis.from_scale(Vector3(thick, h, thick)), Vector3(x_back, h * 0.5, z) - net_origin))
	for j in range(1, 5):
		var y := lerpf(0.0, h, float(j) / 5.0)
		cord_transforms.append(Transform3D(Basis.from_scale(Vector3(thick, thick, hw * 2.0)), Vector3(x_back, y, 0.0) - net_origin))
	# Maglie tetto (orizzontali + laterali)
	for i in range(1, 13):
		var z := lerpf(-hw, hw, float(i) / 13.0)
		cord_transforms.append(Transform3D(Basis.from_scale(Vector3(GameConstants.GOAL_DEPTH, thick, thick)), Vector3((x_line + x_back) * 0.5, h, z) - net_origin))
	for k in range(1, 5):
		var x := lerpf(x_line, x_back, float(k) / 5.0)
		cord_transforms.append(Transform3D(Basis.from_scale(Vector3(thick, thick, hw * 2.0)), Vector3(x, h, 0.0) - net_origin))
		# Maglie laterali (sinistra e destra)
		for sz in [-hw, hw]:
			cord_transforms.append(Transform3D(Basis.from_scale(Vector3(thick, h, thick)), Vector3(x, h * 0.5, sz) - net_origin))
	for j in range(1, 5):
		var y := lerpf(0.0, h, float(j) / 5.0)
		for sz in [-hw, hw]:
			cord_transforms.append(Transform3D(Basis.from_scale(Vector3(GameConstants.GOAL_DEPTH, thick, thick)), Vector3((x_line + x_back) * 0.5, y, sz) - net_origin))

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var unit_box := BoxMesh.new()
	unit_box.size = Vector3.ONE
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

	# Compensazione posizione per effetto rete che si gonfia
	return net_mesh_bg

func _build_zone_highlights() -> void:
	var m2 := StandardMaterial3D.new()
	m2.albedo_color = Color(1.0, 0.18, 0.18, 0.24)
	m2.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m2.emission_enabled = true
	m2.emission = Color(1.0, 0.18, 0.18)
	m2.emission_energy_multiplier = 0.6

	highlight_2m_left = _make_box(Vector3(GameConstants.TWO_M_DIST, 0.04, 15.8), Vector3(-13.0 + GameConstants.TWO_M_DIST * 0.5, 0.09, 0.0), m2, false)
	highlight_2m_right = _make_box(Vector3(GameConstants.TWO_M_DIST, 0.04, 15.8), Vector3(13.0 - GameConstants.TWO_M_DIST * 0.5, 0.09, 0.0), m2, false)
	highlight_2m_left.visible = false
	highlight_2m_right.visible = false
	add_child(highlight_2m_left)
	add_child(highlight_2m_right)

	var m5 := StandardMaterial3D.new()
	m5.albedo_color = Color(1.0, 0.86, 0.18, 0.18)
	m5.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m5.emission_enabled = true
	m5.emission = Color(1.0, 0.86, 0.18)
	m5.emission_energy_multiplier = 0.55

	highlight_5m_left = _make_box(Vector3(GameConstants.FIVE_M_DIST, 0.04, 15.8), Vector3(-13.0 + GameConstants.FIVE_M_DIST * 0.5, 0.08, 0.0), m5, false)
	highlight_5m_right = _make_box(Vector3(GameConstants.FIVE_M_DIST, 0.04, 15.8), Vector3(13.0 - GameConstants.FIVE_M_DIST * 0.5, 0.08, 0.0), m5, false)
	highlight_5m_left.visible = false
	highlight_5m_right.visible = false
	add_child(highlight_5m_left)
	add_child(highlight_5m_right)

func _make_box(sz: Vector3, pos: Vector3, mat: Material, cast_shadow: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	if not cast_shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
