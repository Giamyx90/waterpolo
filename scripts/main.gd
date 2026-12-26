extends Node2D

enum GameState {
	TITLE,
	QUARTER_START,
	SWIM_OFF,
	PLAYING,
	FOUL_PAUSE,
	FREE_THROW,
	PENALTY_SHOT,
	SPECIAL_CUTIN,
	GOAL,
	GAME_OVER
}

# Nodi mondo
var _camera: Camera2D
var _pool: PoolRenderer
var _audio: AudioManager
var _entities_root: Node2D
var _fx_root: Node2D
var _ball: BallEntity

# Squadre
var _players: Array[PlayerEntity] = []
var _blue_team: Array[PlayerEntity] = []
var _red_team: Array[PlayerEntity] = []
var _active_player: PlayerEntity = null
var _ref_top: RefereeEntity
var _ref_bottom: RefereeEntity

# Texture reali CC0
var _tex_splash: Texture2D
var _tex_spark: Texture2D
var _tex_star: Texture2D
var _tex_flare: Texture2D
var _tex_twirl: Texture2D
var _tex_magic: Texture2D
var _tex_blue_hero: Texture2D
var _tex_red_hero: Texture2D

# Stato partita e regole FINA/World Aquatics
var _state: GameState = GameState.TITLE
var _state_timer: float = 0.0
var _paused: bool = false
var _muted: bool = false
var _difficulty_idx: int = 1

var _quarter: int = 1
var _quarter_time: float = GameConstants.QUARTER_DURATION
var _overtime: bool = false
var _sides_swapped: bool = false # dopo Q2 cambio campo!

var _score_blue: int = 0
var _score_red: int = 0
var _spirit_blue: float = 55.0
var _spirit_red: float = 35.0

var _shot_clock: float = GameConstants.SHOT_CLOCK_DURATION
var _possession_team: int = -1
var _team_fouls_blue: int = 0
var _team_fouls_red: int = 0
var _blue_man_up: int = 4
var _red_man_up: int = 4

# Stato rigore / fallo
var _penalty_team: int = 0
var _penalty_shooter: PlayerEntity = null
var _foul_award_team: int = 0
var _foul_pos: Vector2 = GameConstants.POOL_CENTER
var _foul_give_ball_to: PlayerEntity = null
var _foul_can_shoot_direct: bool = false
var _foul_is_sideline: bool = false
var _foul_notice: String = ""
var _foul_notice_timer: float = 0.0

# Controlli
var _charging_shot: bool = false
var _shot_charge: float = 0.0
var _use_mouse_aim: bool = false
var _last_mouse_world: Vector2 = GameConstants.POOL_CENTER
var _pass_target: PlayerEntity = null

# Banner & Cut-in
var _last_scorer: int = 0
var _banner_text: String = ""
var _banner_sub: String = ""
var _banner_color: Color = GameConstants.BLUE_GLOW
var _shake: float = 0.0
var _hitstop: float = 0.0
var _target_zoom: float = 1.0
var _target_cam_pos: Vector2 = GameConstants.POOL_CENTER
var _cutin_team: int = 0
var _cutin_shooter: PlayerEntity = null
var _cutin_dir: Vector2 = Vector2.RIGHT
var _cutin_progress: float = 0.0
var _goal_burst_done: bool = false

# Particelle
var _fx_items: Array[Dictionary] = []

# UI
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
var _excl_panel_blue: Panel
var _lbl_excl_blue: Label
var _bar_excl_blue: ProgressBar
var _excl_panel_red: Panel
var _lbl_excl_red: Label
var _bar_excl_red: ProgressBar
var _title_panel: Control
var _gameover_panel: Control
var _lbl_go_title: Label
var _lbl_go_score: Label
var _lbl_go_stats: Label
var _diff_buttons: Array[Button] = []
var _overlay_draw: Node2D
var _time: float = 0.0
var _last_ball_height: float = 0.0

func _ready() -> void:
	randomize()
	_load_shared_textures()
	_setup_world()
	_setup_teams()
	_setup_ui()
	_set_state(GameState.TITLE)

func _load_shared_textures() -> void:
	_tex_splash = load("res://assets/particles/circle_05.png")
	_tex_spark = load("res://assets/particles/spark_01.png")
	_tex_star = load("res://assets/particles/star_04.png")
	_tex_flare = load("res://assets/particles/flare_01.png")
	_tex_twirl = load("res://assets/particles/twirl_01.png")
	_tex_magic = load("res://assets/particles/magic_03.png")
	_tex_blue_hero = load("res://assets/players/blue/char_1.png")
	_tex_red_hero = load("res://assets/players/red/char_1.png")

func _setup_world() -> void:
	_audio = AudioManager.new()
	add_child(_audio)

	_camera = Camera2D.new()
	_camera.position = GameConstants.POOL_CENTER
	_camera.enabled = true
	add_child(_camera)

	_pool = PoolRenderer.new()
	add_child(_pool)

	_entities_root = Node2D.new()
	add_child(_entities_root)

	_fx_root = Node2D.new()
	add_child(_fx_root)

	_ball = BallEntity.new()
	var ball_tex: Texture2D = load("res://assets/equipment/ball_volley2.png")
	_ball.setup(ball_tex, _tex_twirl)
	_ball.reset_center()
	_entities_root.add_child(_ball)

	# Arbitri reali a bordo vasca (superiore e inferiore)
	_ref_top = RefereeEntity.new()
	_ref_top.setup(108.0, 1.0)
	add_child(_ref_top)

	_ref_bottom = RefereeEntity.new()
	_ref_bottom.setup(666.0, -1.0)
	add_child(_ref_bottom)

func _setup_teams() -> void:
	var blue_arm: Texture2D = load("res://assets/players/blue/char_11.png")
	var red_arm: Texture2D = load("res://assets/players/red/char_11.png")
	var green_arm: Texture2D = load("res://assets/players/green/char_11.png")
	var gk_body: Texture2D = load("res://assets/players/green/char_1.png")

	var blue_homes := [
		Vector2(150, 388),
		Vector2(385, 245),
		Vector2(385, 531),
		Vector2(540, 388),
	]
	var red_homes := [
		Vector2(1130, 388),
		Vector2(895, 245),
		Vector2(895, 531),
		Vector2(740, 388),
	]

	for i in range(4):
		var role := "GK" if i == 0 else "FIELD"
		var b_tex: Texture2D = gk_body if i == 0 else load("res://assets/players/blue/char_%d.png" % (i + 1))
		var b_arm: Texture2D = green_arm if i == 0 else blue_arm
		var pb := PlayerEntity.new()
		pb.setup(0, role, i + 1, blue_homes[i], b_tex, b_arm, _tex_magic, i == 3)
		_entities_root.add_child(pb)
		_players.append(pb)
		_blue_team.append(pb)

		var r_tex: Texture2D = gk_body if i == 0 else load("res://assets/players/red/char_%d.png" % (i + 1))
		var r_arm: Texture2D = green_arm if i == 0 else red_arm
		var pr := PlayerEntity.new()
		pr.setup(1, role, i + 1, red_homes[i], r_tex, r_arm, _tex_magic, i == 3)
		_entities_root.add_child(pr)
		_players.append(pr)
		_red_team.append(pr)

	_select_player(_blue_team[3])

