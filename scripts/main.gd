extends Node3D

enum GameState {
	TITLE,
	ANTHEM,
	QUARTER_START,
	SWIM_OFF,
	PLAYING,
	FOUL_PAUSE,
	FREE_THROW,
	PENALTY_SHOT,
	SPECIAL_CUTIN,
	GOAL,
	REPLAY,
	GAME_OVER
}

# Nodi 3D
var _camera: Camera3D
var _pool: Pool3D
var _audio: AudioManager
var _ball: Ball3D
var _ref_far: Referee3D
var _ref_near: Referee3D
var _aim_line: MeshInstance3D
var _foul_ring: MeshInstance3D

# Squadre 3D
var _players: Array[Swimmer3D] = []
var _blue_team: Array[Swimmer3D] = []
var _red_team: Array[Swimmer3D] = []
var _active_player: Swimmer3D = null
var _athlete_scene: PackedScene

# Effetti 3D leggeri (mesh + materiali condivisi per zero stutter WebGL2!)
var _fx_items: Array[Dictionary] = []
var _fx_mesh: Mesh
var _fx_mats: Dictionary = {}

# Stato partita e regole World Aquatics
var _state: GameState = GameState.TITLE
var _state_timer: float = 0.0
var _paused: bool = false
var _muted: bool = false
var _difficulty_idx: int = 1
var _player_nation_idx: int = 0 # ITALIA
var _cpu_nation_idx: int = 1    # UNGHERIA
var _anthem_phase: int = 0      # 0 = inno squadra 1, 1 = inno squadra 2
var _anthem_player: AudioStreamPlayer
var _anthem_http: HTTPRequest
var _anthem_pending_code: String = ""
const ANTHEM_DURATION := 14.0
var _lbl_team_a_name: Label
var _lbl_team_b_name: Label
var _lbl_excl_a_title: Label
var _lbl_excl_b_title: Label
var _lbl_pick_player: Label
var _lbl_pick_cpu: Label
var _ultra_graphics: bool = false
var _special_shots_enabled: bool = false

var _quarter: int = 1
var _quarter_time: float = GameConstants.QUARTER_DURATION
var _overtime: bool = false
var _sides_swapped: bool = false

var _score_blue: int = 0
var _score_red: int = 0
var _spirit_blue: float = 60.0
var _spirit_red: float = 35.0
var _shot_clock: float = GameConstants.SHOT_CLOCK_DURATION
var _possession_team: int = -1
var _team_fouls_blue: int = 0
var _team_fouls_red: int = 0
var _blue_man_up: int = 7
var _red_man_up: int = 7

# Stato fallo / tiro libero / rigore
var _foul_award_team: int = 0
var _foul_pos: Vector3 = Vector3.ZERO
var _foul_give_ball_to: Swimmer3D = null
var _foul_can_shoot_direct: bool = false
var _foul_is_sideline: bool = false
var _foul_notice: String = ""
var _foul_notice_timer: float = 0.0
var _penalty_team: int = 0
var _penalty_shooter: Swimmer3D = null

# Controlli
var _charging_shot: bool = false
var _shot_charge: float = 0.0
var _pass_target: Swimmer3D = null

# Controlli Mobile Touch (Joystick virtuale + pulsanti multi-touch)
var _touch_ui_enabled: bool = false
var _joy_finger: int = -1
var _joy_center: Vector2 = Vector2(138.0, 565.0)
var _joy_knob: Vector2 = Vector2(138.0, 565.0)
var _joy_radius: float = 72.0
var _touch_move: Vector2 = Vector2.ZERO
var _touch_buttons: Array[Dictionary] = []
var _btn_touch_toggle: Button

# Banner & Cut-in
var _last_scorer: int = 0
var _banner_text: String = ""
var _banner_sub: String = ""
var _banner_color: Color = GameConstants.BLUE_GLOW
var _shake: float = 0.0
var _hitstop: float = 0.0
var _cutin_team: int = 0
var _cutin_shooter: Swimmer3D = null
var _cutin_dir: Vector3 = Vector3(1, 0, 0)
var _cutin_progress: float = 0.0
var _goal_burst_done: bool = false
var _last_ball_y: float = 0.0
var _time: float = 0.0
var _goal_net_side: int = 1
var _gk_hold_timer: float = 0.0
var _ai_decision_timer: float = 0.0

# Buffer Replay automatico al rallentatore dopo ogni goal
var _replay_frames: Array[Dictionary] = []
var _replay_sample_acc: float = 0.0
var _replay_cursor: float = 0.0
var _replay_lock_timer: float = 0.0

# UI 2D
var _ui_layer: CanvasLayer
var _hud_root: Control
var _lbl_score_blue: Label
var _lbl_score_red: Label
var _lbl_timer: Label
var _lbl_quarter: Label
var _lbl_shot_clock: Label
var _lbl_man_up_blue: Label
var _lbl_man_up_red: Label
var _bar_spirit_blue: ProgressBar
var _bar_spirit_red: ProgressBar
var _lbl_spirit_ready: Label
var _lbl_pause: Label
var _pause_panel: Control
var _lbl_commentary: Label
var _commentary_timer: float = 0.0
var _commentary_cooldown: float = 0.0
var _lbl_excl_blue: Label
var _bar_excl_blue: ProgressBar
var _lbl_excl_red: Label
var _bar_excl_red: ProgressBar
var _bar_charge: ProgressBar
var _title_panel: Control
var _gameover_panel: Control
var _lbl_go_title: Label
var _lbl_go_score: Label
var _lbl_go_stats: Label
var _diff_buttons: Array[Button] = []
var _overlay_draw: Node2D

func _ready() -> void:
	randomize()
	_athlete_scene = load("res://assets/models/athlete.glb")
	_setup_world()
	_setup_teams()
	_setup_anthem_player()
	_setup_ui()
	_apply_selected_national_teams()
	_set_state(GameState.TITLE)

func _setup_anthem_player() -> void:
	_anthem_player = AudioStreamPlayer.new()
	_anthem_player.bus = "Master"
	add_child(_anthem_player)
	_anthem_http = HTTPRequest.new()
	add_child(_anthem_http)
	_anthem_http.request_completed.connect(_on_anthem_http_completed)

func _on_anthem_http_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result == HTTPRequest.RESULT_SUCCESS and response_code == 200 and body.size() > 4096:
		if _anthem_pending_code != "":
			var cache_path := "user://anthem_%s.mp3" % _anthem_pending_code
			var f := FileAccess.open(cache_path, FileAccess.WRITE)
			if f != null:
				f.store_buffer(body)
				f.close()
		if _state != GameState.ANTHEM or _muted:
			return
		var mp3 := AudioStreamMP3.new()
		mp3.data = body
		_anthem_player.stream = mp3
		_anthem_player.volume_db = -5.0
		_anthem_player.play()

func _stop_real_anthem() -> void:
	if _anthem_player != null:
		_anthem_player.stop()
	if _anthem_http != null:
		_anthem_http.cancel_request()
	if OS.has_feature("web"):
		JavaScriptBridge.eval("if(window._aqAnthem){try{window._aqAnthem.pause();window._aqAnthem.currentTime=0;}catch(e){}}")

func _commentate(text: String, _speak_voice: bool = false, urgent: bool = false) -> void:
	if not urgent and _commentary_cooldown > 0.0:
		return
	if _lbl_commentary != null:
		_lbl_commentary.text = text
		_lbl_commentary.visible = true
		_commentary_timer = 2.4
	_commentary_cooldown = 0.50 if not urgent else 0.12

func _play_national_anthem(code: String) -> void:
	if _anthem_player == null:
		return
	_stop_real_anthem()
	var iso_map := {
		"ITA":"it","HUN":"hu","ESP":"es","SRB":"rs","CRO":"hr","GRE":"gr","MNE":"me","USA":"us",
		"FRA":"fr","NED":"nl","GER":"de","AUS":"au","JPN":"jp","BRA":"br","CAN":"ca","CHN":"cn"
	}
	var iso: String = String(iso_map.get(code, "it"))
	var url := "https://nationalanthems.info/%s.mp3" % iso
	if OS.has_feature("web"):
		JavaScriptBridge.eval("try{window._aqAnthem=new Audio('%s');window._aqAnthem.volume=0.45;window._aqAnthem.play().catch(function(){});}catch(e){}" % url)
		return
	# Su Desktop (GIOCA.bat): usa cache locale istantanea user:// se presente, altrimenti scarica e salva!
	var cache_path := "user://anthem_%s.mp3" % code
	if FileAccess.file_exists(cache_path):
		var bytes := FileAccess.get_file_as_bytes(cache_path)
		if bytes.size() > 4096:
			var mp3 := AudioStreamMP3.new()
			mp3.data = bytes
			_anthem_player.stream = mp3
			_anthem_player.volume_db = -5.0
			_anthem_player.play()
			return
	if _anthem_http != null:
		_anthem_pending_code = code
		var headers := PackedStringArray(["User-Agent: Mozilla/5.0 (Windows NT 10.0; Win64; x64)", "Accept: */*"])
		var err := _anthem_http.request(url, headers)
		if err == OK:
			return
	# Fallback locale offline (16-bit PCM)
	const C4 := 261.63; const D4 := 293.66; const Eb4 := 311.13; const E4 := 329.63
	const F4 := 349.23; const Fs4 := 369.99; const G4 := 392.00; const Ab4 := 415.30
	const A4 := 440.00; const Bb4 := 466.16; const B4 := 493.88; const C5 := 523.25
	const D5 := 587.33; const E5 := 659.25; const F5 := 698.46; const G5 := 783.99

	var melodies := {
		# Inno di Mameli ("Fratelli d'Italia...")
		"ITA": [[C4,0.28],[D4,0.14],[E4,0.28],[F4,0.28],[G4,0.42],[E4,0.14],[F4,0.28],[D4,0.28],[E4,0.56],[C4,0.28],[G4,0.28],[G4,0.28],[A4,0.28],[G4,0.28],[F4,0.28],[E4,0.56]],
		# Himnusz (Ungheria)
		"HUN": [[Bb4,0.50],[A4,0.25],[G4,0.25],[F4,0.50],[G4,0.50],[A4,0.50],[Bb4,0.50],[C5,0.75],[Bb4,0.25],[A4,0.50],[G4,0.50],[F4,0.75]],
		# Marcha Real (Spagna)
		"ESP": [[G4,0.42],[D5,0.28],[B4,0.28],[G4,0.28],[C5,0.42],[A4,0.28],[Fs4,0.28],[D4,0.42],[G4,0.28],[A4,0.28],[B4,0.28],[C5,0.28],[D5,0.56]],
		# Boze pravde (Serbia)
		"SRB": [[G4,0.36],[G4,0.36],[A4,0.36],[G4,0.36],[F4,0.36],[E4,0.36],[D4,0.56],[E4,0.36],[F4,0.36],[G4,0.36],[F4,0.36],[E4,0.70]],
		# Lijepa nasa (Croazia)
		"CRO": [[C4,0.45],[E4,0.45],[G4,0.60],[F4,0.25],[E4,0.45],[D4,0.45],[C4,0.45],[D4,0.45],[E4,0.65]],
		# Ymnos is tin Eleftherian (Grecia)
		"GRE": [[F4,0.30],[F4,0.30],[G4,0.30],[A4,0.45],[A4,0.30],[G4,0.30],[F4,0.30],[E4,0.45],[D4,0.30],[E4,0.30],[F4,0.60]],
		# Oj, svijetla majska zoro (Montenegro)
		"MNE": [[G4,0.38],[A4,0.38],[B4,0.38],[C5,0.52],[B4,0.38],[A4,0.38],[G4,0.52],[F4,0.38],[E4,0.38],[G4,0.62]],
		# Star-Spangled Banner ("Oh, say can you see...")
		"USA": [[G4,0.30],[E4,0.16],[C4,0.42],[E4,0.42],[G4,0.42],[C5,0.82],[E5,0.30],[D5,0.16],[C5,0.42],[E4,0.42],[Fs4,0.42],[G4,0.82]],
		# La Marseillaise ("Allons enfants de la Patrie...")
		"FRA": [[D4,0.22],[G4,0.36],[G4,0.24],[A4,0.36],[A4,0.24],[D5,0.48],[B4,0.22],[G4,0.22],[G4,0.22],[B4,0.22],[G4,0.22],[E4,0.48],[C5,0.52],[A4,0.24],[Fs4,0.24],[G4,0.68]],
		# Wilhelmus (Olanda)
		"NED": [[D4,0.36],[G4,0.36],[G4,0.36],[A4,0.22],[B4,0.22],[C5,0.22],[A4,0.22],[B4,0.44],[A4,0.36],[G4,0.36],[G4,0.36],[Fs4,0.36],[E4,0.36],[G4,0.62]],
		# Das Lied der Deutschen (Germania)
		"GER": [[C4,0.56],[D4,0.24],[E4,0.40],[D4,0.40],[F4,0.40],[E4,0.40],[D4,0.24],[B4,0.24],[C5,0.42],[G4,0.42],[F4,0.42],[E4,0.42],[D4,0.62]],
		# Advance Australia Fair
		"AUS": [[G4,0.28],[C4,0.42],[G4,0.28],[C4,0.42],[E4,0.42],[G4,0.56],[E4,0.28],[F4,0.28],[G4,0.28],[A4,0.42],[G4,0.28],[E4,0.42],[D4,0.62]],
		# Kimigayo (Giappone)
		"JPN": [[D4,0.58],[C4,0.58],[D4,0.58],[E4,0.58],[G4,0.58],[E4,0.58],[D4,0.92],[E4,0.58],[G4,0.58],[A4,0.88]],
		# Hino Nacional Brasileiro
		"BRA": [[C4,0.26],[F4,0.34],[E4,0.18],[F4,0.26],[G4,0.34],[A4,0.18],[A4,0.26],[G4,0.26],[F4,0.26],[E4,0.26],[D4,0.34],[C4,0.26],[G4,0.52]],
		# O Canada
		"CAN": [[A4,0.56],[C5,0.40],[C5,0.22],[F4,0.72],[G4,0.36],[A4,0.36],[Bb4,0.36],[C5,0.36],[D5,0.36],[G4,0.78]],
		# March of the Volunteers (Cina)
		"CHN": [[G4,0.28],[C5,0.42],[C5,0.28],[C5,0.42],[E5,0.28],[G5,0.28],[E5,0.28],[C5,0.56],[D5,0.28],[D5,0.28],[E5,0.28],[D5,0.28],[C5,0.62]],
	}
	var notes: Array = melodies.get(code, melodies["ITA"])
	var sample_rate := 22050
	var total_sec := 0.0
	for n in notes:
		total_sec += float(n[1])
	var total_samples := int(total_sec * sample_rate)
	var data := PackedByteArray()
	data.resize(total_samples * 2)
	var idx := 0
	for n in notes:
		var freq: float = float(n[0])
		var dur: float = float(n[1])
		var n_samples := int(dur * sample_rate)
		for i in range(n_samples):
			if idx + 1 >= data.size():
				break
			var t := float(i) / float(sample_rate)
			var env := clampf(t / 0.025, 0.0, 1.0) * clampf((dur - t) / 0.065, 0.0, 1.0)
			# Timbro tipo banda di ottoni olimpica
			var sig := sin(TAU * freq * t) * 0.52 + sin(TAU * freq * 2.0 * t) * 0.28 + sin(TAU * freq * 3.0 * t) * 0.12 + sin(TAU * freq * 0.5 * t) * 0.18
			var v := int(clampf(sig * env * 0.40, -1.0, 1.0) * 32767.0)
			data[idx] = v & 0xFF
			data[idx + 1] = (v >> 8) & 0xFF
			idx += 2
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sample_rate
	wav.stereo = false
	wav.data = data
	_anthem_player.stream = wav
	_anthem_player.volume_db = -3.0
	_anthem_player.play()

func _apply_selected_national_teams() -> void:
	var ta: Dictionary = GameConstants.NATIONAL_TEAMS[_player_nation_idx]
	var tb: Dictionary = GameConstants.NATIONAL_TEAMS[_cpu_nation_idx]
	for p in _blue_team:
		p.apply_national_colors(ta["primary"], ta["accent"])
	for p in _red_team:
		p.apply_national_colors(tb["primary"], tb["accent"])
	if _lbl_team_a_name != null:
		_lbl_team_a_name.text = String(ta["code"])
		_lbl_team_a_name.add_theme_color_override("font_color", (ta["primary"] as Color).lightened(0.25))
	if _lbl_team_b_name != null:
		_lbl_team_b_name.text = String(tb["code"])
		_lbl_team_b_name.add_theme_color_override("font_color", (tb["primary"] as Color).lightened(0.25))
	if _lbl_excl_a_title != null:
		_lbl_excl_a_title.text = "ESPULSIONI %s" % String(ta["code"])
	if _lbl_excl_b_title != null:
		_lbl_excl_b_title.text = "ESPULSIONI %s" % String(tb["code"])
	if _lbl_pick_player != null:
		_lbl_pick_player.text = "%s (%s)" % [String(ta["name"]), String(ta["code"])]
	if _lbl_pick_cpu != null:
		_lbl_pick_cpu.text = "%s (%s)" % [String(tb["name"]), String(tb["code"])]

