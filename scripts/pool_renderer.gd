class_name PoolRenderer
extends Node2D

var water_tex: Texture2D
var wave_tex: Texture2D
var _time: float = 0.0
var _left_net_ripple: float = 0.0
var _right_net_ripple: float = 0.0
var highlight_2m_side: int = 0 # -1 sinistra, 1 destra, 0 nessuno
var highlight_5m_side: int = 0 # -1 sinistra, 1 destra, 0 nessuno

func _ready() -> void:
	if ResourceLoader.exists("res://assets/water/textureWater.png"):
		water_tex = load("res://assets/water/textureWater.png")
	if ResourceLoader.exists("res://assets/water/waveWater.png"):
		wave_tex = load("res://assets/water/waveWater.png")

func trigger_net_ripple(side: int) -> void:
	if side < 0:
		_left_net_ripple = 1.0
	else:
		_right_net_ripple = 1.0

func _process(delta: float) -> void:
	_time += delta
	_left_net_ripple = maxf(0.0, _left_net_ripple - delta * 1.35)
	_right_net_ripple = maxf(0.0, _right_net_ripple - delta * 1.35)
	queue_redraw()

func _draw() -> void:
	var pr := GameConstants.POOL_RECT

	# Sfondo bordo piscina / impianto sportivo
	draw_rect(Rect2(0, 0, GameConstants.VIEW_W, GameConstants.VIEW_H), Color(0.09, 0.16, 0.26), true)

	# Piastrelle bordo piscina esterno
	var deck := pr.grow(36.0)
	draw_rect(deck, Color(0.76, 0.84, 0.90), true)
	draw_rect(deck, Color(0.50, 0.62, 0.72), false, 4.0)
	for x in range(int(deck.position.x), int(deck.end.x), 48):
		draw_line(Vector2(x, deck.position.y), Vector2(x, deck.end.y), Color(0.62, 0.72, 0.80, 0.42), 1.5)
	for y in range(int(deck.position.y), int(deck.end.y), 48):
		draw_line(Vector2(deck.position.x, y), Vector2(deck.end.x, y), Color(0.62, 0.72, 0.80, 0.42), 1.5)

	# Pozzetti espulsioni (Exclusion Boxes) a bordo vasca
	_draw_exclusion_box(GameConstants.BLUE_EXCLUSION_BOX, GameConstants.BLUE_MAIN, "OUT BLU")
	_draw_exclusion_box(GameConstants.RED_EXCLUSION_BOX, GameConstants.RED_MAIN, "OUT ROSSI")

	# Base vasca profonda con gradiente visivo (bordo piu scuro, centro piu luminoso)
	draw_rect(pr, Color(0.03, 0.37, 0.64), true)
	draw_rect(pr.grow(-42.0), Color(0.05, 0.46, 0.75, 0.55), true)
	draw_rect(pr.grow(-96.0), Color(0.07, 0.52, 0.82, 0.35), true)

	# Texture acqua reale CC0 scorrevole su due livelli per effetto profondita
	if water_tex != null:
		_draw_water_layer(pr, 128.0, _time * 16.0, _time * 8.0, Color(0.28, 0.80, 1.0, 0.28))
		_draw_water_layer(pr, 160.0, -_time * 11.0, _time * 13.0, Color(0.68, 0.94, 1.0, 0.14))

	# Onde morbide animate / caustiche
	for i in range(6):
		var wy := pr.position.y + 42.0 + i * 86.0
		var shift := sin(_time * 1.45 + i * 1.1) * 18.0
		draw_line(Vector2(pr.position.x + 8.0, wy), Vector2(pr.end.x - 8.0, wy), Color(0.76, 0.96, 1.0, 0.08), 11.0)
		if wave_tex != null:
			for j in range(10):
				var wx := pr.position.x + 32.0 + j * 108.0 + shift
				if wx + 33.0 < pr.end.x:
					draw_texture(wave_tex, Vector2(wx, wy - 6.0 + sin(_time * 2.2 + j * 0.9) * 4.5), Color(1, 1, 1, 0.18))

	# Corsie longitudinali sul fondo vasca
	for k in range(1, 5):
		var ly := pr.position.y + pr.size.y * (float(k) / 5.0)
		draw_line(Vector2(pr.position.x + 28.0, ly), Vector2(pr.end.x - 28.0, ly), Color(0.01, 0.20, 0.40, 0.50), 6.0)
		draw_line(Vector2(pr.position.x + 28.0, ly), Vector2(pr.position.x + 48.0, ly), Color(0.01, 0.20, 0.40, 0.65), 14.0)
		draw_line(Vector2(pr.end.x - 48.0, ly), Vector2(pr.end.x - 28.0, ly), Color(0.01, 0.20, 0.40, 0.65), 14.0)

	# Evidenziazione dinamica zone regolamentari (2m fuorigioco o 5m rigore)
	var two_m := GameConstants.TWO_M_DIST
	var five_m := GameConstants.FIVE_M_DIST
	if highlight_2m_side < 0:
		draw_rect(Rect2(pr.position.x, pr.position.y, two_m, pr.size.y), Color(1.0, 0.22, 0.22, 0.18 + sin(_time * 14.0) * 0.08), true)
	elif highlight_2m_side > 0:
		draw_rect(Rect2(pr.end.x - two_m, pr.position.y, two_m, pr.size.y), Color(1.0, 0.22, 0.22, 0.18 + sin(_time * 14.0) * 0.08), true)

	if highlight_5m_side < 0:
		draw_rect(Rect2(pr.position.x, pr.position.y, five_m, pr.size.y), Color(1.0, 0.86, 0.22, 0.14 + sin(_time * 10.0) * 0.06), true)
	elif highlight_5m_side > 0:
		draw_rect(Rect2(pr.end.x - five_m, pr.position.y, five_m, pr.size.y), Color(1.0, 0.86, 0.22, 0.14 + sin(_time * 10.0) * 0.06), true)

	# Ombra interna del bordo vasca (effetto profondita reale)
	draw_rect(Rect2(pr.position.x, pr.position.y, pr.size.x, 14.0), Color(0.0, 0.10, 0.22, 0.42), true)
	draw_rect(Rect2(pr.position.x, pr.position.y, 12.0, pr.size.y), Color(0.0, 0.10, 0.22, 0.30), true)

	# Linee regolamentari della pallanuoto
	var mid_x := GameConstants.POOL_CENTER.x

	# Metà campo bianca
	draw_line(Vector2(mid_x, pr.position.y), Vector2(mid_x, pr.end.y), Color(1, 1, 1, 0.78), 4.0)
	draw_arc(GameConstants.POOL_CENTER, 72.0, 0, TAU, 48, Color(1, 1, 1, 0.56), 3.0)
	draw_circle(GameConstants.POOL_CENTER, 7.0, Color(1, 1, 1, 0.88))

	# Linee dei 2m (rosse) e 5m/6m (gialle)
	_draw_dashed_vline(pr.position.x + two_m, pr.position.y, pr.end.y, Color(1.0, 0.24, 0.24, 0.72))
	_draw_dashed_vline(pr.end.x - two_m, pr.position.y, pr.end.y, Color(1.0, 0.24, 0.24, 0.72))
	_draw_dashed_vline(pr.position.x + five_m, pr.position.y, pr.end.y, Color(1.0, 0.88, 0.22, 0.72))
	_draw_dashed_vline(pr.end.x - five_m, pr.position.y, pr.end.y, Color(1.0, 0.88, 0.22, 0.72))

	# Etichette discrete 2m / 5m sul bordo inferiore
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(pr.position.x + two_m - 10, pr.end.y + 20), "2m", HORIZONTAL_ALIGNMENT_CENTER, 24, 12, Color(0.85, 0.18, 0.18))
	draw_string(font, Vector2(pr.end.x - two_m - 10, pr.end.y + 20), "2m", HORIZONTAL_ALIGNMENT_CENTER, 24, 12, Color(0.85, 0.18, 0.18))
	draw_string(font, Vector2(pr.position.x + five_m - 10, pr.end.y + 20), "5m", HORIZONTAL_ALIGNMENT_CENTER, 24, 12, Color(0.75, 0.56, 0.05))
	draw_string(font, Vector2(pr.end.x - five_m - 10, pr.end.y + 20), "5m", HORIZONTAL_ALIGNMENT_CENTER, 24, 12, Color(0.75, 0.56, 0.05))

	# Corde/boe laterali (sopra e sotto)
	_draw_buoy_rope(pr.position.x, pr.end.x, pr.position.y + 4.0)
	_draw_buoy_rope(pr.position.x, pr.end.x, pr.end.y - 4.0)

	# Porte sinistra (Blu) e destra (Rossa)
	_draw_goal(-1, _left_net_ripple)
	_draw_goal(1, _right_net_ripple)

	# Coni segnacampo laterali sui bordi
	for x_pos in [pr.position.x + two_m, pr.end.x - two_m]:
		draw_circle(Vector2(x_pos, pr.position.y - 12.0), 6.0, Color(1.0, 0.22, 0.22))
		draw_circle(Vector2(x_pos, pr.end.y + 10.0), 6.0, Color(1.0, 0.22, 0.22))
	for x_pos in [pr.position.x + five_m, pr.end.x - five_m]:
		draw_circle(Vector2(x_pos, pr.position.y - 12.0), 6.0, Color(1.0, 0.88, 0.18))
		draw_circle(Vector2(x_pos, pr.end.y + 10.0), 6.0, Color(1.0, 0.88, 0.18))

	draw_rect(pr, Color(0.95, 0.98, 1.0, 0.85), false, 3.0)

