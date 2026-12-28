class_name Swimmer3D
extends Node3D

var team: int = 0 # 0 = Giocatore, 1 = Avversario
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
var is_backstroke: bool = false
var is_replay_override: bool = false
var is_pass_target: bool = false

var _swim_pivot: Node3D
var _model_root: Node3D
var _skeleton: Skeleton3D
var _idx_head: int = -1
var _idx_spine2: int = -1
var _idx_uarm_l: int = -1
var _idx_larm_l: int = -1
var _idx_uarm_r: int = -1
var _idx_larm_r: int = -1
var _idx_thigh_l: int = -1
var _idx_thigh_r: int = -1
var _idx_calf_l: int = -1
var _idx_calf_r: int = -1

var _selection_ring: MeshInstance3D
var _pass_ring: MeshInstance3D
var _offside_ring: MeshInstance3D
var _wake_ring: MeshInstance3D
var _foam_puffs: Array[MeshInstance3D] = []
var _card_mesh: MeshInstance3D
var _card_timer: float = 0.0
var _wake_time: float = 0.0
var _cap_mat: StandardMaterial3D
var _ear_mat: StandardMaterial3D
var _suit_mat: StandardMaterial3D
var _suit_stripe_mat: StandardMaterial3D

func apply_national_colors(primary: Color, accent: Color) -> void:
	if role == "GK":
		return
	if _cap_mat != null: _cap_mat.albedo_color = primary
	if _ear_mat != null: _ear_mat.albedo_color = accent
	if _suit_mat != null: _suit_mat.albedo_color = primary.darkened(0.08)
	if _suit_stripe_mat != null: _suit_stripe_mat.albedo_color = accent

var _rest_uarm_l: Quaternion = Quaternion.IDENTITY
var _rest_larm_l: Quaternion = Quaternion.IDENTITY
var _rest_uarm_r: Quaternion = Quaternion.IDENTITY
var _rest_larm_r: Quaternion = Quaternion.IDENTITY
var _rest_head: Quaternion = Quaternion.IDENTITY
var _rest_spine2: Quaternion = Quaternion.IDENTITY
var _rest_thigh_l: Quaternion = Quaternion.IDENTITY
var _rest_thigh_r: Quaternion = Quaternion.IDENTITY
var _rest_calf_l: Quaternion = Quaternion.IDENTITY
var _rest_calf_r: Quaternion = Quaternion.IDENTITY