func _setup_world() -> void:
	_audio = AudioManager.new()
	add_child(_audio)

	_pool = Pool3D.new()
	add_child(_pool)

	_camera = Camera3D.new()
	_camera.fov = 44.0
	_camera.position = Vector3(0.0, 12.2, 18.8)
	_camera.current = true
	add_child(_camera)
	_camera.look_at(Vector3(0.0, 0.2, 0.0), Vector3.UP)

	_ball = Ball3D.new()
	add_child(_ball)
	_ball.reset_center()

	# Due arbitri 3D reali a bordo vasca (sul deck esterno alla vasca 32x20m)
	_ref_far = Referee3D.new()
	add_child(_ref_far)
	_ref_far.setup(-11.2, 1.0, _athlete_scene)

	_ref_near = Referee3D.new()
	add_child(_ref_near)
	_ref_near.setup(11.2, -1.0, _athlete_scene)

	# Linea di mira 3D per Tiro Libero / Carica Tiro
	_aim_line = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.14, 0.05, 5.2)
	_aim_line.mesh = bm
	var am := StandardMaterial3D.new()
	am.albedo_color = Color(1.0, 0.88, 0.18, 0.85)
	am.emission_enabled = true
	am.emission = GameConstants.GOLD
	am.emission_energy_multiplier = 1.6
	am.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_aim_line.material_override = am
	_aim_line.visible = false
	add_child(_aim_line)

	# Cerchio regolamentare attorno alla punizione / tiro libero
	_foul_ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 2.05
	tm.outer_radius = 2.22
	tm.rings = 32
	_foul_ring.mesh = tm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(1.0, 0.90, 0.22, 0.72)
	fm.emission_enabled = true
	fm.emission = GameConstants.GOLD
	fm.emission_energy_multiplier = 1.0
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_foul_ring.material_override = fm
	_foul_ring.visible = false
	add_child(_foul_ring)

func _setup_teams() -> void:
	# Formazione olimpica REALE 7 vs 7 (1 Portiere + 6 giocatori di movimento)
	var b_homes := [
		Vector3(-11.4, 0, 0.0),  # 1: Portiere
		Vector3(-7.6, 0, -4.6),  # 2: Ala difensiva sx
		Vector3(-7.6, 0, 4.6),   # 3: Ala difensiva dx
		Vector3(-4.2, 0, -5.6),  # 4: Ala sinistra
		Vector3(-4.2, 0, 5.6),   # 5: Ala destra
		Vector3(-2.6, 0, -1.6),  # 6: Regista
		Vector3(-2.0, 0, 1.4),   # 7: Centroboa / Capitano
	]
	var r_homes := [
		Vector3(11.4, 0, 0.0),
		Vector3(7.6, 0, -4.6),
		Vector3(7.6, 0, 4.6),
		Vector3(4.2, 0, -5.6),
		Vector3(4.2, 0, 5.6),
		Vector3(2.6, 0, -1.6),
		Vector3(2.0, 0, 1.4),
	]

	for i in range(7):
		var role := "GK" if i == 0 else "FIELD"
		var pb := Swimmer3D.new()
		add_child(pb)
		pb.setup(0, role, i + 1, b_homes[i], _athlete_scene, i == 6)
		_players.append(pb)
		_blue_team.append(pb)

		var pr := Swimmer3D.new()
		add_child(pr)
		pr.setup(1, role, i + 1, r_homes[i], _athlete_scene, i == 6)
		_players.append(pr)
		_red_team.append(pr)

	_select_player(_blue_team[6])

func _get_goal_side(team: int) -> int:
	if team == 0:
		return -1 if not _sides_swapped else 1
	return 1 if not _sides_swapped else -1

func _get_attack_dir(team: int) -> float:
	return float(-_get_goal_side(team))

func _get_own_goal_x(team: int) -> float:
	return GameConstants.POOL_LEFT if _get_goal_side(team) < 0 else GameConstants.POOL_RIGHT

func _get_enemy_goal_x(team: int) -> float:
	return GameConstants.POOL_RIGHT if _get_goal_side(team) < 0 else GameConstants.POOL_LEFT

func _setup_ui() -> void:
	_ui_layer = CanvasLayer.new()
	add_child(_ui_layer)

	_overlay_draw = OverlayCanvas.new()
	_overlay_draw.main = self
	_ui_layer.add_child(_overlay_draw)

	_hud_root = Control.new()
	_hud_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_layer.add_child(_hud_root)

	# Tabellone centrale TV
	var top_bar := Panel.new()
	top_bar.position = Vector2(260, 10)
	top_bar.size = Vector2(760, 78)
	top_bar.add_theme_stylebox_override("panel", _make_panel_style(Color(0.03, 0.08, 0.16, 0.88), Color(0.32, 0.85, 1.0, 0.85), 3))
	_hud_root.add_child(top_bar)

	var lbl_b_name := _make_label("ITA", 20, GameConstants.BLUE_GLOW, HORIZONTAL_ALIGNMENT_LEFT)
	lbl_b_name.position = Vector2(20, 8)
	lbl_b_name.size = Vector2(120, 26)
	top_bar.add_child(lbl_b_name)
	_lbl_team_a_name = lbl_b_name

	_lbl_man_up_blue = _make_label("7v7", 13, Color(0.85, 0.96, 1.0), HORIZONTAL_ALIGNMENT_LEFT)
	_lbl_man_up_blue.position = Vector2(122, 10)
	_lbl_man_up_blue.size = Vector2(64, 22)
	top_bar.add_child(_lbl_man_up_blue)

	_lbl_score_blue = _make_label("0", 40, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	_lbl_score_blue.position = Vector2(194, 4)
	_lbl_score_blue.size = Vector2(64, 52)
	top_bar.add_child(_lbl_score_blue)

	_lbl_quarter = _make_label("QUARTO 1 / 4", 15, GameConstants.BLUE_GLOW, HORIZONTAL_ALIGNMENT_CENTER)
	_lbl_quarter.position = Vector2(280, 5)
	_lbl_quarter.size = Vector2(200, 20)
	top_bar.add_child(_lbl_quarter)

	_lbl_timer = _make_label("00:45", 29, GameConstants.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_lbl_timer.position = Vector2(280, 22)
	_lbl_timer.size = Vector2(200, 34)
	top_bar.add_child(_lbl_timer)

	_lbl_shot_clock = _make_label("POS: 30s", 14, Color(0.92, 0.98, 1.0), HORIZONTAL_ALIGNMENT_CENTER)
	_lbl_shot_clock.position = Vector2(280, 53)
	_lbl_shot_clock.size = Vector2(200, 20)
	top_bar.add_child(_lbl_shot_clock)

	_lbl_score_red = _make_label("0", 40, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	_lbl_score_red.position = Vector2(502, 4)
	_lbl_score_red.size = Vector2(64, 52)
	top_bar.add_child(_lbl_score_red)

	_lbl_man_up_red = _make_label("7v7", 13, Color(1.0, 0.85, 0.80), HORIZONTAL_ALIGNMENT_RIGHT)
	_lbl_man_up_red.position = Vector2(574, 10)
	_lbl_man_up_red.size = Vector2(64, 22)
	top_bar.add_child(_lbl_man_up_red)

	var lbl_r_name := _make_label("HUN", 20, GameConstants.RED_GLOW, HORIZONTAL_ALIGNMENT_RIGHT)
	lbl_r_name.position = Vector2(620, 8)
	lbl_r_name.size = Vector2(120, 26)
	top_bar.add_child(lbl_r_name)
	_lbl_team_b_name = lbl_r_name

	_bar_spirit_blue = _make_bar(Vector2(20, 46), Vector2(162, 16), GameConstants.BLUE_GLOW, 100.0)
	top_bar.add_child(_bar_spirit_blue)

	_bar_spirit_red = _make_bar(Vector2(578, 46), Vector2(162, 16), GameConstants.RED_GLOW, 100.0)
	top_bar.add_child(_bar_spirit_red)

	# Tabelloni ESPULSIONI 20s dedicati
	var excl_b := Panel.new()
	excl_b.position = Vector2(22, 10)
	excl_b.size = Vector2(222, 74)
	excl_b.add_theme_stylebox_override("panel", _make_panel_style(Color(0.04, 0.11, 0.22, 0.90), GameConstants.BLUE_MAIN, 2))
	_hud_root.add_child(excl_b)
	var eb_t := _make_label("ESPULSIONI ITA", 13, GameConstants.BLUE_GLOW, HORIZONTAL_ALIGNMENT_CENTER)
	eb_t.position = Vector2(8, 6); eb_t.size = Vector2(206, 18)
	excl_b.add_child(eb_t)
	_lbl_excl_a_title = eb_t
	_lbl_excl_blue = _make_label("NESSUNA", 21, Color(0.78, 0.90, 1.0, 0.7), HORIZONTAL_ALIGNMENT_CENTER)
	_lbl_excl_blue.position = Vector2(8, 22); _lbl_excl_blue.size = Vector2(206, 30)
	excl_b.add_child(_lbl_excl_blue)
	_bar_excl_blue = _make_bar(Vector2(18, 54), Vector2(186, 10), GameConstants.GOLD, GameConstants.EXCLUSION_DURATION)
	excl_b.add_child(_bar_excl_blue)

	var excl_r := Panel.new()
	excl_r.position = Vector2(1036, 10)
	excl_r.size = Vector2(222, 74)
	excl_r.add_theme_stylebox_override("panel", _make_panel_style(Color(0.18, 0.05, 0.09, 0.90), GameConstants.RED_MAIN, 2))
	_hud_root.add_child(excl_r)
	var er_t := _make_label("ESPULSIONI HUN", 13, GameConstants.RED_GLOW, HORIZONTAL_ALIGNMENT_CENTER)
	er_t.position = Vector2(8, 6); er_t.size = Vector2(206, 18)
	excl_r.add_child(er_t)
	_lbl_excl_b_title = er_t
	_lbl_excl_red = _make_label("NESSUNA", 21, Color(1.0, 0.84, 0.84, 0.7), HORIZONTAL_ALIGNMENT_CENTER)
	_lbl_excl_red.position = Vector2(8, 22); _lbl_excl_red.size = Vector2(206, 30)
	excl_r.add_child(_lbl_excl_red)
	_bar_excl_red = _make_bar(Vector2(18, 54), Vector2(186, 10), GameConstants.GOLD, GameConstants.EXCLUSION_DURATION)
	excl_r.add_child(_bar_excl_red)

	_lbl_spirit_ready = _make_label("[SPAZIO / E] TIRO POTENTE PRONTO!", 17, GameConstants.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_lbl_spirit_ready.position = Vector2(390, 92)
	_lbl_spirit_ready.size = Vector2(500, 26)
	_lbl_spirit_ready.visible = false
	_hud_root.add_child(_lbl_spirit_ready)

	_bar_charge = _make_bar(Vector2(500, 648), Vector2(280, 16), GameConstants.GOLD, 100.0)
	_bar_charge.visible = false
	_hud_root.add_child(_bar_charge)

	_lbl_pause = _make_label("PAUSA", 34, GameConstants.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_lbl_pause.position = Vector2(240, 330)
	_lbl_pause.size = Vector2(800, 56)
	_lbl_pause.visible = false
	_hud_root.add_child(_lbl_pause)

	_lbl_commentary = _make_label("", 17, Color(1.0, 0.96, 0.84), HORIZONTAL_ALIGNMENT_CENTER)
	_lbl_commentary.position = Vector2(180, 650)
	_lbl_commentary.size = Vector2(920, 30)
	_lbl_commentary.visible = false
	_hud_root.add_child(_lbl_commentary)

	var btn_pause_hud := Button.new()
	btn_pause_hud.text = "PAUSA"
	btn_pause_hud.position = Vector2(1056, 94)
	btn_pause_hud.size = Vector2(86, 30)
	btn_pause_hud.add_theme_font_size_override("font_size", 13)
	btn_pause_hud.add_theme_stylebox_override("normal", _make_panel_style(Color(0.04, 0.14, 0.28, 0.88), GameConstants.GOLD, 2))
	btn_pause_hud.add_theme_color_override("font_color", GameConstants.GOLD)
	btn_pause_hud.focus_mode = Control.FOCUS_NONE
	btn_pause_hud.pressed.connect(_toggle_pause)
	_hud_root.add_child(btn_pause_hud)

	var controls_lbl := _make_label(
		"FRECCE: Nuota/Mira  |  S: Passa/Cambia  |  D: Tira (tieni) / Difendi  |  A: Cross  |  Q: Fallo Grave  |  SPAZIO/E: Tiro Speciale  |  SHIFT: Scatto",
		14,
		Color(0.92, 0.98, 1.0, 0.95),
		HORIZONTAL_ALIGNMENT_CENTER
	)
	controls_lbl.position = Vector2(20, 686)
	controls_lbl.size = Vector2(1240, 26)
	_hud_root.add_child(controls_lbl)

	_title_panel = _build_title_panel()
	_ui_layer.add_child(_title_panel)

	_gameover_panel = _build_gameover_panel()
	_ui_layer.add_child(_gameover_panel)

	_pause_panel = _build_pause_panel()
	_pause_panel.visible = false
	_ui_layer.add_child(_pause_panel)

	_setup_touch_controls()

func _can_pause_now() -> bool:
	return _state != GameState.TITLE and _state != GameState.GAME_OVER

func _set_paused(p: bool) -> void:
	_paused = p
	if _lbl_pause != null:
		_lbl_pause.visible = false
	if _pause_panel != null:
		_pause_panel.visible = _paused

func _toggle_pause() -> void:
	if not _can_pause_now():
		return
	_set_paused(not _paused)
	_audio.play("select", -5.0, 1.05 if _paused else 0.95)

func _build_pause_panel() -> Control:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.01, 0.05, 0.12, 0.68)
	root.add_child(dim)

	var card := Panel.new()
	card.position = Vector2(430, 195)
	card.size = Vector2(420, 330)
	card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.03, 0.10, 0.22, 0.96), GameConstants.GOLD, 3))
	root.add_child(card)

	var title := _make_label("PAUSA", 40, GameConstants.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	title.position = Vector2(20, 22); title.size = Vector2(380, 52)
	card.add_child(title)

	var hint := _make_label("Premi ESC o P per riprendere", 14, Color(0.84, 0.94, 1.0), HORIZONTAL_ALIGNMENT_CENTER)
	hint.position = Vector2(20, 74); hint.size = Vector2(380, 22)
	card.add_child(hint)

	var btn_resume := Button.new()
	btn_resume.text = "RIPRENDI"
	btn_resume.position = Vector2(60, 114); btn_resume.size = Vector2(300, 50)
	btn_resume.add_theme_font_size_override("font_size", 21)
	btn_resume.add_theme_stylebox_override("normal", _make_panel_style(Color(0.08, 0.56, 0.96), GameConstants.GOLD, 2))
	btn_resume.add_theme_color_override("font_color", Color.WHITE)
	btn_resume.pressed.connect(func():
		_set_paused(false)
		_audio.play("select", -5.0, 1.0)
	)
	card.add_child(btn_resume)

	var btn_restart := Button.new()
	btn_restart.text = "RICOMINCIA PARTITA"
	btn_restart.position = Vector2(60, 178); btn_restart.size = Vector2(300, 46)
	btn_restart.add_theme_font_size_override("font_size", 18)
	btn_restart.add_theme_stylebox_override("normal", _make_panel_style(Color(0.10, 0.28, 0.46), Color(0.42, 0.78, 1.0), 2))
	btn_restart.add_theme_color_override("font_color", Color.WHITE)
	btn_restart.pressed.connect(func():
		_set_paused(false)
		_start_new_match()
	)
	card.add_child(btn_restart)

	var btn_menu := Button.new()
	btn_menu.text = "MENU PRINCIPALE"
	btn_menu.position = Vector2(60, 238); btn_menu.size = Vector2(300, 46)
	btn_menu.add_theme_font_size_override("font_size", 18)
	btn_menu.add_theme_stylebox_override("normal", _make_panel_style(Color(0.32, 0.12, 0.16), GameConstants.RED_GLOW, 2))
	btn_menu.add_theme_color_override("font_color", Color.WHITE)
	btn_menu.pressed.connect(func():
		_set_paused(false)
		_set_state(GameState.TITLE)
	)
	card.add_child(btn_menu)

	return root

func _build_title_panel() -> Control:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.07, 0.14, 0.56)
	root.add_child(dim)

	var card := Panel.new()
	card.position = Vector2(260, 88)
	card.size = Vector2(760, 544)
	card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.03, 0.10, 0.22, 0.92), GameConstants.GOLD, 4))
	root.add_child(card)

	var badge := _make_label("PALLANUOTO 3D  •  TUTTE LE NAZIONALI", 15, GameConstants.BLUE_GLOW, HORIZONTAL_ALIGNMENT_CENTER)
	badge.position = Vector2(20, 20); badge.size = Vector2(720, 24)
	card.add_child(badge)

	var title := _make_label("AQUA CAPTAIN 3D", 50, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	title.position = Vector2(20, 44); title.size = Vector2(720, 62)
	card.add_child(title)

	var sub := _make_label("WORLD CHAMPIONSHIP", 24, GameConstants.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	sub.position = Vector2(20, 102); sub.size = Vector2(720, 32)
	card.add_child(sub)

	# SELETTORE NAZIONALI (Giocatore e Avversario)
	var lbl_p1 := _make_label("LA TUA NAZIONALE", 14, GameConstants.BLUE_GLOW, HORIZONTAL_ALIGNMENT_CENTER)
	lbl_p1.position = Vector2(52, 148); lbl_p1.size = Vector2(300, 22)
	card.add_child(lbl_p1)

	var btn_p1_l := Button.new(); btn_p1_l.text = "◄"; btn_p1_l.position = Vector2(52, 174); btn_p1_l.size = Vector2(46, 40)
	btn_p1_l.pressed.connect(func():
		_player_nation_idx = posmod(_player_nation_idx - 1, GameConstants.NATIONAL_TEAMS.size())
		if _player_nation_idx == _cpu_nation_idx: _player_nation_idx = posmod(_player_nation_idx - 1, GameConstants.NATIONAL_TEAMS.size())
		_apply_selected_national_teams(); _audio.play("select", -5.0, 1.0)
	)
	card.add_child(btn_p1_l)
	_lbl_pick_player = _make_label("ITALIA (ITA)", 19, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	_lbl_pick_player.position = Vector2(102, 174); _lbl_pick_player.size = Vector2(200, 40)
	card.add_child(_lbl_pick_player)
	var btn_p1_r := Button.new(); btn_p1_r.text = "►"; btn_p1_r.position = Vector2(306, 174); btn_p1_r.size = Vector2(46, 40)
	btn_p1_r.pressed.connect(func():
		_player_nation_idx = posmod(_player_nation_idx + 1, GameConstants.NATIONAL_TEAMS.size())
		if _player_nation_idx == _cpu_nation_idx: _player_nation_idx = posmod(_player_nation_idx + 1, GameConstants.NATIONAL_TEAMS.size())
		_apply_selected_national_teams(); _audio.play("select", -5.0, 1.08)
	)
	card.add_child(btn_p1_r)

	var lbl_vs := _make_label("VS", 22, GameConstants.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	lbl_vs.position = Vector2(354, 174); lbl_vs.size = Vector2(52, 40)
	card.add_child(lbl_vs)

	var lbl_p2 := _make_label("AVVERSARIO", 14, GameConstants.RED_GLOW, HORIZONTAL_ALIGNMENT_CENTER)
	lbl_p2.position = Vector2(408, 148); lbl_p2.size = Vector2(300, 22)
	card.add_child(lbl_p2)

	var btn_p2_l := Button.new(); btn_p2_l.text = "◄"; btn_p2_l.position = Vector2(408, 174); btn_p2_l.size = Vector2(46, 40)
	btn_p2_l.pressed.connect(func():
		_cpu_nation_idx = posmod(_cpu_nation_idx - 1, GameConstants.NATIONAL_TEAMS.size())
		if _cpu_nation_idx == _player_nation_idx: _cpu_nation_idx = posmod(_cpu_nation_idx - 1, GameConstants.NATIONAL_TEAMS.size())
		_apply_selected_national_teams(); _audio.play("select", -5.0, 0.95)
	)
	card.add_child(btn_p2_l)
	_lbl_pick_cpu = _make_label("UNGHERIA (HUN)", 19, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	_lbl_pick_cpu.position = Vector2(458, 174); _lbl_pick_cpu.size = Vector2(200, 40)
	card.add_child(_lbl_pick_cpu)
	var btn_p2_r := Button.new(); btn_p2_r.text = "►"; btn_p2_r.position = Vector2(662, 174); btn_p2_r.size = Vector2(46, 40)
	btn_p2_r.pressed.connect(func():
		_cpu_nation_idx = posmod(_cpu_nation_idx + 1, GameConstants.NATIONAL_TEAMS.size())
		if _cpu_nation_idx == _player_nation_idx: _cpu_nation_idx = posmod(_cpu_nation_idx + 1, GameConstants.NATIONAL_TEAMS.size())
		_apply_selected_national_teams(); _audio.play("select", -5.0, 1.02)
	)
	card.add_child(btn_p2_r)

	var rules_info := _make_label(
		"4 Quarti + Cambio Campo + Golden Goal  •  Shot Clock 30s  •  Inni Nazionali\nTiro Libero oltre 5m • Fallo Laterale • Espulsioni 20s • Rigori 5m",
		14,
		Color(0.86, 0.95, 1.0),
		HORIZONTAL_ALIGNMENT_CENTER
	)
	rules_info.position = Vector2(24, 232); rules_info.size = Vector2(712, 46)
	card.add_child(rules_info)

	var ctrl_info := _make_label(
		"FRECCE: Nuota/Mira  •  S: Passa/Cambia  •  D: Tira (tieni) / Difendi\nA: Cross  •  Q: Fallo Grave  •  SPAZIO/E: Tiro Speciale  •  SHIFT: Scatto",
		14,
		GameConstants.GOLD,
		HORIZONTAL_ALIGNMENT_CENTER
	)
	ctrl_info.position = Vector2(24, 286); ctrl_info.size = Vector2(712, 40)
	card.add_child(ctrl_info)

	_diff_buttons.clear()
	for i in range(GameConstants.DIFFICULTIES.size()):
		var btn := Button.new()
		btn.text = GameConstants.DIFFICULTIES[i]["name"]
		btn.position = Vector2(155 + i * 155, 344)
		btn.size = Vector2(140, 44)
		btn.add_theme_font_size_override("font_size", 18)
		var idx := i
		btn.pressed.connect(func():
			_difficulty_idx = idx
			_refresh_diff_buttons()
			_audio.play("select", -4.0, 1.0 + idx * 0.1)
		)
		card.add_child(btn)
		_diff_buttons.append(btn)
	_refresh_diff_buttons()

	var play_btn := Button.new()
	play_btn.text = "GIOCA"
	play_btn.position = Vector2(260, 412)
	play_btn.size = Vector2(240, 62)
	play_btn.add_theme_font_size_override("font_size", 28)
	play_btn.add_theme_stylebox_override("normal", _make_panel_style(Color(0.08, 0.56, 0.96), GameConstants.GOLD, 3))
	play_btn.add_theme_stylebox_override("hover", _make_panel_style(Color(0.16, 0.68, 1.0), Color.WHITE, 3))
	play_btn.add_theme_color_override("font_color", Color.WHITE)
	play_btn.pressed.connect(_start_new_match)
	card.add_child(play_btn)

	# Selettore Doppio Profilo Grafico (WEB FLUID / ULTRA) + Tiro Potente (OFF / ON)
	var gfx_btn := Button.new()
	gfx_btn.text = "GRAFICA: WEB FLUID"
	gfx_btn.position = Vector2(124, 484)
	gfx_btn.size = Vector2(246, 38)
	gfx_btn.add_theme_font_size_override("font_size", 14)
	gfx_btn.add_theme_stylebox_override("normal", _make_panel_style(Color(0.06, 0.22, 0.38), Color(0.32, 0.80, 1.0), 2))
	gfx_btn.add_theme_color_override("font_color", Color(0.88, 0.96, 1.0))
	gfx_btn.pressed.connect(func():
		_ultra_graphics = not _ultra_graphics
		gfx_btn.text = "GRAFICA: ULTRA" if _ultra_graphics else "GRAFICA: WEB FLUID"
		if _pool != null:
			_pool.apply_graphics_profile(_ultra_graphics)
		_audio.play("select", -5.0, 1.12 if _ultra_graphics else 0.95)
	)
	card.add_child(gfx_btn)

	var spec_btn := Button.new()
	spec_btn.text = "CUT-IN TIRO: OFF"
	spec_btn.position = Vector2(390, 484)
	spec_btn.size = Vector2(246, 38)
	spec_btn.add_theme_font_size_override("font_size", 14)
	spec_btn.add_theme_stylebox_override("normal", _make_panel_style(Color(0.14, 0.18, 0.26), Color(0.60, 0.72, 0.86), 2))
	spec_btn.add_theme_color_override("font_color", Color(0.88, 0.96, 1.0))
	spec_btn.pressed.connect(func():
		_special_shots_enabled = not _special_shots_enabled
		spec_btn.text = "CUT-IN TIRO: ON" if _special_shots_enabled else "CUT-IN TIRO: OFF"
		spec_btn.add_theme_stylebox_override("normal", _make_panel_style(
			Color(0.34, 0.24, 0.06) if _special_shots_enabled else Color(0.14, 0.18, 0.26),
			GameConstants.GOLD if _special_shots_enabled else Color(0.60, 0.72, 0.86), 2
		))
		_audio.play("select", -5.0, 1.12 if _special_shots_enabled else 0.95)
	)
	card.add_child(spec_btn)

	return root

func _build_gameover_panel() -> Control:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.06, 0.14, 0.72)
	root.add_child(dim)

	var card := Panel.new()
	card.position = Vector2(340, 180)
	card.size = Vector2(600, 360)
	card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.04, 0.11, 0.22, 0.96), GameConstants.GOLD, 4))
	root.add_child(card)

	_lbl_go_title = _make_label("VITTORIA!", 52, GameConstants.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_lbl_go_title.position = Vector2(20, 28); _lbl_go_title.size = Vector2(560, 68)
	card.add_child(_lbl_go_title)

	_lbl_go_score = _make_label("0 - 0", 46, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	_lbl_go_score.position = Vector2(20, 104); _lbl_go_score.size = Vector2(560, 58)
	card.add_child(_lbl_go_score)

	_lbl_go_stats = _make_label("Falli: 0 - 0", 18, Color(0.84, 0.94, 1.0), HORIZONTAL_ALIGNMENT_CENTER)
	_lbl_go_stats.position = Vector2(20, 168); _lbl_go_stats.size = Vector2(560, 30)
	card.add_child(_lbl_go_stats)

	var retry := Button.new()
	retry.text = "RIGIOCA"
	retry.position = Vector2(170, 224); retry.size = Vector2(260, 56)
	retry.add_theme_font_size_override("font_size", 24)
	retry.add_theme_stylebox_override("normal", _make_panel_style(Color(0.08, 0.56, 0.96), GameConstants.GOLD, 3))
	retry.add_theme_stylebox_override("hover", _make_panel_style(Color(0.16, 0.68, 1.0), Color.WHITE, 3))
	retry.add_theme_color_override("font_color", Color.WHITE)
	retry.pressed.connect(_start_new_match)
	card.add_child(retry)

	var menu := Button.new()
	menu.text = "MENU"
	menu.position = Vector2(225, 294); menu.size = Vector2(150, 36)
	menu.add_theme_font_size_override("font_size", 16)
	menu.pressed.connect(func():
		_audio.play("click", -4.0)
		_set_state(GameState.TITLE)
	)
	card.add_child(menu)

	return root

func _refresh_diff_buttons() -> void:
	for i in range(_diff_buttons.size()):
		var active := (i == _difficulty_idx)
		var bg := Color(0.12, 0.54, 0.92) if active else Color(0.10, 0.19, 0.30)
		var border := GameConstants.GOLD if active else Color(0.45, 0.60, 0.78)
		_diff_buttons[i].add_theme_stylebox_override("normal", _make_panel_style(bg, border, 2))
		_diff_buttons[i].add_theme_stylebox_override("hover", _make_panel_style(bg.lightened(0.12), Color.WHITE, 2))
		_diff_buttons[i].add_theme_color_override("font_color", Color.WHITE)

func _make_panel_style(bg: Color, border: Color, bw: int = 2) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.border_width_left = bw; s.border_width_top = bw; s.border_width_right = bw; s.border_width_bottom = bw
	s.corner_radius_top_left = 10; s.corner_radius_top_right = 10; s.corner_radius_bottom_left = 10; s.corner_radius_bottom_right = 10
	return s

func _make_bar(pos: Vector2, sz: Vector2, col: Color, max_v: float) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.position = pos; bar.size = sz
	bar.min_value = 0.0; bar.max_value = max_v; bar.show_percentage = false
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.08, 0.14, 0.22, 0.9)
	bg.corner_radius_top_left = 6; bg.corner_radius_top_right = 6; bg.corner_radius_bottom_left = 6; bg.corner_radius_bottom_right = 6
	var fill := StyleBoxFlat.new()
	fill.bg_color = col
	fill.corner_radius_top_left = 6; fill.corner_radius_top_right = 6; fill.corner_radius_bottom_left = 6; fill.corner_radius_bottom_right = 6
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)
	return bar

func _make_label(txt: String, size_px: int, col: Color, align: HorizontalAlignment) -> Label:
	var l := Label.new()
	l.text = txt; l.horizontal_alignment = align; l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.02, 0.06, 0.14, 0.95))
	l.add_theme_constant_override("outline_size", 4)
	return l

