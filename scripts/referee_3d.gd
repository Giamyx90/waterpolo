class_name Referee3D
extends Node3D

var deck_z: float = -11.2
var look_dir: float = 1.0 # +1 guarda verso +Z (piscina), -1 guarda verso -Z

var _model: Node3D
var _skeleton: Skeleton3D
var _idx_uarm_l: int = -1
var _idx_uarm_r: int = -1
var _idx_thigh_l: int = -1
var _idx_thigh_r: int = -1
var _idx_calf_l: int = -1
var _idx_calf_r: int = -1

var _rest_uarm_l: Quaternion = Quaternion.IDENTITY
var _rest_uarm_r: Quaternion = Quaternion.IDENTITY
var _rest_thigh_l: Quaternion = Quaternion.IDENTITY
var _rest_thigh_r: Quaternion = Quaternion.IDENTITY
var _rest_calf_l: Quaternion = Quaternion.IDENTITY
var _rest_calf_r: Quaternion = Quaternion.IDENTITY

var _card_mesh: MeshInstance3D
var _signal_timer: float = 0.0
var _signal_mode: String = "none" # "foul", "exclusion", "penalty", "goal"
var _signal_dir_x: float = 1.0
var _walk_phase: float = 0.0
var _time: float = 0.0

func setup(p_z: float, p_look_dir: float, athlete_scene: PackedScene) -> void:
	deck_z = p_z
	look_dir = p_look_dir
	position = Vector3(0.0, 0.15, deck_z)

	_model = athlete_scene.instantiate() as Node3D
	_model.scale = Vector3(1.02, 1.02, 1.02)
	_model.rotation.y = 0.0 if look_dir > 0.0 else PI
	add_child(_model)

	# Contact Shadow morbida sotto i piedi dell'arbitro sul deck
	var sh := MeshInstance3D.new()
	var qm := PlaneMesh.new()
	qm.size = Vector2(0.95, 0.95)
	sh.mesh = qm
	var sh_img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for sy in range(32):
		for sx in range(32):
			var d := Vector2(float(sx) - 15.5, float(sy) - 15.5).length() / 16.0
			var a := clampf((1.0 - d * d) * 0.45, 0.0, 0.45)
			sh_img.set_pixel(sx, sy, Color(0.02, 0.05, 0.10, a))
	var sh_mat := StandardMaterial3D.new()
	sh_mat.albedo_texture = ImageTexture.create_from_image(sh_img)
	sh_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sh_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sh.material_override = sh_mat
	sh.position = Vector3(0.0, 0.02, 0.0)
	sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sh)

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
		_idx_uarm_l = _skeleton.find_bone("upperarm_l")
		_idx_uarm_r = _skeleton.find_bone("upperarm_r")
		_idx_thigh_l = _skeleton.find_bone("thigh_l")
		_idx_thigh_r = _skeleton.find_bone("thigh_r")
		_idx_calf_l = _skeleton.find_bone("calf_l")
		_idx_calf_r = _skeleton.find_bone("calf_r")

		if _idx_uarm_l >= 0: _rest_uarm_l = _skeleton.get_bone_rest(_idx_uarm_l).basis.get_rotation_quaternion()
		if _idx_uarm_r >= 0: _rest_uarm_r = _skeleton.get_bone_rest(_idx_uarm_r).basis.get_rotation_quaternion()
		if _idx_thigh_l >= 0: _rest_thigh_l = _skeleton.get_bone_rest(_idx_thigh_l).basis.get_rotation_quaternion()
		if _idx_thigh_r >= 0: _rest_thigh_r = _skeleton.get_bone_rest(_idx_thigh_r).basis.get_rotation_quaternion()
		if _idx_calf_l >= 0: _rest_calf_l = _skeleton.get_bone_rest(_idx_calf_l).basis.get_rotation_quaternion()
		if _idx_calf_r >= 0: _rest_calf_r = _skeleton.get_bone_rest(_idx_calf_r).basis.get_rotation_quaternion()

		_attach_uniform(white_mat, navy_mat, shoe_mat)

		# Cartellino giallo/rosso (solo per ammonizione/espulsione)
		var attach := BoneAttachment3D.new()
		attach.bone_name = "hand_r"
		_skeleton.add_child(attach)
		_card_mesh = MeshInstance3D.new()
		var cbox := BoxMesh.new()
		cbox.size = Vector3(0.18, 0.26, 0.025)
		_card_mesh.mesh = cbox
		_card_mesh.position = Vector3(0.0, 0.22, 0.06)
		_card_mesh.visible = false
		_card_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		attach.add_child(_card_mesh)