func setup(p_team: int, p_role: String, p_num: int, p_home: Vector3, athlete_scene: PackedScene, p_captain: bool = false) -> void:
	team = p_team
	role = p_role
	number = p_num
	home_pos = p_home
	position = Vector3(p_home.x, GameConstants.SWIMMER_Y, p_home.z)
	is_captain = p_captain
	facing = Vector3(1, 0, 0) if team == 0 else Vector3(-1, 0, 0)
	swim_phase = float(p_num) * 1.37

	# Modello umano reale CC0 Quaternius dentro _swim_pivot (ruota attorno al petto a pelo d'acqua!)
	_swim_pivot = Node3D.new()
	_swim_pivot.position = Vector3(0.0, -GameConstants.SWIMMER_Y, 0.0) # y=0.0 superficie acqua!
	add_child(_swim_pivot)

	_model_root = athlete_scene.instantiate() as Node3D
	_model_root.scale = Vector3(1.06, 1.06, 1.06)
	_model_root.position = Vector3(0.0, -1.35, 0.0)
	_swim_pivot.add_child(_model_root)

	# Pelle umana naturale distinta per ogni atleta
	var skin_tones := [
		Color(0.89, 0.70, 0.55),
		Color(0.82, 0.61, 0.46),
		Color(0.70, 0.49, 0.35),
		Color(0.93, 0.75, 0.61),
	]
	var mat_skin := StandardMaterial3D.new()
	mat_skin.albedo_color = skin_tones[(number + team * 2) % skin_tones.size()]
	mat_skin.roughness = 0.38
	mat_skin.clearcoat_enabled = true
	mat_skin.clearcoat = 0.72 # Pelle bagnata realistica!
	mat_skin.clearcoat_roughness = 0.14
	_apply_human_materials(_model_root, mat_skin)

	_skeleton = _find_skeleton(_model_root)
	if _skeleton != null:
		_idx_head = _skeleton.find_bone("Head")
		_idx_spine2 = _skeleton.find_bone("spine_02")
		_idx_uarm_l = _skeleton.find_bone("upperarm_l")
		_idx_larm_l = _skeleton.find_bone("lowerarm_l")
		_idx_uarm_r = _skeleton.find_bone("upperarm_r")
		_idx_larm_r = _skeleton.find_bone("lowerarm_r")
		_idx_thigh_l = _skeleton.find_bone("thigh_l")
		_idx_thigh_r = _skeleton.find_bone("thigh_r")
		_idx_calf_l = _skeleton.find_bone("calf_l")
		_idx_calf_r = _skeleton.find_bone("calf_r")

		if _idx_head >= 0: _rest_head = _skeleton.get_bone_rest(_idx_head).basis.get_rotation_quaternion()
		if _idx_spine2 >= 0: _rest_spine2 = _skeleton.get_bone_rest(_idx_spine2).basis.get_rotation_quaternion()
		if _idx_uarm_l >= 0: _rest_uarm_l = _skeleton.get_bone_rest(_idx_uarm_l).basis.get_rotation_quaternion()
		if _idx_larm_l >= 0: _rest_larm_l = _skeleton.get_bone_rest(_idx_larm_l).basis.get_rotation_quaternion()
		if _idx_uarm_r >= 0: _rest_uarm_r = _skeleton.get_bone_rest(_idx_uarm_r).basis.get_rotation_quaternion()
		if _idx_larm_r >= 0: _rest_larm_r = _skeleton.get_bone_rest(_idx_larm_r).basis.get_rotation_quaternion()
		if _idx_thigh_l >= 0: _rest_thigh_l = _skeleton.get_bone_rest(_idx_thigh_l).basis.get_rotation_quaternion()
		if _idx_thigh_r >= 0: _rest_thigh_r = _skeleton.get_bone_rest(_idx_thigh_r).basis.get_rotation_quaternion()
		if _idx_calf_l >= 0: _rest_calf_l = _skeleton.get_bone_rest(_idx_calf_l).basis.get_rotation_quaternion()
		if _idx_calf_r >= 0: _rest_calf_r = _skeleton.get_bone_rest(_idx_calf_r).basis.get_rotation_quaternion()

		_attach_water_polo_cap()
		_attach_swimsuit()

	# Indicatori sobri da trasmissione TV
	_selection_ring = _make_ring(0.72, 0.80, Color(1.0, 0.90, 0.22, 0.72))
	_selection_ring.position = Vector3(0.0, -GameConstants.SWIMMER_Y + 0.06, 0.0)
	_selection_ring.visible = false
	add_child(_selection_ring)

	_pass_ring = _make_ring(0.68, 0.76, Color(0.28, 0.94, 1.0, 0.72))
	_pass_ring.position = Vector3(0.0, -GameConstants.SWIMMER_Y + 0.06, 0.0)
	_pass_ring.visible = false
	add_child(_pass_ring)

	_offside_ring = _make_ring(0.86, 0.98, Color(0.98, 0.22, 0.22, 0.82))
	_offside_ring.position = Vector3(0.0, -GameConstants.SWIMMER_Y + 0.07, 0.0)
	_offside_ring.visible = false
	add_child(_offside_ring)

	_build_water_wake()

	_card_mesh = MeshInstance3D.new()
	var cbox := BoxMesh.new()
	cbox.size = Vector3(0.28, 0.38, 0.04)
	_card_mesh.mesh = cbox
	_card_mesh.position = Vector3(0.38, 2.32, 0.0)
	_card_mesh.visible = false
	add_child(_card_mesh)

