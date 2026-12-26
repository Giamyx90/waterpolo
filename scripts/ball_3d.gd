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

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.88, 0.14)
	if ResourceLoader.exists("res://assets/equipment/ball_volley2.png"):
		mat.albedo_texture = load("res://assets/equipment/ball_volley2.png")
	mat.roughness = 0.24
	mat.metallic = 0.05
	_mesh.material_override = mat
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh)

	_aura = MeshInstance3D.new()
	var am := SphereMesh.new()
	am.radius = GameConstants.BALL_RADIUS * 1.9
	am.height = GameConstants.BALL_RADIUS * 3.8
	_aura.mesh = am
	var amat := StandardMaterial3D.new()
	amat.albedo_color = Color(0.28, 0.88, 1.0, 0.38)
	amat.emission_enabled = true
	amat.emission = Color(0.28, 0.88, 1.0)
	amat.emission_energy_multiplier = 2.6
	amat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_aura.material_override = amat
	_aura.visible = false
	_aura.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_aura)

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
	amat.albedo_color = Color(col.r, col.g, col.b, 0.42)
	amat.emission = col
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