func _start_new_match() -> void:
	_score_blue = 0; _score_red = 0
	_team_fouls_blue = 0; _team_fouls_red = 0
	_quarter = 1; _quarter_time = GameConstants.QUARTER_DURATION
	_overtime = false; _sides_swapped = false
	_set_paused(false)
	_spirit_blue = 60.0; _spirit_red = 35.0
	_shot_clock = GameConstants.SHOT_CLOCK_DURATION
	_possession_team = -1

	for p in _players:
		p.personal_fouls = 0; p.is_excluded = false; p.is_fouled_out = false
		p.exclusion_timer = 0.0; p.stamina = 100.0

	_apply_selected_national_teams()
	_setup_anthem_lineup()
	_anthem_phase = 0
	var ta: Dictionary = GameConstants.NATIONAL_TEAMS[_player_nation_idx]
	_play_national_anthem(String(ta["code"]))
	_set_state(GameState.ANTHEM)

func _setup_anthem_lineup() -> void:
	_ball.reset_center()
	for i in range(_blue_team.size()):
		_blue_team[i].reset_to_pos(Vector3(-7.6 + i * 1.02, 0, -2.5), Vector3(0, 0, 1))
	for i in range(_red_team.size()):
		_red_team[i].reset_to_pos(Vector3(1.4 + i * 1.02, 0, -2.5), Vector3(0, 0, 1))

func _start_quarter_one() -> void:
	_stop_real_anthem()
	_setup_swim_off_positions()
	_audio.play("whistle", -2.0, 1.0)
	_banner_text = "1° QUARTO"
	_banner_sub = "SPRINT INIZIALE (SWIM-OFF)!"
	_banner_color = GameConstants.GOLD
	_commentate("Fischio d'inizio! Si parte con lo sprint!")
	_set_state(GameState.QUARTER_START)

func _setup_swim_off_positions() -> void:
	_pool.set_zone_highlights(0, 0)
	_ball.reset_center()
	_charging_shot = false; _shot_charge = 0.0
	_shot_clock = GameConstants.SHOT_CLOCK_DURATION
	var zs := [0.0, -5.8, 5.8, -3.6, 3.6, -1.5, 1.5]
	var home_dx := [1.2, 5.4, 5.4, 8.6, 8.6, 10.4, 11.0]
	for i in range(_blue_team.size()):
		var bx := _get_own_goal_x(0) + _get_attack_dir(0) * (1.2 if i == 0 else 1.8)
		var rx := _get_own_goal_x(1) + _get_attack_dir(1) * (1.2 if i == 0 else 1.8)
		_blue_team[i].home_pos = Vector3(_get_own_goal_x(0) + _get_attack_dir(0) * home_dx[i], 0, zs[i])
		_red_team[i].home_pos = Vector3(_get_own_goal_x(1) + _get_attack_dir(1) * home_dx[i], 0, zs[i])
		_blue_team[i].reset_to_pos(Vector3(bx, 0, zs[i]), Vector3(_get_attack_dir(0), 0, 0))
		_red_team[i].reset_to_pos(Vector3(rx, 0, zs[i]), Vector3(_get_attack_dir(1), 0, 0))
	_select_best_available_blue(_blue_team[6])

func _reset_after_goal_positions(kickoff_team: int) -> void:
	_pool.set_zone_highlights(0, 0)
	_charging_shot = false; _shot_charge = 0.0
	_shot_clock = GameConstants.SHOT_CLOCK_DURATION
	_possession_team = kickoff_team
	_ball.reset_center()
	for i in range(_blue_team.size()):
		_blue_team[i].reset_to_pos(_blue_team[i].home_pos, Vector3(_get_attack_dir(0), 0, 0))
		_red_team[i].reset_to_pos(_red_team[i].home_pos, Vector3(_get_attack_dir(1), 0, 0))
	var starter := _get_active_field_player(_blue_team if kickoff_team == 0 else _red_team)
	if starter != null:
		starter.position = Vector3(-_get_attack_dir(kickoff_team) * 0.9, GameConstants.SWIMMER_Y, 0.0)
		starter.has_ball = true
		_ball.holder = starter
		_ball.last_team = kickoff_team
		if kickoff_team == 0:
			_select_player(starter)

func _get_active_field_player(list: Array[Swimmer3D]) -> Swimmer3D:
	for i in range(list.size() - 1, -1, -1):
		var p := list[i]
		if p.role == "FIELD" and not p.is_excluded and not p.is_fouled_out:
			return p
	return list[0]

func _select_best_available_blue(preferred: Swimmer3D = null) -> void:
	if preferred != null and not preferred.is_excluded and not preferred.is_fouled_out and preferred.role == "FIELD":
		_select_player(preferred)
		return
	_select_player(_get_active_field_player(_blue_team))

func _select_player(p: Swimmer3D) -> void:
	if _active_player != null:
		_active_player.is_selected = false
	_active_player = p
	if _active_player != null:
		_active_player.is_selected = true

func _set_state(new_state: GameState) -> void:
	_state = new_state
	_title_panel.visible = (new_state == GameState.TITLE)
	_gameover_panel.visible = (new_state == GameState.GAME_OVER)
	_hud_root.visible = (new_state != GameState.TITLE)
	_foul_ring.visible = (new_state == GameState.FREE_THROW)
	if new_state != GameState.FREE_THROW and new_state != GameState.PENALTY_SHOT:
		_aim_line.visible = false

	match new_state:
		GameState.ANTHEM:
			_state_timer = ANTHEM_DURATION
		GameState.QUARTER_START:
			_state_timer = 1.5
		GameState.SWIM_OFF:
			_state_timer = 3.6
		GameState.FOUL_PAUSE:
			_state_timer = 1.25
		GameState.FREE_THROW:
			_state_timer = 0.0
			if _foul_give_ball_to != null:
				_foul_ring.position = Vector3(_foul_give_ball_to.position.x, 0.14, _foul_give_ball_to.position.z)
		GameState.PENALTY_SHOT:
			_state_timer = 0.0
		GameState.SPECIAL_CUTIN:
			_state_timer = 0.72
			_cutin_progress = 0.0
			_audio.play("special", -1.0, 1.0)
		GameState.GOAL:
			_state_timer = 1.25
			_goal_burst_done = false
		GameState.REPLAY:
			_replay_cursor = 0.0
			_replay_lock_timer = 0.85
			_audio.play("select", -5.0, 0.85)
		GameState.GAME_OVER:
			_lbl_go_score.text = "%d  -  %d" % [_score_blue, _score_red]
			var p_name: String = String(GameConstants.NATIONAL_TEAMS[_player_nation_idx]["name"])
			var c_name: String = String(GameConstants.NATIONAL_TEAMS[_cpu_nation_idx]["name"])
			_lbl_go_stats.text = "Falli: %s %d  •  %s %d" % [p_name, _team_fouls_blue, c_name, _team_fouls_red]
			if _score_blue > _score_red:
				_lbl_go_title.text = "VITTORIA!"
				_lbl_go_title.add_theme_color_override("font_color", GameConstants.GOLD)
				_audio.play("goal", 0.0, 1.15)
			else:
				_lbl_go_title.text = "SCONFITTA"
				_lbl_go_title.add_theme_color_override("font_color", GameConstants.RED_GLOW)
				_audio.play("hit", -2.0, 0.85)