func _build_water_wake() -> void:
	# Onda circolare morbida con sprite alpha reale (wake_ring.png)
	_wake_ring = MeshInstance3D.new()
	var wq := QuadMesh.new()
	wq.size = Vector2(1.45, 1.45)
	_wake_ring.mesh = wq
	var wm := StandardMaterial3D.new()
	wm.albedo_texture = load("res://assets/textures/wake_ring.png") as Texture2D
	wm.albedo_color = Color(0.94, 0.99, 1.0, 0.56)
	wm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wm.cull_mode = BaseMaterial3D.CULL_DISABLED
	wm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_wake_ring.material_override = wm
	_wake_ring.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	_wake_ring.position = Vector3(0.0, -GameConstants.SWIMMER_Y + 0.045, 0.0)
	_wake_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_wake_ring)

	# Billboard spray di schiuma reale (splash_spray.png) al posto delle sfere!
	var foam_mat := StandardMaterial3D.new()
	foam_mat.albedo_texture = load("res://assets/textures/splash_spray.png") as Texture2D
	foam_mat.albedo_color = Color(0.95, 0.99, 1.0, 0.65)
	foam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	foam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	foam_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	foam_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED

	var puff_mesh := QuadMesh.new()
	puff_mesh.size = Vector2(0.46, 0.46)
	for i in range(2):
		var puff := MeshInstance3D.new()
		puff.mesh = puff_mesh
		puff.material_override = foam_mat
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		puff.position = Vector3(0.0, -GameConstants.SWIMMER_Y + 0.06, 0.0)
		add_child(puff)
		_foam_puffs.append(puff)

func _attach_swimsuit() -> void:
	if _skeleton == null:
		return
	if _skeleton.find_bone("pelvis") < 0:
		return
	var attach := BoneAttachment3D.new()
	attach.bone_name = "pelvis"
	_skeleton.add_child(attach)

	var suit_col := Color(0.04, 0.36, 0.90) if team == 0 else Color(0.86, 0.11, 0.12)
	var stripe_col := Color(0.96, 0.98, 1.0) if team == 0 else Color(0.14, 0.08, 0.10)
	if role == "GK":
		suit_col = Color(0.12, 0.14, 0.18)
		stripe_col = GameConstants.GOLD

	var suit_mat := StandardMaterial3D.new()
	suit_mat.albedo_color = suit_col
	suit_mat.roughness = 0.38
	_suit_mat = suit_mat

	var stripe_mat := StandardMaterial3D.new()
	stripe_mat.albedo_color = stripe_col
	stripe_mat.roughness = 0.34
	_suit_stripe_mat = stripe_mat

	# Fascia costume/slip aderente sui fianchi
	var brief := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.21
	cyl.bottom_radius = 0.20
	cyl.height = 0.26
	cyl.radial_segments = 14
	brief.mesh = cyl
	brief.material_override = suit_mat
	brief.position = Vector3(0.0, -0.02, 0.0)
	brief.scale = Vector3(1.08, 1.0, 0.80)
	brief.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	attach.add_child(brief)

	# Elastico vita colorato
	var band := MeshInstance3D.new()
	var bc := CylinderMesh.new()
	bc.top_radius = 0.215
	bc.bottom_radius = 0.215
	bc.height = 0.045
	bc.radial_segments = 14
	band.mesh = bc
	band.material_override = stripe_mat
	band.position = Vector3(0.0, 0.095, 0.0)
	band.scale = Vector3(1.08, 1.0, 0.80)
	band.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	attach.add_child(band)

	# Gambe del costume (boxer/slip sportivo da pallanuoto)
	for lx in [-0.115, 0.115]:
		var leg := MeshInstance3D.new()
		var lc := CylinderMesh.new()
		lc.top_radius = 0.118
		lc.bottom_radius = 0.110
		lc.height = 0.16
		lc.radial_segments = 10
		leg.mesh = lc
		leg.material_override = suit_mat
		leg.position = Vector3(lx, -0.15, 0.0)
		leg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		attach.add_child(leg)