func _draw_water_layer(pr: Rect2, tile: float, sx: float, sy: float, col: Color) -> void:
	var ox := fposmod(sx, tile)
	var oy := fposmod(sy, tile)
	var y := pr.position.y - tile + oy
	while y < pr.end.y:
		var x := pr.position.x - tile + ox
		while x < pr.end.x:
			var src := Rect2(Vector2.ZERO, water_tex.get_size())
			var dst := Rect2(x, y, tile, tile)
			var clipped := dst.intersection(pr)
			if clipped.size.x > 0 and clipped.size.y > 0:
				var u0 := (clipped.position.x - dst.position.x) / tile * src.size.x
				var v0 := (clipped.position.y - dst.position.y) / tile * src.size.y
				var uw := clipped.size.x / tile * src.size.x
				var vh := clipped.size.y / tile * src.size.y
				draw_texture_rect_region(water_tex, clipped, Rect2(u0, v0, uw, vh), col)
			x += tile
		y += tile

func _draw_exclusion_box(rect: Rect2, accent: Color, label: String) -> void:
	draw_rect(rect, Color(0.08, 0.14, 0.22, 0.88), true)
	draw_rect(rect, accent, false, 2.0)
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(rect.position.x, rect.position.y + 20), label, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 12, Color(0.9, 0.96, 1.0, 0.82))

