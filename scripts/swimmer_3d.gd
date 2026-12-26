class_name Swimmer3D
extends Node3D

var team: int = 0 # 0 = Azzurri (Blu), 1 = Sharks (Rosso)
var role: String = "FIELD" # "GK" o "FIELD"
var number: int = 1
var is_captain: bool = false
var is_selected: bool = false
var home_pos: Vector3 = Vector3.ZERO
var velocity: Vector3 = Vector3.ZERO
var facing: Vector3 = Vector3(1, 0, 0)

var swim_phase: float = 0.0
var dash_timer: float = 0.0
var dash_cooldown: float = 0.0
var tackle_timer: float = 0.0
var stun_timer: float = 0.0
var throw_anim: float = 0.0
var pickup_cooldown: float = 0.0
var charge_ratio: float = 0.0
var has_ball: bool = false

# Regole reali pallanuoto
var stamina: float = 100.0
var personal_fouls: int = 0
var is_excluded: bool = false
var is_fouled_out: bool = false
var exclusion_timer: float = 0.0
var offside_timer: float = 0.0
var is_offside_warn: bool = false
var goal_dive_timer: float = 0.0

var _model_root: Node3D
var _skeleton: Skeleton3D
var is_backstroke: bool = false
var is_replay_override: bool = false
var _idx_head: int = -1
var _idx_spine2: int = -1
var _idx_uarm_l: int = -1
var _idx_larm_l: int = -1
var _idx_uarm_r: int = -1
var _idx_larm_r: int = -1

var _selection_ring: MeshInstance3D
var _offside_ring: MeshInstance3D
var _wake_ring: MeshInstance3D
var _card_mesh: MeshInstance3D
var _card_timer: float = 0.0
var _wake_time: float = 0.0

# Pose base salvate per animazione procedurale pulita
var _rest_uarm_l: Quaternion = Quaternion.IDENTITY
var _rest_larm_l: Quaternion = Quaternion.IDENTITY
var _rest_uarm_r: Quaternion = Quaternion.IDENTITY
var _rest_larm_r: Quaternion = Quaternion.IDENTITY
var _rest_head: Quaternion = Quaternion.IDENTITY
var _rest_spine2: Quaternion = Quaternion.IDENTITY

