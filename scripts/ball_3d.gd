class_name Ball3D
extends Node3D

var velocity: Vector3 = Vector3.ZERO
var holder: Swimmer3D = null
var last_team: int = -1
var is_special: bool = false
var special_team: int = -1
var special_timer: float = 0.0

var _mesh: MeshInstance3D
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

	# Materiale gomma opaca da vera palla da pallanuoto (Mikasa/Kap7: zero effetto plastica lucida!)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _make_water_polo_texture()
	mat.roughness = 0.88
	mat.metallic = 0.0
	mat.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	_mesh.material_override = mat
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh)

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

func _make_water_polo_texture() -> ImageTexture:
	# Classica palla da pallanuoto ARANCIONE opaca con righe/scanalature nere in gomma ruvida!
	var w := 256
	var h := 128
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var col_orange := Color(0.95, 0.48, 0.08)
	var col_seam := Color(0.06, 0.06, 0.08)

	for y in range(h):
		var v := float(y) / float(h)
		for x in range(w):
			var u := float(x) / float(w)
			var panel_u := fposmod(u * 6.0, 1.0)
			var dist_u := minf(panel_u, 1.0 - panel_u)
			# Righe curve caratteristiche stile Mikasa da pallanuoto
			var wave_eq := absf(v - 0.5 - sin(u * TAU * 3.0) * 0.04)
			var polar := (v < 0.09 or v > 0.91)
			var grain := sin(float(x * 19 + y * 37)) * 0.020 # micro-grip gomma opaca
			var c := Color(
				clampf(col_orange.r + grain, 0.0, 1.0),
				clampf(col_orange.g + grain * 0.7, 0.0, 1.0),
				clampf(col_orange.b + grain * 0.3, 0.0, 1.0)
			)
			if dist_u < 0.042 or wave_eq < 0.032 or polar:
				c = col_seam
			img.set_pixel(x, y, c)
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
