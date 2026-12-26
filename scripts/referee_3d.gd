class_name Referee3D
extends Node3D

var deck_z: float = -9.1
var look_dir: float = 1.0 # +1 guarda verso +Z (piscina), -1 guarda verso -Z

var _model: Node3D
var _skeleton: Skeleton3D
var _idx_uarm_r: int = -1
var _rest_uarm_r: Quaternion = Quaternion.IDENTITY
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
	_paint_referee(_model, white_mat)

	_skeleton = _find_skeleton(_model)
	if _skeleton != null:
		_idx_uarm_r = _skeleton.find_bone("upperarm_r")
		if _idx_uarm_r >= 0:
			_rest_uarm_r = _skeleton.get_bone_rest(_idx_uarm_r).basis.get_rotation_quaternion()

		var attach := BoneAttachment3D.new()
		attach.bone_name = "hand_r"
		_skeleton.add_child(attach)

		_flag_mesh = MeshInstance3D.new()
		var fbox := BoxMesh.new()
		fbox.size = Vector3(0.04, 0.38, 0.38)
		_flag_mesh.mesh = fbox
		_flag_mesh.material_override = white_mat
		_flag_mesh.position = Vector3(0.0, 0.22, 0.0)
		_flag_mesh.visible = false
		_flag_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		attach.add_child(_flag_mesh)

		_card_mesh = MeshInstance3D.new()
		var cbox := BoxMesh.new()
		cbox.size = Vector3(0.20, 0.28, 0.03)
		_card_mesh.mesh = cbox
		_card_mesh.position = Vector3(0.0, 0.24, 0.08)
		_card_mesh.visible = false
		_card_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		attach.add_child(_card_mesh)

func signal_foul(card_type: int = 0) -> void:
	_signal_timer = 2.2
	if _flag_mesh != null:
		_flag_mesh.visible = (card_type == 0)
	if _card_mesh != null:
		if card_type > 0:
			var cm := StandardMaterial3D.new()
			cm.albedo_color = Color(0.98, 0.14, 0.14) if card_type == 2 else Color(1.0, 0.88, 0.10)
			cm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			_card_mesh.material_override = cm
			_card_mesh.visible = true
		else:
			_card_mesh.visible = false

func signal_goal() -> void:
	_signal_timer = 1.9
	if _flag_mesh != null: _flag_mesh.visible = true
	if _card_mesh != null: _card_mesh.visible = false

func tick(delta: float, ball_x: float) -> void:
	_time += delta
	var tx := clampf(ball_x, -11.0, 11.0)
	var old_x := position.x
	position.x = lerpf(position.x, tx, minf(1.0, delta * 3.6))
	var moving := absf(position.x - old_x) > 0.015
	_model.position.y = absf(sin(_time * 8.0)) * (0.04 if moving else 0.0)

	if _signal_timer > 0.0:
		_signal_timer -= delta
		if _skeleton != null and _idx_uarm_r >= 0:
			_skeleton.set_bone_pose_rotation(_idx_uarm_r, _rest_uarm_r * Quaternion.from_euler(Vector3(-2.6, 0.0, 0.25 + sin(_time * 12.0) * 0.15)))
		if _signal_timer <= 0.0:
			if _flag_mesh != null: _flag_mesh.visible = false
			if _card_mesh != null: _card_mesh.visible = false
			if _skeleton != null and _idx_uarm_r >= 0:
				_skeleton.set_bone_pose_rotation(_idx_uarm_r, _rest_uarm_r)

func _paint_referee(node: Node, mat_a: Material) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.name.to_lower().contains("superhero"):
			mi.material_override = mat_a
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in node.get_children():
		_paint_referee(c, mat_a)

func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for c in node.get_children():
		var f := _find_skeleton(c)
		if f != null:
			return f
	return null