func _setup_touch_controls() -> void:
	_touch_ui_enabled = DisplayServer.is_touchscreen_available() or OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")

	# Pulsante piccolo per attivare/disattivare comandi touch anche su PC/tablet
	_btn_touch_toggle = Button.new()
	_btn_touch_toggle.text = "TOUCH: ON" if _touch_ui_enabled else "TOUCH: OFF"
	_btn_touch_toggle.position = Vector2(1148, 92)
	_btn_touch_toggle.size = Vector2(112, 28)
	_btn_touch_toggle.add_theme_font_size_override("font_size", 12)
	_btn_touch_toggle.add_theme_stylebox_override("normal", _make_panel_style(Color(0.05, 0.14, 0.26, 0.85), GameConstants.BLUE_GLOW, 1))
	_btn_touch_toggle.add_theme_color_override("font_color", Color.WHITE)
	_btn_touch_toggle.pressed.connect(func():
		_touch_ui_enabled = not _touch_ui_enabled
		_btn_touch_toggle.text = "TOUCH: ON" if _touch_ui_enabled else "TOUCH: OFF"
		if not _touch_ui_enabled:
			_joy_finger = -1
			_touch_move = Vector2.ZERO
			_joy_knob = _joy_center
	)
	_hud_root.add_child(_btn_touch_toggle)

	# Definizione pulsanti touch multi-finger (lato destro)
	_touch_buttons = [
		{"id": "shoot", "label": "TIRA\nDIF (D)", "pos": Vector2(1152, 560), "r": 54.0, "col": Color(0.96, 0.30, 0.22), "finger": -1},
		{"id": "pass", "label": "PASSA\n(S)", "pos": Vector2(1038, 608), "r": 46.0, "col": Color(0.14, 0.62, 0.98), "finger": -1},
		{"id": "cross", "label": "CROSS\n(A)", "pos": Vector2(1042, 496), "r": 42.0, "col": Color(0.18, 0.78, 0.56), "finger": -1},
		{"id": "special", "label": "SPECIAL\n(SP)", "pos": Vector2(1162, 442), "r": 42.0, "col": Color(1.0, 0.82, 0.18), "finger": -1},
		{"id": "foul", "label": "FALLO\n(Q)", "pos": Vector2(944, 594), "r": 38.0, "col": Color(0.86, 0.20, 0.42), "finger": -1},
		{"id": "dash", "label": "SCATTO", "pos": Vector2(944, 502), "r": 36.0, "col": Color(0.28, 0.86, 1.0), "finger": -1},
	]

func _handle_touch_event(event: InputEvent) -> bool:
	if _state == GameState.ANTHEM:
		if event is InputEventScreenTouch and event.pressed:
			_start_quarter_one()
			return true
		return false
	if _state == GameState.REPLAY:
		if event is InputEventScreenTouch and event.pressed and _replay_lock_timer <= 0.0:
			_finish_replay()
			return true
		return true
	if _state == GameState.TITLE or _state == GameState.GAME_OVER or _paused:
		return false
	if event is InputEventScreenTouch:
		# Al primo tocco su qualsiasi dispositivo, mostra automaticamente i comandi touch
		if event.pressed and not _touch_ui_enabled:
			_touch_ui_enabled = true
			if _btn_touch_toggle != null:
				_btn_touch_toggle.text = "TOUCH: ON"
		var pos: Vector2 = event.position
		if event.pressed:
			# Controlla i pulsanti touch a destra
			for b in _touch_buttons:
				if pos.distance_to(b["pos"]) <= float(b["r"]) + 14.0 and int(b["finger"]) == -1:
					b["finger"] = event.index
					_trigger_touch_button_down(String(b["id"]))
					return true
			# Altrimenti se lato sinistro inferiore -> Joystick virtuale
			if pos.x < 420.0 and pos.y > 320.0 and _joy_finger == -1:
				_joy_finger = event.index
				_joy_center = Vector2(clampf(pos.x, 96.0, 260.0), clampf(pos.y, 450.0, 620.0))
				_joy_knob = _joy_center
				_touch_move = Vector2.ZERO
				return true
		else:
			if event.index == _joy_finger:
				_joy_finger = -1
				_joy_knob = _joy_center
				_touch_move = Vector2.ZERO
				return true
			for b in _touch_buttons:
				if int(b["finger"]) == event.index:
					b["finger"] = -1
					_trigger_touch_button_up(String(b["id"]))
					return true
	elif event is InputEventScreenDrag:
		if event.index == _joy_finger:
			var d: Vector2 = event.position - _joy_center
			if d.length() > _joy_radius:
				d = d.normalized() * _joy_radius
			_joy_knob = _joy_center + d
			_touch_move = d / _joy_radius
			return true
	return false

func _trigger_touch_button_down(bid: String) -> void:
	if _state == GameState.FREE_THROW and _foul_award_team == 0:
		match bid:
			"shoot":
				if _foul_can_shoot_direct:
					_charging_shot = true; _shot_charge = 0.0
				else:
					_audio.play("hit", -4.0, 1.05)
					_foul_notice = "DENTRO I 5m: DEVI PASSARE O CROSSARE!"
					_foul_notice_timer = 1.6
			"pass":
				_handle_pass_or_switch(); _pool.set_zone_highlights(0, 0); _set_state(GameState.PLAYING)
			"cross":
				_handle_cross(); _pool.set_zone_highlights(0, 0); _set_state(GameState.PLAYING)
		return
	if _state == GameState.PENALTY_SHOT and _penalty_team == 0:
		if bid == "shoot" or bid == "special":
			_charging_shot = true; _shot_charge = 0.0
		return
	if _state == GameState.PLAYING:
		match bid:
			"shoot": _on_primary_pressed()
			"pass": _handle_pass_or_switch()
			"cross": _handle_cross()
			"foul": _handle_heavy_foul()
			"special": _try_player_special()
			"dash": _handle_dash()

func _trigger_touch_button_up(bid: String) -> void:
	if (bid == "shoot" or (bid == "special" and _state == GameState.PENALTY_SHOT)) and _charging_shot:
		_release_shot()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		_handle_touch_event(event)
		return
	if not (event is InputEventKey):
		return
	var kc: int = event.keycode
	if event.pressed and not event.echo:
		if kc == KEY_M:
			_muted = not _muted
			AudioServer.set_bus_mute(0, _muted)
			if _muted:
				_stop_real_anthem()
			return
		if (kc == KEY_P or kc == KEY_ESCAPE) and _can_pause_now():
			_toggle_pause()
			return
		if kc == KEY_ENTER or kc == KEY_KP_ENTER:
			if _state == GameState.TITLE or _state == GameState.GAME_OVER:
				_start_new_match()
				return
		if _paused:
			return
		if _state == GameState.ANTHEM:
			if kc == KEY_SPACE or kc == KEY_D or kc == KEY_ENTER or kc == KEY_KP_ENTER:
				_start_quarter_one()
			return
		if _state == GameState.REPLAY:
			if _replay_lock_timer <= 0.0 and (kc == KEY_SPACE or kc == KEY_D or kc == KEY_ENTER or kc == KEY_KP_ENTER):
				_finish_replay()
			return
		if _state == GameState.FREE_THROW and _foul_award_team == 0:
			if kc == KEY_D:
				if _foul_can_shoot_direct:
					_charging_shot = true
					_shot_charge = 0.0
				else:
					_audio.play("hit", -4.0, 1.05)
					_foul_notice = "DENTRO I 5m: DEVI PASSARE (S) O CROSSARE (A)!"
					_foul_notice_timer = 1.6
			elif kc == KEY_S:
				_handle_pass_or_switch()
				_pool.set_zone_highlights(0, 0)
				_set_state(GameState.PLAYING)
			elif kc == KEY_A:
				_handle_cross()
				_pool.set_zone_highlights(0, 0)
				_set_state(GameState.PLAYING)
		elif _state == GameState.PENALTY_SHOT and _penalty_team == 0:
			if kc == KEY_D or kc == KEY_SPACE:
				_charging_shot = true
				_shot_charge = 0.0
		elif _state == GameState.PLAYING:
			if kc == KEY_D:
				_on_primary_pressed()
			elif kc == KEY_S:
				_handle_pass_or_switch()
			elif kc == KEY_A:
				_handle_cross()
			elif kc == KEY_Q:
				_handle_heavy_foul()
			elif kc == KEY_SPACE or kc == KEY_E:
				_try_player_special()
			elif kc == KEY_SHIFT:
				_handle_dash()
	elif not event.pressed:
		if (kc == KEY_D or (kc == KEY_SPACE and _state == GameState.PENALTY_SHOT)) and _charging_shot:
			_release_shot()

func _on_primary_pressed() -> void:
	if _ball.holder != null and _ball.holder.team == 0:
		_charging_shot = true
		_shot_charge = 0.0
	else:
		_handle_tackle()

func _process(delta: float) -> void:
	_time += delta
	if _commentary_cooldown > 0.0:
		_commentary_cooldown -= delta
	if _commentary_timer > 0.0:
		_commentary_timer -= delta
		if _commentary_timer <= 0.0 and _lbl_commentary != null:
			_lbl_commentary.visible = false
	_update_camera(delta)
	_update_fx(delta)
	_update_hud()
	if _foul_notice_timer > 0.0:
		_foul_notice_timer = maxf(0.0, _foul_notice_timer - delta)
	_ref_far.tick(delta, _ball.position.x)
	_ref_near.tick(delta, _ball.position.x)
	_overlay_draw.queue_redraw()

	if _paused:
		return
	if _hitstop > 0.0:
		_hitstop -= delta
		return

	match _state:
		GameState.TITLE:
			_ball.tick_visual(delta)
			for p in _players:
				p.tick_visual(delta, false)
		GameState.ANTHEM:
			_state_timer -= delta
			_ball.tick_visual(delta)
			for p in _players:
				p.tick_visual(delta, false)
			if _state_timer <= 0.0:
				if _anthem_phase == 0:
					_anthem_phase = 1
					_state_timer = ANTHEM_DURATION
					var tb: Dictionary = GameConstants.NATIONAL_TEAMS[_cpu_nation_idx]
					_play_national_anthem(String(tb["code"]))
				else:
					_start_quarter_one()
		GameState.QUARTER_START:
			_state_timer -= delta
			_ball.tick_visual(delta)
			for p in _players:
				p.tick_visual(delta, false)
			if _state_timer <= 0.0:
				_audio.play("whistle", -2.0, 1.32)
				_set_state(GameState.SWIM_OFF)
		GameState.SWIM_OFF:
			_tick_swim_off(delta)
		GameState.FOUL_PAUSE:
			_state_timer -= delta
			_ball.tick_visual(delta)
			for p in _players:
				p.tick_visual(delta, false)
			if _state_timer <= 0.0:
				if _foul_give_ball_to != null:
					_ball.holder = _foul_give_ball_to
					_foul_give_ball_to.has_ball = true
					_foul_give_ball_to.facing = Vector3(_get_attack_dir(_foul_award_team), 0, 0)
					_ball.position = _foul_give_ball_to.position + Vector3(_foul_give_ball_to.facing.x * 0.6, 1.48, _foul_give_ball_to.facing.z * 0.6)
					_possession_team = _foul_give_ball_to.team
					_shot_clock = GameConstants.SHOT_CLOCK_DURATION
					if _foul_give_ball_to.team == 0:
						_select_player(_foul_give_ball_to)
				_set_state(GameState.FREE_THROW)
		GameState.FREE_THROW:
			_tick_free_throw(delta)
		GameState.PENALTY_SHOT:
			_tick_penalty_shot(delta)
		GameState.SPECIAL_CUTIN:
			_state_timer -= delta
			_cutin_progress = clampf(1.0 - (_state_timer / 0.72), 0.0, 1.0)
			if _state_timer <= 0.0:
				_execute_special_shot()
				_set_state(GameState.PLAYING)
		GameState.GOAL:
			_state_timer -= delta
			if not _goal_burst_done:
				_goal_burst_done = true
				_spawn_burst(_ball.position, 14, GameConstants.GOLD, 4.8, 0.13)
				_spawn_burst(_ball.position, 14, Color(0.88, 0.98, 1.0), 4.2, 0.14)
			# Fisica rete: la palla ENTRA fino in fondo alla porta, gonfia la rete e RESTA sulla rete!
			_ball.velocity.x *= pow(0.55, delta)
			_ball.velocity.z *= pow(0.32, delta)
			_ball.velocity.y -= 10.5 * delta
			_ball.position += _ball.velocity * delta
			var x_line := GameConstants.POOL_LEFT if _goal_net_side < 0 else GameConstants.POOL_RIGHT
			var x_back := x_line + _goal_net_side * (GameConstants.GOAL_DEPTH - GameConstants.BALL_RADIUS)
			if (_goal_net_side > 0 and _ball.position.x >= x_back) or (_goal_net_side < 0 and _ball.position.x <= x_back):
				_ball.position.x = x_back
				if absf(_ball.velocity.x) > 0.8:
					_pool.trigger_net_ripple(_goal_net_side)
				_ball.velocity.x = -_ball.velocity.x * 0.08
			else:
				# Impedisce alla palla di rimbalzare indietro sulla linea di porta
				var deep_min := minf(x_line + _goal_net_side * 0.32, x_back)
				var deep_max := maxf(x_line + _goal_net_side * 0.32, x_back)
				_ball.position.x = clampf(_ball.position.x, deep_min, deep_max)
			_ball.position.z = clampf(_ball.position.z, -GameConstants.GOAL_HALF_W + GameConstants.BALL_RADIUS, GameConstants.GOAL_HALF_W - GameConstants.BALL_RADIUS)
			_ball.position.y = clampf(_ball.position.y, GameConstants.BALL_RADIUS, GameConstants.GOAL_HEIGHT - GameConstants.BALL_RADIUS)
			_ball.tick_visual(delta)
			_record_replay_frame(delta)
			for p in _players:
				p.tick_visual(delta, false)
			if _state_timer <= 0.0:
				if _replay_frames.size() >= 8:
					_set_state(GameState.REPLAY)
				else:
					_finish_replay()
		GameState.REPLAY:
			_tick_replay(delta)
		GameState.PLAYING:
			_tick_playing(delta)
		GameState.GAME_OVER:
			_ball.tick_visual(delta)
			for p in _players:
				p.tick_visual(delta, false)

func _update_camera(delta: float) -> void:
	_shake = maxf(0.0, _shake - delta * 2.2)
	var target_pos := Vector3(_ball.position.x * 0.36, 11.6, 18.2)
	var target_look := Vector3(_ball.position.x * 0.44, 0.1, _ball.position.z * 0.25)

	if _state == GameState.TITLE:
		var ang := _time * 0.18
		target_pos = Vector3(sin(ang) * 18.0, 9.8, cos(ang) * 16.5)
		target_look = Vector3(0.0, 0.3, 0.0)
	elif _state == GameState.ANTHEM:
		var pan_x := lerpf(-7.2, -1.6, 1.0 - _state_timer / ANTHEM_DURATION) if _anthem_phase == 0 else lerpf(1.6, 7.2, 1.0 - _state_timer / ANTHEM_DURATION)
		target_pos = Vector3(pan_x, 4.2, 7.8)
		target_look = Vector3(pan_x, 0.65, -2.5)
	elif _state == GameState.FREE_THROW and _foul_can_shoot_direct and _foul_give_ball_to != null:
		var dir := _get_attack_dir(_foul_award_team)
		target_pos = _foul_give_ball_to.position + Vector3(-dir * 5.2, 4.4, 5.2)
		target_look = Vector3(_get_enemy_goal_x(_foul_award_team), 0.7, 0.0)
	elif _state == GameState.PENALTY_SHOT and _penalty_shooter != null:
		var dir := _get_attack_dir(_penalty_team)
		target_pos = _penalty_shooter.position + Vector3(-dir * 4.6, 3.8, 4.4)
		target_look = Vector3(_get_enemy_goal_x(_penalty_team), 0.7, 0.0)
	elif _state == GameState.SPECIAL_CUTIN and _cutin_shooter != null:
		target_pos = _cutin_shooter.position + Vector3(0.0, 3.4, 6.2)
		target_look = _cutin_shooter.position + Vector3(0.0, 1.3, 0.0)
	elif _state == GameState.GOAL:
		target_pos = Vector3(_ball.position.x * 0.55, 6.8, 11.4)
		target_look = Vector3(_ball.position.x * 0.85, 0.65, 0.0)
	elif _state == GameState.REPLAY:
		var side := float(_goal_net_side)
		target_pos = Vector3(_ball.position.x - side * 7.2, 4.6, 8.8)
		target_look = Vector3(_ball.position.x, 0.65, _ball.position.z * 0.45)

	var target_fov := 44.0
	if _state == GameState.ANTHEM or _state == GameState.REPLAY:
		target_fov = 36.0
	elif _state == GameState.FREE_THROW or _state == GameState.PENALTY_SHOT:
		target_fov = 38.0
	elif _state == GameState.SPECIAL_CUTIN:
		target_fov = 34.0
	_camera.fov = lerpf(_camera.fov, target_fov, minf(1.0, delta * 4.5))
	# Leggero Handheld Sway da ripresa Broadcast TV
	var sway := Vector3(sin(_time * 1.15) * 0.08, sin(_time * 0.82) * 0.05, cos(_time * 0.95) * 0.04)
	var shake_v := Vector3(randf_range(-1, 1), randf_range(-0.5, 0.5), randf_range(-1, 1)) * _shake * 0.32
	_camera.position = _camera.position.lerp(target_pos + sway, minf(1.0, delta * 4.5)) + shake_v
	_camera.look_at(target_look, Vector3.UP)