# Helper cambio campo (Blu attacca a destra in Q1/Q2, a sinistra in Q3/Q4)
func _get_goal_side(team: int) -> int:
	# Restituisce -1 se difende sinistra, +1 se difende destra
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

	# Tabellone centrale compatto (lascia liberi i pozzetti espulsioni ai lati!)
	var top_bar := Panel.new()
	top_bar.position = Vector2(260, 10)
	top_bar.size = Vector2(760, 78)
	top_bar.add_theme_stylebox_override("panel", _make_panel_style(Color(0.04, 0.10, 0.20, 0.92), Color(0.32, 0.85, 1.0, 0.85), 3))
	_hud_root.add_child(top_bar)

	var lbl_b_name := _make_label("AZZURRI", 19, GameConstants.BLUE_GLOW, HORIZONTAL_ALIGNMENT_LEFT)
	lbl_b_name.position = Vector2(20, 8)
	lbl_b_name.size = Vector2(120, 26)
	top_bar.add_child(lbl_b_name)

	_lbl_man_up_blue = _make_label("4v4", 13, Color(0.85, 0.96, 1.0), HORIZONTAL_ALIGNMENT_LEFT)
	_lbl_man_up_blue.position = Vector2(122, 10)
	_lbl_man_up_blue.size = Vector2(64, 22)
	top_bar.add_child(_lbl_man_up_blue)

	_lbl_score_blue = _make_label("0", 40, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	_lbl_score_blue.position = Vector2(194, 4)
	_lbl_score_blue.size = Vector2(64, 52)
	top_bar.add_child(_lbl_score_blue)

	_lbl_quarter = _make_label("Q1", 16, GameConstants.BLUE_GLOW, HORIZONTAL_ALIGNMENT_CENTER)
	_lbl_quarter.position = Vector2(280, 5)
	_lbl_quarter.size = Vector2(200, 22)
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

	_lbl_man_up_red = _make_label("4v4", 13, Color(1.0, 0.85, 0.80), HORIZONTAL_ALIGNMENT_RIGHT)
	_lbl_man_up_red.position = Vector2(574, 10)
	_lbl_man_up_red.size = Vector2(64, 22)
	top_bar.add_child(_lbl_man_up_red)

	var lbl_r_name := _make_label("SHARKS", 19, GameConstants.RED_GLOW, HORIZONTAL_ALIGNMENT_RIGHT)
	lbl_r_name.position = Vector2(620, 8)
	lbl_r_name.size = Vector2(120, 26)
	top_bar.add_child(lbl_r_name)

	_bar_spirit_blue = _make_spirit_bar(Vector2(20, 46), Vector2(162, 16), GameConstants.BLUE_GLOW)
	top_bar.add_child(_bar_spirit_blue)

	_bar_spirit_red = _make_spirit_bar(Vector2(578, 46), Vector2(162, 16), GameConstants.RED_GLOW)
	top_bar.add_child(_bar_spirit_red)

	_lbl_spirit_ready = _make_label("[SPAZIO / E] TIDAL CANNON PRONTO!", 17, GameConstants.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_lbl_spirit_ready.position = Vector2(390, 92)
	_lbl_spirit_ready.size = Vector2(500, 26)
	_lbl_spirit_ready.visible = false
	_hud_root.add_child(_lbl_spirit_ready)

	_lbl_pause = _make_label("PAUSA  (Premi P per riprendere)", 34, GameConstants.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_lbl_pause.position = Vector2(240, 330)
	_lbl_pause.size = Vector2(800, 56)
	_lbl_pause.visible = false
	_hud_root.add_child(_lbl_pause)

	# Tabelloni dedicati dei secondi dell'espulsione (20s) ai lati del tabellone centrale
	_excl_panel_blue = Panel.new()
	_excl_panel_blue.position = Vector2(22, 10)
	_excl_panel_blue.size = Vector2(222, 74)
	_excl_panel_blue.add_theme_stylebox_override("panel", _make_panel_style(Color(0.05, 0.12, 0.24, 0.94), GameConstants.BLUE_MAIN, 2))
	_hud_root.add_child(_excl_panel_blue)

	var eb_title := _make_label("ESPULSIONI BLU", 13, GameConstants.BLUE_GLOW, HORIZONTAL_ALIGNMENT_CENTER)
	eb_title.position = Vector2(8, 6)
	eb_title.size = Vector2(206, 18)
	_excl_panel_blue.add_child(eb_title)

	_lbl_excl_blue = _make_label("NESSUNA", 22, Color(0.75, 0.88, 0.98, 0.7), HORIZONTAL_ALIGNMENT_CENTER)
	_lbl_excl_blue.position = Vector2(8, 22)
	_lbl_excl_blue.size = Vector2(206, 30)
	_excl_panel_blue.add_child(_lbl_excl_blue)

	_bar_excl_blue = _make_spirit_bar(Vector2(18, 54), Vector2(186, 10), GameConstants.GOLD)
	_bar_excl_blue.max_value = GameConstants.EXCLUSION_DURATION
	_bar_excl_blue.value = 0.0
	_excl_panel_blue.add_child(_bar_excl_blue)

	_excl_panel_red = Panel.new()
	_excl_panel_red.position = Vector2(1036, 10)
	_excl_panel_red.size = Vector2(222, 74)
	_excl_panel_red.add_theme_stylebox_override("panel", _make_panel_style(Color(0.18, 0.06, 0.10, 0.94), GameConstants.RED_MAIN, 2))
	_hud_root.add_child(_excl_panel_red)

	var er_title := _make_label("ESPULSIONI SHARKS", 13, GameConstants.RED_GLOW, HORIZONTAL_ALIGNMENT_CENTER)
	er_title.position = Vector2(8, 6)
	er_title.size = Vector2(206, 18)
	_excl_panel_red.add_child(er_title)

	_lbl_excl_red = _make_label("NESSUNA", 22, Color(1.0, 0.82, 0.82, 0.7), HORIZONTAL_ALIGNMENT_CENTER)
	_lbl_excl_red.position = Vector2(8, 22)
	_lbl_excl_red.size = Vector2(206, 30)
	_excl_panel_red.add_child(_lbl_excl_red)

	_bar_excl_red = _make_spirit_bar(Vector2(18, 54), Vector2(186, 10), GameConstants.GOLD)
	_bar_excl_red.max_value = GameConstants.EXCLUSION_DURATION
	_bar_excl_red.value = 0.0
	_excl_panel_red.add_child(_bar_excl_red)

	var controls_lbl := _make_label(
		"FRECCE: Nuota  |  S: Passa / Cambia  |  D: Tira / Difendi  |  A: Cross  |  Q: Fallo Grave  |  SPAZIO/E: Tiro Speciale  |  SHIFT: Scatto  |  P: Pausa",
		14,
		Color(0.90, 0.97, 1.0, 0.94),
		HORIZONTAL_ALIGNMENT_CENTER
	)
	controls_lbl.position = Vector2(20, 686)
	controls_lbl.size = Vector2(1240, 26)
	_hud_root.add_child(controls_lbl)

	_title_panel = _build_title_panel()
	_ui_layer.add_child(_title_panel)

	_gameover_panel = _build_gameover_panel()
	_ui_layer.add_child(_gameover_panel)

func _build_title_panel() -> Control:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.08, 0.16, 0.72)
	root.add_child(dim)

	var card := Panel.new()
	card.position = Vector2(290, 122)
	card.size = Vector2(700, 476)
	card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.04, 0.12, 0.24, 0.96), GameConstants.GOLD, 4))
	root.add_child(card)

	var badge := _make_label("PALLANUOTO REALE  •  STILE CALCIO GIAPPONESE", 16, GameConstants.BLUE_GLOW, HORIZONTAL_ALIGNMENT_CENTER)
	badge.position = Vector2(20, 24)
	badge.size = Vector2(660, 26)
	card.add_child(badge)

	var title := _make_label("AQUA CAPTAIN", 58, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	title.position = Vector2(20, 52)
	title.size = Vector2(660, 72)
	card.add_child(title)

	var sub := _make_label("TIDAL STRIKE", 32, GameConstants.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	sub.position = Vector2(20, 118)
	sub.size = Vector2(660, 40)
	card.add_child(sub)

	var rules_info := _make_label(
		"4 Quarti + Cambio Campo + Golden Goal  •  Shot Clock 30s\nFalli, Punizioni, Espulsioni 20s (3=OUT), Rigori 5m e Fuorigioco 2m",
		16,
		Color(0.86, 0.95, 1.0),
		HORIZONTAL_ALIGNMENT_CENTER
	)
	rules_info.position = Vector2(30, 168)
	rules_info.size = Vector2(640, 48)
	card.add_child(rules_info)

	var ctrl_info := _make_label(
		"FRECCE: Nuota  •  S: Passa / Cambia  •  D: Tira / Difendi  •  A: Cross\nQ: Fallo Grave (difesa)  •  SPAZIO/E: Tiro Speciale  •  SHIFT: Scatto",
		14,
		GameConstants.GOLD,
		HORIZONTAL_ALIGNMENT_CENTER
	)
	ctrl_info.position = Vector2(30, 222)
	ctrl_info.size = Vector2(640, 42)
	card.add_child(ctrl_info)

	_diff_buttons.clear()
	for i in range(GameConstants.DIFFICULTIES.size()):
		var btn := Button.new()
		btn.text = GameConstants.DIFFICULTIES[i]["name"]
		btn.position = Vector2(125 + i * 155, 282)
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
	play_btn.position = Vector2(230, 352)
	play_btn.size = Vector2(240, 62)
	play_btn.add_theme_font_size_override("font_size", 28)
	play_btn.add_theme_stylebox_override("normal", _make_panel_style(Color(0.08, 0.56, 0.96), GameConstants.GOLD, 3))
	play_btn.add_theme_stylebox_override("hover", _make_panel_style(Color(0.16, 0.68, 1.0), Color.WHITE, 3))
	play_btn.add_theme_color_override("font_color", Color.WHITE)
	play_btn.pressed.connect(_start_new_match)
	card.add_child(play_btn)

	var cred := _make_label("Asset grafici e audio CC0: Kenney.nl", 13, Color(0.65, 0.78, 0.9, 0.8), HORIZONTAL_ALIGNMENT_CENTER)
	cred.position = Vector2(20, 434)
	cred.size = Vector2(660, 22)
	card.add_child(cred)

	return root

func _build_gameover_panel() -> Control:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.06, 0.14, 0.74)
	root.add_child(dim)

	var card := Panel.new()
	card.position = Vector2(340, 180)
	card.size = Vector2(600, 360)
	card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.04, 0.11, 0.22, 0.96), GameConstants.GOLD, 4))
	root.add_child(card)

	_lbl_go_title = _make_label("VITTORIA!", 52, GameConstants.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_lbl_go_title.position = Vector2(20, 28)
	_lbl_go_title.size = Vector2(560, 68)
	card.add_child(_lbl_go_title)

	_lbl_go_score = _make_label("0 - 0", 46, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	_lbl_go_score.position = Vector2(20, 104)
	_lbl_go_score.size = Vector2(560, 58)
	card.add_child(_lbl_go_score)

	_lbl_go_stats = _make_label("Falli: 0 - 0", 18, Color(0.84, 0.94, 1.0), HORIZONTAL_ALIGNMENT_CENTER)
	_lbl_go_stats.position = Vector2(20, 168)
	_lbl_go_stats.size = Vector2(560, 30)
	card.add_child(_lbl_go_stats)

	var retry := Button.new()
	retry.text = "RIGIOCA"
	retry.position = Vector2(170, 224)
	retry.size = Vector2(260, 56)
	retry.add_theme_font_size_override("font_size", 24)
	retry.add_theme_stylebox_override("normal", _make_panel_style(Color(0.08, 0.56, 0.96), GameConstants.GOLD, 3))
	retry.add_theme_stylebox_override("hover", _make_panel_style(Color(0.16, 0.68, 1.0), Color.WHITE, 3))
	retry.add_theme_color_override("font_color", Color.WHITE)
	retry.pressed.connect(_start_new_match)
	card.add_child(retry)

	var menu := Button.new()
	menu.text = "MENU"
	menu.position = Vector2(225, 294)
	menu.size = Vector2(150, 36)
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
	s.border_width_left = bw
	s.border_width_top = bw
	s.border_width_right = bw
	s.border_width_bottom = bw
	s.corner_radius_top_left = 10
	s.corner_radius_top_right = 10
	s.corner_radius_bottom_left = 10
	s.corner_radius_bottom_right = 10
	return s

func _make_spirit_bar(pos: Vector2, sz: Vector2, col: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.position = pos
	bar.size = sz
	bar.min_value = 0.0
	bar.max_value = 100.0
	bar.show_percentage = false
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.08, 0.14, 0.22, 0.9)
	bg.corner_radius_top_left = 6
	bg.corner_radius_top_right = 6
	bg.corner_radius_bottom_left = 6
	bg.corner_radius_bottom_right = 6
	var fill := StyleBoxFlat.new()
	fill.bg_color = col
	fill.corner_radius_top_left = 6
	fill.corner_radius_top_right = 6
	fill.corner_radius_bottom_left = 6
	fill.corner_radius_bottom_right = 6
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)
	return bar

func _make_label(txt: String, size_px: int, col: Color, align: HorizontalAlignment) -> Label:
	var l := Label.new()
	l.text = txt
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.02, 0.06, 0.14, 0.95))
	l.add_theme_constant_override("outline_size", 4)
	return l

func _start_new_match() -> void:
	_score_blue = 0
	_score_red = 0
	_team_fouls_blue = 0
	_team_fouls_red = 0
	_quarter = 1
	_quarter_time = GameConstants.QUARTER_DURATION
	_overtime = false
	_sides_swapped = false
	_paused = false
	_lbl_pause.visible = false
	_spirit_blue = 55.0
	_spirit_red = 35.0
	_shot_clock = GameConstants.SHOT_CLOCK_DURATION
	_possession_team = -1

	for p in _players:
		p.personal_fouls = 0
		p.is_excluded = false
		p.is_fouled_out = false
		p.exclusion_timer = 0.0
		p.stamina = 100.0

	_setup_swim_off_positions()
	_audio.play("whistle", -2.0, 1.0)
	_banner_text = "1° QUARTO"
	_banner_sub = "SPRINT INIZIALE (SWIM-OFF)!"
	_banner_color = GameConstants.GOLD
	_set_state(GameState.QUARTER_START)

func _setup_swim_off_positions() -> void:
	_pool.highlight_2m_side = 0
	_pool.highlight_5m_side = 0
	_ball.reset_center()
	_charging_shot = false
	_shot_charge = 0.0
	_shot_clock = GameConstants.SHOT_CLOCK_DURATION

	var ys := [388.0, 226.0, 550.0, 388.0]
	for i in range(4):
		var bx := _get_own_goal_x(0) + _get_attack_dir(0) * (54.0 if i == 0 else 72.0)
		var rx := _get_own_goal_x(1) + _get_attack_dir(1) * (54.0 if i == 0 else 72.0)
		_blue_team[i].home_pos = Vector2(_get_own_goal_x(0) + _get_attack_dir(0) * (54.0 if i == 0 else (280.0 if i < 3 else 430.0)), ys[i])
		_red_team[i].home_pos = Vector2(_get_own_goal_x(1) + _get_attack_dir(1) * (54.0 if i == 0 else (280.0 if i < 3 else 430.0)), ys[i])
		_blue_team[i].reset_to_pos(Vector2(bx, ys[i]), Vector2(_get_attack_dir(0), 0))
		_red_team[i].reset_to_pos(Vector2(rx, ys[i]), Vector2(_get_attack_dir(1), 0))
	_select_best_available_blue(_blue_team[3])

