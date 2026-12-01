class_name Battle
extends RefCounted
## Simulação pura de uma fase (sem desenho). Regras:
## - o canhão atira unidades em linha reta enquanto o jogador segura;
## - portões somam (+N) ou multiplicam (xN) as unidades que passam;
## - aliados e inimigos trocam dano ao se tocar e morrem quando a vida zera;
## - aliado que alcança a torre causa dano e é consumido;
## - vitória ao destruir a torre; derrota se um inimigo chegar à linha da base.

enum State { PLAYING, WON, LOST }

const W := 720.0
const TOWER_X0 := 180.0
const TOWER_X1 := 540.0
const TOWER_TOP := 70.0
const TOWER_BOTTOM := 230.0
const CANNON_MIN := 70.0
const CANNON_MAX := 650.0
const CANNON_SPEED := 2200.0
const BASE_FIRE_INTERVAL := 0.11
const ALLY_SPEED := 320.0
const MAX_ALLIES := 450
const MAX_ENEMIES := 200
const CELL := 48.0
const GATE_MAX_VALUE := 12

const NORMAL := 0
const BRUTE := 1
const BOSS := 2
const RUNNER := 3

class Unit:
	var x := 0.0
	var y := 0.0
	var hp := 1
	var max_hp := 1
	var dmg := 1
	var r := 9.0
	var speed := 0.0
	var phase := 0.0
	var kind := 0
	var gates := 0
	var alive := true

class Turret:
	var x := 60.0
	var y := 330.0
	var r := 30.0
	var hp := 20
	var max_hp := 20
	var timer := 1.0
	var interval := 1.4
	var reach := 340.0
	var beam := 0.0
	var beam_to := Vector2.ZERO
	var alive := true

class Gate:
	var kind := 0 # 0 soma, 1 multiplica
	var value := 2
	var cx := 360.0
	var w := 300.0
	var y := 600.0
	var h := 46.0
	var speed := 0.0
	var dir := 1.0
	var grow_every := 0
	var passes := 0
	var flash := 0.0

var level: Dictionary
var field_h: float
var cannon_x := 360.0
var cannon_y: float
var base_y: float
var allies: Array[Unit] = []
var enemies: Array[Unit] = []
var gates: Array[Gate] = []
var turrets: Array[Turret] = []
var fire_interval := BASE_FIRE_INTERVAL
var ally_hp := 1
var ally_dmg := 1
## Contadores de eventos para o áudio; quem consome zera.
var ev_shot := 0
var ev_gate := 0
var ev_kill := 0
var ev_tower := 0
var ev_turret := 0
var tower_hp: int
var tower_max: int
var tower_flash := 0.0
var score := 0
var kills := 0
var state := State.PLAYING
var time := 0.0
var peak_allies := 0

var _fire_timer := BASE_FIRE_INTERVAL
var _spawn_timer := 1.0
var _boss_spawned := 0
var _rng := RandomNumberGenerator.new()

func _init(level_data: Dictionary, height: float, upgrades: Dictionary = {}) -> void:
	level = level_data
	fire_interval = BASE_FIRE_INTERVAL - 0.004 * int(upgrades.get("fire", 0))
	ally_hp = 1 + int(int(upgrades.get("hp", 0)) / 2)
	ally_dmg = 1 + int(int(upgrades.get("power", 0)) / 3)
	_fire_timer = fire_interval
	field_h = height
	cannon_y = height - 150.0
	base_y = height - 70.0
	tower_max = int(level["tower_hp"])
	tower_hp = tower_max
	_rng.seed = 104729 * int(level["number"])
	var top := TOWER_BOTTOM + 170.0
	var bottom := cannon_y - 260.0
	for g: Dictionary in level["gates"]:
		var gate := Gate.new()
		gate.kind = g["kind"]
		gate.value = g["value"]
		gate.cx = g["cx"]
		gate.w = g["w"]
		gate.y = lerpf(top, bottom, g["t"])
		gate.speed = g["speed"]
		gate.grow_every = g["grow_every"]
		gates.append(gate)
	for t: Dictionary in level["turrets"]:
		var turret := Turret.new()
		turret.x = t["x"]
		turret.y = lerpf(TOWER_BOTTOM + 70.0, top - 30.0, t["t"])
		turret.hp = int(t["hp"])
		turret.max_hp = turret.hp
		turret.timer = 1.0 + t["t"]
		turrets.append(turret)

