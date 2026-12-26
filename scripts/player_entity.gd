class_name PlayerEntity
extends Node2D

var team: int = 0 # 0 = Blu (Giocatore), 1 = Rosso (IA)
var role: String = "FIELD" # "GK" o "FIELD"
var number: int = 1
var is_captain: bool = false
var is_selected: bool = false
var home_pos: Vector2 = Vector2.ZERO
var velocity: Vector2 = Vector2.ZERO
var facing: Vector2 = Vector2.RIGHT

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

var _body_sprite: Sprite2D
var _arm_left: Sprite2D
var _arm_right: Sprite2D
var _emote_sprite: Sprite2D
var _aura_sprite: Sprite2D
var _card_sprite: Sprite2D
var _emote_timer: float = 0.0
var _card_timer: float = 0.0
var _emotes: Dictionary = {}
var _tex_yellow_card: Texture2D
var _tex_red_card: Texture2D
var _wake_time: float = 0.0

func setup(p_team: int, p_role: String, p_num: int, p_home: Vector2, body_tex: Texture2D, arm_tex: Texture2D, aura_tex: Texture2D, p_captain: bool = false) -> void:
	team = p_team
	role = p_role
	number = p_num
	home_pos = p_home
	global_position = p_home
	is_captain = p_captain
	facing = Vector2.RIGHT if team == 0 else Vector2.LEFT

	_aura_sprite = Sprite2D.new()
	_aura_sprite.texture = aura_tex
	_aura_sprite.scale = Vector2(0.14, 0.14)
	_aura_sprite.visible = false
	add_child(_aura_sprite)

	_arm_left = Sprite2D.new()
	_arm_left.texture = arm_tex
	_arm_left.scale = Vector2(1.45, 1.45)
	_arm_left.position = Vector2(6.0, -18.0)
	add_child(_arm_left)

	_arm_right = Sprite2D.new()
	_arm_right.texture = arm_tex
	_arm_right.scale = Vector2(1.45, -1.45)
	_arm_right.position = Vector2(6.0, 18.0)
	add_child(_arm_right)

	_body_sprite = Sprite2D.new()
	_body_sprite.texture = body_tex
	_body_sprite.scale = Vector2(1.65, 1.65)
	add_child(_body_sprite)

	_emote_sprite = Sprite2D.new()
	_emote_sprite.position = Vector2(0, -34)
	_emote_sprite.scale = Vector2(1.85, 1.85)
	_emote_sprite.visible = false
	add_child(_emote_sprite)

	_card_sprite = Sprite2D.new()
	_card_sprite.position = Vector2(20, -28)
	_card_sprite.scale = Vector2(1.7, 1.7)
	_card_sprite.visible = false
	add_child(_card_sprite)

	if ResourceLoader.exists("res://assets/equipment/card_yellow.png"):
		_tex_yellow_card = load("res://assets/equipment/card_yellow.png")
	if ResourceLoader.exists("res://assets/equipment/card_red.png"):
		_tex_red_card = load("res://assets/equipment/card_red.png")

	var map := {
		"exclamation": "res://assets/emotes/emote_exclamation.png",
		"exclamations": "res://assets/emotes/emote_exclamations.png",
		"drop": "res://assets/emotes/emote_drop.png",
		"drops": "res://assets/emotes/emote_drops.png",
		"angry": "res://assets/emotes/emote_faceAngry.png",
		"happy": "res://assets/emotes/emote_faceHappy.png",
		"star": "res://assets/emotes/emote_star.png",
		"swirl": "res://assets/emotes/emote_swirl.png",
	}
	for ename in map.keys():
		if ResourceLoader.exists(map[ename]):
			_emotes[ename] = load(map[ename])

func show_emote(ename: String, duration: float = 0.75) -> void:
	if _emotes.has(ename):
		_emote_sprite.texture = _emotes[ename]
		_emote_sprite.visible = true
		_emote_timer = duration

func show_card(is_red: bool, duration: float = 1.6) -> void:
	_card_sprite.texture = _tex_red_card if is_red else _tex_yellow_card
	_card_sprite.visible = (_card_sprite.texture != null)
	_card_timer = duration

func reset_to_pos(pos: Vector2, face_dir: Vector2) -> void:
	if is_excluded or is_fouled_out:
		return
	global_position = pos
	velocity = Vector2.ZERO
	facing = face_dir.normalized()
	dash_timer = 0.0
	tackle_timer = 0.0
	stun_timer = 0.0
	pickup_cooldown = 0.0
	charge_ratio = 0.0
	has_ball = false
	offside_timer = 0.0
	is_offside_warn = false
	_emote_sprite.visible = false
	_emote_timer = 0.0

