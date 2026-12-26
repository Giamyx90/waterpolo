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

	# Pelle naturale (viso/braccia/mani), poi vestito completo da arbitro olimpico!
	var skin_mat := StandardMaterial3D.new()
	skin_mat.albedo_color = Color(0.86, 0.67, 0.52)
	skin_mat.roughness = 0.50
	_paint_referee(_model, skin_mat)

	var white_mat := StandardMaterial3D.new()
	white_mat.albedo_color = Color(0.96, 0.97, 0.99)
	white_mat.roughness = 0.36

	var navy_mat := StandardMaterial3D.new()
	navy_mat.albedo_color = Color(0.08, 0.14, 0.28)
	navy_mat.roughness = 0.45

	var shoe_mat := StandardMaterial3D.new()
	shoe_mat.albedo_color = Color(0.92, 0.93, 0.95)
	shoe_mat.roughness = 0.40

	_skeleton = _find_skeleton(_model)
	if _skeleton != null:
		_idx_uarm_r = _skeleton.find_bone("upperarm_r")
		if _idx_uarm_r >= 0:
			_rest_uarm_r = _skeleton.get_bone_rest(_idx_uarm_r).basis.get_rotation_quaternion()

		_attach_uniform(white_mat, navy_mat, shoe_mat)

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

func _attach_uniform(white_mat: Material, navy_mat: Material, shoe_mat: Material) -> void:
	# Polo bianca olimpica sul busto
	if _skeleton.find_bone("spine_02") >= 0:
		var torso_att := BoneAttachment3D.new()
		torso_att.bone_name = "spine_02"
		_skeleton.add_child(torso_att)

		var shirt := MeshInstance3D.new()
		var sc := CylinderMesh.new()
		sc.top_radius = 0.225; sc.bottom_radius = 0.20; sc.height = 0.48; sc.radial_segments = 14
		shirt.mesh = sc
		shirt.material_override = white_mat
		shirt.position = Vector3(0.0, 0.08, 0.0)
		shirt.scale = Vector3(1.12, 1.0, 0.78)
		shirt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		torso_att.add_child(shirt)

		# Colletto e cordino fischietto blu navy
		var collar := MeshInstance3D.new()
		var cc := CylinderMesh.new()
		cc.top_radius = 0.13; cc.bottom_radius = 0.16; cc.height = 0.08; cc.radial_segments = 12
		collar.mesh = cc
		collar.material_override = navy_mat
		collar.position = Vector3(0.0, 0.31, 0.0)
		collar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		torso_att.add_child(collar)

		# Maniche corte bianche
		for sx in [-0.24, 0.24]:
			var sleeve := MeshInstance3D.new()
			var sl := CylinderMesh.new()
			sl.top_radius = 0.09; sl.bottom_radius = 0.082; sl.height = 0.18; sl.radial_segments = 10
			sleeve.mesh = sl
			sleeve.material_override = white_mat
			sleeve.position = Vector3(sx, 0.22, 0.0)
			sleeve.rotation.z = PI * 0.5
			sleeve.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			torso_att.add_child(sleeve)

		# Fischietto argentato sul petto
		var whistle := MeshInstance3D.new()
		var wb := BoxMesh.new()
		wb.size = Vector3(0.055, 0.04, 0.045)
		whistle.mesh = wb
		var wmat := StandardMaterial3D.new()
		wmat.albedo_color = Color(0.86, 0.88, 0.92)
		wmat.metallic = 0.85; wmat.roughness = 0.18
		whistle.material_override = wmat
		whistle.position = Vector3(0.0, 0.14, 0.175)
		whistle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		torso_att.add_child(whistle)

	# Pantaloni lunghi / Bermuda blu navy
	if _skeleton.find_bone("pelvis") >= 0:
		var hip_att := BoneAttachment3D.new()
		hip_att.bone_name = "pelvis"
		_skeleton.add_child(hip_att)

		var waist := MeshInstance3D.new()
		var wc := CylinderMesh.new()
		wc.top_radius = 0.21; wc.bottom_radius = 0.20; wc.height = 0.24; wc.radial_segments = 14
		waist.mesh = wc
		waist.material_override = navy_mat
		waist.position = Vector3(0.0, -0.02, 0.0)
		waist.scale = Vector3(1.10, 1.0, 0.82)
		waist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hip_att.add_child(waist)

	for pair in [["thigh_l", "calf_l"], ["thigh_r", "calf_r"]]:
		var tb := String(pair[0])
		if _skeleton.find_bone(tb) >= 0:
			var tatt := BoneAttachment3D.new()
			tatt.bone_name = tb
			_skeleton.add_child(tatt)
			var pant := MeshInstance3D.new()
			var pc := CylinderMesh.new()
			pc.top_radius = 0.115; pc.bottom_radius = 0.095; pc.height = 0.44; pc.radial_segments = 10
			pant.mesh = pc
			pant.material_override = navy_mat
			pant.position = Vector3(0.0, 0.18, 0.0)
			pant.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			tatt.add_child(pant)

		var cb := String(pair[1])
		if _skeleton.find_bone(cb) >= 0:
			var catt := BoneAttachment3D.new()
			catt.bone_name = cb
			_skeleton.add_child(catt)
			var shin := MeshInstance3D.new()
			var shc := CylinderMesh.new()
			shc.top_radius = 0.09; shc.bottom_radius = 0.07; shc.height = 0.42; shc.radial_segments = 10
			shin.mesh = shc
			shin.material_override = navy_mat
			shin.position = Vector3(0.0, 0.19, 0.0)
			shin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			catt.add_child(shin)

	# Scarpe bianche da piscina
	for fb in ["foot_l", "foot_r"]:
		if _skeleton.find_bone(fb) >= 0:
			var fatt := BoneAttachment3D.new()
			fatt.bone_name = fb
			_skeleton.add_child(fatt)
			var shoe := MeshInstance3D.new()
			var shb := BoxMesh.new()
			shb.size = Vector3(0.13, 0.09, 0.28)
			shoe.mesh = shb
			shoe.material_override = shoe_mat
			shoe.position = Vector3(0.0, 0.02, 0.07)
			shoe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			fatt.add_child(shoe)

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

func _paint_referee(node: Node, mat_skin: Material) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.name.to_lower().contains("superhero"):
			mi.material_override = mat_skin
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in node.get_children():
		_paint_referee(c, mat_skin)

func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for c in node.get_children():
		var f := _find_skeleton(c)
		if f != null:
			return f
	return null