func _attach_water_polo_cap() -> void:
	if _skeleton == null or _idx_head < 0:
		return
	var attach := BoneAttachment3D.new()
	attach.bone_name = "Head"
	_skeleton.add_child(attach)

	var cap_col := Color(0.04, 0.42, 0.98) if team == 0 else Color(0.95, 0.14, 0.14)
	var ear_col := Color(0.98, 0.99, 1.0) if team == 0 else Color(0.12, 0.08, 0.10)
	if role == "GK":
		cap_col = Color(0.98, 0.12, 0.12)
		ear_col = GameConstants.GOLD

	var cap_mat := StandardMaterial3D.new()
	cap_mat.albedo_color = cap_col
	cap_mat.roughness = 0.20
	cap_mat.clearcoat_enabled = true
	cap_mat.clearcoat = 0.55
	cap_mat.clearcoat_roughness = 0.16
	_cap_mat = cap_mat
	var ear_mat := StandardMaterial3D.new()
	ear_mat.albedo_color = ear_col
	ear_mat.roughness = 0.30
	_ear_mat = ear_mat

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

	var stripe := MeshInstance3D.new()
	var sb := BoxMesh.new()
	sb.size = Vector3(0.06, 0.05, 0.29)
	stripe.mesh = sb
	stripe.material_override = ear_mat
	stripe.position = Vector3(0.0, 0.21, 0.0)
	stripe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	attach.add_child(stripe)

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

	var gog := MeshInstance3D.new()
	var gb := BoxMesh.new()
	gb.size = Vector3(0.22, 0.058, 0.055)
	gog.mesh = gb
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(0.06, 0.10, 0.18)
	gmat.roughness = 0.08
	gmat.metallic = 0.86 # Vetro scuro riflettente!
	gog.material_override = gmat
	gog.position = Vector3(0.0, 0.095, 0.13)
	gog.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	attach.add_child(gog)