func setup(p_team: int, p_role: String, p_num: int, p_home: Vector3, athlete_scene: PackedScene, p_captain: bool = false) -> void:
	team = p_team
	role = p_role
	number = p_num
	home_pos = p_home
	position = Vector3(p_home.x, GameConstants.SWIMMER_Y, p_home.z)
	is_captain = p_captain
	facing = Vector3(1, 0, 0) if team == 0 else Vector3(-1, 0, 0)
	swim_phase = float(p_num) * 1.37

	# Modello umano reale CC0 Quaternius
	_model_root = athlete_scene.instantiate() as Node3D
	_model_root.scale = Vector3(1.06, 1.06, 1.06)
	add_child(_model_root)

	# Pelle umana naturale distinta per ogni atleta (zero manichini!)
	var skin_tones := [
		Color(0.89, 0.70, 0.55),
		Color(0.82, 0.61, 0.46),
		Color(0.70, 0.49, 0.35),
		Color(0.93, 0.75, 0.61),
	]
	var mat_skin := StandardMaterial3D.new()
	mat_skin.albedo_color = skin_tones[(number + team * 2) % skin_tones.size()]
	mat_skin.roughness = 0.54
	_apply_human_materials(_model_root, mat_skin)

	# Trova lo scheletro reale per animazione di NUOTO VERO + calottina incollata alla testa!
	_skeleton = _find_skeleton(_model_root)
	if _skeleton != null:
		_idx_head = _skeleton.find_bone("Head")
		_idx_spine2 = _skeleton.find_bone("spine_02")
		_idx_uarm_l = _skeleton.find_bone("upperarm_l")
		_idx_larm_l = _skeleton.find_bone("lowerarm_l")
		_idx_uarm_r = _skeleton.find_bone("upperarm_r")
		_idx_larm_r = _skeleton.find_bone("lowerarm_r")

		if _idx_head >= 0: _rest_head = _skeleton.get_bone_rest(_idx_head).basis.get_rotation_quaternion()
		if _idx_spine2 >= 0: _rest_spine2 = _skeleton.get_bone_rest(_idx_spine2).basis.get_rotation_quaternion()
		if _idx_uarm_l >= 0: _rest_uarm_l = _skeleton.get_bone_rest(_idx_uarm_l).basis.get_rotation_quaternion()
		if _idx_larm_l >= 0: _rest_larm_l = _skeleton.get_bone_rest(_idx_larm_l).basis.get_rotation_quaternion()
		if _idx_uarm_r >= 0: _rest_uarm_r = _skeleton.get_bone_rest(_idx_uarm_r).basis.get_rotation_quaternion()
		if _idx_larm_r >= 0: _rest_larm_r = _skeleton.get_bone_rest(_idx_larm_r).basis.get_rotation_quaternion()

		_attach_water_polo_cap()

	# Indicatori sobri stile trasmissione TV (niente anelli neon esagerati)
	_selection_ring = _make_ring(0.70, 0.78, Color(1.0, 0.90, 0.22, 0.78))
	_selection_ring.position = Vector3(0.0, -GameConstants.SWIMMER_Y + 0.05, 0.0)
	_selection_ring.visible = false
	add_child(_selection_ring)

	_offside_ring = _make_ring(0.86, 0.98, Color(0.98, 0.22, 0.22, 0.85))
	_offside_ring.position = Vector3(0.0, -GameConstants.SWIMMER_Y + 0.06, 0.0)
	_offside_ring.visible = false
	add_child(_offside_ring)

	_wake_ring = _make_ring(0.46, 0.56, Color(0.90, 0.97, 1.0, 0.36))
	_wake_ring.position = Vector3(0.0, -GameConstants.SWIMMER_Y + 0.03, 0.0)
	add_child(_wake_ring)

	_card_mesh = MeshInstance3D.new()
	var cbox := BoxMesh.new()
	cbox.size = Vector3(0.28, 0.38, 0.04)
	_card_mesh.mesh = cbox
	_card_mesh.position = Vector3(0.38, 2.32, 0.0)
	_card_mesh.visible = false
	add_child(_card_mesh)