func step(dt: float, target_x: float, firing: bool) -> void:
	if state != State.PLAYING:
		return
	time += dt
	tower_flash = maxf(0.0, tower_flash - dt)
	cannon_x = move_toward(cannon_x, clampf(target_x, CANNON_MIN, CANNON_MAX), CANNON_SPEED * dt)
	_fire(dt, firing)
	_move_gates(dt)
	_update_turrets(dt)
	_spawn_enemies(dt)
	_move_allies(dt)
	_move_enemies(dt)
	_fight()
	_compact()
	peak_allies = maxi(peak_allies, allies.size())
	if tower_hp <= 0:
		_win()
	else:
		for e in enemies:
			if e.y >= base_y:
				state = State.LOST
				return

func gate_multiplier(g: Gate) -> float:
	return float(g.value) if g.kind == 1 else 1.0 + float(g.value)

func _win() -> void:
	state = State.WON
	score += 100 * int(level["number"])
	enemies.clear()

func _fire(dt: float, firing: bool) -> void:
	if not firing:
		_fire_timer = minf(_fire_timer + dt, fire_interval)
		return
	_fire_timer += dt
	while _fire_timer >= fire_interval:
		_fire_timer -= fire_interval
		if allies.size() < MAX_ALLIES:
			ev_shot += 1
			var u := Unit.new()
			u.hp = ally_hp
			u.max_hp = ally_hp
			u.dmg = ally_dmg
			u.x = cannon_x + _rng.randf_range(-4.0, 4.0)
			u.y = cannon_y - 30.0
			allies.append(u)

func _move_gates(dt: float) -> void:
	for g in gates:
		g.flash = maxf(0.0, g.flash - dt)
		if g.speed > 0.0:
			g.cx += g.dir * g.speed * dt
			var lo := g.w * 0.5 + 10.0
			var hi := W - g.w * 0.5 - 10.0
			if g.cx < lo:
				g.cx = lo
				g.dir = 1.0
			elif g.cx > hi:
				g.cx = hi
				g.dir = -1.0

func _spawn_enemies(dt: float) -> void:
	if level["boss"]:
		if _boss_spawned == 0 and time >= 2.0:
			_boss_spawned = 1
			_spawn(BOSS)
		elif _boss_spawned == 1 and tower_hp * 2 <= tower_max:
			_boss_spawned = 2
			_spawn(BOSS)
	_spawn_timer -= dt
	if _spawn_timer > 0.0:
		return
	_spawn_timer = level["spawn_interval"]
	for i in int(level["wave_size"]):
		var roll := _rng.randf()
		if roll < float(level["brute_chance"]):
			_spawn(BRUTE)
		elif roll < float(level["brute_chance"]) + float(level["runner_chance"]):
			_spawn(RUNNER)
		else:
			_spawn(NORMAL)

func _spawn(kind: int) -> void:
	if enemies.size() >= MAX_ENEMIES:
		return
	var e := Unit.new()
	e.kind = kind
	e.x = _rng.randf_range(TOWER_X0 + 30.0, TOWER_X1 - 30.0)
	e.y = TOWER_BOTTOM + 10.0
	e.phase = _rng.randf() * TAU
	var base_speed: float = level["enemy_speed"]
	match kind:
		RUNNER:
			e.hp = 1
			e.r = 7.0
			e.speed = base_speed * 1.6
		BRUTE:
			e.hp = 5
			e.r = 15.0
			e.speed = base_speed * 0.7
		BOSS:
			e.hp = int(level["boss_hp"])
			e.r = 34.0
			e.speed = base_speed * 0.5
		_:
			e.hp = 1
			e.speed = base_speed
	e.max_hp = e.hp
	enemies.append(e)