func _reset_after_goal_positions(kickoff_team: int) -> void:
	_pool.highlight_2m_side = 0
	_pool.highlight_5m_side = 0
	_charging_shot = false
	_shot_charge = 0.0
	_shot_clock = GameConstants.SHOT_CLOCK_DURATION
	_possession_team = kickoff_team
	_ball.reset_center()

	for i in range(4):
		var bp := _blue_team[i].home_pos
		var rp := _red_team[i].home_pos
		_blue_team[i].reset_to_pos(bp, Vector2(_get_attack_dir(0), 0))
		_red_team[i].reset_to_pos(rp, Vector2(_get_attack_dir(1), 0))

	var starter_list := _blue_team if kickoff_team == 0 else _red_team
	var starter := _get_active_field_player(starter_list)
	if starter != null:
		starter.global_position = GameConstants.POOL_CENTER - Vector2(_get_attack_dir(kickoff_team) * 32.0, 0)
		starter.has_ball = true
		_ball.holder = starter
		_ball.last_team = kickoff_team
		if kickoff_team == 0:
			_select_player(starter)

func _get_active_field_player(list: Array[PlayerEntity]) -> PlayerEntity:
	for i in range(list.size() - 1, -1, -1):
		var p := list[i]
		if p.role == "FIELD" and not p.is_excluded and not p.is_fouled_out:
			return p
	return list[0]

func _select_best_available_blue(preferred: PlayerEntity = null) -> void:
	if preferred != null and not preferred.is_excluded and not preferred.is_fouled_out and preferred.role == "FIELD":
		_select_player(preferred)
		return
	var alt := _get_active_field_player(_blue_team)
	_select_player(alt)

func _select_player(p: PlayerEntity) -> void:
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

	match new_state:
		GameState.QUARTER_START:
			_state_timer = 1.5
			_target_zoom = 1.0
			_target_cam_pos = GameConstants.POOL_CENTER
		GameState.SWIM_OFF:
			_state_timer = 3.2
			_target_zoom = 1.0
			_target_cam_pos = GameConstants.POOL_CENTER
		GameState.FOUL_PAUSE:
			_state_timer = 1.35
			_target_zoom = 1.05
			_target_cam_pos = _foul_pos.lerp(GameConstants.POOL_CENTER, 0.45)
		GameState.FREE_THROW:
			_state_timer = 0.0
			_target_zoom = 1.02
			_target_cam_pos = _foul_pos.lerp(GameConstants.POOL_CENTER, 0.55)
		GameState.PENALTY_SHOT:
			_state_timer = 0.0
			_target_zoom = 1.08
			var gx := _get_enemy_goal_x(_penalty_team)
			_target_cam_pos = Vector2(lerpf(gx, GameConstants.POOL_CENTER.x, 0.42), GameConstants.POOL_CENTER.y)
		GameState.SPECIAL_CUTIN:
			_state_timer = 0.72
			_cutin_progress = 0.0
			_audio.play("special", -1.0, 1.0)
			_target_zoom = 1.18
			if _cutin_shooter != null:
				_target_cam_pos = _cutin_shooter.global_position.lerp(GameConstants.POOL_CENTER, 0.35)
		GameState.GOAL:
			_state_timer = 1.85
			_goal_burst_done = false
			_target_zoom = 1.08
			_target_cam_pos = _ball.global_position.lerp(GameConstants.POOL_CENTER, 0.5)
		GameState.PLAYING:
			_target_zoom = 1.0
			_target_cam_pos = GameConstants.POOL_CENTER
		GameState.GAME_OVER:
			_target_zoom = 1.0
			_target_cam_pos = GameConstants.POOL_CENTER
			_lbl_go_score.text = "%d  -  %d" % [_score_blue, _score_red]
			_lbl_go_stats.text = "Falli subiti/commessi: Azzurri %d  •  Sharks %d" % [_team_fouls_blue, _team_fouls_red]
			if _score_blue > _score_red:
				_lbl_go_title.text = "VITTORIA!"
				_lbl_go_title.add_theme_color_override("font_color", GameConstants.GOLD)
				_audio.play("goal", 0.0, 1.15)
			else:
				_lbl_go_title.text = "SCONFITTA"
				_lbl_go_title.add_theme_color_override("font_color", GameConstants.RED_GLOW)
				_audio.play("hit", -2.0, 0.85)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var kc: int = event.keycode
		if event.pressed and not event.echo:
			if kc == KEY_M:
				_muted = not _muted
				AudioServer.set_bus_mute(0, _muted)
				return
			if kc == KEY_P and (_state == GameState.PLAYING or _state == GameState.SWIM_OFF or _state == GameState.PENALTY_SHOT):
				_paused = not _paused
				_lbl_pause.visible = _paused
				return
			if kc == KEY_ESCAPE and _state != GameState.TITLE:
				_paused = false
				_lbl_pause.visible = false
				_set_state(GameState.TITLE)
				return
			if kc == KEY_ENTER or kc == KEY_KP_ENTER:
				if _state == GameState.TITLE or _state == GameState.GAME_OVER:
					_start_new_match()
					return
			if _paused:
				return
			if _state == GameState.PLAYING or _state == GameState.PENALTY_SHOT or _state == GameState.FREE_THROW:
				if kc == KEY_D:
					if _state == GameState.FREE_THROW and _foul_award_team == 0:
						if _foul_can_shoot_direct:
							_shot_charge = 0.80
							_release_shot()
							_pool.highlight_2m_side = 0
							_pool.highlight_5m_side = 0
							_set_state(GameState.PLAYING)
						else:
							_audio.play("hit", -4.0, 1.05)
							_foul_notice = "DENTRO I 5m: DEVI PASSARE (S) O CROSSARE (A)!"
							_foul_notice_timer = 1.6
					else:
						_on_primary_pressed()
				elif kc == KEY_S and (_state == GameState.PLAYING or _state == GameState.FREE_THROW):
					if _state == GameState.FREE_THROW and _foul_award_team == 0:
						_handle_pass_or_switch()
						_pool.highlight_2m_side = 0
						_pool.highlight_5m_side = 0
						_set_state(GameState.PLAYING)
					elif _state == GameState.PLAYING:
						_handle_pass_or_switch()
				elif kc == KEY_A and (_state == GameState.PLAYING or _state == GameState.FREE_THROW):
					if _state == GameState.FREE_THROW and _foul_award_team == 0:
						_handle_cross()
						_pool.highlight_2m_side = 0
						_pool.highlight_5m_side = 0
						_set_state(GameState.PLAYING)
					elif _state == GameState.PLAYING:
						_handle_cross()
				elif kc == KEY_Q and _state == GameState.PLAYING:
					_handle_heavy_foul()
				elif (kc == KEY_SPACE or kc == KEY_E) and _state == GameState.PLAYING:
					_try_player_special()
				elif kc == KEY_SPACE and _state == GameState.PENALTY_SHOT:
					_on_primary_pressed()
				elif kc == KEY_SHIFT and _state == GameState.PLAYING:
					_handle_dash()
		elif not event.pressed:
			if (kc == KEY_D or (kc == KEY_SPACE and _state == GameState.PENALTY_SHOT)) and _charging_shot:
				_release_shot()

func _on_primary_pressed() -> void:
	if _ball.holder != null and _ball.holder.team == 0:
		_charging_shot = true
		_shot_charge = 0.0
	elif _state == GameState.PLAYING:
		_handle_tackle()

func _process(delta: float) -> void:
	_time += delta
	_shake = maxf(0.0, _shake - delta * 28.0)
	_camera.zoom = _camera.zoom.lerp(Vector2(_target_zoom, _target_zoom), minf(1.0, delta * 7.5))
	var shake_off := Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * _shake
	_camera.position = _camera.position.lerp(_target_cam_pos, minf(1.0, delta * 6.0)) + shake_off

	_update_fx(delta)
	_update_hud()
	if _foul_notice_timer > 0.0:
		_foul_notice_timer = maxf(0.0, _foul_notice_timer - delta)
	if _ref_top != null:
		_ref_top.tick(delta, _ball.global_position.x)
	if _ref_bottom != null:
		_ref_bottom.tick(delta, _ball.global_position.x)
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
					_foul_give_ball_to.facing = Vector2(_get_attack_dir(_foul_award_team), 0)
					_ball.global_position = _foul_give_ball_to.global_position + _foul_give_ball_to.facing * 21.0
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
				_spawn_burst(_ball.global_position, _tex_star, 22, GameConstants.GOLD, 300.0, 0.095)
				_spawn_burst(_ball.global_position, _tex_splash, 26, Color(0.85, 0.98, 1.0), 340.0, 0.11)
			_ball.velocity *= pow(0.06, delta)
			_ball.global_position += _ball.velocity * delta
			_ball.tick_visual(delta)
			for p in _players:
				p.tick_visual(delta, false)
			if _state_timer <= 0.0:
				if _overtime:
					_set_state(GameState.GAME_OVER)
				else:
					_reset_after_goal_positions(1 - _last_scorer)
					_banner_text = "RIPRESA!"
					_banner_sub = "%d - %d" % [_score_blue, _score_red]
					_banner_color = GameConstants.BLUE_GLOW if _last_scorer == 0 else GameConstants.RED_GLOW
					_set_state(GameState.PLAYING)
		GameState.PLAYING:
			_tick_playing(delta)
		GameState.GAME_OVER:
			_ball.tick_visual(delta)
			for p in _players:
				p.tick_visual(delta, false)

