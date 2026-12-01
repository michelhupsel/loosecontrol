extends Node2D
## Telas (menu, loja, jogo, pausa, resultado), entrada por toque e desenho.
## A lógica de jogo vive em Battle; o áudio em GameAudio; o progresso em SaveData.

enum Screen { MENU, SHOP, PLAY, PAUSE, RESULT }

const W := 720.0
const ALLY_COLOR := Color(0.25, 0.62, 1.0)
const ENEMY_COLOR := Color(0.95, 0.27, 0.33)
const RUNNER_COLOR := Color(1.0, 0.75, 0.2)
const BRUTE_COLOR := Color(0.62, 0.30, 0.85)
const BOSS_COLOR := Color(0.30, 0.78, 0.35)
const THEMES := [
	{"top": Color(0.10, 0.13, 0.24), "bottom": Color(0.06, 0.07, 0.14), "tower": Color(0.42, 0.34, 0.48)},
	{"top": Color(0.22, 0.10, 0.10), "bottom": Color(0.10, 0.05, 0.07), "tower": Color(0.58, 0.30, 0.25)},
	{"top": Color(0.07, 0.21, 0.18), "bottom": Color(0.04, 0.10, 0.10), "tower": Color(0.30, 0.52, 0.42)},
	{"top": Color(0.17, 0.12, 0.27), "bottom": Color(0.08, 0.05, 0.15), "tower": Color(0.56, 0.46, 0.72)},
]
const SHOP_ITEMS := [
	{"id": "fire", "name": "Cadência", "desc": "O canhão atira mais rápido"},
	{"id": "hp", "name": "Resistência", "desc": "Unidades aguentam mais golpes"},
	{"id": "power", "name": "Poder", "desc": "Mais dano por unidade"},
]

var screen := Screen.MENU
var battle: Battle
var level_no := 1
var pointer_x := 360.0
var pressing := false
var result_wait := 0.0
var result_coins := 0
var field_h := 1280.0
var inset_top := 0.0
var inset_bottom := 0.0
var font: Font = ThemeDB.fallback_font
var buttons: Dictionary = {}
var manual := false
var audio: GameAudio

func _ready() -> void:
	field_h = get_viewport_rect().size.y
	if OS.has_feature("ios") or OS.has_feature("android"):
		var win := DisplayServer.window_get_size()
		var safe := DisplayServer.get_display_safe_area()
		if win.y > 0 and safe.size.y > 0:
			var k := field_h / float(win.y)
			inset_top = maxf(0.0, float(safe.position.y)) * k
			inset_bottom = maxf(0.0, float(win.y - safe.end.y)) * k
	level_no = SaveData.level()
	var args := OS.get_cmdline_user_args()
	if "--bot" in args:
		_run_bot()
		return
	manual = _arg(args, "shot", "") != ""
	if not manual:
		audio = GameAudio.new()
		add_child(audio)
		audio.set_enabled(SaveData.sound_on())
		audio.music(true)
	else:
		_run_shot(args)

func _process(delta: float) -> void:
	if manual:
		return
	if screen == Screen.PLAY:
		battle.step(minf(delta, 0.05), pointer_x, pressing)
		audio.play_battle(battle)
		if battle.state != Battle.State.PLAYING:
			_finish()
	elif screen == Screen.RESULT:
		result_wait = maxf(0.0, result_wait - delta)
	queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and screen == Screen.PLAY:
		_go(Screen.PAUSE)

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var p := get_local_mouse_position()
		pressing = event.pressed and screen == Screen.PLAY
		pointer_x = p.x
		if event.pressed:
			_tap(p)
	elif event is InputEventMouseMotion:
		pointer_x = get_local_mouse_position().x

func _go(s: Screen) -> void:
	screen = s
	buttons.clear()
	pressing = false
	if audio != null:
		audio.music(s == Screen.MENU or s == Screen.SHOP)

func _start_level(n: int) -> void:
	level_no = n
	var up := SaveData.upgrades()
	battle = Battle.new(Levels.get_level(n), field_h - inset_top - inset_bottom, up)
	pointer_x = battle.cannon_x
	_go(Screen.PLAY)

func _finish() -> void:
	var won := battle.state == Battle.State.WON
	result_coins = int(battle.score / 8) + (20 + 5 * level_no if won else 0)
	if not manual:
		SaveData.record(level_no + 1 if won else level_no, battle.score, result_coins)
		audio.play("vitoria" if won else "derrota")
	result_wait = 0.7
	_go(Screen.RESULT)

