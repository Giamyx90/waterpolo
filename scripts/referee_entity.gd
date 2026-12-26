class_name RefereeEntity
extends Node2D

var side_y: float = 104.0 # Top deck o Bottom deck
var look_dir: float = 1.0 # +1 guarda verso il basso (piscina), -1 guarda verso l'alto
var target_x: float = GameConstants.POOL_CENTER.x

var _body_sprite: Sprite2D
var _flag_sprite: Sprite2D
var _card_sprite: Sprite2D
var _whistle_ring: float = 0.0
var _signal_timer: float = 0.0
var _signal_card: int = 0 # 0 = nessun cartellino, 1 = giallo, 2 = rosso
var _time: float = 0.0

var _tex_yellow: Texture2D
var _tex_red: Texture2D

func setup(p_y: float, p_look_dir: float) -> void:
	side_y = p_y
	look_dir = p_look_dir
	global_position = Vector2(GameConstants.POOL_CENTER.x, side_y)

	if ResourceLoader.exists("res://assets/equipment/card_yellow.png"):
		_tex_yellow = load("res://assets/equipment/card_yellow.png")
	if ResourceLoader.exists("res://assets/equipment/card_red.png"):
		_tex_red = load("res://assets/equipment/card_red.png")

	_body_sprite = Sprite2D.new()
	if ResourceLoader.exists("res://assets/players/white/char_1.png"):
		_body_sprite.texture = load("res://assets/players/white/char_1.png")
	_body_sprite.scale = Vector2(1.45, 1.45)
	_body_sprite.rotation = PI * 0.5 if look_dir > 0.0 else -PI * 0.5
	add_child(_body_sprite)

	_flag_sprite = Sprite2D.new()
	if ResourceLoader.exists("res://assets/equipment/flag_white.png"):
		_flag_sprite.texture = load("res://assets/equipment/flag_white.png")
	_flag_sprite.scale = Vector2(0.75, 0.75)
	_flag_sprite.position = Vector2(18.0, look_dir * 6.0)
	_flag_sprite.visible = false
	add_child(_flag_sprite)

	_card_sprite = Sprite2D.new()
	_card_sprite.scale = Vector2(1.6, 1.6)
	_card_sprite.position = Vector2(-18.0, -look_dir * 12.0)
	_card_sprite.visible = false
	add_child(_card_sprite)

func signal_foul(card_type: int = 0) -> void:
	_whistle_ring = 1.0
	_signal_timer = 2.0
	_signal_card = card_type
	_flag_sprite.visible = true
	if card_type == 1 and _tex_yellow != null:
		_card_sprite.texture = _tex_yellow
		_card_sprite.visible = true
	elif card_type == 2 and _tex_red != null:
		_card_sprite.texture = _tex_red
		_card_sprite.visible = true
	else:
		_card_sprite.visible = false

func signal_goal() -> void:
	_whistle_ring = 1.0
	_signal_timer = 1.8
	_signal_card = 0
	_flag_sprite.visible = true
	_card_sprite.visible = false

func tick(delta: float, ball_x: float) -> void:
	_time += delta
	target_x = clampf(ball_x, GameConstants.POOL_LEFT + 70.0, GameConstants.POOL_RIGHT - 70.0)
	var old_x := global_position.x
	global_position.x = lerpf(global_position.x, target_x, minf(1.0, delta * 3.8))
	var moving := absf(global_position.x - old_x) > 0.2

	# Leggero passo mentre cammina lungo la vasca
	_body_sprite.position.y = sin(_time * 12.0) * (1.8 if moving else 0.3)

	if _signal_timer > 0.0:
		_signal_timer -= delta
		_flag_sprite.rotation = sin(_time * 18.0) * 0.45
		if _signal_timer <= 0.0:
			_flag_sprite.visible = false
			_card_sprite.visible = false

	_whistle_ring = maxf(0.0, _whistle_ring - delta * 1.4)
	queue_redraw()

func _draw() -> void:
	# Ombra sul bordo piastrellato
	draw_circle(Vector2(2, 4), 14.0, Color(0.0, 0.08, 0.16, 0.32))

	# Onda sonora del fischietto!
	if _whistle_ring > 0.0:
		var r := 16.0 + (1.0 - _whistle_ring) * 44.0
		draw_arc(Vector2.ZERO, r, 0, TAU, 24, Color(1.0, 0.92, 0.25, _whistle_ring * 0.9), 2.8)
		var f := ThemeDB.fallback_font
		draw_string_outline(f, Vector2(-28, -22 if look_dir < 0 else 28), "FII!", HORIZONTAL_ALIGNMENT_CENTER, 56, 13, 3, Color(0, 0, 0))
		draw_string(f, Vector2(-28, -22 if look_dir < 0 else 28), "FII!", HORIZONTAL_ALIGNMENT_CENTER, 56, 13, Color(1.0, 0.92, 0.25))