func _attach_water_polo_cap() -> void:
	if _skeleton == null or _idx_head < 0:
		return
	var attach := BoneAttachment3D.new()
	attach.bone_name = "Head"
	_skeleton.add_child(attach)

	# Colori autentici calottine olimpiche:
	# Portieri = ROSSO intenso con numero/paraorecchie oro
	# Azzurri = BLU/AZZURRO vivido con paraorecchie bianchi
	# Sharks = BIANCO/ROSSO o NERO/ROSSO ben visibili in acqua
	var cap_col := Color(0.04, 0.42, 0.98) if team == 0 else Color(0.95, 0.14, 0.14)
	var ear_col := Color(0.98, 0.99, 1.0) if team == 0 else Color(0.12, 0.08, 0.10)
	if role == "GK":
		cap_col = Color(0.98, 0.12, 0.12)
		ear_col = GameConstants.GOLD

	var cap_mat := StandardMaterial3D.new()
	cap_mat.albedo_color = cap_col
	cap_mat.roughness = 0.22
	cap_mat.metallic = 0.05

	var ear_mat := StandardMaterial3D.new()
	ear_mat.albedo_color = ear_col
	ear_mat.roughness = 0.30

	# Calotta aderente sopra la testa
	var cap := MeshInstance3D.new()
	var cs := SphereMesh.new()
	cs.radius = 0.155
	cs.height = 0.21
	cs.radial_segments = 14
	cs.rings = 8
	cap.mesh = cs
	cap.material_override = cap_mat
	cap.position = Vector3(0.0, 0.135, -0.005)
	cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	attach.add_child(cap)

	# Banda centrale stile calottina professionale
	var stripe := MeshInstance3D.new()
	var sb := BoxMesh.new()
	sb.size = Vector3(0.06, 0.05, 0.29)
	stripe.mesh = sb
	stripe.material_override = ear_mat
	stripe.position = Vector3(0.0, 0.21, 0.0)
	stripe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	attach.add_child(stripe)

	# Paraorecchie rigidi da pallanuoto ai due lati della testa
	for sx in [-0.145, 0.145]:
		var ear := MeshInstance3D.new()
		var ec := CylinderMesh.new()
		ec.top_radius = 0.058
		ec.bottom_radius = 0.058
		ec.height = 0.036
		ec.radial_segments = 10
		ear.mesh = ec
		ear.material_override = ear_mat
		ear.position = Vector3(sx, 0.085, 0.0)
		ear.rotation.z = PI * 0.5
		ear.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		attach.add_child(ear)

	# Numero giocatore stampato su entrambi i lati della calottina
	for side_dir in [-1.0, 1.0]:
		var lbl := Label3D.new()
		lbl.text = str(number)
		lbl.font_size = 56
		lbl.pixel_size = 0.0022
		lbl.modulate = Color.WHITE if team == 0 else GameConstants.GOLD
		lbl.outline_modulate = Color(0, 0, 0)
		lbl.outline_size = 8
		lbl.position = Vector3(side_dir * 0.168, 0.145, 0.0)
		lbl.rotation.y = side_dir * PI * 0.5
		attach.add_child(lbl)

	# Occhialini realistici
	var gog := MeshInstance3D.new()
	var gb := BoxMesh.new()
	gb.size = Vector3(0.22, 0.058, 0.055)
	gog.mesh = gb
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(0.08, 0.12, 0.20)
	gmat.roughness = 0.10
	gmat.metallic = 0.6
	gog.material_override = gmat
	gog.position = Vector3(0.0, 0.095, 0.13)
	gog.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	attach.add_child(gog)

func show_card(is_red: bool, duration: float = 2.0) -> void:
	var cm := StandardMaterial3D.new()
	cm.albedo_color = Color(0.98, 0.14, 0.14) if is_red else Color(1.0, 0.88, 0.10)
	cm.emission_enabled = true
	cm.emission = cm.albedo_color
	cm.emission_energy_multiplier = 0.8
	_card_mesh.material_override = cm
	_card_mesh.visible = true
	_card_timer = duration

func reset_to_pos(pos: Vector3, face_dir: Vector3) -> void:
	if is_excluded or is_fouled_out:
		return
	position = Vector3(pos.x, GameConstants.SWIMMER_Y, pos.z)
	velocity = Vector3.ZERO
	facing = Vector3(face_dir.x, 0.0, face_dir.z).normalized()
	dash_timer = 0.0
	tackle_timer = 0.0
	stun_timer = 0.0
	pickup_cooldown = 0.0
	charge_ratio = 0.0
	has_ball = false
	offside_timer = 0.0
	is_offside_warn = false

