extends Node2D
## Telas (menu, jogo, resultado), entrada por toque e desenho. A lógica vive em Battle.

enum Screen { MENU, PLAY, RESULT }

const W := 720.0
const BG_TOP := Color(0.10, 0.13, 0.24)
const BG_BOTTOM := Color(0.06, 0.07, 0.14)
const ALLY_COLOR := Color(0.25, 0.62, 1.0)
const ENEMY_COLOR := Color(0.95, 0.27, 0.33)
const BRUTE_COLOR := Color(0.62, 0.30, 0.85)
const BOSS_COLOR := Color(0.30, 0.78, 0.35)

var screen := Screen.MENU
var battle: Battle
var level_no := 1
var pointer_x := 360.0
var pressing := false
var result_wait := 0.0
var field_h := 1280.0
var font: Font = ThemeDB.fallback_font
var buttons: Dictionary = {}
var manual := false

func _ready() -> void:
	field_h = get_viewport_rect().size.y
	level_no = SaveData.level()
	var args := OS.get_cmdline_user_args()
	if "--bot" in args:
		_run_bot()
	elif _arg(args, "shot", "") != "":
		_run_shot(args)

func _process(delta: float) -> void:
	if manual:
		return
	if screen == Screen.PLAY:
		battle.step(minf(delta, 0.05), pointer_x, pressing)
		if battle.state != Battle.State.PLAYING:
			_finish()
	elif screen == Screen.RESULT:
		result_wait = maxf(0.0, result_wait - delta)
	queue_redraw()

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var p := get_local_mouse_position()
		pressing = event.pressed
		pointer_x = p.x
		if event.pressed:
			_tap(p)
	elif event is InputEventMouseMotion:
		pointer_x = get_local_mouse_position().x

func _go(s: Screen) -> void:
	screen = s
	buttons.clear()
	pressing = false

func _start_level(n: int) -> void:
	level_no = n
	battle = Battle.new(Levels.get_level(n), field_h)
	pointer_x = battle.cannon_x
	_go(Screen.PLAY)

func _finish() -> void:
	if manual:
		pass
	elif battle.state == Battle.State.WON:
		SaveData.record(level_no + 1, battle.score)
	else:
		SaveData.record(level_no, battle.score)
	result_wait = 0.7
	_go(Screen.RESULT)

func _tap(p: Vector2) -> void:
	if screen == Screen.MENU:
		if buttons.has("play") and buttons["play"].has_point(p):
			_start_level(level_no)
	elif screen == Screen.RESULT and result_wait <= 0.0:
		if buttons.has("next") and buttons["next"].has_point(p):
			_start_level(level_no + 1)
		elif buttons.has("retry") and buttons["retry"].has_point(p):
			_start_level(level_no)
		elif buttons.has("menu") and buttons["menu"].has_point(p):
			level_no = SaveData.level()
			_go(Screen.MENU)

# ---------------------------------------------------------------- desenho

func _draw() -> void:
	_draw_background()
	match screen:
		Screen.MENU:
			_draw_menu()
		Screen.PLAY:
			_draw_battle()
			_draw_hud()
		Screen.RESULT:
			_draw_battle()
			_draw_hud()
			_draw_result()

func _draw_background() -> void:
	draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(W, 0), Vector2(W, field_h), Vector2(0, field_h)]),
		PackedColorArray([BG_TOP, BG_TOP, BG_BOTTOM, BG_BOTTOM]))
	for i in 5:
		var x := 60.0 + i * 150.0
		draw_line(Vector2(x, 0), Vector2(x, field_h), Color(1, 1, 1, 0.025), 2.0)

func _text(s: String, center: Vector2, size: int, color: Color) -> void:
	draw_string(font, Vector2(center.x - 400.0, center.y + size * 0.35), s, HORIZONTAL_ALIGNMENT_CENTER, 800.0, size, color)

func _button(id: String, rect: Rect2, label: String, color: Color) -> void:
	buttons[id] = rect
	draw_rect(Rect2(rect.position + Vector2(0, 6), rect.size), color.darkened(0.45))
	draw_rect(rect, color)
	_text(label, rect.get_center(), 40, Color.WHITE)

func _draw_menu() -> void:
	_text("LooseControl", Vector2(W * 0.5, field_h * 0.22), 84, Color.WHITE)
	_draw_ally(Vector2(W * 0.5 - 90, field_h * 0.36), 34.0)
	_draw_enemy(Vector2(W * 0.5 + 90, field_h * 0.36), 34.0, Battle.NORMAL)
	_text("Fase %d" % level_no, Vector2(W * 0.5, field_h * 0.5), 48, Color(1, 1, 1, 0.85))
	_button("play", Rect2(W * 0.5 - 170, field_h * 0.58, 340, 110), "JOGAR", Color(0.20, 0.72, 0.38))
	_text("Melhor pontuação: %d" % SaveData.best_score(), Vector2(W * 0.5, field_h * 0.58 + 190), 30, Color(1, 1, 1, 0.6))

