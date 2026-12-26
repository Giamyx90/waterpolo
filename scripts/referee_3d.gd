class_name Referee3D
extends Node3D

var deck_z: float = -9.1
var look_dir: float = 1.0 # +1 guarda verso +Z (piscina), -1 guarda verso -Z

var _model: Node3D
var _anim_player: AnimationPlayer
var _card_mesh: MeshInstance3D
var _flag_mesh: MeshInstance3D
var _signal_timer: float = 0.0
var _time: float = 0.0

func setup(p_z: float, p_look_dir: float, athlete_scene: PackedScene) -> void:
	deck_z = p_z
	look_dir = p_look_dir
	position = Vector3(0.0, 0.15, deck_z)

	_model = athlete_scene.instantiate() as Node3D
	_model.scale = Vector3(1.02, 1.02, 1.02)
	_model.rotation.y = 0.0 if look_dir > 0.0 else PI
	add_child(_model)

	var white_mat := StandardMaterial3D.new()
	white_mat.albedo_color = Color(0.95, 0.96, 0.98)
	white_mat.roughness = 0.35

	var dark_mat := StandardMaterial3D.new()
	dark_mat.albedo_color = Color(0.14, 0.18, 0.24)
	dark_mat.roughness = 0.55

	_paint_referee(_model, white_mat, dark_mat)
	_anim_player = _find_anim_player(_model)
	_play_anim("idle")

	_flag_mesh = MeshInstance3D.new()
	var fbox := BoxMesh.new()
	fbox.size = Vector3(0.04, 0.42, 0.42)
	_flag_mesh.mesh = fbox
	_flag_mesh.material_override = white_mat
	_flag_mesh.position = Vector3(0.45, 1.85, 0.22 * look_dir)
	_flag_mesh.visible = false
	add_child(_flag_mesh)

	_card_mesh = MeshInstance3D.new()
	var cbox := BoxMesh.new()
	cbox.size = Vector3(0.24, 0.34, 0.04)
	_card_mesh.mesh = cbox
	_card_mesh.position = Vector3(-0.42, 2.05, 0.0)
	_card_mesh.visible = false
	add_child(_card_mesh)

func signal_foul(card_type: int = 0) -> void:
	_signal_timer = 2.2
	_flag_mesh.visible = true
	if card_type > 0:
		var cm := StandardMaterial3D.new()
		cm.albedo_color = Color(0.98, 0.14, 0.14) if card_type == 2 else Color(1.0, 0.88, 0.10)
		cm.emission_enabled = true
		cm.emission = cm.albedo_color
		cm.emission_energy_multiplier = 0.9
		_card_mesh.material_override = cm
		_card_mesh.visible = true
	else:
		_card_mesh.visible = false

func signal_goal() -> void:
	_signal_timer = 1.9
	_flag_mesh.visible = true
	_card_mesh.visible = false

func tick(delta: float, ball_x: float) -> void:
	_time += delta
	var tx := clampf(ball_x, -11.0, 11.0)
	var old_x := position.x
	position.x = lerpf(position.x, tx, minf(1.0, delta * 3.6))
	var moving := absf(position.x - old_x) > 0.015
	_play_anim("walk" if moving else "idle")

	if _signal_timer > 0.0:
		_signal_timer -= delta
		_flag_mesh.rotation.z = sin(_time * 18.0) * 0.45
		if _signal_timer <= 0.0:
			_flag_mesh.visible = false
			_card_mesh.visible = false

func _paint_referee(node: Node, mat_a: Material, mat_b: Material) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.material_override = mat_a if mi.name.to_lower().contains("surface") else mat_b
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for c in node.get_children():
		_paint_referee(c, mat_a, mat_b)

func _find_anim_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for c in node.get_children():
		var found := _find_anim_player(c)
		if found != null:
			return found
	return null

func _play_anim(hint: String) -> void:
	if _anim_player == null:
		return
	for a in _anim_player.get_animation_list():
		if a.to_lower().contains(hint):
			if _anim_player.current_animation != a:
				_anim_player.play(a, 0.2)
			return