func _move_allies(dt: float) -> void:
	for u in allies:
		u.y -= ALLY_SPEED * dt
		for i in gates.size():
			var g := gates[i]
			if (u.gates & (1 << i)) != 0:
				continue
			if absf(u.y - g.y) <= g.h * 0.5 and absf(u.x - g.cx) <= g.w * 0.5:
				_pass_gate(u, i, g)
		for t in turrets:
			if t.alive and (u.x - t.x) * (u.x - t.x) + (u.y - t.y) * (u.y - t.y) <= (t.r + u.r) * (t.r + u.r):
				t.hp -= u.dmg
				u.alive = false
				ev_tower += 1
				if t.hp <= 0:
					t.alive = false
					score += 50
					ev_kill += 1
				break
		if not u.alive:
			continue
		if u.y <= TOWER_BOTTOM and u.x >= TOWER_X0 and u.x <= TOWER_X1:
			tower_hp -= u.dmg
			ev_tower += 1
			tower_flash = 0.1
			score += 1
			u.alive = false
		elif u.y < -30.0:
			u.alive = false

func _pass_gate(u: Unit, index: int, g: Gate) -> void:
	var bit := 1 << index
	u.gates |= bit
	var extras := g.value if g.kind == 0 else g.value - 1
	for k in extras:
		if allies.size() >= MAX_ALLIES:
			break
		var c := Unit.new()
		c.x = clampf(u.x + _rng.randf_range(-16.0, 16.0), 12.0, W - 12.0)
		c.y = u.y + _rng.randf_range(0.0, 14.0)
		c.gates = u.gates
		c.hp = ally_hp
		c.max_hp = ally_hp
		c.dmg = ally_dmg
		allies.append(c)
	ev_gate += 1
	g.flash = 0.15
	g.passes += 1
	if g.kind == 0 and g.grow_every > 0 and g.passes % g.grow_every == 0 and g.value < GATE_MAX_VALUE:
		g.value += 1

func _update_turrets(dt: float) -> void:
	for t in turrets:
		t.beam = maxf(0.0, t.beam - dt)
		if not t.alive:
			continue
		t.timer -= dt
		if t.timer > 0.0:
			continue
		var best: Unit = null
		var best_d := t.reach * t.reach
		for a in allies:
			var d := (a.x - t.x) * (a.x - t.x) + (a.y - t.y) * (a.y - t.y)
			if a.alive and d < best_d:
				best_d = d
				best = a
		if best != null:
			t.timer = t.interval
			t.beam = 0.12
			t.beam_to = Vector2(best.x, best.y)
			best.hp -= 1
			if best.hp <= 0:
				best.alive = false
			ev_turret += 1
		else:
			t.timer = 0.2

func _move_enemies(dt: float) -> void:
	for e in enemies:
		e.y += e.speed * dt
		e.x = clampf(e.x + sin(time * 2.0 + e.phase) * 18.0 * dt, 20.0, W - 20.0)

func _fight() -> void:
	if enemies.is_empty() or allies.is_empty():
		return
	var grid := {}
	for e in enemies:
		var key := _cell(e.x, e.y)
		if grid.has(key):
			grid[key].append(e)
		else:
			grid[key] = [e]
	for a in allies:
		if not a.alive:
			continue
		var cx := int(a.x / CELL)
		var cy := int(a.y / CELL)
		var hit := false
		for dx in range(-1, 2):
			for dy in range(-1, 2):
				var key := (cx + dx) + (cy + dy) * 1000
				if not grid.has(key):
					continue
				for e: Unit in grid[key]:
					if not e.alive:
						continue
					var rr := a.r + e.r
					if (a.x - e.x) * (a.x - e.x) + (a.y - e.y) * (a.y - e.y) <= rr * rr:
						_hit(a, e)
						hit = true
						break
				if hit:
					break
			if hit:
				break

func _hit(a: Unit, e: Unit) -> void:
	e.hp -= a.dmg
	a.hp -= 1
	if a.hp <= 0:
		a.alive = false
	if e.hp <= 0:
		e.alive = false
		kills += 1
		ev_kill += 1
		score += 300 if e.kind == BOSS else (30 if e.kind == BRUTE else (15 if e.kind == RUNNER else 10))

func _cell(x: float, y: float) -> int:
	return int(x / CELL) + int(y / CELL) * 1000

func _compact() -> void:
	var keep_a: Array[Unit] = []
	for u in allies:
		if u.alive:
			keep_a.append(u)
	allies = keep_a
	var keep_e: Array[Unit] = []
	for e in enemies:
		if e.alive:
			keep_e.append(e)
	enemies = keep_e