func _tick_free_throw(delta: float) -> void:
	var taker := _foul_give_ball_to
	if taker == null or taker.is_excluded or taker.is_fouled_out:
		_pool.highlight_2m_side = 0
		_pool.highlight_5m_side = 0
		_set_state(GameState.PLAYING)
		return

	# Il battitore puo orientarsi con le frecce prima di battere la punizione
	if _foul_award_team == 0:
		var aim_dir := Vector2.ZERO
		if Input.is_key_pressed(KEY_LEFT):
			aim_dir.x -= 1.0
		if Input.is_key_pressed(KEY_RIGHT):
			aim_dir.x += 1.0
		if Input.is_key_pressed(KEY_UP):
			aim_dir.y -= 1.0
		if Input.is_key_pressed(KEY_DOWN):
			aim_dir.y += 1.0
		if aim_dir != Vector2.ZERO:
			taker.facing = taker.facing.lerp(aim_dir.normalized(), minf(1.0, delta * 14.0)).normalized()
	else:
		# L'IA batte la punizione / tiro libero / rimessa laterale dopo un breve istante
		_state_timer += delta
		var mate := _find_best_pass_target(taker)
		if _foul_can_shoot_direct and randf() < 0.55:
			taker.facing = _get_aim_towards_goal(taker, _foul_award_team)
		elif mate != null:
			taker.facing = (mate.global_position - taker.global_position).normalized()
		if _state_timer > 0.95:
			_pool.highlight_2m_side = 0
			_pool.highlight_5m_side = 0
			var dir := taker.facing.normalized()
			if _foul_can_shoot_direct and (mate == null or randf() < 0.55):
				dir = _get_aim_towards_goal(taker, _foul_award_team)
				_release_ball_with_velocity(taker, dir * 780.0, 210.0)
				_audio.play("shoot", -2.0, 1.05)
			elif mate != null:
				dir = (mate.global_position - taker.global_position).normalized()
				_release_ball_with_velocity(taker, dir * 560.0, 150.0)
				_audio.play("pass", -3.0, 1.05)
			else:
				dir = Vector2(_get_attack_dir(_foul_award_team), 0)
				_release_ball_with_velocity(taker, dir * 560.0, 160.0)
				_audio.play("pass", -3.0, 1.0)
			taker.throw_anim = 1.0
			_set_state(GameState.PLAYING)
			return

	_ball.global_position = taker.global_position + taker.facing.normalized() * 21.0
	_ball.tick_visual(delta)
	for p in _players:
		p.tick_visual(delta, false)

func _tick_swim_off(delta: float) -> void:
	_state_timer -= delta
	_update_human_player(delta)
	for p in _players:
		if p != _active_player and p.role == "FIELD" and not p.is_excluded and not p.is_fouled_out:
			var d_vec := (_ball.global_position - p.global_position).normalized()
			p.facing = p.facing.lerp(d_vec, minf(1.0, delta * 10.0)).normalized()
			var spd := 275.0 if p.team == 0 else 260.0 * float(GameConstants.DIFFICULTIES[_difficulty_idx]["speed"])
			p.velocity = p.velocity.lerp(d_vec * spd, minf(1.0, delta * 8.0))
		p.global_position += p.velocity * delta
		_clamp_player_to_pool(p)
		p.tick_visual(delta, false)

		if p.role == "FIELD" and p.global_position.distance_to(_ball.global_position) < 34.0:
			p.has_ball = true
			_ball.holder = p
			_ball.last_team = p.team
			_possession_team = p.team
			_shot_clock = GameConstants.SHOT_CLOCK_DURATION
			if p.team == 0:
				_select_player(p)
			_audio.play("splash", -2.0, 1.1)
			_spawn_burst(_ball.global_position, _tex_splash, 12, Color(0.9, 0.99, 1.0), 190.0, 0.07)
			_set_state(GameState.PLAYING)
			return

	_ball.tick_visual(delta)
	if _state_timer <= 0.0:
		_set_state(GameState.PLAYING)

func _tick_penalty_shot(delta: float) -> void:
	var gk_team := 1 - _penalty_team
	var gk := (_red_team[0] if gk_team == 1 else _blue_team[0])
	var shooter := _penalty_shooter

	# Portiere oscilla leggermente sulla linea
	var target_y := clampf(GameConstants.POOL_CENTER.y + sin(_time * 4.5) * 62.0, GameConstants.GOAL_TOP + 22.0, GameConstants.GOAL_BOTTOM - 22.0)
	gk.global_position.y = lerpf(gk.global_position.y, target_y, minf(1.0, delta * 5.0))
	gk.tick_visual(delta, false)

	if shooter != null:
		if _penalty_team == 0:
			if _use_mouse_aim:
				shooter.facing = (_last_mouse_world - shooter.global_position).normalized()
			else:
				var dy := 0.0
				if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
					dy -= 1.0
				if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
					dy += 1.0
				var aim := Vector2(_get_attack_dir(0), dy * 0.55).normalized()
				shooter.facing = aim
			if _charging_shot:
				_shot_charge = minf(1.0, _shot_charge + delta * 1.45)
				shooter.charge_ratio = _shot_charge
		else:
			_state_timer += delta
			if _state_timer > 0.9:
				var aim_y := randf_range(GameConstants.GOAL_TOP + 20.0, GameConstants.GOAL_BOTTOM - 20.0)
				var aim := (Vector2(_get_enemy_goal_x(1), aim_y) - shooter.global_position).normalized()
				_release_ball_with_velocity(shooter, aim * 800.0, 170.0)
				shooter.throw_anim = 1.0
				_audio.play("shoot", -1.0, 1.1)
				_set_state(GameState.PLAYING)
				return
		shooter.tick_visual(delta, false)

	if _ball.holder != null:
		_ball.global_position = _ball.holder.global_position + _ball.holder.facing * 21.0
	_ball.tick_visual(delta)

	for p in _players:
		if p != gk and p != shooter:
			p.tick_visual(delta, false)

func _tick_playing(delta: float) -> void:
	# Clock di quarto
	if not _overtime:
		_quarter_time = maxf(0.0, _quarter_time - delta)
		if _quarter_time <= 0.0:
			_advance_quarter()
			return

	# Cronometro dei 30 secondi (Shot Clock)
	if _possession_team != -1:
		_shot_clock = maxf(0.0, _shot_clock - delta)
		if _shot_clock <= 0.0:
			_call_shot_clock_violation()
			return

	# Aggiornamento espulsioni 20s nei pozzetti
	_update_exclusions(delta)

	# Ricarica SPIRITO
	var diff_mult: float = float(GameConstants.DIFFICULTIES[_difficulty_idx]["special_rate"])
	_spirit_blue = minf(100.0, _spirit_blue + delta * (7.2 if _possession_team == 0 else 4.0))
	_spirit_red = minf(100.0, _spirit_red + delta * (6.5 if _possession_team == 1 else 3.6) * diff_mult)

	# Auto-selezione quando un compagno blu riceve palla
	if _ball.holder != null and _ball.holder.team == 0 and _ball.holder.role == "FIELD":
		if _active_player != _ball.holder:
			_select_player(_ball.holder)
	elif _active_player != null and (_active_player.is_excluded or _active_player.is_fouled_out):
		_select_best_available_blue()

	# Carica tiro giocatore
	if _charging_shot:
		if _ball.holder == null or _ball.holder.team != 0:
			_charging_shot = false
			_shot_charge = 0.0
		else:
			_shot_charge = minf(1.0, _shot_charge + delta * 1.48)
			_ball.holder.charge_ratio = _shot_charge
	else:
		for p in _blue_team:
			p.charge_ratio = 0.0

	_update_human_player(delta)
	_pass_target = _find_best_pass_target(_active_player) if (_ball.holder == _active_player) else null

	for p in _players:
		if p != _active_player and not p.is_excluded and not p.is_fouled_out:
			_update_ai_player(p, delta)

	# Fisica acqua + stamina + spruzzi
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
			var rec := 16.0 if p.velocity.length() < 90.0 else 8.5
			p.stamina = minf(100.0, p.stamina + delta * rec)

		p.global_position += p.velocity * delta
		_clamp_player_to_pool(p)

		if p.velocity.length() > 140.0 and randf() < delta * 10.0:
			_spawn_single_fx(p.global_position - p.facing * 14.0, -p.facing * 45.0, _tex_splash, Color(0.88, 0.98, 1.0, 0.55), 0.34, 0.045)

		p.tick_visual(delta, (p.team == 0 and _spirit_blue >= 50.0) or (p.team == 1 and _spirit_red >= 100.0))

	# Regola del fuorigioco sui 2 metri!
	_check_2m_offside(delta)

	_resolve_player_collisions()
	_update_ball(delta)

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
	_blue_man_up = 0
	_red_man_up = 0
	var b_idx := 0
	var r_idx := 0
	for p in _players:
		if p.is_excluded:
			if not p.is_fouled_out:
				p.exclusion_timer -= delta
				if p.exclusion_timer <= 0.0:
					p.is_excluded = false
					p.exclusion_timer = 0.0
					p.global_position = Vector2(
						GameConstants.BLUE_EXCLUSION_BOX.get_center().x if p.team == 0 else GameConstants.RED_EXCLUSION_BOX.get_center().x,
						GameConstants.POOL_TOP + 34.0
					)
					p.show_emote("happy", 0.6)
					_audio.play("select", -5.0, 1.2)
			var box := GameConstants.BLUE_EXCLUSION_BOX if p.team == 0 else GameConstants.RED_EXCLUSION_BOX
			var slot := b_idx if p.team == 0 else r_idx
			p.global_position = Vector2(box.position.x + 28.0 + slot * 32.0, box.get_center().y)
			p.velocity = Vector2.ZERO
			if p.team == 0:
				b_idx += 1
			else:
				r_idx += 1
		else:
			if p.team == 0:
				_blue_man_up += 1
			else:
				_red_man_up += 1

func _check_2m_offside(delta: float) -> void:
	_pool.highlight_2m_side = 0
	for p in _players:
		p.is_offside_warn = false
		if p.role == "GK" or p.is_excluded or p.is_fouled_out or p.has_ball:
			p.offside_timer = maxf(0.0, p.offside_timer - delta * 2.0)
			continue
		var enemy_gx := _get_enemy_goal_x(p.team)
		var dist_to_goal := absf(p.global_position.x - enemy_gx)
		var ball_dist_to_goal := absf(_ball.global_position.x - enemy_gx)
		if dist_to_goal < GameConstants.TWO_M_DIST and ball_dist_to_goal > GameConstants.TWO_M_DIST + 14.0:
			p.is_offside_warn = true
			p.offside_timer += delta
			_pool.highlight_2m_side = -_get_goal_side(p.team)
			if p.offside_timer >= GameConstants.OFFSIDE_2M_GRACE:
				p.offside_timer = 0.0
				_call_foul(1 - p.team, p.global_position, "FUORIGIOCO 2M!", "PALLA AGLI AVVERSARI", false, p)
				return
		else:
			p.offside_timer = maxf(0.0, p.offside_timer - delta * 2.5)

func _call_shot_clock_violation() -> void:
	var award := 1 - _possession_team
	_call_foul(award, _ball.global_position, "30 SECONDI!", "TEMPO SCADUTO - PALLA PERSA", false, null)