func _update_aim_line(shooter: Swimmer3D) -> void:
	if shooter == null:
		_aim_line.visible = false
		return
	var len_l := 3.6 + _shot_charge * 3.8
	var f := Vector3(shooter.facing.x, 0, shooter.facing.z).normalized()
	_aim_line.visible = true
	_aim_line.scale = Vector3(1.0, 1.0, len_l / 5.2)
	_aim_line.position = Vector3(shooter.position.x, 0.16, shooter.position.z) + f * (len_l * 0.5 + 0.5)
	_aim_line.rotation.y = atan2(f.x, f.z)

func _tick_swim_off(delta: float) -> void:
	_state_timer -= delta
	_update_human_player(delta)
	for p in _players:
		if p != _active_player and p.role == "FIELD" and not p.is_excluded and not p.is_fouled_out:
			var dv := Vector3(_ball.position.x - p.position.x, 0, _ball.position.z - p.position.z).normalized()
			p.facing = p.facing.lerp(dv, minf(1.0, delta * 10.0)).normalized()
			var spd := 5.6 if p.team == 0 else 5.2 * float(GameConstants.DIFFICULTIES[_difficulty_idx]["speed"])
			p.velocity = p.velocity.lerp(dv * spd, minf(1.0, delta * 8.0))
		p.position += p.velocity * delta
		_clamp_player_to_pool(p)
		p.tick_visual(delta, false)
		var d2 := Vector2(p.position.x - _ball.position.x, p.position.z - _ball.position.z).length()
		if p.role == "FIELD" and d2 < 0.95:
			p.has_ball = true; _ball.holder = p; _ball.last_team = p.team
			_possession_team = p.team; _shot_clock = GameConstants.SHOT_CLOCK_DURATION
			if p.team == 0:
				_select_player(p)
			_audio.play("splash", -2.0, 1.1)
			_spawn_burst(_ball.position, 10, Color(0.9, 0.99, 1.0), 3.2, 0.11)
			_set_state(GameState.PLAYING)
			return
	_ball.tick_visual(delta)
	if _state_timer <= 0.0:
		_set_state(GameState.PLAYING)

func _tick_free_throw(delta: float) -> void:
	var taker := _foul_give_ball_to
	if taker == null or taker.is_excluded or taker.is_fouled_out:
		_pool.set_zone_highlights(0, 0)
		_set_state(GameState.PLAYING)
		return

	if _foul_award_team == 0:
		var aim := Vector3(_touch_move.x, 0.0, _touch_move.y)
		if Input.is_key_pressed(KEY_LEFT): aim.x -= 1.0
		if Input.is_key_pressed(KEY_RIGHT): aim.x += 1.0
		if Input.is_key_pressed(KEY_UP): aim.z -= 1.0
		if Input.is_key_pressed(KEY_DOWN): aim.z += 1.0
		if aim.length() > 0.12:
			taker.facing = taker.facing.lerp(aim.normalized(), minf(1.0, delta * 12.0)).normalized()
		if _charging_shot:
			_shot_charge = minf(1.0, _shot_charge + delta * 1.45)
			taker.charge_ratio = _shot_charge
		if _foul_can_shoot_direct:
			_update_aim_line(taker)
	else:
		_state_timer += delta
		var mate := _find_best_pass_target(taker)
		if _foul_can_shoot_direct and randf() < 0.6:
			taker.facing = _get_aim_towards_goal(taker, _foul_award_team)
		elif mate != null:
			taker.facing = Vector3(mate.position.x - taker.position.x, 0, mate.position.z - taker.position.z).normalized()
		if _state_timer > 0.95:
			_pool.set_zone_highlights(0, 0)
			if _foul_can_shoot_direct and (mate == null or randf() < 0.55):
				var dir := _get_aim_towards_goal(taker, _foul_award_team)
				_release_ball(taker, dir * 16.5 + Vector3(0, 3.8, 0))
				_audio.play("shoot", -2.0, 1.05)
			elif mate != null:
				var dir := Vector3(mate.position.x - taker.position.x, 0, mate.position.z - taker.position.z).normalized()
				_release_ball(taker, dir * 12.0 + Vector3(0, 2.8, 0))
				_audio.play("pass", -3.0, 1.05)
			else:
				_release_ball(taker, Vector3(_get_attack_dir(_foul_award_team) * 11.5, 2.8, 0))
				_audio.play("pass", -3.0, 1.0)
			taker.throw_anim = 1.0
			_set_state(GameState.PLAYING)
			return

	_ball.position = Vector3(taker.position.x + taker.facing.x * 0.62, 0.34, taker.position.z + taker.facing.z * 0.62)
	_ball.tick_visual(delta)
	for p in _players:
		p.tick_visual(delta, false)

func _tick_penalty_shot(delta: float) -> void:
	var gk := _red_team[0] if _penalty_team == 0 else _blue_team[0]
	var shooter := _penalty_shooter
	gk.position.z = lerpf(gk.position.z, sin(_time * 4.5) * 1.65, minf(1.0, delta * 5.0))
	gk.tick_visual(delta, false)

	if shooter != null:
		if _penalty_team == 0:
			var dz := _touch_move.y * 0.7
			if Input.is_key_pressed(KEY_UP): dz -= 0.7
			if Input.is_key_pressed(KEY_DOWN): dz += 0.7
			shooter.facing = Vector3(_get_attack_dir(0), 0, dz).normalized()
			if _charging_shot:
				_shot_charge = minf(1.0, _shot_charge + delta * 1.45)
				shooter.charge_ratio = _shot_charge
			_update_aim_line(shooter)
		else:
			_state_timer += delta
			if _state_timer > 0.9:
				var aim := Vector3(_get_enemy_goal_x(1) - shooter.position.x, 0, randf_range(-1.9, 1.9) - shooter.position.z).normalized()
				_release_ball(shooter, aim * 16.5 + Vector3(0, 3.2, 0))
				shooter.throw_anim = 1.0
				_audio.play("shoot", -1.0, 1.1)
				_set_state(GameState.PLAYING)
				return
		shooter.tick_visual(delta, false)

	if _ball.holder != null:
		_ball.position = Vector3(_ball.holder.position.x + _ball.holder.facing.x * 0.62, 0.34, _ball.holder.position.z + _ball.holder.facing.z * 0.62)
	_ball.tick_visual(delta)
	for p in _players:
		if p != gk and p != shooter:
			p.tick_visual(delta, false)

func _tick_playing(delta: float) -> void:
	if not _overtime:
		_quarter_time = maxf(0.0, _quarter_time - delta)
		if _quarter_time <= 0.0:
			_advance_quarter()
			return

	if _possession_team != -1:
		_shot_clock = maxf(0.0, _shot_clock - delta)
		if _shot_clock <= 0.0:
			_call_foul(1 - _possession_team, _ball.position, "30 SECONDI!", "TEMPO SCADUTO - PALLA PERSA", false, null)
			return

	_update_exclusions(delta)

	var diff_mult: float = float(GameConstants.DIFFICULTIES[_difficulty_idx]["special_rate"])
	_spirit_blue = minf(100.0, _spirit_blue + delta * (7.5 if _possession_team == 0 else 4.2))
	_spirit_red = minf(100.0, _spirit_red + delta * (6.8 if _possession_team == 1 else 3.8) * diff_mult)

	if _ball.holder != null and _ball.holder.team == 0 and _ball.holder.role == "FIELD":
		if _active_player != _ball.holder:
			_select_player(_ball.holder)
	elif _active_player != null and (_active_player.is_excluded or _active_player.is_fouled_out):
		_select_best_available_blue()

	if _charging_shot:
		if _ball.holder == null or _ball.holder.team != 0:
			_charging_shot = false; _shot_charge = 0.0; _aim_line.visible = false
		else:
			_shot_charge = minf(1.0, _shot_charge + delta * 1.45)
			_ball.holder.charge_ratio = _shot_charge
			_update_aim_line(_ball.holder)
	else:
		_aim_line.visible = false
		for p in _blue_team:
			p.charge_ratio = 0.0

	_update_human_player(delta)
	_pass_target = _find_best_pass_target(_active_player) if (_ball.holder == _active_player) else null
	for p in _players:
		p.is_pass_target = (p == _pass_target)

	for p in _players:
		if p != _active_player and not p.is_excluded and not p.is_fouled_out:
			_update_ai_player(p, delta)

	for p in _players:
		if p.is_excluded or p.is_fouled_out:
			p.tick_visual(delta, false)
			continue
		p.dash_timer = maxf(0.0, p.dash_timer - delta)
		p.dash_cooldown = maxf(0.0, p.dash_cooldown - delta)
		p.tackle_timer = maxf(0.0, p.tackle_timer - delta)
		p.stun_timer = maxf(0.0, p.stun_timer - delta)
		p.pickup_cooldown = maxf(0.0, p.pickup_cooldown - delta)
		if p.dash_timer > 0.0:
			p.stamina = maxf(0.0, p.stamina - delta * 60.0)
		else:
			p.stamina = minf(100.0, p.stamina + delta * 12.0)
		p.position += p.velocity * delta
		_clamp_player_to_pool(p)
		if Vector2(p.velocity.x, p.velocity.z).length() > 3.2 and randf() < delta * 10.0:
			_spawn_single_fx(Vector3(p.position.x, 0.08, p.position.z), Vector3(-p.facing.x, 0.8, -p.facing.z) * 1.1, Color(0.9, 0.98, 1.0), 0.34, 0.11)
		p.tick_visual(delta, (p.team == 0 and _spirit_blue >= 50.0) or (p.team == 1 and _spirit_red >= 100.0))

	_check_2m_offside(delta)
	_resolve_player_collisions()
	_update_ball(delta)
	_record_replay_frame(delta)

func _record_replay_frame(delta: float) -> void:
	_replay_sample_acc += delta
	if _replay_sample_acc < 0.033:
		return
	_replay_sample_acc = 0.0
	var p_data: Array[Dictionary] = []
	for p in _players:
		p_data.append({
			"pos": p.position,
			"facing": p.facing,
			"vel": p.velocity,
			"has_ball": p.has_ball,
			"back": p.is_backstroke,
		})
	_replay_frames.append({
		"ball_pos": _ball.position,
		"ball_special": _ball.is_special,
		"players": p_data,
	})
	while _replay_frames.size() > 96:
		_replay_frames.pop_front()

func _tick_replay(delta: float) -> void:
	_replay_lock_timer = maxf(0.0, _replay_lock_timer - delta)
	_ball.holder = null
	# Replay fluido con INTERPOLAZIONE lineare tra frame (rallentatore 0.62x senza scatti!)
	_replay_cursor += delta * 18.5
	var i0 := int(floorf(_replay_cursor))
	if i0 >= _replay_frames.size() - 1:
		_finish_replay()
		return
	var frac := _replay_cursor - float(i0)
	var f0: Dictionary = _replay_frames[i0]
	var f1: Dictionary = _replay_frames[i0 + 1]
	_ball.position = (f0["ball_pos"] as Vector3).lerp(f1["ball_pos"] as Vector3, frac)
	_ball.is_special = bool(f0["ball_special"])
	_ball.tick_visual(delta * 0.62)
	var pd0: Array = f0["players"]
	var pd1: Array = f1["players"]
	for i in range(mini(_players.size(), mini(pd0.size(), pd1.size()))):
		var p := _players[i]
		p.position = (pd0[i]["pos"] as Vector3).lerp(pd1[i]["pos"] as Vector3, frac)
		p.facing = (pd0[i]["facing"] as Vector3).lerp(pd1[i]["facing"] as Vector3, frac).normalized()
		p.velocity = (pd0[i]["vel"] as Vector3).lerp(pd1[i]["vel"] as Vector3, frac)
		p.has_ball = bool(pd0[i]["has_ball"])
		p.is_backstroke = bool(pd0[i]["back"])
		p.tick_visual(delta * 0.62, false)

func _finish_replay() -> void:
	_replay_frames.clear()
	if _overtime:
		_set_state(GameState.GAME_OVER)
	else:
		_reset_after_goal_positions(1 - _last_scorer)
		_set_state(GameState.PLAYING)

func _advance_quarter() -> void:
	if _quarter < GameConstants.TOTAL_QUARTERS:
		_quarter += 1
		_quarter_time = GameConstants.QUARTER_DURATION
		if _quarter == 3:
			_sides_swapped = true
			_banner_text = "3° QUARTO"
			_banner_sub = "CAMBIO CAMPO!"
		else:
			_banner_text = "%d° QUARTO" % _quarter
			_banner_sub = "SPRINT INIZIALE!"
		_banner_color = GameConstants.GOLD
		_setup_swim_off_positions()
		_audio.play("whistle", -1.0, 0.95)
		_set_state(GameState.QUARTER_START)
	elif _score_blue == _score_red:
		_overtime = true
		_banner_text = "GOLDEN GOAL!"
		_banner_sub = "CHI SEGNA VINCE"
		_banner_color = GameConstants.GOLD
		_setup_swim_off_positions()
		_audio.play("whistle", -1.0, 1.35)
		_set_state(GameState.QUARTER_START)
	else:
		_audio.play("whistle", -1.0, 0.85)
		_set_state(GameState.GAME_OVER)

func _update_exclusions(delta: float) -> void:
	_blue_man_up = 0; _red_man_up = 0
	var b_idx := 0; var r_idx := 0
	for p in _players:
		if p.is_excluded:
			if not p.is_fouled_out:
				p.exclusion_timer -= delta
				if p.exclusion_timer <= 0.0:
					p.is_excluded = false; p.exclusion_timer = 0.0
					p.position = Vector3(GameConstants.BLUE_EXCL_POS.x if p.team == 0 else GameConstants.RED_EXCL_POS.x, GameConstants.SWIMMER_Y, -7.2)
					_audio.play("select", -5.0, 1.2)
			var base := GameConstants.BLUE_EXCL_POS if p.team == 0 else GameConstants.RED_EXCL_POS
			var slot := b_idx if p.team == 0 else r_idx
			var sx := base.x + (slot * 0.72 if p.team == 0 else -slot * 0.72)
			p.position = Vector3(sx, GameConstants.SWIMMER_Y, base.z)
			p.facing = Vector3(0.0, 0.0, 1.0)
			p.velocity = Vector3.ZERO
			if p.team == 0: b_idx += 1
			else: r_idx += 1
		else:
			if p.team == 0: _blue_man_up += 1
			else: _red_man_up += 1

func _check_2m_offside(delta: float) -> void:
	var h2m := 0
	for p in _players:
		p.is_offside_warn = false
		if p.role == "GK" or p.is_excluded or p.is_fouled_out or p.has_ball:
			p.offside_timer = maxf(0.0, p.offside_timer - delta * 2.0)
			continue
		var enemy_gx := _get_enemy_goal_x(p.team)
		if absf(p.position.x - enemy_gx) < GameConstants.TWO_M_DIST and absf(_ball.position.x - enemy_gx) > GameConstants.TWO_M_DIST + 0.45:
			p.is_offside_warn = true
			p.offside_timer += delta
			h2m = -_get_goal_side(p.team)
			if p.offside_timer >= GameConstants.OFFSIDE_2M_GRACE:
				p.offside_timer = 0.0
				_call_foul(1 - p.team, p.position, "FUORIGIOCO 2M!", "PALLA AGLI AVVERSARI", false, p)
				return
		else:
			p.offside_timer = maxf(0.0, p.offside_timer - delta * 2.5)
	if _state == GameState.PLAYING:
		_pool.highlight_2m_left.visible = (h2m < 0)
		_pool.highlight_2m_right.visible = (h2m > 0)

