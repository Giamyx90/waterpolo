class_name BallEntity
extends Node2D

var velocity: Vector2 = Vector2.ZERO
var height: float = 0.0
var height_vel: float = 0.0
var holder: PlayerEntity = null
var last_team: int = -1
var is_special: bool = false
var special_team: int = -1
var special_timer: float = 0.0
var spin_speed: float = 0.0

var _ball_sprite: Sprite2D
var _aura_sprite: Sprite2D
var _trail: Array[Vector2] = []
var _time: float = 0.0

func setup(ball_tex: Texture2D, aura_tex: Texture2D) -> void:
	_aura_sprite = Sprite2D.new()
	_aura_sprite.texture = aura_tex
	_aura_sprite.scale = Vector2(0.18, 0.18)
	_aura_sprite.visible = false
	add_child(_aura_sprite)

	_ball_sprite = Sprite2D.new()
	_ball_sprite.texture = ball_tex
	_ball_sprite.scale = Vector2(1.42, 1.42)
	add_child(_ball_sprite)

func reset_center() -> void:
	global_position = GameConstants.POOL_CENTER
	velocity = Vector2.ZERO
	height = 0.0
	height_vel = 0.0
	holder = null
	is_special = false
	special_team = -1
	special_timer = 0.0
	spin_speed = 0.0
	_trail.clear()

func activate_special(team: int, duration: float = 1.6) -> void:
	is_special = true
	special_team = team
	special_timer = duration
	spin_speed = 24.0

func tick_visual(delta: float) -> void:
	_time += delta
	if special_timer > 0.0:
		special_timer -= delta
		if special_timer <= 0.0 or velocity.length() < 260.0:
			is_special = false

	# Animazione rimbalzo verticale (altezza sopra l'acqua)
	if holder == null:
		if height > 0.0 or height_vel != 0.0:
			height += height_vel * delta
			height_vel -= 680.0 * delta
			if height <= 0.0:
				height = 0.0
				if absf(height_vel) > 90.0:
					height_vel = -height_vel * 0.42
				else:
					height_vel = 0.0
	else:
		height = 6.0
		height_vel = 0.0

	var s := 1.42 + height * 0.008
	_ball_sprite.scale = Vector2(s, s)
	_ball_sprite.position = Vector2(0, -height)
	_ball_sprite.rotation += (velocity.length() * 0.015 + spin_speed) * delta
	spin_speed = maxf(0.0, spin_speed - delta * 6.0)

	# Aura di energia per il Tiro Speciale
	_aura_sprite.visible = is_special
	if is_special:
		var a_col := GameConstants.BLUE_GLOW if special_team == 0 else GameConstants.RED_GLOW
		_aura_sprite.modulate = Color(a_col.r, a_col.g, a_col.b, 0.85)
		_aura_sprite.position = _ball_sprite.position
		_aura_sprite.rotation += delta * 18.0
		var pulse := 0.16 + sin(_time * 28.0) * 0.03
		_aura_sprite.scale = Vector2(pulse, pulse)

	# Scia luminosa quando viaggia veloce
	if velocity.length() > 360.0 or is_special:
		_trail.push_front(global_position + Vector2(0, -height))
		var max_t := 16 if is_special else 8
		while _trail.size() > max_t:
			_trail.pop_back()
	elif _trail.size() > 0:
		_trail.pop_back()

	queue_redraw()

func _draw() -> void:
	# Scia in stile anime / calcio giapponese
	if _trail.size() > 1:
		var base_col := (GameConstants.BLUE_GLOW if special_team == 0 else GameConstants.RED_GLOW) if is_special else Color(1.0, 0.94, 0.55)
		for i in range(_trail.size()):
			var t := 1.0 - float(i) / float(_trail.size())
			var lp := _trail[i] - global_position
			var rad := (18.0 if is_special else 9.0) * t
			draw_circle(lp, rad, Color(base_col.r, base_col.g, base_col.b, t * (0.52 if is_special else 0.25)))

	# Ombra sull'acqua
	var shadow_r := maxf(7.0, 12.0 - height * 0.08)
	draw_circle(Vector2(2, 6), shadow_r, Color(0.0, 0.12, 0.24, 0.36))

	# Piccole onde intorno alla palla quando è in acqua
	if holder == null and height < 4.0:
		var r := 14.0 + fmod(_time * 18.0, 10.0)
		var a := clampf(1.0 - (r - 14.0) / 10.0, 0.0, 1.0) * 0.45
		draw_arc(Vector2.ZERO, r, 0, TAU, 18, Color(0.9, 0.98, 1.0, a), 1.8)