func _call_foul(award_team: int, pos: Vector2, title: String, sub: String, is_exclusion: bool, culprit: PlayerEntity) -> void:
	_audio.play("whistle", -1.0, 1.05 if not is_exclusion else 1.38)
	_charging_shot = false
	_shot_charge = 0.0
	_ball.holder = null
	_ball.velocity = Vector2.ZERO
	_ball.is_special = false
	for p in _players:
		p.has_ball = false
		p.velocity = Vector2.ZERO
		p.charge_ratio = 0.0

	_foul_award_team = award_team
	_foul_pos = pos
	_foul_is_sideline = (title == "FALLO LATERALE!")
	_foul_notice = ""
	_foul_notice_timer = 0.0
	var enemy_gx := _get_enemy_goal_x(award_team)
	var dist_to_goal := absf(pos.x - enemy_gx)
	# Regola reale: tiro libero diretto consentito SOLO su fallo fuori dai 5m (non da rimessa laterale/angolo)
	_foul_can_shoot_direct = (not _foul_is_sideline) and (title != "ANGOLO!") and (dist_to_goal >= GameConstants.FIVE_M_DIST)
	if _foul_can_shoot_direct:
		_pool.highlight_5m_side = -_get_goal_side(award_team)
	_banner_text = title
	_banner_sub = sub
	if _foul_can_shoot_direct and not is_exclusion:
		_banner_sub = "TIRO LIBERO DIRETTO CONSENTITO (OLTRE 5m)!"
	_banner_color = GameConstants.GOLD if (is_exclusion or _foul_can_shoot_direct) else (GameConstants.BLUE_GLOW if award_team == 0 else GameConstants.RED_GLOW)

	if culprit != null:
		if culprit.team == 0:
			_team_fouls_blue += 1
		else:
			_team_fouls_red += 1
		if is_exclusion:
			culprit.personal_fouls += 1
			culprit.is_excluded = true
			var red := culprit.personal_fouls >= GameConstants.MAX_PERSONAL_FOULS
			culprit.is_fouled_out = red
			culprit.exclusion_timer = 999.0 if red else GameConstants.EXCLUSION_DURATION
			culprit.show_card(red, 2.0)
			if _ref_top != null:
				_ref_top.signal_foul(2 if red else 1)
			if _ref_bottom != null:
				_ref_bottom.signal_foul(2 if red else 1)
			if culprit == _active_player:
				_select_best_available_blue()
		else:
			if _ref_top != null:
				_ref_top.signal_foul(0)
			if _ref_bottom != null:
				_ref_bottom.signal_foul(0)
	else:
		if _ref_top != null:
			_ref_top.signal_foul(0)
		if _ref_bottom != null:
			_ref_bottom.signal_foul(0)

	# Allontana leggermente i difensori per la punizione regolare
	var award_list := _blue_team if award_team == 0 else _red_team
	var taker := _get_active_field_player(award_list)
	if taker != null:
		var clamped_y := GameConstants.POOL_TOP + 26.0 if (_foul_is_sideline and pos.y < GameConstants.POOL_CENTER.y) else (GameConstants.POOL_BOTTOM - 26.0 if _foul_is_sideline else clampf(pos.y, GameConstants.POOL_TOP + 48.0, GameConstants.POOL_BOTTOM - 48.0))
		taker.global_position = Vector2(
			clampf(pos.x, GameConstants.POOL_LEFT + 56.0, GameConstants.POOL_RIGHT - 56.0),
			clamped_y
		)
	_foul_give_ball_to = taker
	_ball.global_position = taker.global_position + Vector2(_get_attack_dir(award_team) * 20.0, 0)

	for p in _players:
		if p.team != award_team and p.role == "FIELD" and not p.is_excluded:
			var d := p.global_position.distance_to(taker.global_position)
			if d < 92.0:
				var push := (p.global_position - taker.global_position).normalized()
				if push == Vector2.ZERO:
					push = Vector2(-_get_attack_dir(award_team), 0)
				p.global_position = taker.global_position + push * 98.0
				_clamp_player_to_pool(p)

	_set_state(GameState.FOUL_PAUSE)

func _award_penalty(award_team: int, culprit: PlayerEntity) -> void:
	_audio.play("whistle", -0.5, 1.45)
	_charging_shot = false
	_shot_charge = 0.0
	_ball.holder = null
	_ball.velocity = Vector2.ZERO
	_ball.is_special = false
	for p in _players:
		p.has_ball = false
		p.velocity = Vector2.ZERO
		p.charge_ratio = 0.0

	if culprit != null:
		culprit.personal_fouls += 1
		var is_red := culprit.personal_fouls >= GameConstants.MAX_PERSONAL_FOULS
		culprit.show_card(is_red, 1.8)
		if _ref_top != null:
			_ref_top.signal_foul(2 if is_red else 1)
		if _ref_bottom != null:
			_ref_bottom.signal_foul(2 if is_red else 1)
		if culprit.team == 0:
			_team_fouls_blue += 1
		else:
			_team_fouls_red += 1

	_penalty_team = award_team
	_pool.highlight_5m_side = -_get_goal_side(award_team)
	var enemy_gx := _get_enemy_goal_x(award_team)
	var dir_to_goal := _get_attack_dir(award_team)
	var pen_x := enemy_gx - dir_to_goal * GameConstants.FIVE_M_DIST

	var list := _blue_team if award_team == 0 else _red_team
	var shooter := _get_active_field_player(list)
	_penalty_shooter = shooter
	shooter.global_position = Vector2(pen_x, GameConstants.POOL_CENTER.y)
	shooter.facing = Vector2(dir_to_goal, 0)
	shooter.has_ball = true
	_ball.holder = shooter
	_ball.last_team = award_team
	_possession_team = award_team
	if award_team == 0:
		_select_player(shooter)

	var gk := (_red_team[0] if award_team == 0 else _blue_team[0])
	gk.global_position = Vector2(enemy_gx - dir_to_goal * 36.0, GameConstants.POOL_CENTER.y)
	gk.facing = Vector2(-dir_to_goal, 0)

	# Tutti gli altri giocatori arretrano dietro la linea dei 5m!
	var idx := 0
	for p in _players:
		if p != shooter and p != gk and not p.is_excluded and not p.is_fouled_out:
			var behind_x := pen_x - dir_to_goal * (95.0 + (idx % 2) * 58.0)
			var y_slot := 200.0 + (idx * 68.0)
			p.global_position = Vector2(behind_x, clampf(y_slot, GameConstants.POOL_TOP + 55.0, GameConstants.POOL_BOTTOM - 55.0))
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

	var input_dir := Vector2.ZERO
	if Input.is_key_pressed(KEY_LEFT):
		input_dir.x -= 1.0
	if Input.is_key_pressed(KEY_RIGHT):
		input_dir.x += 1.0
	if Input.is_key_pressed(KEY_UP):
		input_dir.y -= 1.0
	if Input.is_key_pressed(KEY_DOWN):
		input_dir.y += 1.0

	if input_dir.length_squared() > 0.0:
		input_dir = input_dir.normalized()
		p.facing = p.facing.lerp(input_dir, minf(1.0, delta * 15.0)).normalized()

	var max_spd := 252.0
	if p.has_ball:
		max_spd = 216.0 if not _charging_shot else 118.0
	if p.stamina < 15.0:
		max_spd *= 0.80
	if p.dash_timer > 0.0:
		max_spd = 410.0

	var target_vel := input_dir * max_spd
	# Inerzia realistica in acqua (accelerazione piu dolce e scivolamento morbido)
	var accel := 8.5 if input_dir != Vector2.ZERO else 4.8
	p.velocity = p.velocity.lerp(target_vel, minf(1.0, delta * accel))

func _handle_cross() -> void:
	if _ball.holder == null or _ball.holder.team != 0:
		return
	var passer := _ball.holder
	var enemy_gx := _get_enemy_goal_x(0)
	var att_dir := _get_attack_dir(0)
	# Trova il compagno piu avanzato per il cross in area, oppure crossa davanti alla porta
	var best_mate: PlayerEntity = null
	var best_progress := -INF
	for m in _blue_team:
		if m == passer or m.role == "GK" or m.is_excluded or m.is_fouled_out:
			continue
		var prog := (m.global_position.x - passer.global_position.x) * att_dir
		if prog > best_progress:
			best_progress = prog
			best_mate = m

	var target_pos := Vector2(enemy_gx - att_dir * 120.0, GameConstants.POOL_CENTER.y + randf_range(-55.0, 55.0))
	if best_mate != null and best_progress > -40.0:
		target_pos = best_mate.global_position + Vector2(att_dir * 45.0, 0)

	var diff := target_pos - passer.global_position
	var dist := maxf(80.0, diff.length())
	var dir := diff.normalized()
	_release_ball_with_velocity(passer, dir * clampf(380.0 + dist * 0.55, 420.0, 680.0), 360.0)
	passer.facing = dir
	passer.throw_anim = 1.0
	_shot_clock = GameConstants.SHOT_CLOCK_DURATION
	_audio.play("pass", -2.0, 0.85)
	_spawn_burst(passer.global_position + dir * 14.0, _tex_splash, 9, Color(0.92, 0.99, 1.0), 170.0, 0.065)
	if best_mate != null:
		_select_player(best_mate)

func _handle_heavy_foul() -> void:
	if _active_player == null or _active_player.is_excluded or _active_player.is_fouled_out:
		return
	var p := _active_player
	# Se si ha la palla, Q non fa fallo (ricorda di usare Spazio/E per lo speciale se pronto)
	if _ball.holder != null and _ball.holder.team == 0:
		return
	# Trova l'avversario piu vicino (priorita al portatore di palla)
	var victim: PlayerEntity = null
	if _ball.holder != null and _ball.holder.team == 1:
		victim = _ball.holder
	else:
		var best_d := INF
		for r in _red_team:
			if r.role == "GK" or r.is_excluded or r.is_fouled_out:
				continue
			var d := p.global_position.distance_to(r.global_position)
			if d < best_d:
				best_d = d
				victim = r
	if victim == null:
		return
	var dist := p.global_position.distance_to(victim.global_position)
	var dir := (victim.global_position - p.global_position).normalized()
	p.facing = dir
	p.dash_timer = 0.25
	p.tackle_timer = 0.28
	p.velocity = dir * 500.0
	p.show_emote("angry", 0.9)
	_spawn_burst(p.global_position, _tex_spark, 10, GameConstants.RED_GLOW, 210.0, 0.07)

	# Se abbastanza vicino, scatta immediatamente il Fallo Grave (Espulsione 20s o Rigore 5m)!
	if dist < 210.0:
		var in_5m := absf(victim.global_position.x - _get_enemy_goal_x(victim.team)) < GameConstants.FIVE_M_DIST
		_shake = 12.0
		if in_5m and victim.has_ball:
			_award_penalty(victim.team, p)
		else:
			_call_foul(victim.team, victim.global_position, "ESPULSIONE 20s!", "FALLO GRAVE - PUNIZIONE", true, p)
	else:
		_audio.play("tackle", -3.0, 0.8)

func _handle_dash() -> void:
	if _active_player == null or _active_player.stun_timer > 0.0 or _active_player.dash_cooldown > 0.0 or _active_player.stamina < 20.0:
		return
	var p := _active_player
	var dir := p.facing.normalized()
	p.dash_timer = 0.26
	p.dash_cooldown = 0.65
	p.velocity = dir * 455.0
	_audio.play("dash", -5.0, randf_range(0.95, 1.12))
	_spawn_burst(p.global_position - dir * 10.0, _tex_splash, 7, Color(0.9, 0.99, 1.0), 140.0, 0.065)

func _handle_tackle() -> void:
	if _active_player == null or _active_player.stun_timer > 0.0 or _active_player.dash_cooldown > 0.0:
		return
	var p := _active_player
	var dir := (_last_mouse_world - p.global_position).normalized() if _use_mouse_aim else p.facing.normalized()
	p.facing = dir
	p.dash_timer = 0.22
	p.dash_cooldown = 0.62
	p.tackle_timer = 0.22
	p.velocity = dir * 465.0
	_audio.play("tackle", -4.0, randf_range(0.95, 1.15))
	p.show_emote("angry", 0.45)
	_spawn_burst(p.global_position - dir * 10.0, _tex_splash, 8, Color(0.9, 0.99, 1.0), 150.0, 0.065)