func _hit(id: String, p: Vector2) -> bool:
	return buttons.has(id) and buttons[id].has_point(p)

func _tap(p: Vector2) -> void:
	match screen:
		Screen.MENU:
			if _hit("play", p):
				audio.play("clique")
				_start_level(level_no)
			elif _hit("shop", p):
				audio.play("clique")
				_go(Screen.SHOP)
			elif _hit("prev", p) and level_no > 1:
				level_no -= 1
				audio.play("clique")
			elif _hit("up", p) and level_no < SaveData.level():
				level_no += 1
				audio.play("clique")
			elif _hit("sound", p):
				SaveData.set_sound(not SaveData.sound_on())
				audio.set_enabled(SaveData.sound_on())
				audio.play("clique")
		Screen.SHOP:
			if _hit("back", p):
				audio.play("clique")
				_go(Screen.MENU)
			for item in SHOP_ITEMS:
				if _hit("buy_" + item["id"], p) and SaveData.buy_upgrade(item["id"]):
					audio.play("moeda")
		Screen.PLAY:
			if _hit("pause", p):
				audio.play("clique")
				_go(Screen.PAUSE)
		Screen.PAUSE:
			if _hit("resume", p):
				audio.play("clique")
				screen = Screen.PLAY
				buttons.clear()
			elif _hit("menu", p):
				audio.play("clique")
				level_no = SaveData.level()
				_go(Screen.MENU)
		Screen.RESULT:
			if result_wait > 0.0:
				return
			if _hit("next", p):
				audio.play("clique")
				_start_level(level_no + 1)
			elif _hit("retry", p):
				audio.play("clique")
				_start_level(level_no)
			elif _hit("shop", p):
				audio.play("clique")
				_go(Screen.SHOP)
			elif _hit("menu", p):
				audio.play("clique")
				level_no = SaveData.level()
				_go(Screen.MENU)

# ---------------------------------------------------------------- desenho

func _theme() -> Dictionary:
	if battle != null and (screen == Screen.PLAY or screen == Screen.PAUSE or screen == Screen.RESULT):
		return THEMES[int(battle.level["theme"])]
	return THEMES[0]

func _draw() -> void:
	_draw_background()
	match screen:
		Screen.MENU:
			_draw_menu()
		Screen.SHOP:
			_draw_shop()
		Screen.PLAY, Screen.PAUSE, Screen.RESULT:
			draw_set_transform(Vector2(0, inset_top))
			_draw_battle()
			draw_set_transform(Vector2.ZERO)
			_draw_hud()
			if screen == Screen.PAUSE:
				_draw_pause()
			elif screen == Screen.RESULT:
				_draw_result()

func _draw_background() -> void:
	var th := _theme()
	draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(W, 0), Vector2(W, field_h), Vector2(0, field_h)]),
		PackedColorArray([th["top"], th["top"], th["bottom"], th["bottom"]]))
	for i in 5:
		var x := 60.0 + i * 150.0
		draw_line(Vector2(x, 0), Vector2(x, field_h), Color(1, 1, 1, 0.025), 2.0)

func _text(s: String, center: Vector2, size: int, color: Color) -> void:
	draw_string(font, Vector2(center.x - 400.0, center.y + size * 0.35), s, HORIZONTAL_ALIGNMENT_CENTER, 800.0, size, color)

