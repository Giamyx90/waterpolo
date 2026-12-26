class_name Swimmer3D
extends Node3D

var team: int = 0 # 0 = Blu, 1 = Rosso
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
var _anim_player: AnimationPlayer
var _selection_ring: MeshInstance3D
var _cap_mesh: MeshInstance3D
var _charge_ring: MeshInstance3D
var _offside_ring: MeshInstance3D
var _card_mesh: MeshInstance3D
var _card_timer: float = 0.0
var _wake_ring: MeshInstance3D
var _wake_time: float = 0.0
var _current_anim: String = ""

func setup(p_team: int, p_role: String, p_num: int, p_home: Vector3, athlete_scene: PackedScene, p_captain: bool = false) -> void:
	team = p_team
	role = p_role
	number = p_num
	home_pos = p_home
	position = Vector3(p_home.x, GameConstants.SWIMMER_Y, p_home.z)
	is_captain = p_captain
	facing = Vector3(1, 0, 0) if team == 0 else Vector3(-1, 0, 0)

	# Modello 3D umano reale CC0 (Quaternius Universal Base Characters)
	_model_root = athlete_scene.instantiate() as Node3D
	_model_root.scale = Vector3(1.06, 1.06, 1.06)
	add_child(_model_root)

	# Colorazione realistica: pelle umana naturale + costume e calottina squadra!
	var cap_col := GameConstants.BLUE_MAIN if team == 0 else GameConstants.RED_MAIN
	var strap_col := Color(0.96, 0.98, 1.0) if team == 0 else Color(0.14, 0.04, 0.06)
	if role == "GK":
		cap_col = Color(0.96, 0.16, 0.16)
		strap_col = GameConstants.GOLD

	var skin_tones := [
		Color(0.88, 0.69, 0.54),
		Color(0.80, 0.60, 0.45),
		Color(0.68, 0.48, 0.34),
		Color(0.92, 0.74, 0.60),
	]
	var mat_skin := StandardMaterial3D.new()
	mat_skin.albedo_color = skin_tones[(number + team) % skin_tones.size()]
	mat_skin.roughness = 0.52

	_apply_team_materials(_model_root, mat_skin, mat_skin)

	# Calottina da pallanuoto 3D + paraorecchie + occhialini
	var cap_mat := StandardMaterial3D.new()
	cap_mat.albedo_color = cap_col
	cap_mat.roughness = 0.25
	_cap_mesh = MeshInstance3D.new()
	var csph := SphereMesh.new()
	csph.radius = 0.155
	csph.height = 0.22
	csph.radial_segments = 12
	csph.rings = 8
	_cap_mesh.mesh = csph
	_cap_mesh.material_override = cap_mat
	_cap_mesh.position = Vector3(0.0, 1.66, -0.01)
	_model_root.add_child(_cap_mesh)

	var strap_mat := StandardMaterial3D.new()
	strap_mat.albedo_color = strap_col
	strap_mat.roughness = 0.3
	for ex in [-0.14, 0.14]:
		var ear := MeshInstance3D.new()
		var es := CylinderMesh.new()
		es.top_radius = 0.055; es.bottom_radius = 0.055; es.height = 0.04; es.radial_segments = 8
		ear.mesh = es
		ear.material_override = strap_mat
		ear.position = Vector3(ex, 1.59, 0.0)
		ear.rotation.z = PI * 0.5
		_model_root.add_child(ear)

	# Fascia occhi / occhialini realistici
	var gog := MeshInstance3D.new()
	var gbox := BoxMesh.new()
	gbox.size = Vector3(0.22, 0.065, 0.06)
	gog.mesh = gbox
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(0.10, 0.14, 0.22)
	gmat.roughness = 0.12
	gmat.metallic = 0.65
	gog.material_override = gmat
	gog.position = Vector3(0.0, 1.60, 0.13)
	_model_root.add_child(gog)

	_anim_player = _find_anim_player(_model_root)
	_play_anim("idle")

	# Anello selezione giocatore attivo sul pelo dell'acqua
	_selection_ring = _make_ring(0.76, 0.88, GameConstants.GOLD)
	_selection_ring.position = Vector3(0.0, -GameConstants.SWIMMER_Y + 0.08, 0.0)
	_selection_ring.visible = false
	add_child(_selection_ring)

	# Anello carica tiro / aura speciale
	_charge_ring = _make_ring(0.88, 1.08, GameConstants.BLUE_GLOW if team == 0 else GameConstants.RED_GLOW)
	_charge_ring.position = Vector3(0.0, -GameConstants.SWIMMER_Y + 0.12, 0.0)
	_charge_ring.visible = false
	add_child(_charge_ring)

	# Anello rosso avviso 2m fuorigioco
	_offside_ring = _make_ring(0.95, 1.15, Color(1.0, 0.18, 0.18))
	_offside_ring.position = Vector3(0.0, -GameConstants.SWIMMER_Y + 0.14, 0.0)
	_offside_ring.visible = false
	add_child(_offside_ring)

	# Onda circolare acqua attorno al nuotatore
	_wake_ring = _make_ring(0.55, 0.65, Color(0.88, 0.97, 1.0, 0.55))
	_wake_ring.position = Vector3(0.0, -GameConstants.SWIMMER_Y + 0.04, 0.0)
	add_child(_wake_ring)

	# Cartellino giallo / rosso sopra la testa
	_card_mesh = MeshInstance3D.new()
	var cbox := BoxMesh.new()
	cbox.size = Vector3(0.28, 0.38, 0.04)
	_card_mesh.mesh = cbox
	_card_mesh.position = Vector3(0.38, 2.32, 0.0)
	_card_mesh.visible = false
	add_child(_card_mesh)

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