func tick_visual(delta: float, special_ready: bool) -> void:
	_wake_time += delta
	var speed := velocity.length()
	swim_phase += delta * (3.6 + speed * 0.052)

	if _emote_timer > 0.0:
		_emote_timer -= delta
		_emote_sprite.position = Vector2(0, -37.0 + sin(_wake_time * 18.0) * 2.5)
		if _emote_timer <= 0.0:
			_emote_sprite.visible = false

	if _card_timer > 0.0:
		_card_timer -= delta
		if _card_timer <= 0.0:
			_card_sprite.visible = false

	if throw_anim > 0.0:
		throw_anim = maxf(0.0, throw_anim - delta * 3.8)
	if goal_dive_timer > 0.0:
		goal_dive_timer = maxf(0.0, goal_dive_timer - delta)

	# Leggero ondeggiamento idrodinamico in acqua
	var bob := sin(_wake_time * 3.8 + number * 1.4) * 1.4
	_body_sprite.position = Vector2(0, bob if not is_excluded else 0.0)

	var ang := facing.angle()
	_body_sprite.rotation = ang + sin(swim_phase) * (0.04 if speed < 30.0 else 0.10)

	# Animazione bracciata realistica (portiere usa DUE mani!)
	var stroke := sin(swim_phase) * (11.0 if speed > 40.0 else 3.0)
	var throw_boost := throw_anim * 18.0
	var right_dir := Vector2.RIGHT.rotated(ang)
	var perp_dir := Vector2(-right_dir.y, right_dir.x)

	if role == "GK":
		var spread := 21.0 + (7.0 if goal_dive_timer > 0.0 else 0.0)
		_arm_left.position = right_dir * (10.0 + throw_boost * 0.6) - perp_dir * spread
		_arm_left.rotation = ang + 0.25
		_arm_right.position = right_dir * (10.0 + throw_boost * 0.6) + perp_dir * spread
		_arm_right.rotation = ang - 0.25
	else:
		_arm_left.position = right_dir * (4.0 + stroke) - perp_dir * 19.0
		_arm_left.rotation = ang + sin(swim_phase) * 0.58
		_arm_right.position = right_dir * (4.0 - stroke + throw_boost) + perp_dir * 19.0
		_arm_right.rotation = ang - sin(swim_phase) * 0.58 + throw_anim * 0.7

	# Aura energetica stile calcio giapponese
	var show_aura := (not is_excluded) and (charge_ratio > 0.08 or dash_timer > 0.0 or (is_selected and special_ready and has_ball))
	_aura_sprite.visible = show_aura
	if show_aura:
		var pulse := 0.14 + sin(_wake_time * 14.0) * 0.025 + charge_ratio * 0.12
		_aura_sprite.scale = Vector2(pulse, pulse)
		_aura_sprite.rotation += delta * (4.5 + charge_ratio * 9.0)
		var col := GameConstants.BLUE_GLOW if team == 0 else GameConstants.RED_GLOW
		if charge_ratio > 0.65:
			col = GameConstants.GOLD
		_aura_sprite.modulate = Color(col.r, col.g, col.b, 0.55 + charge_ratio * 0.35)

	if is_excluded or is_fouled_out:
		_body_sprite.modulate = Color(0.75, 0.75, 0.80, 0.65)
	elif stun_timer > 0.0:
		_body_sprite.modulate = Color(1.0, 0.72, 0.72) if fmod(_wake_time * 18.0, 1.0) > 0.5 else Color(1, 1, 1)
	else:
		_body_sprite.modulate = Color(1, 1, 1)

	queue_redraw()