func tick_visual(delta: float, _special_ready: bool) -> void:
	_wake_time += delta
	var spd := Vector2(velocity.x, velocity.z).length()
	swim_phase += delta * (3.2 + spd * 1.95)

	if _card_timer > 0.0:
		_card_timer -= delta
		_card_mesh.rotation.y += delta * 3.0
		if _card_timer <= 0.0:
			_card_mesh.visible = false

	if throw_anim > 0.0:
		throw_anim = maxf(0.0, throw_anim - delta * 3.8)
	if goal_dive_timer > 0.0:
		goal_dive_timer = maxf(0.0, goal_dive_timer - delta)

	var target_yaw := atan2(facing.x, facing.z)
	_model_root.rotation.y = lerp_angle(_model_root.rotation.y, target_yaw, minf(1.0, delta * 12.0))

	# POSTURA DA NUOTO REALE (ben sopra il pelo dell'acqua!):
	# - Quando nuota in avanti: stile libero alto a testa alta (testa, spalle e braccia fuori!)
	# - Quando arretra in difesa (is_backstroke): dorso alto guardando sempre la palla!
	# - Quando ha la palla o fa il portiere: assetto verticale a bicicletta (eggbeater)!
	var is_swimming := (not is_excluded) and (not is_fouled_out) and spd > 0.75 and (not has_ball) and role != "GK"
	var target_pitch := 0.04
	var float_y := 0.02
	if is_excluded or is_fouled_out:
		target_pitch = 0.0
		_model_root.position.y = 0.96
	elif is_swimming:
		if is_backstroke:
			target_pitch = -0.82 # dorso alto!
			float_y = 0.24
		else:
			target_pitch = 0.96 # stile libero alto testa fuori!
			float_y = 0.22
		_model_root.position.y = float_y + sin(_wake_time * 4.5 + number) * 0.04
	else:
		target_pitch = 0.12 if spd > 0.5 else 0.04
		_model_root.position.y = 0.06 + sin(_wake_time * 4.0 + number) * 0.035

	if not is_replay_override:
		_model_root.rotation.x = lerpf(_model_root.rotation.x, target_pitch - throw_anim * 0.25, minf(1.0, delta * 8.0))

	# ANIMAZIONE SCHELETRICA DI NUOTO (bracciate alternate stile libero / tiro pallanuoto!)
	_animate_swim_skeleton(is_swimming, spd)

	_selection_ring.visible = is_selected and not is_excluded and not is_fouled_out
	if _selection_ring.visible:
		var pulse := 1.0 + sin(_wake_time * 8.0) * 0.06
		_selection_ring.scale = Vector3(pulse, 1.0, pulse)

	_offside_ring.visible = is_offside_warn and not is_excluded
	if _offside_ring.visible:
		var os := 1.0 + sin(_wake_time * 16.0) * 0.12
		_offside_ring.scale = Vector3(os, 1.0, os)

	_wake_ring.visible = not is_excluded and not is_fouled_out
	if _wake_ring.visible:
		var ws := 0.85 + fmod(_wake_time * (0.9 + spd * 0.22) + number * 0.3, 0.85)
		_wake_ring.scale = Vector3(ws, 1.0, ws)

