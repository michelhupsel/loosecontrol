class_name Levels
extends RefCounted
## Definição de fases por dados. Gera a fase N de forma determinística.

static func get_level(n: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7919 * n
	var boss := n % 5 == 0
	var tower_hp := int((350.0 + n * 150.0 + n * n * 25.0) * (1.5 if boss else 1.0))
	var rows := 1 + (1 if n >= 4 else 0) + (1 if n >= 9 else 0)
	var gates: Array = []
	for r in rows:
		var t := 0.5 if rows == 1 else float(r) / float(rows - 1)
		if rng.randf() < 0.55:
			gates.append(_gate(rng, 185.0, 330.0, t, n, false))
			gates.append(_gate(rng, 535.0, 330.0, t, n, false))
		else:
			gates.append(_gate(rng, 360.0, 260.0, t, n, n >= 3))
	var turrets: Array = []
	var turret_count := 0 if n < 6 else (1 if n < 11 else 2)
	for k in turret_count:
		turrets.append({"x": 62.0 if k % 2 == 0 else 658.0, "t": 0.1 + 0.5 * k, "hp": 12 + n * 3})
	return {
		"number": n,
		"theme": int((n - 1) / 5) % 4,
		"turrets": turrets,
		"runner_chance": clampf((n - 2) * 0.05, 0.0, 0.3) if n >= 3 else 0.0,
		"boss": boss,
		"tower_hp": tower_hp,
		"spawn_interval": maxf(0.9, 2.4 - n * 0.1),
		"wave_size": 1 + int(n / 4),
		"brute_chance": clampf((n - 2) * 0.06, 0.0, 0.5),
		"enemy_speed": 50.0 + minf(n * 3.0, 40.0),
		"boss_hp": 30 + n * 8,
		"gates": gates,
	}

static func _gate(rng: RandomNumberGenerator, cx: float, w: float, t: float, n: int, moving: bool) -> Dictionary:
	var is_mul := rng.randf() < 0.45
	var value := 2 if is_mul and rng.randf() < 0.75 else (3 if is_mul else rng.randi_range(2, 5))
	return {
		"kind": 1 if is_mul else 0,
		"value": value,
		"cx": cx,
		"w": w,
		"t": t,
		"speed": (60.0 + n * 6.0) if moving else 0.0,
		"grow_every": 0 if is_mul else 8,
	}
