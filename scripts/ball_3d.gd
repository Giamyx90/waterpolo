class_name Ball3D
extends Node3D

var velocity: Vector3 = Vector3.ZERO
var holder: Swimmer3D = null
var last_team: int = -1
var is_special: bool = false
var special_team: int = -1
var special_timer: float = 0.0

var _mesh: MeshInstance3D
var _shadow: MeshInstance3D
var _aura: MeshInstance3D
var _time: float = 0.0

func _ready() -> void:
	_mesh = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = GameConstants.BALL_RADIUS
	sm.height = GameConstants.BALL_RADIUS * 2.0
	sm.radial_segments = 24
	sm.rings = 16
	_mesh.mesh = sm

	# PBR gomma opaca con Normal Map antiscivolo (classica palla arancione a righe nere!)
	var tex_pair := _make_water_polo_textures()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex_pair["albedo"]
	mat.normal_enabled = true
	mat.normal_texture = tex_pair["normal"]
	mat.normal_scale = 0.9
	mat.roughness = 0.88
	mat.metallic = 0.0
	mat.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	_mesh.material_override = mat
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh)

	# Contact Shadow morbida sulla superficie dell'acqua
	_shadow = MeshInstance3D.new()
	var qm := PlaneMesh.new()
	qm.size = Vector2(0.72, 0.72)
	_shadow.mesh = qm
	var sh_mat := StandardMaterial3D.new()
	sh_mat.albedo_texture = _make_blob_shadow_tex()
	sh_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sh_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shadow.material_override = sh_mat
	_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shadow.top_level = true
	add_child(_shadow)

	_aura = MeshInstance3D.new()
	var am := SphereMesh.new()
	am.radius = GameConstants.BALL_RADIUS * 1.9
	am.height = GameConstants.BALL_RADIUS * 3.8
	_aura.mesh = am
	var amat := StandardMaterial3D.new()
	amat.albedo_color = Color(0.28, 0.88, 1.0, 0.34)
	amat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	amat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_aura.material_override = amat
	_aura.visible = false
	_aura.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_aura)

func _make_water_polo_textures() -> Dictionary:
	var w := 256
	var h := 128
	var albedo_img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var normal_img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var col_orange := Color(0.95, 0.48, 0.08)
	var col_seam := Color(0.06, 0.06, 0.08)

	for y in range(h):
		var v := float(y) / float(h)
		for x in range(w):
			var u := float(x) / float(w)
			var panel_u := fposmod(u * 6.0, 1.0)
			var dist_u := minf(panel_u, 1.0 - panel_u)
			var wave_eq := absf(v - 0.5 - sin(u * TAU * 3.0) * 0.04)
			var polar := (v < 0.09 or v > 0.91)
			var is_seam := (dist_u < 0.042 or wave_eq < 0.032 or polar)

			# Micro-grip gomma ruvida (albedo + derivata per normal map)
			var gx := cos(float(x * 19 + y * 37)) * 0.16
			var gy := sin(float(x * 23 - y * 29)) * 0.16
			var grain := gx * 0.08
			var c := col_seam if is_seam else Color(
				clampf(col_orange.r + grain, 0.0, 1.0),
				clampf(col_orange.g + grain * 0.7, 0.0, 1.0),
				clampf(col_orange.b + grain * 0.3, 0.0, 1.0)
			)
			albedo_img.set_pixel(x, y, c)

			var nx := clampf(0.5 + (0.0 if not is_seam else -0.22) + gx * 0.5, 0.0, 1.0)
			var ny := clampf(0.5 + (0.0 if not is_seam else -0.22) + gy * 0.5, 0.0, 1.0)
			normal_img.set_pixel(x, y, Color(nx, ny, 0.96, 1.0))

	return {
		"albedo": ImageTexture.create_from_image(albedo_img),
		"normal": ImageTexture.create_from_image(normal_img),
	}

func _make_blob_shadow_tex() -> ImageTexture:
	var sz := 64
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half := float(sz) * 0.5
	for y in range(sz):
		for x in range(sz):
			var d := Vector2(float(x) - half + 0.5, float(y) - half + 0.5).length() / half
			var a := clampf((1.0 - d * d) * 0.42, 0.0, 0.42)
			img.set_pixel(x, y, Color(0.01, 0.06, 0.14, a))
	return ImageTexture.create_from_image(img)

func reset_center() -> void:
	position = Vector3(0.0, GameConstants.BALL_RADIUS + 0.04, 0.0)
	velocity = Vector3.ZERO
	holder = null
	is_special = false
	special_team = -1
	special_timer = 0.0
	_aura.visible = false

func activate_special(team: int, duration: float = 1.7) -> void:
	is_special = true
	special_team = team
	special_timer = duration
	var col := GameConstants.BLUE_GLOW if team == 0 else GameConstants.RED_GLOW
	var amat := _aura.material_override as StandardMaterial3D
	amat.albedo_color = Color(col.r, col.g, col.b, 0.38)
	_aura.visible = true

func tick_visual(delta: float) -> void:
	_time += delta
	if special_timer > 0.0:
		special_timer -= delta
		if special_timer <= 0.0 or velocity.length() < 5.0:
			is_special = false
	_aura.visible = is_special
	if is_special:
		var s := 1.0 + sin(_time * 26.0) * 0.14
		_aura.scale = Vector3.ONE * s
	var spd := velocity.length()
	if spd > 0.2:
		_mesh.rotation.x += delta * spd * 1.4
		_mesh.rotation.z -= delta * spd * 0.9

	# Aggiorna contact shadow sulla superficie acqua (scala in base all'altezza!)
	if _shadow != null:
		var h := maxf(0.0, position.y - GameConstants.BALL_RADIUS)
		var sc := clampf(1.0 + h * 0.14, 1.0, 1.9)
		_shadow.global_position = Vector3(position.x, 0.085, position.z)
		_shadow.scale = Vector3(sc, 1.0, sc)