func _draw() -> void:
	if not is_excluded and not is_fouled_out:
		# Cerchi d'acqua concentrici sotto il nuotatore
		var ripple_r := 21.0 + fmod(_wake_time * 20.0 + number * 4.0, 15.0)
		var ripple_a := clampf(1.0 - (ripple_r - 21.0) / 15.0, 0.0, 1.0) * 0.42
		draw_arc(Vector2.ZERO, ripple_r, 0, TAU, 24, Color(0.84, 0.97, 1.0, ripple_a), 2.1)

		# Scia a V (Kelvin wake) realistica quando si nuota veloci
		var spd := velocity.length()
		if spd > 70.0:
			var back := -facing.normalized()
			var perp := Vector2(-back.y, back.x)
			var w_len := clampf(spd * 0.14, 14.0, 44.0)
			var w_a := clampf((spd - 70.0) / 220.0, 0.15, 0.55)
			draw_line(back * 8.0 + perp * 11.0, back * (12.0 + w_len) + perp * (14.0 + w_len * 0.45), Color(0.92, 0.99, 1.0, w_a), 2.6)
			draw_line(back * 8.0 - perp * 11.0, back * (12.0 + w_len) - perp * (14.0 + w_len * 0.45), Color(0.92, 0.99, 1.0, w_a), 2.6)

		# Ombra morbida sott'acqua
		draw_circle(Vector2(3, 6), 18.5, Color(0.0, 0.12, 0.25, 0.36))

	# Avviso fuorigioco 2m lampeggiante
	if is_offside_warn:
		var pulse := 0.5 + 0.5 * sin(_wake_time * 18.0)
		draw_arc(Vector2.ZERO, 30.0, 0, TAU, 24, Color(1.0, 0.22, 0.22, 0.45 + pulse * 0.55), 3.4)
		var f := ThemeDB.fallback_font
		draw_string_outline(f, Vector2(-24, -46), "2M!", HORIZONTAL_ALIGNMENT_CENTER, 48, 16, 4, Color(0, 0, 0))
		draw_string(f, Vector2(-24, -46), "2M!", HORIZONTAL_ALIGNMENT_CENTER, 48, 16, Color(1.0, 0.3, 0.3))

	# Anello selezione giocatore attivo
	if is_selected and not is_excluded and not is_fouled_out:
		var sel_r := 27.0 + sin(_wake_time * 10.0) * 1.8
		draw_arc(Vector2.ZERO, sel_r, 0, TAU, 32, Color(1.0, 0.92, 0.25, 0.95), 3.2)
		var tri := PackedVector2Array([
			Vector2(0, -32),
			Vector2(-7, -42),
			Vector2(7, -42)
		])
		draw_colored_polygon(tri, Color(1.0, 0.92, 0.25, 0.95))
	elif is_captain and not is_excluded and not is_fouled_out:
		draw_arc(Vector2.ZERO, 24.0, 0, TAU, 24, GameConstants.GOLD * Color(1, 1, 1, 0.45), 1.8)

	# Pallini falli personali (max 3 = fuori partita!)
	if personal_fouls > 0 and not is_excluded and not is_fouled_out:
		for f_idx in range(personal_fouls):
			var px := -8.0 + f_idx * 8.0
			var col := Color(1.0, 0.86, 0.18) if f_idx < 2 else Color(1.0, 0.2, 0.2)
			draw_circle(Vector2(px, 24.0), 3.2, col)

	# Timer espulsione nel pozzetto
	if is_excluded:
		var f := ThemeDB.fallback_font
		var txt := "OUT" if is_fouled_out else "%ds" % int(ceilf(exclusion_timer))
		draw_string_outline(f, Vector2(-24, -22), txt, HORIZONTAL_ALIGNMENT_CENTER, 48, 15, 4, Color(0, 0, 0))
		draw_string(f, Vector2(-24, -22), txt, HORIZONTAL_ALIGNMENT_CENTER, 48, 15, Color(1.0, 0.88, 0.25))

	# Barra stamina sotto il giocatore attivo
	if is_selected and not is_excluded and stamina < 99.0:
		var sw := 38.0
		var sp := Vector2(-sw * 0.5, 31.0)
		draw_rect(Rect2(sp - Vector2(1, 1), Vector2(sw + 2, 5.0)), Color(0, 0, 0, 0.65), true)
		var scol := Color(0.28, 0.94, 0.62) if stamina > 30.0 else Color(1.0, 0.42, 0.25)
		draw_rect(Rect2(sp, Vector2(sw * (stamina / 100.0), 3.0)), scol, true)

	# Barra carica tiro
	if charge_ratio > 0.02:
		var bw := 42.0
		var bh := 6.0
		var bp := Vector2(-bw * 0.5, 38.0)
		draw_rect(Rect2(bp - Vector2(1, 1), Vector2(bw + 2, bh + 2)), Color(0, 0, 0, 0.72), true)
		var bar_col := GameConstants.BLUE_GLOW.lerp(GameConstants.GOLD, charge_ratio) if team == 0 else GameConstants.RED_GLOW.lerp(GameConstants.GOLD, charge_ratio)
		draw_rect(Rect2(bp, Vector2(bw * charge_ratio, bh)), bar_col, true)