func _call_foul(award_team: int, pos: Vector3, title: String, sub: String, is_exclusion: bool, culprit: Swimmer3D) -> void:
	_audio.play("whistle", -1.0, 1.05 if not is_exclusion else 1.38)
	_commentate("Espulsione temporanea! Uomo in più!" if is_exclusion else title.capitalize(), true, is_exclusion)
	_charging_shot = false; _shot_charge = 0.0; _aim_line.visible = false
	_ball.holder = null; _ball.velocity = Vector3.ZERO; _ball.is_special = false
	for p in _players:
		p.has_ball = false; p.velocity = Vector3.ZERO; p.charge_ratio = 0.0

	_foul_award_team = award_team
	_foul_pos = Vector3(pos.x, 0.0, pos.z)
	_foul_is_sideline = (title == "FALLO LATERALE!")
	_foul_notice = ""; _foul_notice_timer = 0.0
	var enemy_gx := _get_enemy_goal_x(award_team)
	_foul_can_shoot_direct = (not _foul_is_sideline) and (title != "ANGOLO!") and (absf(pos.x - enemy_gx) >= GameConstants.FIVE_M_DIST)
	_pool.set_zone_highlights(0, -_get_goal_side(award_team) if _foul_can_shoot_direct else 0)

	_banner_text = title
	_banner_sub = "TIRO LIBERO DIRETTO (OLTRE 5m)!" if (_foul_can_shoot_direct and not is_exclusion) else sub
	_banner_color = GameConstants.GOLD if (is_exclusion or _foul_can_shoot_direct) else (GameConstants.BLUE_GLOW if award_team == 0 else GameConstants.RED_GLOW)

	var card := 0
	if culprit != null:
		if culprit.team == 0: _team_fouls_blue += 1
		else: _team_fouls_red += 1
		if is_exclusion:
			culprit.personal_fouls += 1
			culprit.is_excluded = true
			var red := culprit.personal_fouls >= GameConstants.MAX_PERSONAL_FOULS
			culprit.is_fouled_out = red
			culprit.exclusion_timer = 999.0 if red else GameConstants.EXCLUSION_DURATION
			culprit.show_card(red, 2.0)
			card = 2 if red else 1
			if culprit == _active_player:
				_select_best_available_blue()
	_ref_far.signal_foul(card)
	_ref_near.signal_foul(card)

	var taker := _get_active_field_player(_blue_team if award_team == 0 else _red_team)
	if taker != null:
		var cz := (-7.1 if pos.z < 0.0 else 7.1) if _foul_is_sideline else clampf(pos.z, -6.5, 6.5)
		taker.position = Vector3(clampf(pos.x, -11.4, 11.4), GameConstants.SWIMMER_Y, cz)
	_foul_give_ball_to = taker
	_ball.position = Vector3(taker.position.x + _get_attack_dir(award_team) * 0.6, 0.34, taker.position.z)

	for p in _players:
		if p.team != award_team and p.role == "FIELD" and not p.is_excluded:
			var diff := Vector3(p.position.x - taker.position.x, 0, p.position.z - taker.position.z)
			if diff.length() < 2.6:
				var push := diff.normalized() if diff.length() > 0.01 else Vector3(-_get_attack_dir(award_team), 0, 0)
				p.position = taker.position + push * 2.9
				_clamp_player_to_pool(p)

	_set_state(GameState.FOUL_PAUSE)

func _award_penalty(award_team: int, culprit: Swimmer3D) -> void:
	_audio.play("whistle", -0.5, 1.45)
	_charging_shot = false; _shot_charge = 0.0
	_ball.holder = null; _ball.velocity = Vector3.ZERO; _ball.is_special = false
	for p in _players:
		p.has_ball = false; p.velocity = Vector3.ZERO; p.charge_ratio = 0.0

	var card := 1
	if culprit != null:
		culprit.personal_fouls += 1
		var is_red := culprit.personal_fouls >= GameConstants.MAX_PERSONAL_FOULS
		card = 2 if is_red else 1
		culprit.show_card(is_red, 2.0)
		if culprit.team == 0: _team_fouls_blue += 1
		else: _team_fouls_red += 1
	_ref_far.signal_foul(card)
	_ref_near.signal_foul(card)

	_penalty_team = award_team
	_pool.set_zone_highlights(0, -_get_goal_side(award_team))
	var enemy_gx := _get_enemy_goal_x(award_team)
	var dir := _get_attack_dir(award_team)
	var pen_x := enemy_gx - dir * GameConstants.FIVE_M_DIST

	var shooter := _get_active_field_player(_blue_team if award_team == 0 else _red_team)
	_penalty_shooter = shooter
	shooter.position = Vector3(pen_x, GameConstants.SWIMMER_Y, 0.0)
	shooter.facing = Vector3(dir, 0, 0)
	shooter.has_ball = true
	_ball.holder = shooter; _ball.last_team = award_team; _possession_team = award_team
	if award_team == 0:
		_select_player(shooter)

	var gk := _red_team[0] if award_team == 0 else _blue_team[0]
	gk.position = Vector3(enemy_gx - dir * 0.85, GameConstants.SWIMMER_Y, 0.0)
	gk.facing = Vector3(-dir, 0, 0)

	var idx := 0
	for p in _players:
		if p != shooter and p != gk and not p.is_excluded and not p.is_fouled_out:
			var row := idx % 2
			var col := idx / 2
			p.position = Vector3(pen_x - dir * (2.6 + row * 1.6), GameConstants.SWIMMER_Y, -5.5 + col * 2.1)
			_clamp_player_to_pool(p)
			idx += 1

	_banner_text = "RIGORE DAI 5M!"
	_banner_sub = "SFIDA 1 VS 1 COL PORTIERE"
	_banner_color = GameConstants.GOLD
	_set_state(GameState.PENALTY_SHOT)

func _update_human_player(delta: float) -> void:
	if _active_player == null or _active_player.is_excluded or _active_player.is_fouled_out:
		return
	var p := _active_player
	if p.stun_timer > 0.0:
		p.velocity *= pow(0.08, delta)
		return
	if p.tackle_timer > 0.0:
		return

	var input_dir := Vector3(_touch_move.x, 0.0, _touch_move.y)
	if Input.is_key_pressed(KEY_LEFT): input_dir.x -= 1.0
	if Input.is_key_pressed(KEY_RIGHT): input_dir.x += 1.0
	if Input.is_key_pressed(KEY_UP): input_dir.z -= 1.0
	if Input.is_key_pressed(KEY_DOWN): input_dir.z += 1.0

	if input_dir.length() > 0.12:
		input_dir = input_dir.limit_length(1.0)
		p.facing = p.facing.lerp(input_dir.normalized(), minf(1.0, delta * 16.5)).normalized()
	else:
		input_dir = Vector3.ZERO

	var spd := 5.8
	if p.has_ball: spd = 4.9 if not _charging_shot else 2.5
	if p.dash_timer > 0.0: spd = 9.0
	p.velocity = p.velocity.lerp(input_dir * spd, minf(1.0, delta * (13.5 if input_dir != Vector3.ZERO else 6.0)))

func _handle_dash() -> void:
	if _active_player == null or _active_player.stun_timer > 0.0 or _active_player.dash_cooldown > 0.0 or _active_player.stamina < 20.0:
		return
	var p := _active_player
	p.dash_timer = 0.28; p.dash_cooldown = 0.65
	p.velocity = p.facing * 9.0
	_audio.play("dash", -5.0, randf_range(0.95, 1.12))
	_spawn_burst(Vector3(p.position.x, 0.1, p.position.z), 8, Color(0.9, 0.99, 1.0), 2.8, 0.11)

func _handle_tackle() -> void:
	if _active_player == null or _active_player.stun_timer > 0.0 or _active_player.dash_cooldown > 0.0:
		return
	var p := _active_player
	p.dash_timer = 0.24; p.dash_cooldown = 0.62; p.tackle_timer = 0.24
	p.velocity = p.facing * 9.2
	_audio.play("tackle", -4.0, randf_range(0.95, 1.15))
	_spawn_burst(Vector3(p.position.x, 0.1, p.position.z), 8, Color(0.9, 0.99, 1.0), 2.8, 0.11)

func _handle_heavy_foul() -> void:
	if _active_player == null or _active_player.is_excluded or _active_player.is_fouled_out:
		return
	if _ball.holder != null and _ball.holder.team == 0:
		return
	var victim: Swimmer3D = _ball.holder if (_ball.holder != null and _ball.holder.team == 1) else null
	if victim == null:
		var best_d := INF
		for r in _red_team:
			if r.role == "GK" or r.is_excluded or r.is_fouled_out:
				continue
			var d := _active_player.position.distance_to(r.position)
			if d < best_d: best_d = d; victim = r
	if victim == null:
		return
	var d := _active_player.position.distance_to(victim.position)
	_active_player.facing = Vector3(victim.position.x - _active_player.position.x, 0, victim.position.z - _active_player.position.z).normalized()
	_active_player.velocity = _active_player.facing * 9.6
	_shake = 1.0
	if d < 5.2:
		var in_6m := absf(victim.position.x - _get_enemy_goal_x(victim.team)) < 5.6
		if in_6m and victim.has_ball:
			_award_penalty(victim.team, _active_player)
		else:
			_call_foul(victim.team, victim.position, "ESPULSIONE 20s!", "FALLO GRAVE - PUNIZIONE", true, _active_player)
	else:
		_audio.play("tackle", -3.0, 0.8)

func _handle_pass_or_switch() -> void:
	if _active_player == null:
		return
	if _ball.holder != null and _ball.holder.team == 0:
		var passer := _ball.holder
		var target := _find_best_pass_target(passer)
		if target != null:
			var diff := Vector3(target.position.x - passer.position.x, 0, target.position.z - passer.position.z)
			var dir := diff.normalized()
			_release_ball(passer, dir * clampf(11.2 + diff.length() * 0.48, 11.2, 16.8) + Vector3(0, 2.2, 0))
			passer.facing = dir; passer.throw_anim = 1.0
			_audio.play("pass", -3.0, randf_range(0.95, 1.12))
			var p_lines := ["Buon passaggio!", "Giro palla rapido.", "Scarica sul compagno.", "Pallone in avanti!"]
			_commentate(p_lines[randi() % p_lines.size()], true, false)
			_spirit_blue = minf(100.0, _spirit_blue + 5.0)
			_select_player(target)
	else:
		var best: Swimmer3D = null
		var best_d := INF
		for p in _blue_team:
			if p.role == "GK" or p == _active_player or p.is_excluded or p.is_fouled_out:
				continue
			var d := p.position.distance_to(_ball.position)
			if d < best_d: best_d = d; best = p
		if best != null:
			_select_player(best)
			_audio.play("click", -6.0, 1.2)

func _handle_cross() -> void:
	if _ball.holder == null or _ball.holder.team != 0:
		return
	var passer := _ball.holder
	var att_dir := _get_attack_dir(0)
	var best_mate: Swimmer3D = null
	var best_prog := -INF
	for m in _blue_team:
		if m == passer or m.role == "GK" or m.is_excluded or m.is_fouled_out:
			continue
		var prog := (m.position.x - passer.position.x) * att_dir
		if prog > best_prog: best_prog = prog; best_mate = m
	var target := Vector3(_get_enemy_goal_x(0) - att_dir * 3.0, 0, randf_range(-1.6, 1.6))
	if best_mate != null and best_prog > -1.0:
		target = best_mate.position + Vector3(att_dir * 1.1, 0, 0)
	var diff := Vector3(target.x - passer.position.x, 0, target.z - passer.position.z)
	var dir := diff.normalized()
	_release_ball(passer, dir * clampf(8.5 + diff.length() * 0.52, 8.8, 14.5) + Vector3(0, 6.2, 0))
	passer.facing = dir; passer.throw_anim = 1.0
	_shot_clock = GameConstants.SHOT_CLOCK_DURATION
	_audio.play("pass", -2.0, 0.85)
	_commentate("Lancio lungo in avanti!", true, false)
	if best_mate != null:
		_select_player(best_mate)

func _find_best_pass_target(passer: Swimmer3D) -> Swimmer3D:
	if passer == null: return null
	var mates := _blue_team if passer.team == 0 else _red_team
	var best: Swimmer3D = null
	var best_score := -INF
	for m in mates:
		if m == passer or m.role == "GK" or m.is_excluded or m.is_fouled_out:
			continue
		var diff := Vector3(m.position.x - passer.position.x, 0, m.position.z - passer.position.z)
		var dist := diff.length()
		if dist < 0.8: continue
		var align := passer.facing.dot(diff / dist)
		var score := align * 2.3 - dist * 0.08
		if score > best_score: best_score = score; best = m
	return best

func _release_shot() -> void:
	_charging_shot = false; _aim_line.visible = false
	var p := _ball.holder
	if p == null or p.team != 0:
		_shot_charge = 0.0
		return
	var power := lerpf(11.5, 19.5, _shot_charge)
	var vy := lerpf(2.2, 4.4, _shot_charge)
	var aim := _get_aim_towards_goal(p, 0)
	_release_ball(p, aim * power + Vector3(0, vy, 0))
	p.facing = aim; p.throw_anim = 1.0; p.charge_ratio = 0.0
	_shot_charge = 0.0
	_shot_clock = GameConstants.SHOT_CLOCK_DURATION
	_audio.play("shoot", -2.0, lerpf(0.95, 1.35, power / 19.5))
	_commentate("Tiro potente!" if power > 15.8 else "Conclusione in porta!", true, true)
	_spawn_burst(Vector3(p.position.x, 0.2, p.position.z), 10, Color(0.92, 0.99, 1.0), 3.6, 0.12)
	_shake = maxf(_shake, lerpf(0.25, 0.9, power / 19.5))
	if _state == GameState.PENALTY_SHOT or _state == GameState.FREE_THROW:
		_pool.set_zone_highlights(0, 0)
		_set_state(GameState.PLAYING)

func _try_player_special() -> void:
	if _ball.holder == null or _ball.holder.team != 0:
		return
	if _spirit_blue < 50.0:
		_audio.play("hit", -5.0, 1.1)
		return
	_spirit_blue = maxf(0.0, _spirit_blue - 50.0)
	_trigger_special_cutin(_ball.holder, 0)

func _trigger_special_cutin(shooter: Swimmer3D, team: int) -> void:
	_charging_shot = false; _shot_charge = 0.0; shooter.charge_ratio = 0.0
	_cutin_shooter = shooter; _cutin_team = team
	_cutin_dir = _get_aim_towards_goal(shooter, team)
	shooter.facing = _cutin_dir
	_shake = 1.2
	if not _special_shots_enabled:
		# Esegue subito il tiro forte SENZA animazione cut-in ne' scritta!
		_execute_special_shot()
		_commentate("Gran bordata in porta!", true, true)
		return
	_set_state(GameState.SPECIAL_CUTIN)
	_commentate("Tiro potente!", true, true)

func _execute_special_shot() -> void:
	if _cutin_shooter == null: return
	var p := _cutin_shooter
	if _ball.holder == p:
		_release_ball(p, _cutin_dir * 23.5 + Vector3(0, 3.6, 0))
	else:
		_ball.velocity = _cutin_dir * 23.5 + Vector3(0, 3.6, 0)
	_ball.activate_special(_cutin_team, 1.8)
	_ball.last_team = _cutin_team
	_shot_clock = GameConstants.SHOT_CLOCK_DURATION
	p.throw_anim = 1.0; _hitstop = 0.05; _shake = 1.8
	_audio.play("shoot", 0.0, 0.72)
	var col := GameConstants.BLUE_GLOW if _cutin_team == 0 else GameConstants.RED_GLOW
	_spawn_burst(Vector3(p.position.x, 0.35, p.position.z), 18, col, 6.2, 0.14)

func _get_aim_towards_goal(p: Swimmer3D, team: int) -> Vector3:
	var gx := _get_enemy_goal_x(team)
	var gz := clampf(p.facing.z * 2.2, -GameConstants.GOAL_HALF_W + 0.35, GameConstants.GOAL_HALF_W - 0.35)
	var to_g := Vector3(gx - p.position.x, 0, gz - p.position.z).normalized()
	return p.facing.lerp(to_g, 0.62).normalized()

func _release_ball(p: Swimmer3D, vel: Vector3) -> void:
	p.has_ball = false; p.pickup_cooldown = 0.38
	_ball.holder = null; _ball.last_team = p.team
	var hdir := Vector3(vel.x, 0, vel.z).normalized()
	_ball.position = Vector3(p.position.x + hdir.x * 0.72, 0.45, p.position.z + hdir.z * 0.72)
	_ball.velocity = vel