func _attach_uniform(white_mat: Material, navy_mat: Material, shoe_mat: Material) -> void:
	# Polo bianca World Aquatics con colletto navy, maniche corte e fischietto Fox 40
	if _skeleton.find_bone("spine_02") >= 0:
		var torso_att := BoneAttachment3D.new()
		torso_att.bone_name = "spine_02"
		_skeleton.add_child(torso_att)

		var shirt := MeshInstance3D.new()
		var sc := CylinderMesh.new()
		sc.top_radius = 0.225; sc.bottom_radius = 0.20; sc.height = 0.48; sc.radial_segments = 14
		shirt.mesh = sc; shirt.material_override = white_mat
		shirt.position = Vector3(0.0, 0.08, 0.0); shirt.scale = Vector3(1.12, 1.0, 0.78)
		shirt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		torso_att.add_child(shirt)

		var collar := MeshInstance3D.new()
		var cc := CylinderMesh.new()
		cc.top_radius = 0.13; cc.bottom_radius = 0.16; cc.height = 0.08; cc.radial_segments = 12
		collar.mesh = cc; collar.material_override = navy_mat
		collar.position = Vector3(0.0, 0.31, 0.0)
		collar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		torso_att.add_child(collar)

		for sx in [-0.24, 0.24]:
			var sleeve := MeshInstance3D.new()
			var sl := CylinderMesh.new()
			sl.top_radius = 0.09; sl.bottom_radius = 0.082; sl.height = 0.18; sl.radial_segments = 10
			sleeve.mesh = sl; sleeve.material_override = white_mat
			sleeve.position = Vector3(sx, 0.22, 0.0); sleeve.rotation.z = PI * 0.5
			sleeve.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			torso_att.add_child(sleeve)

		var whistle := MeshInstance3D.new()
		var wb := BoxMesh.new(); wb.size = Vector3(0.055, 0.04, 0.045)
		whistle.mesh = wb
		var wmat := StandardMaterial3D.new()
		wmat.albedo_color = Color(0.86, 0.88, 0.92); wmat.metallic = 0.85; wmat.roughness = 0.18
		whistle.material_override = wmat; whistle.position = Vector3(0.0, 0.14, 0.175)
		whistle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		torso_att.add_child(whistle)

	# Cuffia radio arbitro internazionale sulla testa
	if _skeleton.find_bone("Head") >= 0:
		var hatt := BoneAttachment3D.new()
		hatt.bone_name = "Head"
		_skeleton.add_child(hatt)
		var ear := MeshInstance3D.new()
		var ec := CylinderMesh.new()
		ec.top_radius = 0.04; ec.bottom_radius = 0.04; ec.height = 0.03; ec.radial_segments = 8
		ear.mesh = ec; ear.material_override = navy_mat
		ear.position = Vector3(0.14, 0.08, 0.0); ear.rotation.z = PI * 0.5
		ear.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hatt.add_child(ear)

	# Pantaloni/bermuda blu navy
	if _skeleton.find_bone("pelvis") >= 0:
		var hip_att := BoneAttachment3D.new()
		hip_att.bone_name = "pelvis"
		_skeleton.add_child(hip_att)
		var waist := MeshInstance3D.new()
		var wc := CylinderMesh.new()
		wc.top_radius = 0.21; wc.bottom_radius = 0.20; wc.height = 0.24; wc.radial_segments = 14
		waist.mesh = wc; waist.material_override = navy_mat
		waist.position = Vector3(0.0, -0.02, 0.0); waist.scale = Vector3(1.10, 1.0, 0.82)
		waist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hip_att.add_child(waist)

	for pair in [["thigh_l", "calf_l"], ["thigh_r", "calf_r"]]:
		var tb := String(pair[0])
		if _skeleton.find_bone(tb) >= 0:
			var tatt := BoneAttachment3D.new(); tatt.bone_name = tb; _skeleton.add_child(tatt)
			var pant := MeshInstance3D.new()
			var pc := CylinderMesh.new()
			pc.top_radius = 0.115; pc.bottom_radius = 0.095; pc.height = 0.44; pc.radial_segments = 10
			pant.mesh = pc; pant.material_override = navy_mat; pant.position = Vector3(0.0, 0.18, 0.0)
			pant.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			tatt.add_child(pant)
		var cb := String(pair[1])
		if _skeleton.find_bone(cb) >= 0:
			var catt := BoneAttachment3D.new(); catt.bone_name = cb; _skeleton.add_child(catt)
			var shin := MeshInstance3D.new()
			var shc := CylinderMesh.new()
			shc.top_radius = 0.09; shc.bottom_radius = 0.07; shc.height = 0.42; shc.radial_segments = 10
			shin.mesh = shc; shin.material_override = navy_mat; shin.position = Vector3(0.0, 0.19, 0.0)
			shin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			catt.add_child(shin)

	# Scarpe bianche da piscina
	for fb in ["foot_l", "foot_r"]:
		if _skeleton.find_bone(fb) >= 0:
			var fatt := BoneAttachment3D.new(); fatt.bone_name = fb; _skeleton.add_child(fatt)
			var shoe := MeshInstance3D.new()
			var shb := BoxMesh.new(); shb.size = Vector3(0.13, 0.09, 0.28)
			shoe.mesh = shb; shoe.material_override = shoe_mat; shoe.position = Vector3(0.0, 0.02, 0.07)
			shoe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			fatt.add_child(shoe)