func _text_left(s: String, pos: Vector2, size: int, color: Color) -> void:
	draw_string(font, Vector2(pos.x, pos.y + size * 0.35), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

func _button(id: String, rect: Rect2, label: String, color: Color, size: int = 40) -> void:
	buttons[id] = rect
	draw_rect(Rect2(rect.position + Vector2(0, 6), rect.size), color.darkened(0.45))
	draw_rect(rect, color)
	_text(label, rect.get_center(), size, Color.WHITE)

func _draw_menu() -> void:
	var cy := field_h
	_text("LooseControl", Vector2(W * 0.5, cy * 0.15), 84, Color.WHITE)
	_draw_ally(Vector2(W * 0.5 - 110, cy * 0.26), 36.0)
	_draw_enemy(Vector2(W * 0.5, cy * 0.26), 36.0, Battle.NORMAL)
	_draw_enemy(Vector2(W * 0.5 + 110, cy * 0.26), 30.0, Battle.RUNNER)
	var unlocked := SaveData.level()
	_button("prev", Rect2(W * 0.5 - 250, cy * 0.36, 90, 90), "<", Color(0.35, 0.4, 0.55) if level_no > 1 else Color(0.2, 0.22, 0.3))
	_text("Fase %d" % level_no, Vector2(W * 0.5, cy * 0.36 + 45), 52, Color(1, 1, 1, 0.9))
	_button("up", Rect2(W * 0.5 + 160, cy * 0.36, 90, 90), ">", Color(0.35, 0.4, 0.55) if level_no < unlocked else Color(0.2, 0.22, 0.3))
	_button("play", Rect2(W * 0.5 - 170, cy * 0.48, 340, 110), "JOGAR", Color(0.20, 0.72, 0.38))
	_button("shop", Rect2(W * 0.5 - 170, cy * 0.48 + 150, 340, 90), "LOJA", Color(0.90, 0.60, 0.15))
	_text("Moedas: %d" % SaveData.coins(), Vector2(W * 0.5, cy * 0.48 + 290), 36, Color(1, 0.9, 0.4))
	_text("Melhor pontuação: %d" % SaveData.best_score(), Vector2(W * 0.5, cy * 0.48 + 345), 28, Color(1, 1, 1, 0.6))
	_button("sound", Rect2(W * 0.5 - 130, cy - 150 - inset_bottom, 260, 70), "Som: ligado" if SaveData.sound_on() else "Som: mudo", Color(0.3, 0.34, 0.48), 28)

func _draw_shop() -> void:
	var cy := field_h
	_text("LOJA", Vector2(W * 0.5, cy * 0.1), 72, Color.WHITE)
	_text("Moedas: %d" % SaveData.coins(), Vector2(W * 0.5, cy * 0.1 + 80), 40, Color(1, 0.9, 0.4))
	var y := cy * 0.24
	for item in SHOP_ITEMS:
		var id: String = item["id"]
		var lvl := SaveData.upgrade(id)
		draw_rect(Rect2(40, y, W - 80, 190), Color(1, 1, 1, 0.07))
		_text_left(item["name"], Vector2(70, y + 36), 40, Color.WHITE)
		_text_left(item["desc"], Vector2(70, y + 82), 24, Color(1, 1, 1, 0.65))
		for i in SaveData.MAX_UPGRADE:
			draw_rect(Rect2(70 + i * 36, y + 112, 28, 16), ALLY_COLOR if i < lvl else Color(1, 1, 1, 0.15))
		if lvl >= SaveData.MAX_UPGRADE:
			_text("MÁXIMO", Vector2(W - 150, y + 100), 32, Color(0.4, 1, 0.5))
		else:
			var cost := SaveData.upgrade_cost(id)
			var ok := SaveData.coins() >= cost
			_button("buy_" + id, Rect2(W - 270, y + 120, 210, 60), "%d moedas" % cost, Color(0.20, 0.72, 0.38) if ok else Color(0.3, 0.32, 0.4), 26)
		y += 215.0
	_button("back", Rect2(W * 0.5 - 150, cy - 170 - inset_bottom, 300, 90), "VOLTAR", Color(0.35, 0.4, 0.55))

func _draw_battle() -> void:
	var b := battle
	draw_line(Vector2(0, b.base_y), Vector2(W, b.base_y), Color(1.0, 0.3, 0.3, 0.55), 4.0)
	_draw_tower(b)
	for t in b.turrets:
		if t.alive:
			_draw_turret(t)
	for g in b.gates:
		_draw_gate(g)
	for e in b.enemies:
		_draw_enemy(Vector2(e.x, e.y), e.r, e.kind)
		if (e.kind != Battle.NORMAL and e.hp < e.max_hp) or e.kind == Battle.BOSS:
			_draw_bar(Rect2(e.x - e.r, e.y - e.r - 14.0, e.r * 2.0, 7.0), float(e.hp) / float(e.max_hp), ENEMY_COLOR)
	for a in b.allies:
		_draw_ally(Vector2(a.x, a.y), a.r)
	for t in b.turrets:
		if t.beam > 0.0:
			draw_line(Vector2(t.x, t.y), t.beam_to, Color(1, 0.4, 0.3, 0.9), 4.0)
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
	elif kind == Battle.RUNNER:
		col = RUNNER_COLOR
	draw_colored_polygon(PackedVector2Array([p + Vector2(-r * 0.95, -r * 0.5), p + Vector2(-r * 0.55, -r * 1.35), p + Vector2(-r * 0.15, -r * 0.8)]), col.lightened(0.25))
	draw_colored_polygon(PackedVector2Array([p + Vector2(r * 0.95, -r * 0.5), p + Vector2(r * 0.55, -r * 1.35), p + Vector2(r * 0.15, -r * 0.8)]), col.lightened(0.25))
	draw_circle(p, r + 1.5, col.darkened(0.5))
	draw_circle(p, r, col)
	var eye := Color.WHITE if kind == Battle.RUNNER else Color(1, 0.95, 0.5)
	draw_circle(p + Vector2(-r * 0.36, -r * 0.1), r * 0.22, eye)
	draw_circle(p + Vector2(r * 0.36, -r * 0.1), r * 0.22, eye)
	draw_circle(p + Vector2(-r * 0.36, -r * 0.05), r * 0.09, Color.BLACK)
	draw_circle(p + Vector2(r * 0.36, -r * 0.05), r * 0.09, Color.BLACK)
	if kind == Battle.BRUTE or kind == Battle.BOSS:
		for sx in [-0.6, 0.0, 0.6]:
			draw_colored_polygon(PackedVector2Array([p + Vector2((sx - 0.2) * r, r * 0.45), p + Vector2(sx * r, r * 0.9), p + Vector2((sx + 0.2) * r, r * 0.45)]), Color.WHITE)
	else:
		draw_line(p + Vector2(-r * 0.4, r * 0.4), p + Vector2(r * 0.4, r * 0.4), Color.BLACK, maxf(2.0, r * 0.1))

func _draw_cannon(b: Battle) -> void:
	var p := Vector2(b.cannon_x, b.cannon_y)
	draw_rect(Rect2(p.x - 14, p.y - 62, 28, 56), Color(0.55, 0.6, 0.7))
	draw_rect(Rect2(p.x - 18, p.y - 66, 36, 14), Color(0.75, 0.8, 0.9))
	draw_circle(p, 46.0, Color(0.20, 0.24, 0.34))
	draw_circle(p, 38.0, ALLY_COLOR)
	draw_circle(p, 16.0, Color(1, 1, 1, 0.85))

func _draw_turret(t: Battle.Turret) -> void:
	var p := Vector2(t.x, t.y)
	draw_circle(p, t.r + 3.0, Color(0.15, 0.08, 0.1))
	draw_circle(p, t.r, Color(0.55, 0.2, 0.25))
	draw_circle(p, t.r * 0.5, Color(1, 0.4, 0.3))
	draw_circle(p, t.r * 0.2, Color.BLACK)
	_draw_bar(Rect2(p.x - t.r, p.y - t.r - 16.0, t.r * 2.0, 8.0), float(t.hp) / float(t.max_hp), ENEMY_COLOR)

func _draw_tower(b: Battle) -> void:
	var x0 := Battle.TOWER_X0
	var w := Battle.TOWER_X1 - Battle.TOWER_X0
	var top := Battle.TOWER_TOP
	var h := Battle.TOWER_BOTTOM - Battle.TOWER_TOP
	var col: Color = _theme()["tower"]
	if b.tower_flash > 0.0:
		col = col.lightened(0.45)
	if b.level["boss"]:
		draw_colored_polygon(PackedVector2Array([Vector2(x0 + 10, top - 20), Vector2(x0 + 40, top - 90), Vector2(x0 + 80, top - 20)]), col.lightened(0.2))
		draw_colored_polygon(PackedVector2Array([Vector2(x0 + w - 10, top - 20), Vector2(x0 + w - 40, top - 90), Vector2(x0 + w - 80, top - 20)]), col.lightened(0.2))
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

func _draw_gate(g: Battle.Gate) -> void:
	var is_mul := g.kind == 1
	var col := Color(0.2, 0.9, 0.45) if is_mul else Color(0.25, 0.55, 1.0)
	var rect := Rect2(g.cx - g.w * 0.5, g.y - g.h * 0.5, g.w, g.h)
	draw_rect(rect, Color(col.r, col.g, col.b, 0.35 + g.flash * 2.0))
	draw_rect(rect, col, false, 3.0)
	_text(("x%d" if is_mul else "+%d") % g.value, rect.get_center(), 34, Color.WHITE)

func _draw_hud() -> void:
	var y := inset_top + 30.0
	_text("Fase %d" % level_no, Vector2(110, y), 30, Color(1, 1, 1, 0.9))
	_text(str(battle.score), Vector2(W - 150, y), 30, Color(1, 0.9, 0.4))
	if screen == Screen.PLAY:
		var pr := Rect2(W - 78, y - 28, 60, 56)
		buttons["pause"] = pr
		draw_rect(pr, Color(1, 1, 1, 0.12))
		draw_rect(Rect2(pr.position + Vector2(18, 14), Vector2(8, 28)), Color.WHITE)
		draw_rect(Rect2(pr.position + Vector2(34, 14), Vector2(8, 28)), Color.WHITE)
		if level_no == 1 and battle.time < 4.0:
			_text("Arraste para mover e segure para atirar", Vector2(W * 0.5, inset_top + battle.cannon_y - 150), 30, Color(1, 1, 1, 0.8))

func _draw_pause() -> void:
	draw_rect(Rect2(0, 0, W, field_h), Color(0, 0, 0, 0.65))
	_text("PAUSADO", Vector2(W * 0.5, field_h * 0.3), 80, Color.WHITE)
	_button("resume", Rect2(W * 0.5 - 190, field_h * 0.45, 380, 100), "CONTINUAR", Color(0.20, 0.72, 0.38))
	_button("menu", Rect2(W * 0.5 - 190, field_h * 0.45 + 140, 380, 90), "MENU", Color(0.35, 0.4, 0.55))

func _draw_result() -> void:
	draw_rect(Rect2(0, 0, W, field_h), Color(0, 0, 0, 0.6))
	var won := battle.state == Battle.State.WON
	_text("VITÓRIA!" if won else "DERROTA", Vector2(W * 0.5, field_h * 0.24), 84, Color(0.4, 1, 0.5) if won else Color(1, 0.4, 0.4))
	_text("Pontos: %d" % battle.score, Vector2(W * 0.5, field_h * 0.24 + 90), 40, Color.WHITE)
	_text("+%d moedas" % result_coins, Vector2(W * 0.5, field_h * 0.24 + 145), 36, Color(1, 0.9, 0.4))
	if won:
		_button("next", Rect2(W * 0.5 - 190, field_h * 0.44, 380, 100), "PRÓXIMA FASE", Color(0.20, 0.72, 0.38))
	else:
		_button("retry", Rect2(W * 0.5 - 190, field_h * 0.44, 380, 100), "TENTAR DE NOVO", Color(0.90, 0.45, 0.2))
	_button("shop", Rect2(W * 0.5 - 190, field_h * 0.44 + 135, 380, 90), "LOJA", Color(0.90, 0.60, 0.15))
	_button("menu", Rect2(W * 0.5 - 190, field_h * 0.44 + 255, 380, 90), "MENU", Color(0.35, 0.4, 0.55))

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
	var args := OS.get_cmdline_user_args()
	var count := int(_arg(args, "levels", "12"))
	var lvl_up := int(_arg(args, "up", "0"))
	var up := {"fire": lvl_up, "hp": lvl_up, "power": lvl_up}
	for n in range(1, count + 1):
		var b := Battle.new(Levels.get_level(n), field_h, up)
		_simulate(b, 240.0)
		print("fase %2d  %-5s  tempo %6.1fs  pontos %5d  torre %4d/%4d  pico aliados %3d  mortes %3d" % [
			n, ["JOGA", "VENCE", "PERDE"][b.state], b.time, b.score, maxi(b.tower_hp, 0), b.tower_max, b.peak_allies, b.kills])
	get_tree().quit()

func _run_shot(args: PackedStringArray) -> void:
	var out := _arg(args, "shot", "shot.png")
	var scr := _arg(args, "screen", "play")
	var seconds := float(_arg(args, "t", "5"))
	level_no = int(_arg(args, "level", "1"))
	if scr == "shop":
		screen = Screen.SHOP
	elif scr != "menu":
		_start_level(level_no)
		_simulate(battle, seconds)
		if battle.state != Battle.State.PLAYING:
			_finish()
			result_wait = 0.0
		elif scr == "pause":
			screen = Screen.PAUSE
	queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out)
	get_tree().quit()