func show_card(is_red: bool, duration: float = 2.0) -> void:
	var cm := StandardMaterial3D.new()
	cm.albedo_color = Color(0.98, 0.14, 0.14) if is_red else Color(1.0, 0.88, 0.10)
	cm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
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
	swim_phase += delta * (2.6 + spd * 1.15)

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
	_swim_pivot.rotation.y = lerp_angle(_swim_pivot.rotation.y, target_yaw, minf(1.0, delta * 12.0))

	# Appena un giocatore si muove (anche CON la palla -> dribbling testa alta!) scende in posizione di nuoto!
	var is_dribbling := (not is_excluded) and (not is_fouled_out) and has_ball and spd > 0.45 and charge_ratio < 0.05 and role != "GK"
	var is_swimming := (not is_excluded) and (not is_fouled_out) and spd > 0.28 and (not has_ball or is_dribbling) and role != "GK"
	var target_pitch := 0.04
	var target_model_y := -1.32
	var target_pivot_y := -GameConstants.SWIMMER_Y
	if is_excluded or is_fouled_out:
		# L'espulso resta IN ACQUA nel pozzetto d'angolo in posizione verticale!
		target_pitch = 0.05
		target_model_y = -1.36
		target_pivot_y = -GameConstants.SWIMMER_Y - 0.08 + sin(_wake_time * 3.8 + number) * 0.025
	elif role == "GK":
		# Portiere: spalle/testa fuori in eggbeater + slancio realistico sulla parata (non fuori dall'acqua!)
		var gk_jump := sin(minf(1.0, goal_dive_timer / 0.55) * PI) * 0.24 if goal_dive_timer > 0.0 else 0.0
		target_pitch = 0.06
		target_model_y = -1.34
		target_pivot_y = -GameConstants.SWIMMER_Y - 0.04 + gk_jump + sin(_wake_time * 4.4 + number) * 0.02
	elif is_swimming:
		if is_backstroke and not is_dribbling:
			target_pitch = -1.36 # ORIZZONTALE a DORSO ALTO immerso a filo d'acqua
			target_model_y = -1.26
			target_pivot_y = -GameConstants.SWIMMER_Y - 0.16
		elif is_dribbling:
			# Dribbling pallanuoto: testa e spalle fuori, corpo immerso che genera l'onda frontale
			target_pitch = 1.12
			target_model_y = -1.26
			target_pivot_y = -GameConstants.SWIMMER_Y - 0.10
		else:
			# Stile libero pallanuoto: busto e gambe IMMERSI, testa/spalle/gomito alto fuori dall'acqua!
			target_pitch = 1.38
			target_model_y = -1.26
			target_pivot_y = -GameConstants.SWIMMER_Y - 0.14
		target_pivot_y += sin(_wake_time * 5.4 + number) * 0.025
	else:
		# Eggbeater verticale immerso fino alle spalle + GAMBATA A RANA esplosiva per uscire fino al costume al tiro!
		var is_shot_jump := (charge_ratio > 0.08 or throw_anim > 0.08)
		var shot_jump := maxf(charge_ratio * 0.36, throw_anim * 0.30) if is_shot_jump else 0.0
		target_pitch = 0.08 - charge_ratio * 0.16 + throw_anim * 0.24
		target_model_y = -1.36
		target_pivot_y = -GameConstants.SWIMMER_Y - 0.06 + shot_jump + sin(_wake_time * 4.2 + number) * 0.02

	_swim_pivot.position.y = lerpf(_swim_pivot.position.y, target_pivot_y, minf(1.0, delta * 12.0))
	_model_root.position.y = lerpf(_model_root.position.y, target_model_y, minf(1.0, delta * 10.0))
	if not is_replay_override:
		_swim_pivot.rotation.x = lerpf(_swim_pivot.rotation.x, target_pitch, minf(1.0, delta * 10.0))

	_animate_swim_skeleton(is_swimming, spd)

	_selection_ring.visible = is_selected and not is_excluded and not is_fouled_out
	if _selection_ring.visible:
		var pulse := 1.0 + sin(_wake_time * 8.0) * 0.06
		_selection_ring.scale = Vector3(pulse, 1.0, pulse)

	_pass_ring.visible = is_pass_target and not is_selected and not is_excluded and not is_fouled_out
	if _pass_ring.visible:
		var pp := 1.0 + sin(_wake_time * 10.0) * 0.08
		_pass_ring.scale = Vector3(pp, 1.0, pp)

	_offside_ring.visible = is_offside_warn and not is_excluded
	if _offside_ring.visible:
		var os := 1.0 + sin(_wake_time * 16.0) * 0.12
		_offside_ring.scale = Vector3(os, 1.0, os)

	# Movimento visibile dell'acqua e schiumetta attorno al nuotatore
	var active_in_water := not is_excluded and not is_fouled_out
	_wake_ring.visible = active_in_water
	if active_in_water:
		var ws := 0.85 + fmod(_wake_time * (0.95 + spd * 0.24) + number * 0.3, 0.90)
		_wake_ring.scale = Vector3(ws, 1.0, ws)

	# Schiumetta bianca prodotta dalle bracciate
	for i in range(_foam_puffs.size()):
		var puff := _foam_puffs[i]
		puff.visible = active_in_water
		if active_in_water:
			var ang := target_yaw + float(i) * (TAU / float(_foam_puffs.size())) + _wake_time * (1.2 + spd * 0.4)
			var dist := 0.42 + fmod(_wake_time * 0.75 + float(i) * 0.25, 0.55) * (1.0 if spd > 0.9 else 0.45)
			var sc := (0.65 + (0.95 - dist) * 0.8) * (1.15 if spd > 0.9 else 0.65)
			puff.position = Vector3(sin(ang) * dist, -GameConstants.SWIMMER_Y + 0.05, cos(ang) * dist)
			puff.scale = Vector3(sc, sc * 0.5, sc)

func _apply_arm_world_delta(idx: int, rest_q: Quaternion, world_euler: Vector3) -> void:
	if idx < 0:
		return
	var dq := Quaternion.from_euler(world_euler)
	_skeleton.set_bone_pose_rotation(idx, dq * rest_q)