func _update_ai_player(p: Swimmer3D, delta: float) -> void:
	if p.stun_timer > 0.0:
		p.velocity *= pow(0.08, delta)
		return
	var diff: Dictionary = GameConstants.DIFFICULTIES[_difficulty_idx]
	var spd_mult: float = 1.0 if p.team == 0 else float(diff["speed"])

	if p.role == "GK":
		var gx := _get_own_goal_x(p.team) + _get_attack_dir(p.team) * 0.92
		var tz := clampf(_ball.position.z, -GameConstants.GOAL_HALF_W + 0.28, GameConstants.GOAL_HALF_W - 0.28)
		# Anticipa la traiettoria dei tiri diretti verso la propria porta!
		var ball_coming := (_ball.holder == null) and (_ball.velocity.x * _get_attack_dir(p.team) < -2.2)
		var t_to_goal := 99.0
		if ball_coming and absf(_ball.velocity.x) > 0.5:
			t_to_goal = (gx - _ball.position.x) / _ball.velocity.x
			if t_to_goal > 0.0 and t_to_goal < 1.35:
				tz = clampf(_ball.position.z + _ball.velocity.z * t_to_goal, -GameConstants.GOAL_HALF_W + 0.25, GameConstants.GOAL_HALF_W - 0.25)
		if p.has_ball:
			_gk_hold_timer = maxf(0.0, _gk_hold_timer - delta)
			p.velocity = p.velocity.lerp(Vector3.ZERO, minf(1.0, delta * 8.0))
			p.facing = Vector3(_get_attack_dir(p.team), 0, 0)
			if _gk_hold_timer <= 0.0:
				var mate := _find_best_pass_target(p)
				var out_d := Vector3(mate.position.x - p.position.x, 0, mate.position.z - p.position.z).normalized() if mate != null else Vector3(_get_attack_dir(p.team), 0, 0)
				_release_ball(p, out_d * 11.8 + Vector3(0, 3.2, 0))
				p.throw_anim = 1.0; _shot_clock = GameConstants.SHOT_CLOCK_DURATION
				_audio.play("pass", -4.0, 1.05)
			return
		var to_t := Vector3(gx - p.position.x, 0, tz - p.position.z)
		# Avvia il TUFFO/SLANCIO visivo appena il tiro sta arrivando!
		if ball_coming and t_to_goal > 0.0 and t_to_goal < 0.72 and absf(tz - p.position.z) > 0.28 and p.goal_dive_timer <= 0.08:
			p.goal_dive_timer = 0.58
			_audio.play("splash", -6.0, 1.15)
		var gk_spd := (11.5 if ball_coming else 5.8) * maxf(0.92, spd_mult)
		var accel := 22.0 if ball_coming else 12.0
		p.velocity = p.velocity.lerp(to_t.limit_length(1.0) * minf(gk_spd, to_t.length() * 14.0), minf(1.0, delta * accel))
		p.facing = Vector3(_get_attack_dir(p.team), 0, 0)
		return

	var enemy_g := Vector3(_get_enemy_goal_x(p.team), 0, 0)
	var target := p.home_pos
	if p.has_ball:
		_ai_decision_timer += delta
		var dg := Vector2(p.position.x - enemy_g.x, p.position.z).length()
		var dir_g := Vector3(enemy_g.x - p.position.x, 0, -p.position.z).normalized()
		p.facing = p.facing.lerp(dir_g, minf(1.0, delta * 12.0)).normalized()
		p.velocity = p.velocity.lerp(dir_g * 4.4 * spd_mult, minf(1.0, delta * 8.5))

		# Tiro Speciale IA se spirito pieno in zona pericolosa (rispetta CUT-IN ON/OFF)
		if p.team == 1 and _spirit_red >= 100.0 and dg < 11.5:
			_spirit_red = 0.0; _ai_decision_timer = 0.0; _trigger_special_cutin(p, 1); return

		# Trova l'angolo LIBERO opposto al portiere avversario
		var opp_gk := _blue_team[0] if p.team == 1 else _red_team[0]
		var open_z := -(GameConstants.GOAL_HALF_W - 0.45) if opp_gk.position.z >= 0.0 else (GameConstants.GOAL_HALF_W - 0.45)
		open_z += randf_range(-0.35, 0.35)
		var smart_aim := Vector3(enemy_g.x - p.position.x, 0, open_z - p.position.z).normalized()

		# 1. Davanti alla porta (dg < 5.0m): TIRA SUBITO senza esitare!
		var must_shoot := (dg < 5.0 and _ai_decision_timer > 0.14)
		# 2. Shot clock in scadenza (< 6.5s) in posizione di tiro: tira subito!
		var clock_shoot := (_shot_clock < 6.5 and dg < 13.0 and _ai_decision_timer > 0.18)
		# 3. Buona distanza (dg < 9.0m): tira con decisione
		var good_shoot := (dg < 9.0 and _ai_decision_timer > lerpf(1.15, 0.48, float(diff["aggro"])))
		if must_shoot or clock_shoot or good_shoot:
			var shot_spd := lerpf(13.5, 17.8, float(diff["aggro"]))
			_release_ball(p, smart_aim * shot_spd + Vector3(0, randf_range(2.2, 3.6), 0))
			p.facing = smart_aim; p.throw_anim = 1.0
			_shot_clock = GameConstants.SHOT_CLOCK_DURATION
			_ai_decision_timer = 0.0
			_audio.play("shoot", -2.5, randf_range(0.92, 1.16))
			return

		# 4. Se pressato da vicino da un avversario e c'e' un compagno piu' vicino alla porta, passa!
		var pressed := false
		var opps := _blue_team if p.team == 1 else _red_team
		for o in opps:
			if o.is_excluded or o.is_fouled_out: continue
			if o.position.distance_to(p.position) < 2.2:
				pressed = true; break
		if pressed and _ai_decision_timer > 0.35:
			var mate := _find_best_pass_target(p)
			if mate != null:
				var mate_dg := absf(mate.position.x - enemy_g.x)
				if mate_dg < dg + 1.0:
					var mdir := Vector3(mate.position.x - p.position.x, 0, mate.position.z - p.position.z).normalized()
					_release_ball(p, mdir * 12.2 + Vector3(0, 2.2, 0))
					p.facing = mdir; p.throw_anim = 1.0
					_ai_decision_timer = 0.0
					_audio.play("pass", -3.0, 1.05)
					return
	else:
		var team_list := _blue_team if p.team == 0 else _red_team
		var closest: Swimmer3D = null
		var best_d := INF
		for m in team_list:
			if m.role == "GK" or m.is_excluded or m.is_fouled_out: continue
			var d := Vector2(m.position.x - _ball.position.x, m.position.z - _ball.position.z).length()
			if d < best_d: best_d = d; closest = m
		if p == closest and (_ball.holder == null or _ball.holder.team != p.team):
			target = Vector3(_ball.position.x, 0, _ball.position.z)
		elif _ball.holder != null and _ball.holder.team == p.team:
			# MODULO REALE 3-3 PALLANUOTO IN ATTACCO (Centroboa ai 2m, Ali ai 2.8m, Esterni/Regista sui 5-6m!)
			var ex := _get_enemy_goal_x(p.team)
			var ad := _get_attack_dir(p.team)
			match p.number:
				7: # Centroboa (sempre centrato sulla linea dei 2m senza finire in fuorigioco!)
					target = Vector3(ex - ad * (GameConstants.TWO_M_DIST + 0.45), 0, sin(_time * 1.4) * 0.65)
				4: # Ala sinistra (lato 2.8m)
					target = Vector3(ex - ad * (GameConstants.TWO_M_DIST + 0.9), 0, -5.2)
				5: # Ala destra (lato 2.8m)
					target = Vector3(ex - ad * (GameConstants.TWO_M_DIST + 0.9), 0, 5.2)
				2: # Esterno sinistro (perimetro 5-6m)
					target = Vector3(ex - ad * 5.6, 0, -3.7 + sin(_time * 1.2) * 0.45)
				3: # Esterno destro (perimetro 5-6m)
					target = Vector3(ex - ad * 5.6, 0, 3.7 - sin(_time * 1.2) * 0.45)
				6: # Regista / Centrale (oltre i 5m per tiro libero / regia)
					target = Vector3(ex - ad * 6.5, 0, sin(_time * 0.9) * 0.85)
				_:
					target = Vector3(ex - ad * 6.0, 0, p.home_pos.z)
		else:
			# DIFESA REALE: Marcatore sul centroboa (2m), ali ai 2.6m, linea difensiva sui 5-6m!
			var ox := _get_own_goal_x(p.team)
			var ad := _get_attack_dir(p.team)
			var opp_pit := _red_team[6] if p.team == 0 else _blue_team[6]
			match p.number:
				7: # Difensore del centroboa: sempre tra il boa avversario e la propria porta
					target = Vector3(clampf(opp_pit.position.x - ad * 0.85, ox + ad * 1.6 if ad > 0 else ox - 5.2, ox + ad * 5.2 if ad > 0 else ox - 1.6), 0, clampf(opp_pit.position.z * 0.85, -2.5, 2.5))
				4: # Copertura ala sinistra
					target = Vector3(ox + ad * 2.6, 0, -4.8)
				5: # Copertura ala destra
					target = Vector3(ox + ad * 2.6, 0, 4.8)
				2: # Perimetro difensivo sinistro (5m)
					target = Vector3(ox + ad * 5.2, 0, -3.2)
				3: # Perimetro difensivo destro (5m)
					target = Vector3(ox + ad * 5.2, 0, 3.2)
				6: # Centrale difensivo (5.8m)
					target = Vector3(ox + ad * 5.8, 0, clampf(_ball.position.z * 0.45, -2.4, 2.4))
				_:
					target = p.home_pos.lerp(Vector3(_ball.position.x, 0, _ball.position.z), 0.30)
		var to_m := Vector3(target.x - p.position.x, 0, target.z - p.position.z)
		var dir := to_m.normalized() if to_m.length() > 0.15 else Vector3.ZERO
		var retreat := (dir.x * _get_attack_dir(p.team) < -0.35) and (_ball.holder != null and _ball.holder.team != p.team)
		p.is_backstroke = retreat
		if dir != Vector3.ZERO:
			var face_target := Vector3(_ball.position.x - p.position.x, 0, _ball.position.z - p.position.z).normalized() if retreat else dir
			p.facing = p.facing.lerp(face_target, minf(1.0, delta * 8.0)).normalized()
		p.velocity = p.velocity.lerp(dir * minf(4.3 * spd_mult, to_m.length() * 3.5), minf(1.0, delta * 7.0))

func _clamp_player_to_pool(p: Swimmer3D) -> void:
	var pad := GameConstants.PLAYER_RADIUS + 0.15
	p.position.x = clampf(p.position.x, GameConstants.POOL_LEFT + pad, GameConstants.POOL_RIGHT - pad)
	p.position.z = clampf(p.position.z, GameConstants.POOL_TOP + pad, GameConstants.POOL_BOTTOM - pad)

func _resolve_player_collisions() -> void:
	for i in range(_players.size()):
		var a := _players[i]
		if a.is_excluded or a.is_fouled_out: continue
		for j in range(i + 1, _players.size()):
			var b := _players[j]
			if b.is_excluded or b.is_fouled_out: continue
			var diff := Vector3(b.position.x - a.position.x, 0, b.position.z - a.position.z)
			var dist := diff.length()
			var min_d := GameConstants.PLAYER_RADIUS * 1.9
			if dist > 0.001 and dist < min_d:
				var n := diff / dist
				var push := (min_d - dist) * 0.5
				a.position -= n * push; b.position += n * push
				if a.team != b.team:
					if a.tackle_timer > 0.0 and b.has_ball and b.stun_timer <= 0.0:
						_handle_tackle_contact(a, b, n)
					elif b.tackle_timer > 0.0 and a.has_ball and a.stun_timer <= 0.0:
						_handle_tackle_contact(b, a, -n)

func _handle_tackle_contact(attacker: Swimmer3D, victim: Swimmer3D, dir: Vector3) -> void:
	var from_behind := victim.facing.dot(dir) > 0.30
	var in_6m := absf(victim.position.x - _get_enemy_goal_x(victim.team)) < 5.6
	var foul_chance := 0.68 if from_behind else (0.58 if (victim.charge_ratio > 0.15 or in_6m) else 0.24)
	if randf() < foul_chance:
		if in_6m and (from_behind or victim.charge_ratio > 0.10 or randf() < 0.42):
			_award_penalty(victim.team, attacker)
		elif from_behind:
			_call_foul(victim.team, victim.position, "ESPULSIONE 20s!", "FALLO GRAVE DA DIETRO", true, attacker)
		else:
			_call_foul(victim.team, victim.position, "FALLO!", "PUNIZIONE", false, attacker)
		return
	victim.has_ball = false; victim.stun_timer = 0.6; victim.pickup_cooldown = 0.8
	victim.velocity = dir * 4.5
	attacker.has_ball = true; attacker.pickup_cooldown = 0.15
	_ball.holder = attacker; _ball.is_special = false
	_possession_team = attacker.team; _shot_clock = GameConstants.SHOT_CLOCK_DURATION
	if attacker.team == 0: _spirit_blue = minf(100.0, _spirit_blue + 14.0)
	else: _spirit_red = minf(100.0, _spirit_red + 14.0)
	_hitstop = 0.04; _shake = 0.65
	_audio.play("tackle", -1.0, 0.9)
	_spawn_burst(Vector3(victim.position.x, 0.15, victim.position.z), 10, Color(0.9, 0.99, 1.0), 3.6, 0.12)

func _update_ball(delta: float) -> void:
	if _ball.holder != null:
		var h := _ball.holder
		_ball.position = Vector3(h.position.x + h.facing.x * 0.65, 0.36, h.position.z + h.facing.z * 0.65)
		_ball.velocity = h.velocity
		_ball.tick_visual(delta)
		_last_ball_y = _ball.position.y
		return

	# Gravita e attrito dell'acqua
	var drag := 0.58 if _ball.is_special else 0.30
	_ball.velocity.x *= pow(drag, delta)
	_ball.velocity.z *= pow(drag, delta)
	_ball.velocity.y -= 12.8 * delta
	_ball.position += _ball.velocity * delta

	if _ball.position.y < GameConstants.BALL_RADIUS:
		_ball.position.y = GameConstants.BALL_RADIUS
		if _last_ball_y > GameConstants.BALL_RADIUS + 0.08 and absf(_ball.velocity.y) > 1.8:
			_audio.play("splash", -5.0, randf_range(0.95, 1.2))
			_spawn_burst(Vector3(_ball.position.x, 0.08, _ball.position.z), 7, Color(0.9, 0.99, 1.0), 2.2, 0.10)
			_ball.velocity.y = -_ball.velocity.y * 0.42
		else:
			_ball.velocity.y = 0.0
	_last_ball_y = _ball.position.y

	if _ball.is_special and randf() < delta * 42.0:
		var col := GameConstants.BLUE_GLOW if _ball.special_team == 0 else GameConstants.RED_GLOW
		_spawn_single_fx(_ball.position, Vector3(randf_range(-1, 1), randf_range(0, 1.2), randf_range(-1, 1)), col, 0.28, 0.13)

	# Fallo Laterale sulle boe superiori/inferiori
	if _ball.position.z < GameConstants.POOL_TOP + GameConstants.BALL_RADIUS:
		_handle_out_of_sideline(-1); return
	elif _ball.position.z > GameConstants.POOL_BOTTOM - GameConstants.BALL_RADIUS:
		_handle_out_of_sideline(1); return

	# Controlla PRIMA la parata dei portieri (cosi' un tiro veloce non "buca" il portiere tra due frame!)
	for p in _players:
		if p.role != "GK" or p.is_excluded or p.is_fouled_out or p.pickup_cooldown > 0.0 or p.stun_timer > 0.0:
			continue
		var gk_d := Vector2(p.position.x - _ball.position.x, p.position.z - _ball.position.z).length()
		var gk_reach := 2.05 if p.goal_dive_timer > 0.0 else 1.75
		if gk_d < gk_reach and _ball.position.y < (GameConstants.GOAL_HEIGHT + 0.30):
			if _ball.is_special and p.team != _ball.special_team:
				if randf() < 0.62:
					_ball.is_special = false
					_ball.velocity = Vector3(-_ball.velocity.x * 0.48, 2.4, _ball.velocity.z * 0.5 + randf_range(-2.0, 2.0))
					p.goal_dive_timer = 0.58; _audio.play("save", -2.0, 1.08); _shake = 0.7
					_commentate("Grande parata del portiere!", false, true)
					_spawn_burst(_ball.position, 10, Color.WHITE, 3.6, 0.13)
					return
				else:
					p.stun_timer = 0.55
					p.velocity = Vector3(_ball.velocity.x, 0, _ball.velocity.z).normalized() * 5.2
					_audio.play("tackle", -3.0, 0.80)
					continue
			p.has_ball = true; _ball.holder = p; _ball.is_special = false
			if _possession_team != p.team:
				_possession_team = p.team; _shot_clock = GameConstants.SHOT_CLOCK_DURATION
			_ball.last_team = p.team
			p.goal_dive_timer = 0.58
			_gk_hold_timer = 0.90
			_audio.play("save", -2.0, 1.05)
			_commentate("Parata sicura del portiere!", false, true)
			_spawn_burst(_ball.position, 8, Color(0.92, 0.99, 1.0), 3.0, 0.11)
			return

	var in_goal_z := absf(_ball.position.z) < GameConstants.GOAL_HALF_W - 0.15
	var in_goal_y := _ball.position.y < GameConstants.GOAL_HEIGHT + 0.12
	if _ball.position.x < GameConstants.POOL_LEFT + GameConstants.BALL_RADIUS:
		if in_goal_z and in_goal_y:
			_on_goal(1 if not _sides_swapped else 0); return
		_handle_out_of_endline(-1); return
	elif _ball.position.x > GameConstants.POOL_RIGHT - GameConstants.BALL_RADIUS:
		if in_goal_z and in_goal_y:
			_on_goal(0 if not _sides_swapped else 1); return
		_handle_out_of_endline(1); return

	for p in _players:
		if p.role == "GK" or p.is_excluded or p.is_fouled_out or p.pickup_cooldown > 0.0 or p.stun_timer > 0.0: continue
		var d2 := Vector2(p.position.x - _ball.position.x, p.position.z - _ball.position.z).length()
		var grab_r := GameConstants.PLAYER_RADIUS + GameConstants.BALL_RADIUS + 0.14
		var max_h := 1.35
		if d2 < grab_r and _ball.position.y < max_h:
			if _ball.is_special and p.team != _ball.special_team:
				p.stun_timer = 0.72
				p.velocity = Vector3(_ball.velocity.x, 0, _ball.velocity.z).normalized() * 6.5
				_audio.play("tackle", -2.0, 0.75)
				continue
			p.has_ball = true; _ball.holder = p; _ball.is_special = false
			if _possession_team != p.team:
				_possession_team = p.team; _shot_clock = GameConstants.SHOT_CLOCK_DURATION
			_ball.last_team = p.team
			if p.team == 0 and p.role == "FIELD": _select_player(p)
			break

	_ball.tick_visual(delta)

func _handle_out_of_sideline(side_z: int) -> void:
	var last_t := _ball.last_team if (_ball.last_team == 0 or _ball.last_team == 1) else 1
	var award := 1 - last_t
	var ez := -7.2 if side_z < 0 else 7.2
	var ox := clampf(_ball.position.x, -11.0, 11.0)
	_audio.play("splash", -4.0, 1.15)
	var award_name: String = String(GameConstants.NATIONAL_TEAMS[_player_nation_idx if award == 0 else _cpu_nation_idx]["name"]).to_upper()
	_call_foul(award, Vector3(ox, 0, ez), "FALLO LATERALE!", "RIMESSA %s" % award_name, false, null)

func _handle_out_of_endline(side: int) -> void:
	var def_team := (0 if side < 0 else 1) if not _sides_swapped else (1 if side < 0 else 0)
	var att_team := 1 - def_team
	if _ball.last_team == def_team:
		var cz := -6.8 if _ball.position.z < 0 else 6.8
		var ex := GameConstants.POOL_LEFT + 1.8 if side < 0 else GameConstants.POOL_RIGHT - 1.8
		_call_foul(att_team, Vector3(ex, 0, cz), "ANGOLO!", "CORNER DAI 2 METRI", false, null)
	else:
		# Rimessa dal fondo del portiere con pausa realistica e fischio arbitrale!
		var gk := _blue_team[0] if def_team == 0 else _red_team[0]
		_ball.position = Vector3(gk.position.x + _get_attack_dir(def_team) * 0.65, 0.38, gk.position.z)
		_ball.velocity = Vector3.ZERO; _ball.is_special = false
		_ball.holder = gk; gk.has_ball = true
		gk.facing = Vector3(_get_attack_dir(def_team), 0, 0)
		_gk_hold_timer = 1.35
		_possession_team = def_team; _shot_clock = GameConstants.SHOT_CLOCK_DURATION
		_ref_far.signal_foul(0); _ref_near.signal_foul(0)
		_audio.play("whistle", -3.0, 1.10)
		_foul_notice = "RIMESSA DAL FONDO DEL PORTIERE"
		_foul_notice_timer = 1.5
		_commentate("Rimessa dal fondo del portiere.", false)