func _draw_dashed_vline(x: float, y0: float, y1: float, col: Color) -> void:
	var y := y0 + 10.0
	while y < y1 - 6.0:
		draw_line(Vector2(x, y), Vector2(x, minf(y + 14.0, y1 - 6.0)), col, 3.0)
		y += 26.0

func _draw_buoy_rope(x0: float, x1: float, y: float) -> void:
	draw_line(Vector2(x0, y), Vector2(x1, y), Color(0.95, 0.95, 0.95, 0.7), 2.0)
	var step := 22.0
	var i := 0
	var x := x0 + 12.0
	while x < x1 - 10.0:
		var c := Color(0.98, 0.98, 1.0)
		if x < x0 + GameConstants.TWO_M_DIST or x > x1 - GameConstants.TWO_M_DIST:
			c = Color(1.0, 0.24, 0.24) if i % 2 == 0 else Color(1, 1, 1)
		elif x < x0 + GameConstants.FIVE_M_DIST or x > x1 - GameConstants.FIVE_M_DIST:
			c = Color(1.0, 0.86, 0.2) if i % 2 == 0 else Color(0.16, 0.52, 0.92)
		else:
			c = Color(0.16, 0.58, 0.96) if i % 2 == 0 else Color(1, 1, 1)
		draw_rect(Rect2(x - 6.0, y - 4.0, 12.0, 8.0), c, true)
		x += step
		i += 1

func _draw_goal(side: int, ripple: float) -> void:
	var x_line := GameConstants.POOL_LEFT if side < 0 else GameConstants.POOL_RIGHT
	var x_back := x_line + side * GameConstants.GOAL_DEPTH
	var gt := GameConstants.GOAL_TOP
	var gb := GameConstants.GOAL_BOTTOM
	var sway := sin(_time * 26.0) * ripple * 11.0 * side

	var rect_x := minf(x_line, x_back)
	var goal_rect := Rect2(rect_x, gt, GameConstants.GOAL_DEPTH, GameConstants.GOAL_HEIGHT)
	draw_rect(goal_rect, Color(0.02, 0.14, 0.26, 0.58), true)

	var net_col := Color(0.92, 0.98, 1.0, 0.68)
	for i in range(1, 6):
		var t := float(i) / 6.0
		var nx := lerpf(x_line, x_back, t) + sway * t
		draw_line(Vector2(nx, gt), Vector2(nx, gb), net_col, 1.4)
	for j in range(1, 9):
		var t := float(j) / 9.0
		var ny := lerpf(gt, gb, t)
		var mid := Vector2(lerpf(x_line, x_back, 0.55) + sway * sin(t * PI), ny)
		draw_line(Vector2(x_line, ny), mid, net_col, 1.4)
		draw_line(mid, Vector2(x_back + sway * 0.4, ny), net_col, 1.4)

	var post_col := Color(0.98, 0.99, 1.0)
	var accent_col := GameConstants.BLUE_GLOW if side < 0 else GameConstants.RED_GLOW
	draw_line(Vector2(x_line, gt), Vector2(x_back, gt), post_col, 6.0)
	draw_line(Vector2(x_line, gb), Vector2(x_back, gb), post_col, 6.0)
	draw_line(Vector2(x_back, gt), Vector2(x_back, gb), post_col, 6.0)
	draw_circle(Vector2(x_line, gt), 7.5, post_col)
	draw_circle(Vector2(x_line, gb), 7.5, post_col)
	draw_circle(Vector2(x_line, gt), 4.0, accent_col)
	draw_circle(Vector2(x_line, gb), 4.0, accent_col)