func signal_foul(card_type: int = 0) -> void:
	_signal_timer = 2.0
	_signal_mode = "exclusion" if card_type > 0 else "foul"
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
	_signal_mode = "goal"
	if _card_mesh != null: _card_mesh.visible = false

func _apply_arm(idx: int, rest_q: Quaternion, world_euler: Vector3) -> void:
	if idx >= 0:
		_skeleton.set_bone_pose_rotation(idx, Quaternion.from_euler(world_euler) * rest_q)

func tick(delta: float, ball_x: float) -> void:
	_time += delta
	var tx := clampf(ball_x, -12.0, 12.0)
	var dx := tx - position.x
	var step := dx * minf(1.0, delta * 3.8)
	position.x += step
	var moving := absf(dx) > 0.22
	if moving:
		_walk_phase += delta * 7.5
		_signal_dir_x = 1.0 if dx > 0.0 else -1.0

	# Camminata naturale lungo il bordo vasca (niente effetto statua che scivola!)
	var leg_swing := sin(_walk_phase) * (0.42 if moving else 0.0)
	_model.position.y = absf(sin(_walk_phase)) * (0.035 if moving else 0.0)
	if _skeleton != null:
		if _idx_thigh_l >= 0:
			_skeleton.set_bone_pose_rotation(_idx_thigh_l, _rest_thigh_l * Quaternion.from_euler(Vector3(-leg_swing, 0.0, 0.0)))
		if _idx_thigh_r >= 0:
			_skeleton.set_bone_pose_rotation(_idx_thigh_r, _rest_thigh_r * Quaternion.from_euler(Vector3(leg_swing, 0.0, 0.0)))
		if _idx_calf_l >= 0:
			_skeleton.set_bone_pose_rotation(_idx_calf_l, _rest_calf_l * Quaternion.from_euler(Vector3(maxf(0.0, leg_swing) * 0.55, 0.0, 0.0)))
		if _idx_calf_r >= 0:
			_skeleton.set_bone_pose_rotation(_idx_calf_r, _rest_calf_r * Quaternion.from_euler(Vector3(maxf(0.0, -leg_swing) * 0.55, 0.0, 0.0)))

		if _signal_timer > 0.0:
			_signal_timer -= delta
			if _signal_mode == "goal":
				# Segnale ufficiale goal: braccio puntato verso il centro vasca!
				_apply_arm(_idx_uarm_r, _rest_uarm_r, Vector3(-1.35, 0.0, -0.35))
				_apply_arm(_idx_uarm_l, _rest_uarm_l, Vector3(0.0, 0.0, 1.05))
			elif _signal_mode == "exclusion":
				# Segnale espulsione: braccio alzato con cartellino + altro braccio verso il pozzetto!
				_apply_arm(_idx_uarm_r, _rest_uarm_r, Vector3(-2.55, 0.0, -0.20))
				_apply_arm(_idx_uarm_l, _rest_uarm_l, Vector3(-1.25, 0.0, 0.85))
			else:
				# Segnale fallo ordinario: braccio teso in direzione d'attacco!
				_apply_arm(_idx_uarm_r, _rest_uarm_r, Vector3(-1.45, 0.0, -0.25))
				_apply_arm(_idx_uarm_l, _rest_uarm_l, Vector3(-0.35, 0.0, 0.95))
			if _signal_timer <= 0.0:
				_signal_mode = "none"
				if _card_mesh != null: _card_mesh.visible = false
		else:
			# Braccia lungo i fianchi con leggera oscillazione da camminata
			var arm_s := leg_swing * 0.55
			_apply_arm(_idx_uarm_l, _rest_uarm_l, Vector3(arm_s, 0.0, 1.10))
			_apply_arm(_idx_uarm_r, _rest_uarm_r, Vector3(-arm_s, 0.0, -1.10))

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