func _animate_swim_skeleton(is_swimming: bool, _spd: float) -> void:
	if _skeleton == null or is_excluded or is_fouled_out:
		return

	if role == "GK":
		# Portiere: eggbeater alto + mani in posizione di guardia pronte, poi slancio verso l'alto/lato in parata!
		_animate_eggbeater_legs(5.8 if goal_dive_timer > 0.0 else 4.9)
		var scull := sin(_wake_time * 5.2) * 0.16
		var dive_t := sin(minf(1.0, goal_dive_timer / 0.55) * PI) if goal_dive_timer > 0.0 else 0.0
		if _idx_spine2 >= 0:
			_skeleton.set_bone_pose_rotation(_idx_spine2, _rest_spine2 * Quaternion.from_euler(Vector3(0.0, scull * 0.18, 0.0)))
		if _idx_head >= 0:
			_skeleton.set_bone_pose_rotation(_idx_head, _rest_head)
		if dive_t > 0.05:
			_apply_arm_world_delta(_idx_uarm_l, _rest_uarm_l, Vector3(-2.65 * dive_t, 0.0, 0.42))
			_apply_arm_world_delta(_idx_uarm_r, _rest_uarm_r, Vector3(-2.65 * dive_t, 0.0, -0.42))
			if _idx_larm_l >= 0:
				_skeleton.set_bone_pose_rotation(_idx_larm_l, _rest_larm_l * Quaternion.from_euler(Vector3(0.15, 0.0, 0.0)))
			if _idx_larm_r >= 0:
				_skeleton.set_bone_pose_rotation(_idx_larm_r, _rest_larm_r * Quaternion.from_euler(Vector3(0.15, 0.0, 0.0)))
		else:
			_apply_arm_world_delta(_idx_uarm_l, _rest_uarm_l, Vector3(-0.78 + scull * 0.4, 0.0, 0.68))
			_apply_arm_world_delta(_idx_uarm_r, _rest_uarm_r, Vector3(-0.78 - scull * 0.4, 0.0, -0.68))
			if _idx_larm_l >= 0:
				_skeleton.set_bone_pose_rotation(_idx_larm_l, _rest_larm_l * Quaternion.from_euler(Vector3(0.95, 0.0, 0.0)))
			if _idx_larm_r >= 0:
				_skeleton.set_bone_pose_rotation(_idx_larm_r, _rest_larm_r * Quaternion.from_euler(Vector3(0.95, 0.0, 0.0)))
		return

	if is_swimming:
		# Gambata stile libero pallanuoto: alta frequenza per sostenere la testa fuori dall'acqua!
		var kick_freq := 3.2 if has_ball else 2.8
		var kick := sin(swim_phase * kick_freq) * 0.38
		if _idx_thigh_l >= 0:
			_skeleton.set_bone_pose_rotation(_idx_thigh_l, _rest_thigh_l * Quaternion.from_euler(Vector3(kick, 0.0, 0.0)))
		if _idx_thigh_r >= 0:
			_skeleton.set_bone_pose_rotation(_idx_thigh_r, _rest_thigh_r * Quaternion.from_euler(Vector3(-kick, 0.0, 0.0)))
		if _idx_calf_l >= 0:
			_skeleton.set_bone_pose_rotation(_idx_calf_l, _rest_calf_l * Quaternion.from_euler(Vector3(0.16 + maxf(0.0, -kick) * 0.65, 0.0, 0.0)))
		if _idx_calf_r >= 0:
			_skeleton.set_bone_pose_rotation(_idx_calf_r, _rest_calf_r * Quaternion.from_euler(Vector3(0.16 + maxf(0.0, kick) * 0.65, 0.0, 0.0)))

		# Biomeccanica reale STILE LIBERO PALLANUOTO (High-Elbow Recovery + Catch & Pull!)
		var dir_sign := -1.0 if is_backstroke else 1.0
		var phase_l := swim_phase * dir_sign
		var phase_r := (swim_phase + PI) * dir_sign
		var roll := sin(swim_phase) * 0.13

		if _idx_spine2 >= 0:
			_skeleton.set_bone_pose_rotation(_idx_spine2, _rest_spine2 * Quaternion.from_euler(Vector3(0.0, roll, 0.0)))
		if _idx_head >= 0:
			var h_pitch := 0.90 if is_backstroke else -1.14
			_skeleton.set_bone_pose_rotation(_idx_head, _rest_head * Quaternion.from_euler(Vector3(h_pitch, -roll * 0.55, 0.0)))

		# Recupero a gomito alto sopra l'acqua (sin(ph) > 0) vs spinta subacquea profonda (sin(ph) < 0)
		var rec_l := maxf(0.0, sin(phase_l))
		var rec_r := maxf(0.0, sin(phase_r))
		var base_flare := 0.42 if has_ball else 0.56
		var flare_l := base_flare - rec_l * 0.18
		var flare_r := -(base_flare - rec_r * 0.18)

		_apply_arm_world_delta(_idx_uarm_l, _rest_uarm_l, Vector3(phase_l, 0.0, flare_l))
		_apply_arm_world_delta(_idx_uarm_r, _rest_uarm_r, Vector3(phase_r, 0.0, flare_r))

		if _idx_larm_l >= 0:
			var elbow_l := 0.34 + rec_l * 1.05
			_skeleton.set_bone_pose_rotation(_idx_larm_l, _rest_larm_l * Quaternion.from_euler(Vector3(elbow_l, 0.0, 0.0)))
		if _idx_larm_r >= 0:
			var elbow_r := 0.34 + rec_r * 1.05
			_skeleton.set_bone_pose_rotation(_idx_larm_r, _rest_larm_r * Quaternion.from_euler(Vector3(elbow_r, 0.0, 0.0)))
	else:
		# EGGBEATER VERTICALE + CATENA CINETICA DEL TIRO (gambe -> torsione busto -> braccio guida -> frustata!)
		var leg_freq := 6.8 if (charge_ratio > 0.08 or throw_anim > 0.08) else 5.4
		_animate_eggbeater_legs(leg_freq)
		var scull := sin(_wake_time * 5.2 + number) * 0.24
		if _idx_head >= 0:
			_skeleton.set_bone_pose_rotation(_idx_head, _rest_head)

		if has_ball or charge_ratio > 0.05 or throw_anim > 0.05:
			# Spinta con GAMBATA A RANA simultanea per uscire dall'acqua fino al costume!
			_animate_breaststroke_jump_legs(charge_ratio, throw_anim)
			# Torsione busto indietro (caricamento) -> scatto esplosivo avanti al rilascio
			var coil_yaw := -0.72 * charge_ratio + throw_anim * 0.62
			if _idx_spine2 >= 0:
				_skeleton.set_bone_pose_rotation(_idx_spine2, _rest_spine2 * Quaternion.from_euler(Vector3(-0.14 * charge_ratio + throw_anim * 0.24, coil_yaw, 0.0)))
			# Braccio opposto (sinistro): spinge indietro/sotto l'acqua per dare slancio e contrappeso al tiro!
			var off_pitch := 0.32 + charge_ratio * 0.65 - throw_anim * 0.55
			_apply_arm_world_delta(_idx_uarm_l, _rest_uarm_l, Vector3(off_pitch, 0.18 * charge_ratio, 0.62))
			if _idx_larm_l >= 0:
				_skeleton.set_bone_pose_rotation(_idx_larm_l, _rest_larm_l * Quaternion.from_euler(Vector3(0.45, 0.0, 0.0)))
			# Braccio tiratore (destro): carico INDIETRO dietro il corpo con gomito flesso -> frustata in avanti!
			var shoot_pitch := -1.85 - charge_ratio * 0.85 + throw_anim * 2.35
			var shoot_yaw := -0.52 * charge_ratio + throw_anim * 0.35
			var shoot_elbow := 1.28 - throw_anim * 1.05
			_apply_arm_world_delta(_idx_uarm_r, _rest_uarm_r, Vector3(shoot_pitch, shoot_yaw, -0.58 + throw_anim * 0.32))
			if _idx_larm_r >= 0:
				_skeleton.set_bone_pose_rotation(_idx_larm_r, _rest_larm_r * Quaternion.from_euler(Vector3(maxf(0.12, shoot_elbow), 0.0, 0.0)))
		else:
			if _idx_spine2 >= 0:
				_skeleton.set_bone_pose_rotation(_idx_spine2, _rest_spine2 * Quaternion.from_euler(Vector3(0.0, scull * 0.16, 0.0)))
			_apply_arm_world_delta(_idx_uarm_l, _rest_uarm_l, Vector3(-0.62 + scull * 0.35, 0.0, 0.88))
			_apply_arm_world_delta(_idx_uarm_r, _rest_uarm_r, Vector3(-0.62 - scull * 0.35, 0.0, -0.88))
			if _idx_larm_l >= 0:
				_skeleton.set_bone_pose_rotation(_idx_larm_l, _rest_larm_l * Quaternion.from_euler(Vector3(0.82, 0.0, 0.0)))
			if _idx_larm_r >= 0:
				_skeleton.set_bone_pose_rotation(_idx_larm_r, _rest_larm_r * Quaternion.from_euler(Vector3(0.82, 0.0, 0.0)))