func _on_goal(scoring_team: int) -> void:
	_last_scorer = scoring_team
	var scorer_name := ""
	if scoring_team == 0:
		scorer_name = String(GameConstants.NATIONAL_TEAMS[_player_nation_idx]["name"]).to_upper()
		_score_blue += 1; _banner_text = "GOAL!"; _banner_sub = scorer_name; _banner_color = GameConstants.BLUE_GLOW
	else:
		scorer_name = String(GameConstants.NATIONAL_TEAMS[_cpu_nation_idx]["name"]).to_upper()
		_score_red += 1; _banner_text = "GOAL!"; _banner_sub = scorer_name; _banner_color = GameConstants.RED_GLOW
	_goal_net_side = _get_goal_side(1 - scoring_team)
	_pool.trigger_net_ripple(_goal_net_side)
	_ref_far.signal_goal(); _ref_near.signal_goal()
	_shake = 1.6
	_audio.play("goal", -1.0, 1.0 if scoring_team == 0 else 0.94)
	_commentate("Goal! Rete di %s!" % scorer_name.capitalize(), true, true)
	_set_state(GameState.GOAL)

func _update_hud() -> void:
	_lbl_score_blue.text = str(_score_blue)
	_lbl_score_red.text = str(_score_red)
	var secs := int(ceilf(_quarter_time))
	_lbl_timer.text = "%02d:%02d" % [secs / 60, secs % 60]
	_lbl_quarter.text = "GOLDEN GOAL" if _overtime else "QUARTO %d / %d" % [_quarter, GameConstants.TOTAL_QUARTERS]
	var sc := int(ceilf(_shot_clock))
	_lbl_shot_clock.text = "POS: %ds" % sc
	_lbl_shot_clock.add_theme_color_override("font_color", Color(1.0, 0.25, 0.22) if sc <= 8 else Color(0.92, 0.98, 1.0))
	_lbl_man_up_blue.text = "%dv%d" % [_blue_man_up, _red_man_up]
	_lbl_man_up_red.text = "%dv%d" % [_red_man_up, _blue_man_up]
	_bar_spirit_blue.value = _spirit_blue
	_bar_spirit_red.value = _spirit_red
	_lbl_spirit_ready.visible = (_state == GameState.PLAYING and _spirit_blue >= 50.0 and _ball.holder != null and _ball.holder.team == 0)
	_bar_charge.visible = _charging_shot
	_bar_charge.value = _shot_charge * 100.0
	_update_excl_panel(0, _lbl_excl_blue, _bar_excl_blue)
	_update_excl_panel(1, _lbl_excl_red, _bar_excl_red)
	if _pool != null:
		var jumbo_t := "GG %02d:%02d" % [secs / 60, secs % 60] if _overtime else "Q%d  %02d:%02d" % [_quarter, secs / 60, secs % 60]
		_pool.update_scoreboard(_score_blue, _score_red, jumbo_t, _shot_clock)

func _update_excl_panel(team: int, lbl: Label, bar: ProgressBar) -> void:
	var list := _blue_team if team == 0 else _red_team
	var excl: Swimmer3D = null
	var out_c := 0
	for p in list:
		if p.is_fouled_out: out_c += 1
		elif p.is_excluded and (excl == null or p.exclusion_timer < excl.exclusion_timer): excl = p
	if excl != null:
		var s := int(ceilf(excl.exclusion_timer))
		lbl.text = "#%d OUT: %ds" % [excl.number, s]
		lbl.add_theme_color_override("font_color", Color(1.0, 0.28, 0.24) if s <= 5 else GameConstants.GOLD)
		bar.value = excl.exclusion_timer
	elif out_c > 0:
		lbl.text = "%d ESPULSO DEF." % out_c
		lbl.add_theme_color_override("font_color", Color(1.0, 0.25, 0.25))
		bar.value = 0.0
	else:
		lbl.text = "NESSUNA"
		lbl.add_theme_color_override("font_color", Color(0.78, 0.90, 1.0, 0.65))
		bar.value = 0.0

func _spawn_burst(pos: Vector3, count: int, col: Color, spd: float, radius: float) -> void:
	var c := mini(count, 10)
	for i in range(c):
		var v := Vector3(randf_range(-1, 1), randf_range(0.35, 1.25), randf_range(-1, 1)).normalized() * randf_range(spd * 0.35, spd)
		_spawn_single_fx(pos, v, col, randf_range(0.28, 0.50), radius * randf_range(0.75, 1.25))

func _spawn_single_fx(pos: Vector3, vel: Vector3, col: Color, life: float, radius: float) -> void:
	if _fx_items.size() > 36:
		return
	if _fx_mesh == null:
		var qm := QuadMesh.new()
		qm.size = Vector2(2.6, 2.6)
		_fx_mesh = qm
	var key := col.to_html(false)
	var mat: StandardMaterial3D
	if _fx_mats.has(key):
		mat = _fx_mats[key]
	else:
		mat = StandardMaterial3D.new()
		mat.albedo_texture = load("res://assets/textures/splash_spray.png") as Texture2D
		mat.albedo_color = Color(col.r, col.g, col.b, 0.90)
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		_fx_mats[key] = mat
	var mi := MeshInstance3D.new()
	mi.mesh = _fx_mesh
	mi.material_override = mat
	mi.position = pos
	mi.scale = Vector3.ONE * radius
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_fx_items.append({"node": mi, "vel": vel, "life": life, "max_life": life, "r": radius})

func _update_fx(delta: float) -> void:
	for i in range(_fx_items.size() - 1, -1, -1):
		var it := _fx_items[i]
		it["life"] -= delta
		var mi: MeshInstance3D = it["node"]
		if it["life"] <= 0.0:
			mi.queue_free(); _fx_items.remove_at(i); continue
		var t: float = it["life"] / it["max_life"]
		it["vel"].y -= 7.5 * delta
		mi.position += it["vel"] * delta
		mi.scale = Vector3.ONE * (float(it["r"]) * t)

class OverlayCanvas extends Node2D:
	var main: Node3D

	func _draw() -> void:
		if main == null: return
		var font := ThemeDB.fallback_font

		# Cut-in ANIME per Tiro Speciale
		if main._state == GameState.ANTHEM:
			var idx: int = main._player_nation_idx if main._anthem_phase == 0 else main._cpu_nation_idx
			var team: Dictionary = GameConstants.NATIONAL_TEAMS[idx]
			var flag_cols: Array = team["flag"]
			draw_rect(Rect2(0, 0, 1280, 46), Color(0, 0, 0, 0.72), true)
			draw_rect(Rect2(0, 674, 1280, 46), Color(0, 0, 0, 0.72), true)
			var fx := 560.0; var fy := 520.0; var fw := 160.0; var fh := 92.0
			draw_rect(Rect2(fx - 4, fy - 4, fw + 8, fh + 8), Color(1, 1, 1, 0.9), true)
			for bi in range(3):
				draw_rect(Rect2(fx + bi * (fw / 3.0), fy, fw / 3.0 + 1.0, fh), flag_cols[bi], true)
			var txt := "INNO NAZIONALE  •  %s (%s)" % [String(team["name"]), String(team["code"])]
			draw_string_outline(font, Vector2(0, 650), txt, HORIZONTAL_ALIGNMENT_CENTER, 1280, 34, 8, Color(0, 0, 0))
			draw_string(font, Vector2(0, 650), txt, HORIZONTAL_ALIGNMENT_CENTER, 1280, 34, GameConstants.GOLD)
			draw_string_outline(font, Vector2(0, 704), "Premi SPAZIO / D / INVIO o tocca per iniziare la partita", HORIZONTAL_ALIGNMENT_CENTER, 1280, 16, 4, Color(0, 0, 0))
			draw_string(font, Vector2(0, 704), "Premi SPAZIO / D / INVIO o tocca per iniziare la partita", HORIZONTAL_ALIGNMENT_CENTER, 1280, 16, Color.WHITE)

		elif main._state == GameState.SPECIAL_CUTIN:
			var t: float = main._cutin_progress
			var team_col: Color = GameConstants.BLUE_MAIN if main._cutin_team == 0 else GameConstants.RED_MAIN
			var glow_col: Color = GameConstants.BLUE_GLOW if main._cutin_team == 0 else GameConstants.RED_GLOW
			draw_rect(Rect2(0, 0, 1280, 720), Color(0.01, 0.04, 0.10, 0.45), true)
			var center := Vector2(640, 360)
			for i in range(28):
				var ang := float(i) * (TAU / 28.0) + t * 0.9
				draw_line(center + Vector2.RIGHT.rotated(ang) * 190.0, center + Vector2.RIGHT.rotated(ang) * 860.0, Color(glow_col.r, glow_col.g, glow_col.b, 0.5), 2.5)
			var poly := PackedVector2Array([Vector2(0, 276), Vector2(1280, 226), Vector2(1280, 444), Vector2(0, 494)])
			draw_colored_polygon(poly, Color(team_col.r * 0.4, team_col.g * 0.4, team_col.b * 0.65, 0.88))
			draw_line(poly[0], poly[1], GameConstants.GOLD, 5.0)
			draw_line(poly[3], poly[2], GameConstants.GOLD, 5.0)
			var team_name: String = String(GameConstants.NATIONAL_TEAMS[main._player_nation_idx if main._cutin_team == 0 else main._cpu_nation_idx]["name"]).to_upper()
			var move_name := "TIRO POTENTE  •  %s" % team_name
			draw_string_outline(font, Vector2(0, 382), move_name, HORIZONTAL_ALIGNMENT_CENTER, 1280, 56, 12, Color(0.02, 0.04, 0.12))
			draw_string(font, Vector2(0, 382), move_name, HORIZONTAL_ALIGNMENT_CENTER, 1280, 56, GameConstants.GOLD)

		elif main._state == GameState.REPLAY:
			draw_rect(Rect2(0, 0, 1280, 44), Color(0.0, 0.0, 0.0, 0.72), true)
			draw_rect(Rect2(0, 676, 1280, 44), Color(0.0, 0.0, 0.0, 0.72), true)
			var pulse := 0.5 + 0.5 * sin(main._time * 10.0)
			draw_circle(Vector2(54, 118), 9.0, Color(1.0, 0.18, 0.18, 0.55 + pulse * 0.45))
			draw_string_outline(font, Vector2(72, 127), "REPLAY GOAL", HORIZONTAL_ALIGNMENT_LEFT, 300, 26, 5, Color(0, 0, 0))
			draw_string(font, Vector2(72, 127), "REPLAY GOAL", HORIZONTAL_ALIGNMENT_LEFT, 300, 26, Color.WHITE)
			draw_string_outline(font, Vector2(0, 668), "Premi SPAZIO / D o tocca per saltare il replay", HORIZONTAL_ALIGNMENT_CENTER, 1280, 16, 4, Color(0, 0, 0))
			draw_string(font, Vector2(0, 668), "Premi SPAZIO / D o tocca per saltare il replay", HORIZONTAL_ALIGNMENT_CENTER, 1280, 16, GameConstants.GOLD)

		elif main._state == GameState.QUARTER_START or main._state == GameState.GOAL or main._state == GameState.FOUL_PAUSE:
			var col: Color = main._banner_color
			draw_rect(Rect2(0, 290, 1280, 146), Color(0.02, 0.07, 0.16, 0.78), true)
			draw_line(Vector2(0, 290), Vector2(1280, 290), col, 4.0)
			draw_line(Vector2(0, 436), Vector2(1280, 436), col, 4.0)
			draw_string_outline(font, Vector2(0, 368), main._banner_text, HORIZONTAL_ALIGNMENT_CENTER, 1280, 62, 12, Color(0.02, 0.04, 0.12))
			draw_string(font, Vector2(0, 368), main._banner_text, HORIZONTAL_ALIGNMENT_CENTER, 1280, 62, GameConstants.GOLD)
			draw_string_outline(font, Vector2(0, 412), main._banner_sub, HORIZONTAL_ALIGNMENT_CENTER, 1280, 25, 6, Color(0.02, 0.04, 0.12))
			draw_string(font, Vector2(0, 412), main._banner_sub, HORIZONTAL_ALIGNMENT_CENTER, 1280, 25, col)

		elif main._state == GameState.FREE_THROW:
			var msg := ""
			if main._foul_award_team == 0:
				if main._foul_is_sideline:
					msg = "FALLO LATERALE!  S: Passa  |  A: Cross"
				elif main._foul_can_shoot_direct:
					msg = "TIRO LIBERO (OLTRE 5m)!  Tieni D: Mira e Tira diretto  |  S: Passa  |  A: Cross"
				else:
					msg = "PUNIZIONE (<5m): Devi passare!  S: Passa  |  A: Cross"
			else:
				msg = "RIMESSA LATERALE AVVERSARIA..." if main._foul_is_sideline else ("TIRO LIBERO AVVERSARIO..." if main._foul_can_shoot_direct else "PUNIZIONE AVVERSARIA...")
			draw_string_outline(font, Vector2(0, 138), msg, HORIZONTAL_ALIGNMENT_CENTER, 1280, 24, 6, Color(0.02, 0.04, 0.12))
			draw_string(font, Vector2(0, 138), msg, HORIZONTAL_ALIGNMENT_CENTER, 1280, 24, GameConstants.GOLD)
			if main._foul_notice_timer > 0.0 and main._foul_notice != "":
				draw_string_outline(font, Vector2(0, 174), main._foul_notice, HORIZONTAL_ALIGNMENT_CENTER, 1280, 20, 5, Color(0.02, 0.04, 0.12))
				draw_string(font, Vector2(0, 174), main._foul_notice, HORIZONTAL_ALIGNMENT_CENTER, 1280, 20, Color(1.0, 0.35, 0.28))

		elif main._state == GameState.PENALTY_SHOT:
			var pmsg := "RIGORE DAI 5M!  Mira con Frecce e tieni D / Spazio" if main._penalty_team == 0 else "RIGORE AVVERSARIO DAI 5M!"
			draw_rect(Rect2(0, 102, 1280, 48), Color(0.02, 0.07, 0.16, 0.80), true)
			draw_line(Vector2(0, 102), Vector2(1280, 102), GameConstants.GOLD, 3.0)
			draw_line(Vector2(0, 150), Vector2(1280, 150), GameConstants.GOLD, 3.0)
			draw_string_outline(font, Vector2(0, 136), pmsg, HORIZONTAL_ALIGNMENT_CENTER, 1280, 26, 6, Color(0.02, 0.04, 0.12))
			draw_string(font, Vector2(0, 136), pmsg, HORIZONTAL_ALIGNMENT_CENTER, 1280, 26, GameConstants.GOLD)

		if main._state == GameState.PLAYING and main._foul_notice_timer > 0.0 and main._foul_notice != "":
			draw_string_outline(font, Vector2(0, 138), main._foul_notice, HORIZONTAL_ALIGNMENT_CENTER, 1280, 22, 5, Color(0.02, 0.04, 0.12))
			draw_string(font, Vector2(0, 138), main._foul_notice, HORIZONTAL_ALIGNMENT_CENTER, 1280, 22, GameConstants.GOLD)

		# Disegno comandi MOBILE TOUCH (Joystick virtuale + pulsanti)
		if main._touch_ui_enabled and main._state != GameState.TITLE and main._state != GameState.GAME_OVER:
			var jc: Vector2 = main._joy_center
			var jk: Vector2 = main._joy_knob
			var jr: float = main._joy_radius
			draw_circle(jc, jr, Color(0.04, 0.12, 0.24, 0.34))
			draw_arc(jc, jr, 0, TAU, 36, Color(0.85, 0.96, 1.0, 0.58), 3.0)
			draw_circle(jk, 30.0, Color(0.28, 0.85, 1.0, 0.65))
			draw_arc(jk, 30.0, 0, TAU, 24, Color(1, 1, 1, 0.9), 2.5)

			for b in main._touch_buttons:
				var bp: Vector2 = b["pos"]
				var br: float = float(b["r"])
				var bc: Color = b["col"]
				var pressed: bool = int(b["finger"]) != -1
				var is_spec: bool = String(b["id"]) == "special"
				var spec_ready: bool = is_spec and main._spirit_blue >= 50.0 and main._ball.holder != null and main._ball.holder.team == 0
				var alpha := 0.72 if pressed else (0.58 if spec_ready else 0.36)
				draw_circle(bp, br, Color(bc.r, bc.g, bc.b, alpha))
				draw_arc(bp, br, 0, TAU, 28, GameConstants.GOLD if spec_ready else Color(1, 1, 1, 0.78), 3.5 if spec_ready else 2.2)
				var lines := String(b["label"]).split("\n")
				for li in range(lines.size()):
					var ly := bp.y - (lines.size() - 1) * 7.0 + li * 15.0 + 4.0
					draw_string_outline(font, Vector2(bp.x - br, ly), lines[li], HORIZONTAL_ALIGNMENT_CENTER, br * 2.0, 13, 3, Color(0, 0, 0, 0.9))
					draw_string(font, Vector2(bp.x - br, ly), lines[li], HORIZONTAL_ALIGNMENT_CENTER, br * 2.0, 13, Color.WHITE)