func _draw_battle() -> void:
	var b := battle
	draw_line(Vector2(0, b.base_y), Vector2(W, b.base_y), Color(1.0, 0.3, 0.3, 0.55), 4.0)
	_draw_tower(b)
	for g in b.gates:
		_draw_gate(b, g)
	for e in b.enemies:
		_draw_enemy(Vector2(e.x, e.y), e.r, e.kind)
		if e.kind != Battle.NORMAL and e.hp < e.max_hp or e.kind == Battle.BOSS:
			_draw_bar(Rect2(e.x - e.r, e.y - e.r - 14.0, e.r * 2.0, 7.0), float(e.hp) / float(e.max_hp), ENEMY_COLOR)
	for a in b.allies:
		_draw_ally(Vector2(a.x, a.y), a.r)
	_draw_cannon(b)

func _draw_ally(p: Vector2, r: float) -> void:
	draw_circle(p, r + 1.5, ALLY_COLOR.darkened(0.45))
	draw_circle(p, r, ALLY_COLOR)
	draw_circle(p + Vector2(-r * 0.36, -r * 0.2), r * 0.24, Color.WHITE)
	draw_circle(p + Vector2(r * 0.36, -r * 0.2), r * 0.24, Color.WHITE)
	draw_circle(p + Vector2(-r * 0.36, -r * 0.2), r * 0.11, Color.BLACK)
	draw_circle(p + Vector2(r * 0.36, -r * 0.2), r * 0.11, Color.BLACK)

func _draw_enemy(p: Vector2, r: float, kind: int) -> void:
	var col := ENEMY_COLOR
	if kind == Battle.BRUTE:
		col = BRUTE_COLOR
	elif kind == Battle.BOSS:
		col = BOSS_COLOR
	draw_colored_polygon(PackedVector2Array([p + Vector2(-r * 0.95, -r * 0.5), p + Vector2(-r * 0.55, -r * 1.35), p + Vector2(-r * 0.15, -r * 0.8)]), col.lightened(0.25))
	draw_colored_polygon(PackedVector2Array([p + Vector2(r * 0.95, -r * 0.5), p + Vector2(r * 0.55, -r * 1.35), p + Vector2(r * 0.15, -r * 0.8)]), col.lightened(0.25))
	draw_circle(p, r + 1.5, col.darkened(0.5))
	draw_circle(p, r, col)
	draw_circle(p + Vector2(-r * 0.36, -r * 0.1), r * 0.22, Color(1, 0.95, 0.5))
	draw_circle(p + Vector2(r * 0.36, -r * 0.1), r * 0.22, Color(1, 0.95, 0.5))
	draw_circle(p + Vector2(-r * 0.36, -r * 0.05), r * 0.09, Color.BLACK)
	draw_circle(p + Vector2(r * 0.36, -r * 0.05), r * 0.09, Color.BLACK)
	draw_line(p + Vector2(-r * 0.4, r * 0.4), p + Vector2(r * 0.4, r * 0.4), Color.BLACK, maxf(2.0, r * 0.1))

func _draw_cannon(b: Battle) -> void:
	var p := Vector2(b.cannon_x, b.cannon_y)
	draw_rect(Rect2(p.x - 14, p.y - 62, 28, 56), Color(0.55, 0.6, 0.7))
	draw_rect(Rect2(p.x - 18, p.y - 66, 36, 14), Color(0.75, 0.8, 0.9))
	draw_circle(p, 46.0, Color(0.20, 0.24, 0.34))
	draw_circle(p, 38.0, ALLY_COLOR)
	draw_circle(p, 16.0, Color(1, 1, 1, 0.85))

func _draw_tower(b: Battle) -> void:
	var x0 := Battle.TOWER_X0
	var w := Battle.TOWER_X1 - Battle.TOWER_X0
	var top := Battle.TOWER_TOP
	var h := Battle.TOWER_BOTTOM - Battle.TOWER_TOP
	var col := Color(0.42, 0.34, 0.48)
	if b.tower_flash > 0.0:
		col = Color(0.85, 0.7, 0.8)
	draw_rect(Rect2(x0, top, w, h), col)
	for i in 6:
		draw_rect(Rect2(x0 + i * (w / 6.0) + 4, top - 22, w / 6.0 - 8, 24), col)
	draw_circle(Vector2(x0 + w * 0.3, top + h * 0.38), 20.0, Color(1, 0.9, 0.3))
	draw_circle(Vector2(x0 + w * 0.7, top + h * 0.38), 20.0, Color(1, 0.9, 0.3))
	draw_circle(Vector2(x0 + w * 0.3, top + h * 0.4), 8.0, Color.BLACK)
	draw_circle(Vector2(x0 + w * 0.7, top + h * 0.4), 8.0, Color.BLACK)
	draw_rect(Rect2(x0 + w * 0.3, top + h * 0.68, w * 0.4, 14), Color.BLACK)
	_draw_bar(Rect2(x0, top - 58, w, 24), float(maxi(b.tower_hp, 0)) / float(b.tower_max), ENEMY_COLOR)
	_text(str(maxi(b.tower_hp, 0)), Vector2(x0 + w * 0.5, top - 46), 22, Color.WHITE)