func _animate_breaststroke_jump_legs(charge: float, release: float) -> void:
	# Gambata a RANA SIMULTANEA (entrambi i lati sincronizzati!) per spingere il tiratore fuori fino al costume:
	# Caricamento: ginocchia flesse e divaricate in alto; Rilascio: frustata simultanea in estensione verso il basso!
	var kick_ext := clampf(release * 1.4 - charge * 0.25, -0.35, 1.0)
	var spread := lerpf(0.72, 0.18, maxf(0.0, kick_ext))
	var thigh_x := lerpf(-1.22, -0.32, maxf(0.0, kick_ext))
	var calf_x := lerpf(1.42, 0.22, maxf(0.0, kick_ext))
	if _idx_thigh_l >= 0:
		_skeleton.set_bone_pose_rotation(_idx_thigh_l, _rest_thigh_l * Quaternion.from_euler(Vector3(thigh_x, 0.0, -spread)))
	if _idx_thigh_r >= 0:
		_skeleton.set_bone_pose_rotation(_idx_thigh_r, _rest_thigh_r * Quaternion.from_euler(Vector3(thigh_x, 0.0, spread)))
	if _idx_calf_l >= 0:
		_skeleton.set_bone_pose_rotation(_idx_calf_l, _rest_calf_l * Quaternion.from_euler(Vector3(calf_x, 0.0, 0.18)))
	if _idx_calf_r >= 0:
		_skeleton.set_bone_pose_rotation(_idx_calf_r, _rest_calf_r * Quaternion.from_euler(Vector3(calf_x, 0.0, -0.18)))