func _handle_pass_or_switch() -> void:
	if _active_player == null:
		return
	if _ball.holder != null and _ball.holder.team == 0:
		var passer := _ball.holder
		var target := _find_best_pass_target(passer)
		if target != null:
			var to_t := target.global_position - passer.global_position
			var dist := to_t.length()
			var dir := to_t.normalized() if dist > 1.0 else passer.facing
			_release_ball_with_velocity(passer, dir * clampf(430.0 + dist * 0.48, 430.0, 700.0), 145.0)
			passer.facing = dir
			passer.throw_anim = 1.0
			_audio.play("pass", -3.0, randf_range(0.95, 1.12))
			_spirit_blue = minf(100.0, _spirit_blue + 5.0)
			_select_player(target)
	else:
		var best: PlayerEntity = null
		var best_d := INF
		for p in _blue_team:
			if p.role == "GK" or p == _active_player or p.is_excluded or p.is_fouled_out:
				continue
			var d := p.global_position.distance_to(_ball.global_position)
			if d < best_d:
				best_d = d
				best = p
		if best != null:
			_select_player(best)
			_audio.play("click", -6.0, 1.2)

func _find_best_pass_target(passer: PlayerEntity) -> PlayerEntity:
	if passer == null:
		return null
	var mates := _blue_team if passer.team == 0 else _red_team
	var aim_dir := (_last_mouse_world - passer.global_position).normalized() if (passer.team == 0 and _use_mouse_aim) else passer.facing
	var best: PlayerEntity = null
	var best_score := -INF
	for m in mates:
		if m == passer or m.role == "GK" or m.is_excluded or m.is_fouled_out:
			continue
		var diff := m.global_position - passer.global_position
		var dist := diff.length()
		if dist < 24.0:
			continue
		var dir := diff / dist
		var align := aim_dir.dot(dir)
		var score := align * 2.5 - dist * 0.0016
		if score > best_score:
			best_score = score
			best = m
	return best

func _release_shot() -> void:
	_charging_shot = false
	var p := _ball.holder
	if p == null or p.team != 0:
		_shot_charge = 0.0
		return
	var power := lerpf(500.0, 860.0, _shot_charge)
	var arc := lerpf(145.0, 290.0, _shot_charge)
	var aim: Vector2
	if _use_mouse_aim:
		var tm := _last_mouse_world - p.global_position
		aim = tm.normalized() if tm.length() > 10.0 else p.facing.normalized()
	else:
		aim = _get_aim_towards_goal(p, 0)
	_release_ball_with_velocity(p, aim * power, arc)
	p.facing = aim
	p.throw_anim = 1.0
	p.charge_ratio = 0.0
	_shot_charge = 0.0
	_shot_clock = GameConstants.SHOT_CLOCK_DURATION # Reset shot clock al tiro!
	_audio.play("shoot", -2.0, lerpf(0.95, 1.35, power / 860.0))
	_spawn_burst(p.global_position + aim * 16.0, _tex_splash, 10, Color(0.92, 0.99, 1.0), 190.0, 0.065)
	_shake = maxf(_shake, lerpf(3.0, 8.5, power / 860.0))
	if _state == GameState.PENALTY_SHOT:
		_pool.highlight_5m_side = 0
		_set_state(GameState.PLAYING)

func _try_player_special() -> void:
	if _ball.holder == null or _ball.holder.team != 0:
		return
	if _spirit_blue < 50.0:
		_audio.play("hit", -5.0, 1.1)
		_ball.holder.show_emote("drop", 0.5)
		return
	_spirit_blue = maxf(0.0, _spirit_blue - 50.0)
	_trigger_special_cutin(_ball.holder, 0)

func _trigger_special_cutin(shooter: PlayerEntity, team: int) -> void:
	_charging_shot = false
	_shot_charge = 0.0
	shooter.charge_ratio = 0.0
	_cutin_shooter = shooter
	_cutin_team = team
	_cutin_dir = _get_aim_towards_goal(shooter, team)
	shooter.facing = _cutin_dir
	shooter.show_emote("exclamations", 0.9)
	_shake = 14.0
	_set_state(GameState.SPECIAL_CUTIN)

func _execute_special_shot() -> void:
	if _cutin_shooter == null:
		return
	var p := _cutin_shooter
	if _ball.holder == p:
		_release_ball_with_velocity(p, _cutin_dir * 1080.0, 260.0)
	else:
		_ball.velocity = _cutin_dir * 1080.0
		_ball.height_vel = 260.0
	_ball.activate_special(_cutin_team, 1.75)
	_ball.last_team = _cutin_team
	_shot_clock = GameConstants.SHOT_CLOCK_DURATION
	p.throw_anim = 1.0
	_hitstop = 0.05
	_shake = 18.0
	_audio.play("shoot", 0.0, 0.72)
	var col := GameConstants.BLUE_GLOW if _cutin_team == 0 else GameConstants.RED_GLOW
	_spawn_burst(p.global_position + _cutin_dir * 18.0, _tex_spark, 16, col, 340.0, 0.09)
	_spawn_burst(p.global_position, _tex_flare, 4, Color.WHITE, 80.0, 0.24)

func _get_aim_towards_goal(p: PlayerEntity, team: int) -> Vector2:
	var goal_x := _get_enemy_goal_x(team)
	var goal_y := clampf(GameConstants.POOL_CENTER.y + p.facing.y * 65.0, GameConstants.GOAL_TOP + 22.0, GameConstants.GOAL_BOTTOM - 22.0)
	var to_goal := (Vector2(goal_x, goal_y) - p.global_position).normalized()
	return p.facing.lerp(to_goal, 0.65).normalized()

func _release_ball_with_velocity(p: PlayerEntity, vel: Vector2, arc: float) -> void:
	p.has_ball = false
	p.pickup_cooldown = 0.34
	_ball.holder = null
	_ball.last_team = p.team
	_ball.global_position = p.global_position + vel.normalized() * 26.0
	_ball.velocity = vel
	_ball.height = 10.0
	_ball.height_vel = arc

func _update_ai_player(p: PlayerEntity, delta: float) -> void:
	if p.stun_timer > 0.0:
		p.velocity *= pow(0.08, delta)
		return

	var diff: Dictionary = GameConstants.DIFFICULTIES[_difficulty_idx]
	var spd_mult: float = 1.0 if p.team == 0 else float(diff["speed"])

	if p.role == "GK":
		var gx := _get_own_goal_x(p.team) + _get_attack_dir(p.team) * 48.0
		var target_y := clampf(_ball.global_position.y, GameConstants.GOAL_TOP + 18.0, GameConstants.GOAL_BOTTOM - 18.0)
		var target := Vector2(gx, target_y)
		if p.has_ball:
			var out_dir := Vector2(_get_attack_dir(p.team), 0)
			var mate := _find_best_pass_target(p)
			if mate != null:
				out_dir = (mate.global_position - p.global_position).normalized()
			_release_ball_with_velocity(p, out_dir * 540.0, 210.0)
			p.throw_anim = 1.0
			_shot_clock = GameConstants.SHOT_CLOCK_DURATION
			_audio.play("pass", -4.0, 1.05)
			return
		var to_t := target - p.global_position
		var gk_spd := 228.0 * spd_mult
		p.velocity = p.velocity.lerp(to_t.limit_length(1.0) * minf(gk_spd, to_t.length() * 6.0), minf(1.0, delta * 9.0))
		p.facing = Vector2(_get_attack_dir(p.team), 0).lerp((_ball.global_position - p.global_position).normalized(), 0.45).normalized()
		return

	var enemy_goal := Vector2(_get_enemy_goal_x(p.team), GameConstants.POOL_CENTER.y)
	var own_goal := Vector2(_get_own_goal_x(p.team), GameConstants.POOL_CENTER.y)
	var move_target := p.home_pos

	if p.has_ball:
		var dist_goal := p.global_position.distance_to(enemy_goal)
		var dir_g := (enemy_goal - p.global_position).normalized()
		p.facing = p.facing.lerp(dir_g, minf(1.0, delta * 10.0)).normalized()
		p.velocity = p.velocity.lerp(dir_g * 195.0 * spd_mult, minf(1.0, delta * 7.5))

		if p.team == 1 and _spirit_red >= 100.0 and dist_goal < 520.0 and randf() < delta * 1.4:
			_spirit_red = 0.0
			_trigger_special_cutin(p, 1)
			return

		if dist_goal < 325.0 and randf() < delta * (1.8 * float(diff["aggro"])):
			var aim := _get_aim_towards_goal(p, p.team)
			_release_ball_with_velocity(p, aim * randf_range(580.0, 760.0), randf_range(160.0, 260.0))
			p.throw_anim = 1.0
			_shot_clock = GameConstants.SHOT_CLOCK_DURATION
			_audio.play("shoot", -3.0, randf_range(0.9, 1.15))
			return
	else:
		var team_list := _blue_team if p.team == 0 else _red_team
		var closest: PlayerEntity = null
		var closest_d := INF
		for m in team_list:
			if m.role == "GK" or m.is_excluded or m.is_fouled_out:
				continue
			var d := m.global_position.distance_to(_ball.global_position)
			if d < closest_d:
				closest_d = d
				closest = m

		if p == closest and (_ball.holder == null or _ball.holder.team != p.team):
			move_target = _ball.global_position
		elif _ball.holder != null and _ball.holder.team == p.team:
			# Si smarca evitando il fuorigioco dei 2m!
			var push_x := _get_attack_dir(p.team) * 210.0
			var enemy_gx := _get_enemy_goal_x(p.team)
			var tx := p.home_pos.x + push_x
			if absf(tx - enemy_gx) < GameConstants.TWO_M_DIST + 26.0:
				tx = enemy_gx - _get_attack_dir(p.team) * (GameConstants.TWO_M_DIST + 34.0)
			move_target = Vector2(
				clampf(tx, GameConstants.POOL_LEFT + 115.0, GameConstants.POOL_RIGHT - 115.0),
				clampf(p.home_pos.y + sin(_time * 1.6 + p.number) * 55.0, GameConstants.POOL_TOP + 60.0, GameConstants.POOL_BOTTOM - 60.0)
			)
		else:
			move_target = p.home_pos.lerp(_ball.global_position, 0.34).lerp(own_goal, 0.14)

		var to_m := move_target - p.global_position
		var dir := to_m.normalized() if to_m.length() > 6.0 else Vector2.ZERO
		if dir != Vector2.ZERO:
			p.facing = p.facing.lerp(dir, minf(1.0, delta * 8.0)).normalized()
		var ai_spd := 208.0 * spd_mult
		p.velocity = p.velocity.lerp(dir * minf(ai_spd, to_m.length() * 4.0), minf(1.0, delta * 7.0))

func _clamp_player_to_pool(p: PlayerEntity) -> void:
	var pad := GameConstants.PLAYER_RADIUS + 4.0
	p.global_position.x = clampf(p.global_position.x, GameConstants.POOL_LEFT + pad, GameConstants.POOL_RIGHT - pad)
	p.global_position.y = clampf(p.global_position.y, GameConstants.POOL_TOP + pad, GameConstants.POOL_BOTTOM - pad)