func _draw_bar(r: Rect2, frac: float, color: Color) -> void:
	draw_rect(r, Color(0, 0, 0, 0.6))
	draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(frac, 0.0, 1.0), r.size.y)), color)

func _draw_gate(b: Battle, g: Battle.Gate) -> void:
	var is_mul := g.kind == 1
	var col := Color(0.2, 0.9, 0.45) if is_mul else Color(0.25, 0.55, 1.0)
	var rect := Rect2(g.cx - g.w * 0.5, g.y - g.h * 0.5, g.w, g.h)
	draw_rect(rect, Color(col.r, col.g, col.b, 0.35 + g.flash * 2.0))
	draw_rect(rect, col, false, 3.0)
	var label := ("x%d" if is_mul else "+%d") % g.value
	_text(label, rect.get_center(), 34, Color.WHITE)

func _draw_hud() -> void:
	_text("Fase %d" % level_no, Vector2(110, 30), 30, Color(1, 1, 1, 0.9))
	_text(str(battle.score), Vector2(W - 100, 30), 30, Color(1, 0.9, 0.4))
	if screen == Screen.PLAY and level_no == 1 and battle.time < 4.0:
		_text("Arraste para mover e segure para atirar", Vector2(W * 0.5, battle.cannon_y - 150), 30, Color(1, 1, 1, 0.8))

func _draw_result() -> void:
	draw_rect(Rect2(0, 0, W, field_h), Color(0, 0, 0, 0.6))
	var won := battle.state == Battle.State.WON
	_text("VITÓRIA!" if won else "DERROTA", Vector2(W * 0.5, field_h * 0.28), 84, Color(0.4, 1, 0.5) if won else Color(1, 0.4, 0.4))
	_text("Pontos: %d" % battle.score, Vector2(W * 0.5, field_h * 0.28 + 90), 40, Color.WHITE)
	if won:
		_button("next", Rect2(W * 0.5 - 190, field_h * 0.48, 380, 100), "PRÓXIMA FASE", Color(0.20, 0.72, 0.38))
	else:
		_button("retry", Rect2(W * 0.5 - 190, field_h * 0.48, 380, 100), "TENTAR DE NOVO", Color(0.90, 0.45, 0.2))
	_button("menu", Rect2(W * 0.5 - 190, field_h * 0.48 + 140, 380, 90), "MENU", Color(0.35, 0.4, 0.55))

# ---------------------------------------------------------------- testes automáticos

func _arg(args: PackedStringArray, key: String, fallback: String) -> String:
	for a in args:
		if a.begins_with("--%s=" % key):
			return a.substr(key.length() + 3)
	return fallback

## Escolhe o x que passa pelos melhores portões e ainda acerta a torre.
func _bot_target(b: Battle) -> float:
	var best_x := 360.0
	var best_score := -1.0
	for step_i in 29:
		var x := 360.0 + (step_i / 2 + 1) * 20.0 * (1.0 if step_i % 2 == 0 else -1.0)
		if step_i == 0:
			x = 360.0
		x = clampf(x, Battle.CANNON_MIN, Battle.CANNON_MAX)
		var total := 1.0
		var rows := {}
		for g in b.gates:
			if absf(x - g.cx) <= g.w * 0.5 - 20.0:
				rows[g.y] = maxf(rows.get(g.y, 1.0), b.gate_multiplier(g))
		for m in rows.values():
			total *= m
		if x < Battle.TOWER_X0 + 10.0 or x > Battle.TOWER_X1 - 10.0:
			total *= 0.0001
		if total > best_score * 1.0001:
			best_score = total
			best_x = x
	return best_x

func _simulate(b: Battle, max_seconds: float) -> void:
	var t := 0.0
	while b.state == Battle.State.PLAYING and t < max_seconds:
		b.step(1.0 / 60.0, _bot_target(b), true)
		t += 1.0 / 60.0

func _run_bot() -> void:
	manual = true
	var count := int(_arg(OS.get_cmdline_user_args(), "levels", "12"))
	for n in range(1, count + 1):
		var b := Battle.new(Levels.get_level(n), field_h)
		_simulate(b, 240.0)
		print("fase %2d  %-5s  tempo %6.1fs  pontos %5d  torre %4d/%4d  pico aliados %3d  mortes %3d" % [
			n, ["JOGA", "VENCE", "PERDE"][b.state], b.time, b.score, maxi(b.tower_hp, 0), b.tower_max, b.peak_allies, b.kills])
	get_tree().quit()

func _run_shot(args: PackedStringArray) -> void:
	manual = true
	var out := _arg(args, "shot", "shot.png")
	var scr := _arg(args, "screen", "play")
	var seconds := float(_arg(args, "t", "5"))
	level_no = int(_arg(args, "level", "1"))
	if scr != "menu":
		_start_level(level_no)
		_simulate(battle, seconds)
		if battle.state != Battle.State.PLAYING:
			_finish()
			result_wait = 0.0
	queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out)
	get_tree().quit()