func _animate_swim_skeleton(is_swimming: bool, _spd: float) -> void:
	if _skeleton == null:
		return
	if is_excluded or is_fouled_out:
		return

	if role == "GK":
		# Portiere: entrambe le braccia alzate pronte a parare!
		var wave := sin(_wake_time * 5.0) * 0.18
		var dive := sin(goal_dive_timer * 8.0) * 0.55 if goal_dive_timer > 0.0 else 0.0
		if _idx_uarm_l >= 0:
			_skeleton.set_bone_pose_rotation(_idx_uarm_l, _rest_uarm_l * Quaternion.from_euler(Vector3(-0.3, 0.0, -1.95 + wave - dive)))
		if _idx_uarm_r >= 0:
			_skeleton.set_bone_pose_rotation(_idx_uarm_r, _rest_uarm_r * Quaternion.from_euler(Vector3(-0.3, 0.0, 1.95 - wave + dive)))
		if _idx_larm_l >= 0:
			_skeleton.set_bone_pose_rotation(_idx_larm_l, _rest_larm_l * Quaternion.from_euler(Vector3(0.0, 0.0, -0.35)))
		if _idx_larm_r >= 0:
			_skeleton.set_bone_pose_rotation(_idx_larm_r, _rest_larm_r * Quaternion.from_euler(Vector3(0.0, 0.0, 0.35)))
		return

	if is_swimming:
		# VERO STILE LIBERO ALTO o DORSO ALTO!
		var stroke_dir := -1.0 if is_backstroke else 1.0
		var s_l := swim_phase * stroke_dir
		var s_r := (swim_phase + PI) * stroke_dir
		var roll := sin(swim_phase) * 0.24
		if _idx_spine2 >= 0:
			_skeleton.set_bone_pose_rotation(_idx_spine2, _rest_spine2 * Quaternion.from_euler(Vector3(-0.14 * stroke_dir, roll, 0.0)))
		if _idx_head >= 0:
			var head_pitch := 0.52 if is_backstroke else -0.78
			_skeleton.set_bone_pose_rotation(_idx_head, _rest_head * Quaternion.from_euler(Vector3(head_pitch, -roll * 0.5, 0.0)))
		if _idx_uarm_l >= 0:
			_skeleton.set_bone_pose_rotation(_idx_uarm_l, _rest_uarm_l * Quaternion.from_euler(Vector3(s_l, 0.0, -0.35)))
		if _idx_larm_l >= 0:
			var bend_l := maxf(0.0, sin(s_l)) * 0.65
			_skeleton.set_bone_pose_rotation(_idx_larm_l, _rest_larm_l * Quaternion.from_euler(Vector3(bend_l, 0.0, 0.0)))
		if _idx_uarm_r >= 0:
			_skeleton.set_bone_pose_rotation(_idx_uarm_r, _rest_uarm_r * Quaternion.from_euler(Vector3(s_r, 0.0, 0.35)))
		if _idx_larm_r >= 0:
			var bend_r := maxf(0.0, sin(s_r)) * 0.65
			_skeleton.set_bone_pose_rotation(_idx_larm_r, _rest_larm_r * Quaternion.from_euler(Vector3(bend_r, 0.0, 0.0)))
	else:
		# EGGBEATER (assetto a bicicletta in acqua): braccio sinistro sostiene, destro alza per il tiro!
		var scull := sin(_wake_time * 6.5 + number) * 0.22
		var cock := 0.0
		if has_ball:
			cock = -2.15 - charge_ratio * 0.45 + throw_anim * 1.4
		if _idx_spine2 >= 0:
			_skeleton.set_bone_pose_rotation(_idx_spine2, _rest_spine2 * Quaternion.from_euler(Vector3(0.0, scull * 0.25, 0.0)))
		if _idx_head >= 0:
			_skeleton.set_bone_pose_rotation(_idx_head, _rest_head)
		if _idx_uarm_l >= 0:
			_skeleton.set_bone_pose_rotation(_idx_uarm_l, _rest_uarm_l * Quaternion.from_euler(Vector3(scull, 0.0, -0.65)))
		if _idx_larm_l >= 0:
			_skeleton.set_bone_pose_rotation(_idx_larm_l, _rest_larm_l * Quaternion.from_euler(Vector3(0.45, 0.0, 0.0)))
		if _idx_uarm_r >= 0:
			_skeleton.set_bone_pose_rotation(_idx_uarm_r, _rest_uarm_r * Quaternion.from_euler(Vector3(cock if has_ball else -scull, 0.0, 0.65)))
		if _idx_larm_r >= 0:
			_skeleton.set_bone_pose_rotation(_idx_larm_r, _rest_larm_r * Quaternion.from_euler(Vector3(0.65 if has_ball else 0.35, 0.0, 0.0)))

func _apply_human_materials(node: Node, mat_skin: Material) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.name.to_lower().contains("superhero"):
			mi.material_override = mat_skin
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in node.get_children():
		_apply_human_materials(c, mat_skin)

func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for c in node.get_children():
		var f := _find_skeleton(c)
		if f != null:
			return f
	return null

func _make_ring(inner_r: float, outer_r: float, col: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = inner_r
	tm.outer_radius = outer_r
	tm.rings = 24
	tm.ring_segments = 6
	mi.mesh = tm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