func _resolve_player_collisions() -> void:
	for i in range(_players.size()):
		var a := _players[i]
		if a.is_excluded or a.is_fouled_out:
			continue
		for j in range(i + 1, _players.size()):
			var b := _players[j]
			if b.is_excluded or b.is_fouled_out:
				continue
			var diff := b.global_position - a.global_position
			var dist := diff.length()
			var min_d := GameConstants.PLAYER_RADIUS * 1.85
			if dist > 0.001 and dist < min_d:
				var n := diff / dist
				var push := (min_d - dist) * 0.5
				a.global_position -= n * push
				b.global_position += n * push

				if a.team != b.team:
					if a.tackle_timer > 0.0 and b.has_ball and b.stun_timer <= 0.0:
						_handle_tackle_contact(a, b, n)
					elif b.tackle_timer > 0.0 and a.has_ball and a.stun_timer <= 0.0:
						_handle_tackle_contact(b, a, -n)

func _handle_tackle_contact(attacker: PlayerEntity, victim: PlayerEntity, dir: Vector2) -> void:
	# Regola reale: contrasto da dietro o durante il tiro -> FALLO / ESPULSIONE / RIGORE 5M!
	var from_behind := victim.facing.dot(dir) > 0.35
	var in_5m := absf(victim.global_position.x - _get_enemy_goal_x(victim.team)) < GameConstants.FIVE_M_DIST
	var foul_chance := 0.22
	if from_behind:
		foul_chance = 0.65
	elif victim.charge_ratio > 0.25:
		foul_chance = 0.55

	if randf() < foul_chance:
		if in_5m and victim.charge_ratio > 0.15:
			_award_penalty(victim.team, attacker)
		elif from_behind:
			_call_foul(victim.team, victim.global_position, "ESPULSIONE 20s!", "FALLO GRAVE DA DIETRO", true, attacker)
		else:
			_call_foul(victim.team, victim.global_position, "FALLO!", "PUNIZIONE", false, attacker)
		return

	# Recupero palla pulito!
	victim.has_ball = false
	victim.stun_timer = 0.62
	victim.pickup_cooldown = 0.80
	victim.velocity = dir * 240.0
	victim.show_emote("drops", 0.65)

	attacker.has_ball = true
	attacker.pickup_cooldown = 0.15
	_ball.holder = attacker
	_ball.is_special = false
	_possession_team = attacker.team
	_shot_clock = GameConstants.SHOT_CLOCK_DURATION
	if attacker.team == 0:
		_spirit_blue = minf(100.0, _spirit_blue + 14.0)
	else:
		_spirit_red = minf(100.0, _spirit_red + 14.0)

	_hitstop = 0.04
	_shake = 7.5
	_audio.play("tackle", -1.0, 0.9)
	_spawn_burst(victim.global_position, _tex_splash, 12, Color(0.9, 0.99, 1.0), 210.0, 0.075)
	_spawn_burst(victim.global_position, _tex_spark, 6, GameConstants.GOLD, 180.0, 0.065)

func _update_ball(delta: float) -> void:
	if _ball.holder != null:
		var h := _ball.holder
		_ball.global_position = h.global_position + h.facing.normalized() * 21.0
		_ball.velocity = h.velocity
		_ball.tick_visual(delta)
		_last_ball_height = _ball.height
		return

	var drag := 0.56 if _ball.is_special else 0.25
	_ball.velocity *= pow(drag, delta)
	_ball.global_position += _ball.velocity * delta

	if _ball.is_special and randf() < delta * 45.0:
		var col := GameConstants.BLUE_GLOW if _ball.special_team == 0 else GameConstants.RED_GLOW
		_spawn_single_fx(_ball.global_position, Vector2(randf_range(-50, 50), randf_range(-50, 50)), _tex_spark, col, 0.28, 0.07)

	# Spruzzo realistico quando la palla cade in acqua
	if _last_ball_height > 4.0 and _ball.height <= 1.0:
		_audio.play("splash", -6.0, randf_range(0.95, 1.2))
		_spawn_burst(_ball.global_position, _tex_splash, 6, Color(0.9, 0.99, 1.0), 95.0, 0.05)
	_last_ball_height = _ball.height

	var bx := _ball.global_position.x
	var by := _ball.global_position.y
	var in_goal_y := (by > GameConstants.GOAL_TOP + 8.0 and by < GameConstants.GOAL_BOTTOM - 8.0)

	# Rimessa laterale (Fallo Laterale) quando la palla esce sulle boe sopra o sotto!
	if by < GameConstants.POOL_TOP + GameConstants.BALL_RADIUS:
		_handle_out_of_sideline(-1)
		return
	elif by > GameConstants.POOL_BOTTOM - GameConstants.BALL_RADIUS:
		_handle_out_of_sideline(1)
		return

	if bx < GameConstants.POOL_LEFT + GameConstants.BALL_RADIUS:
		if in_goal_y:
			_on_goal(1 if not _sides_swapped else 0)
			return
		# Rimessa del portiere o Calcio d'angolo!
		_handle_out_of_endline(-1)
		return
	elif bx > GameConstants.POOL_RIGHT - GameConstants.BALL_RADIUS:
		if in_goal_y:
			_on_goal(0 if not _sides_swapped else 1)
			return
		_handle_out_of_endline(1)
		return

	for p in _players:
		if p.is_excluded or p.is_fouled_out or p.pickup_cooldown > 0.0 or p.stun_timer > 0.0:
			continue
		var grab_r := GameConstants.PLAYER_RADIUS + GameConstants.BALL_RADIUS + (10.0 if p.role == "GK" else 4.0)
		var d := p.global_position.distance_to(_ball.global_position)
		if d < grab_r:
			if _ball.is_special and p.team != _ball.special_team:
				if p.role == "GK" and randf() < 0.36:
					_ball.is_special = false
					_ball.velocity = -_ball.velocity * 0.45
					p.goal_dive_timer = 0.45
					p.show_emote("exclamation", 0.7)
					_audio.play("save", 0.0, 1.1)
					_shake = 10.0
					_spawn_burst(_ball.global_position, _tex_flare, 4, Color.WHITE, 120.0, 0.16)
				else:
					p.stun_timer = 0.75
					p.velocity = _ball.velocity.normalized() * 340.0
					p.show_emote("swirl", 0.85)
					_audio.play("tackle", -2.0, 0.75)
					_spawn_burst(p.global_position, _tex_splash, 10, Color(0.9, 0.99, 1.0), 220.0, 0.075)
				continue

			p.has_ball = true
			_ball.holder = p
			_ball.is_special = false
			if _possession_team != p.team:
				_possession_team = p.team
				_shot_clock = GameConstants.SHOT_CLOCK_DURATION
			_ball.last_team = p.team
			if p.role == "GK":
				p.goal_dive_timer = 0.38
				_audio.play("save", -2.0, 1.0)
				p.show_emote("happy", 0.5)
			if p.team == 0 and p.role == "FIELD":
				_select_player(p)
			break

	_ball.tick_visual(delta)

func _handle_out_of_sideline(side_y: int) -> void:
	var last_t := _ball.last_team if (_ball.last_team == 0 or _ball.last_team == 1) else 1
	var award_team := 1 - last_t
	var edge_y := GameConstants.POOL_TOP + 26.0 if side_y < 0 else GameConstants.POOL_BOTTOM - 26.0
	var out_x := clampf(_ball.global_position.x, GameConstants.POOL_LEFT + 64.0, GameConstants.POOL_RIGHT - 64.0)
	_audio.play("splash", -4.0, 1.15)
	_spawn_burst(Vector2(out_x, edge_y), _tex_splash, 10, Color(0.9, 0.99, 1.0), 150.0, 0.065)
	var sub := "RIMESSA AZZURRI" if award_team == 0 else "RIMESSA SHARKS"
	_call_foul(award_team, Vector2(out_x, edge_y), "FALLO LATERALE!", sub, false, null)

func _handle_out_of_endline(side: int) -> void:
	var def_team := (0 if side < 0 else 1) if not _sides_swapped else (1 if side < 0 else 0)
	var att_team := 1 - def_team
	var edge_x := GameConstants.POOL_LEFT + 28.0 if side < 0 else GameConstants.POOL_RIGHT - 28.0
	if _ball.last_team == def_team:
		# Calcio d'angolo dai 2m!
		var cy := GameConstants.POOL_TOP + 34.0 if _ball.global_position.y < GameConstants.POOL_CENTER.y else GameConstants.POOL_BOTTOM - 34.0
		var corner_pos := Vector2(edge_x - side * GameConstants.TWO_M_DIST * 0.65, cy)
		_call_foul(att_team, corner_pos, "ANGOLO!", "CORNER DAI 2 METRI", false, null)
	else:
		# Rimessa dal fondo del portiere
		var gk := _blue_team[0] if def_team == 0 else _red_team[0]
		_ball.global_position = gk.global_position
		_ball.velocity = Vector2.ZERO
		_ball.is_special = false
		_ball.holder = gk
		gk.has_ball = true
		_possession_team = def_team
		_shot_clock = GameConstants.SHOT_CLOCK_DURATION
		_audio.play("whistle", -4.0, 1.15)

func _on_goal(scoring_team: int) -> void:
	_last_scorer = scoring_team
	if scoring_team == 0:
		_score_blue += 1
		_banner_text = "GOOOAL!!"
		_banner_sub = "AZZURRI WAVE!"
		_banner_color = GameConstants.BLUE_GLOW
	else:
		_score_red += 1
		_banner_text = "GOOOAL!!"
		_banner_sub = "CRIMSON SHARKS!"
		_banner_color = GameConstants.RED_GLOW

	var net_side := -_get_goal_side(1 - scoring_team)
	_pool.trigger_net_ripple(net_side)
	if _ref_top != null:
		_ref_top.signal_goal()
	if _ref_bottom != null:
		_ref_bottom.signal_goal()

	for p in _players:
		if p.team == scoring_team:
			p.show_emote("star", 1.5)
		else:
			p.show_emote("drop", 1.2)

	_shake = 20.0
	_audio.play("goal", 0.0, 1.0 if scoring_team == 0 else 0.86)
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

	# Aggiorna tabelloni dedicati dei secondi dell'espulsione
	_update_exclusion_panel(0, _lbl_excl_blue, _bar_excl_blue)
	_update_exclusion_panel(1, _lbl_excl_red, _bar_excl_red)

func _update_exclusion_panel(team: int, lbl: Label, bar: ProgressBar) -> void:
	var list := _blue_team if team == 0 else _red_team
	var active_excl: PlayerEntity = null
	var fouled_out_count := 0
	for p in list:
		if p.is_fouled_out:
			fouled_out_count += 1
		elif p.is_excluded:
			if active_excl == null or p.exclusion_timer < active_excl.exclusion_timer:
				active_excl = p
	if active_excl != null:
		var secs := int(ceilf(active_excl.exclusion_timer))
		lbl.text = "#%d OUT: %ds" % [active_excl.number, secs]
		lbl.add_theme_color_override("font_color", Color(1.0, 0.30, 0.25) if secs <= 5 else GameConstants.GOLD)
		bar.value = active_excl.exclusion_timer
	elif fouled_out_count > 0:
		lbl.text = "%d ESPULSO DEF." % fouled_out_count
		lbl.add_theme_color_override("font_color", Color(1.0, 0.25, 0.25))
		bar.value = 0.0
	else:
		lbl.text = "NESSUNA"
		lbl.add_theme_color_override("font_color", Color(0.75, 0.88, 0.98, 0.65))
		bar.value = 0.0