func tick_visual(delta: float, special_ready: bool) -> void:
	_wake_time += delta
	var spd := Vector2(velocity.x, velocity.z).length()
	swim_phase += delta * (2.6 + spd * 1.45)

	if _card_timer > 0.0:
		_card_timer -= delta
		_card_mesh.rotation.y += delta * 3.0
		if _card_timer <= 0.0:
			_card_mesh.visible = false

	if throw_anim > 0.0:
		throw_anim = maxf(0.0, throw_anim - delta * 3.8)
	if goal_dive_timer > 0.0:
		goal_dive_timer = maxf(0.0, goal_dive_timer - delta)

	# Rotazione verso la direzione di nuoto/mira
	var target_yaw := atan2(facing.x, facing.z)
	_model_root.rotation.y = lerp_angle(_model_root.rotation.y, target_yaw, minf(1.0, delta * 12.0))

	# Inclinazione realistica in acqua (orizzontale quando nuota veloce, verticale sul posto)
	var swim_tilt := clampf(spd / 4.8, 0.0, 1.0) * 0.42
	if is_excluded or is_fouled_out:
		swim_tilt = 0.0
		_model_root.position.y = 1.35
	else:
		_model_root.position.y = sin(_wake_time * 3.8 + number) * 0.045 - swim_tilt * 0.12
	_model_root.rotation.x = swim_tilt - throw_anim * 0.28

	# Selezione animazione reale da athlete.glb
	if is_excluded or is_fouled_out:
		_play_anim("idle")
	elif spd > 3.6:
		_play_anim("run")
	elif spd > 0.7:
		_play_anim("walk")
	else:
		_play_anim("idle")

	_selection_ring.visible = is_selected and not is_excluded and not is_fouled_out
	if _selection_ring.visible:
		var pulse := 1.0 + sin(_wake_time * 9.0) * 0.08
		_selection_ring.scale = Vector3(pulse, 1.0, pulse)

	_charge_ring.visible = (not is_excluded) and (charge_ratio > 0.06 or (is_selected and special_ready and has_ball))
	if _charge_ring.visible:
		var s := 1.0 + charge_ratio * 0.55 + sin(_wake_time * 16.0) * 0.06
		_charge_ring.scale = Vector3(s, 1.0, s)

	_offside_ring.visible = is_offside_warn and not is_excluded
	if _offside_ring.visible:
		var os := 1.0 + sin(_wake_time * 18.0) * 0.14
		_offside_ring.scale = Vector3(os, 1.0, os)

	_wake_ring.visible = not is_excluded and not is_fouled_out
	if _wake_ring.visible:
		var ws := 0.85 + fmod(_wake_time * (0.9 + spd * 0.15) + number * 0.3, 0.75)
		_wake_ring.scale = Vector3(ws, 1.0, ws)

func _apply_team_materials(node: Node, mat_body: Material, mat_skin: Material) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.material_override == null and mi.mesh != null and mi.mesh.get_surface_count() > 0:
			var existing := mi.get_active_material(0)
			if existing == null:
				mi.material_override = mat_skin
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in node.get_children():
		_apply_team_materials(c, mat_body, mat_skin)

func _find_anim_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for c in node.get_children():
		var found := _find_anim_player(c)
		if found != null:
			return found
	return null

func _play_anim(name_hint: String) -> void:
	if _anim_player == null or _current_anim == name_hint:
		return
	var anims := _anim_player.get_animation_list()
	for a in anims:
		if a.to_lower().contains(name_hint):
			_anim_player.play(a, 0.18)
			_current_anim = name_hint
			return
	if anims.size() > 0:
		_anim_player.play(anims[0], 0.18)
		_current_anim = name_hint

func _make_ring(inner_r: float, outer_r: float, col: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = inner_r
	tm.outer_radius = outer_r
	tm.rings = 28
	tm.ring_segments = 8
	mi.mesh = tm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 0.85
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