func _animate_eggbeater_legs(freq: float) -> void:
	# Posizione seduta VERIFICATA matematicamente su athlete.glb:
	# - thigh_l: t_x=-1.05 (ginocchio AVANTI +Z=+0.33), t_z=-0.45 (divaricato FUORI +X=+0.19)
	# - thigh_r: t_x=-1.05 (ginocchio AVANTI +Z=+0.33), t_z=+0.45 (divaricato FUORI -X=-0.19)
	# - calf_l/r: c_x=+1.15 (polpaccio/piede GIU e INDIETRO y=-0.45, z=-0.10)
	var ph_l := _wake_time * freq + float(number)
	var ph_r := ph_l + PI
	var whip_l := sin(ph_l) * 0.28
	var whip_r := sin(ph_r) * 0.28
	var spread_l := -0.45 - cos(ph_l) * 0.18
	var spread_r := 0.45 + cos(ph_r) * 0.18
	if _idx_thigh_l >= 0:
		_skeleton.set_bone_pose_rotation(_idx_thigh_l, _rest_thigh_l * Quaternion.from_euler(Vector3(-1.05 - whip_l * 0.45, 0.0, spread_l)))
	if _idx_thigh_r >= 0:
		_skeleton.set_bone_pose_rotation(_idx_thigh_r, _rest_thigh_r * Quaternion.from_euler(Vector3(-1.05 - whip_r * 0.45, 0.0, spread_r)))
	if _idx_calf_l >= 0:
		_skeleton.set_bone_pose_rotation(_idx_calf_l, _rest_calf_l * Quaternion.from_euler(Vector3(1.15 + maxf(0.0, cos(ph_l)) * 0.35, 0.0, 0.18 - whip_l * 0.30)))
	if _idx_calf_r >= 0:
		_skeleton.set_bone_pose_rotation(_idx_calf_r, _rest_calf_r * Quaternion.from_euler(Vector3(1.15 + maxf(0.0, cos(ph_r)) * 0.35, 0.0, -0.18 + whip_r * 0.30)))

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
	tm.rings = 20
	tm.ring_segments = 6
	mi.mesh = tm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