func _spawn_burst(pos: Vector2, tex: Texture2D, count: int, col: Color, speed: float, base_scale: float) -> void:
	for i in range(count):
		var ang := randf_range(0.0, TAU)
		var spd := randf_range(speed * 0.35, speed)
		_spawn_single_fx(pos, Vector2.RIGHT.rotated(ang) * spd, tex, col, randf_range(0.30, 0.58), base_scale * randf_range(0.75, 1.35))

func _spawn_single_fx(pos: Vector2, vel: Vector2, tex: Texture2D, col: Color, life: float, scl: float) -> void:
	var sp := Sprite2D.new()
	sp.texture = tex
	sp.global_position = pos
	sp.modulate = col
	sp.scale = Vector2(scl, scl)
	_fx_root.add_child(sp)
	_fx_items.append({
		"node": sp,
		"vel": vel,
		"life": life,
		"max_life": life,
		"scale": scl,
	})

func _update_fx(delta: float) -> void:
	for i in range(_fx_items.size() - 1, -1, -1):
		var item := _fx_items[i]
		item["life"] -= delta
		var sp: Sprite2D = item["node"]
		if item["life"] <= 0.0:
			sp.queue_free()
			_fx_items.remove_at(i)
			continue
		var t: float = item["life"] / item["max_life"]
		sp.global_position += item["vel"] * delta
		item["vel"] *= pow(0.2, delta)
		sp.scale = Vector2.ONE * (item["scale"] * (0.45 + (1.0 - t) * 0.9))
		sp.modulate.a = t

class OverlayCanvas extends Node2D:
	var main: Node2D

	func _draw() -> void:
		if main == null:
			return

		var cam: Camera2D = main._camera

		# Freccia passaggio e mirino mouse quando il giocatore blu ha palla
		if (main._state == GameState.PLAYING or main._state == GameState.PENALTY_SHOT) and main._active_player != null:
			if main._pass_target != null and main._state == GameState.PLAYING:
				var p0: Vector2 = (main._active_player.global_position - cam.position) * cam.zoom + Vector2(640, 360)
				var p1: Vector2 = (main._pass_target.global_position - cam.position) * cam.zoom + Vector2(640, 360)
				draw_line(p0, p1, Color(0.35, 0.95, 1.0, 0.35), 2.5)
				draw_arc(p1, 24.0, 0, TAU, 20, Color(0.35, 0.95, 1.0, 0.55), 2.5)

			if main._use_mouse_aim and main._active_player.has_ball:
				var m: Vector2 = (main._last_mouse_world - cam.position) * cam.zoom + Vector2(640, 360)
				draw_arc(m, 11.0, 0, TAU, 16, Color(1.0, 0.92, 0.25, 0.85), 2.0)
				draw_line(m - Vector2(16, 0), m - Vector2(6, 0), Color(1.0, 0.92, 0.25, 0.85), 2.0)
				draw_line(m + Vector2(6, 0), m + Vector2(16, 0), Color(1.0, 0.92, 0.25, 0.85), 2.0)
				draw_line(m - Vector2(0, 16), m - Vector2(0, 6), Color(1.0, 0.92, 0.25, 0.85), 2.0)
				draw_line(m + Vector2(0, 6), m + Vector2(0, 16), Color(1.0, 0.92, 0.25, 0.85), 2.0)

		# Cut-in anime per Tiro Speciale
		if main._state == GameState.SPECIAL_CUTIN:
			var t: float = main._cutin_progress
			var team_col: Color = GameConstants.BLUE_MAIN if main._cutin_team == 0 else GameConstants.RED_MAIN
			var glow_col: Color = GameConstants.BLUE_GLOW if main._cutin_team == 0 else GameConstants.RED_GLOW
			draw_rect(Rect2(0, 0, 1280, 720), Color(0.01, 0.04, 0.10, 0.58), true)
			var center := Vector2(640, 360)
			for i in range(28):
				var ang := float(i) * (TAU / 28.0) + t * 0.9
				var inner := 180.0 + sin(t * 24.0 + i) * 45.0
				var p_a := center + Vector2.RIGHT.rotated(ang) * inner
				var p_b := center + Vector2.RIGHT.rotated(ang) * 860.0
				draw_line(p_a, p_b, Color(glow_col.r, glow_col.g, glow_col.b, 0.45), 3.0 if i % 2 == 0 else 1.5)

			var band_y := 250.0
			var slide := lerpf(-220.0, 0.0, minf(1.0, t * 4.5))
			var poly := PackedVector2Array([
				Vector2(0, band_y + 26.0 + slide * 0.2),
				Vector2(1280, band_y - 26.0 + slide * 0.2),
				Vector2(1280, band_y + 194.0 + slide * 0.2),
				Vector2(0, band_y + 246.0 + slide * 0.2),
			])
			draw_colored_polygon(poly, Color(team_col.r * 0.45, team_col.g * 0.45, team_col.b * 0.65, 0.94))
			draw_line(poly[0], poly[1], GameConstants.GOLD, 5.0)
			draw_line(poly[3], poly[2], GameConstants.GOLD, 5.0)

			var hero_tex: Texture2D = main._tex_blue_hero if main._cutin_team == 0 else main._tex_red_hero
			if hero_tex != null:
				var hx := lerpf(-120.0, 300.0, minf(1.0, t * 3.8)) if main._cutin_team == 0 else lerpf(1400.0, 980.0, minf(1.0, t * 3.8))
				var hs := Vector2(7.5, 7.5)
				var hrect := Rect2(Vector2(hx, 360) - hero_tex.get_size() * hs * 0.5, hero_tex.get_size() * hs)
				if main._tex_flare != null:
					var fsize: Vector2 = main._tex_flare.get_size() * Vector2(0.85, 0.85)
					draw_texture_rect(main._tex_flare, Rect2(Vector2(hx, 360) - fsize * 0.5, fsize), false, Color(glow_col.r, glow_col.g, glow_col.b, 0.72))
				draw_texture_rect(hero_tex, hrect, false)

			var move_name := "TIDAL CANNON!!" if main._cutin_team == 0 else "SHARK TORPEDO!!"
			var font := ThemeDB.fallback_font
			draw_string_outline(font, Vector2(0, 382), move_name, HORIZONTAL_ALIGNMENT_CENTER, 1280, 68, 12, Color(0.02, 0.04, 0.12))
			draw_string(font, Vector2(0, 382), move_name, HORIZONTAL_ALIGNMENT_CENTER, 1280, 68, GameConstants.GOLD)

		# Banner per Quarto / Fallo / Espulsione / Rigore / Goal
		elif main._state == GameState.QUARTER_START or main._state == GameState.GOAL or main._state == GameState.FOUL_PAUSE:
			var font := ThemeDB.fallback_font
			var col: Color = main._banner_color
			draw_rect(Rect2(0, 290, 1280, 146), Color(0.02, 0.07, 0.16, 0.78), true)
			draw_line(Vector2(0, 290), Vector2(1280, 290), col, 4.0)
			draw_line(Vector2(0, 436), Vector2(1280, 436), col, 4.0)
			draw_string_outline(font, Vector2(0, 368), main._banner_text, HORIZONTAL_ALIGNMENT_CENTER, 1280, 64, 12, Color(0.02, 0.04, 0.12))
			draw_string(font, Vector2(0, 368), main._banner_text, HORIZONTAL_ALIGNMENT_CENTER, 1280, 64, GameConstants.GOLD)
			draw_string_outline(font, Vector2(0, 412), main._banner_sub, HORIZONTAL_ALIGNMENT_CENTER, 1280, 26, 6, Color(0.02, 0.04, 0.12))
			draw_string(font, Vector2(0, 412), main._banner_sub, HORIZONTAL_ALIGNMENT_CENTER, 1280, 26, col)
		elif main._state == GameState.FREE_THROW:
			var font := ThemeDB.fallback_font
			if main._foul_give_ball_to != null:
				var fp: Vector2 = (main._foul_give_ball_to.global_position - cam.position) * cam.zoom + Vector2(640, 360)
				draw_arc(fp, 92.0, 0, TAU, 36, Color(1.0, 0.92, 0.25, 0.48), 2.6)
				draw_arc(fp, 34.0, 0, TAU, 24, Color(1.0, 1.0, 1.0, 0.78), 2.4)
				if main._foul_can_shoot_direct and main._foul_award_team == 0:
					var goal_pt: Vector2 = (Vector2(main._get_enemy_goal_x(0), GameConstants.POOL_CENTER.y) - cam.position) * cam.zoom + Vector2(640, 360)
					draw_line(fp, fp.lerp(goal_pt, 0.42), Color(1.0, 0.86, 0.24, 0.65), 3.0)
			var msg := ""
			if main._foul_award_team == 0:
				if main._foul_is_sideline:
					msg = "FALLO LATERALE!  Premi S (Passa) o A (Cross)"
				elif main._foul_can_shoot_direct:
					msg = "TIRO LIBERO (OLTRE 5m)!  D: Tira diretto  |  S: Passa  |  A: Cross"
				else:
					msg = "PUNIZIONE (<5m): Devi passare!  S: Passa  |  A: Cross"
			else:
				msg = "RIMESSA LATERALE AVVERSARIA..." if main._foul_is_sideline else ("TIRO LIBERO AVVERSARIO..." if main._foul_can_shoot_direct else "PUNIZIONE AVVERSARIA...")
			draw_string_outline(font, Vector2(0, 158), msg, HORIZONTAL_ALIGNMENT_CENTER, 1280, 24, 6, Color(0.02, 0.04, 0.12))
			draw_string(font, Vector2(0, 158), msg, HORIZONTAL_ALIGNMENT_CENTER, 1280, 24, GameConstants.GOLD)
			if main._foul_notice_timer > 0.0 and main._foul_notice != "":
				draw_string_outline(font, Vector2(0, 192), main._foul_notice, HORIZONTAL_ALIGNMENT_CENTER, 1280, 20, 5, Color(0.02, 0.04, 0.12))
				draw_string(font, Vector2(0, 192), main._foul_notice, HORIZONTAL_ALIGNMENT_CENTER, 1280, 20, Color(1.0, 0.35, 0.28))
		elif main._state == GameState.PENALTY_SHOT and main._penalty_team == 0:
			var font := ThemeDB.fallback_font
			draw_string_outline(font, Vector2(0, 158), "RIGORE DAI 5M!  Mira con Frecce e premi D / Spazio", HORIZONTAL_ALIGNMENT_CENTER, 1280, 26, 6, Color(0.02, 0.04, 0.12))
			draw_string(font, Vector2(0, 158), "RIGORE DAI 5M!  Mira con Frecce e premi D / Spazio", HORIZONTAL_ALIGNMENT_CENTER, 1280, 26, GameConstants.GOLD)
