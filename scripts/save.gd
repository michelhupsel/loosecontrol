class_name SaveData
extends RefCounted
## Progresso local (user://), sem nenhuma rede.

const PATH := "user://loosecontrol.cfg"

static func _load() -> ConfigFile:
	var cfg := ConfigFile.new()
	cfg.load(PATH)
	return cfg

static func level() -> int:
	return int(_load().get_value("progress", "level", 1))

static func best_score() -> int:
	return int(_load().get_value("progress", "best_score", 0))

static func record(level_reached: int, score: int) -> void:
	var cfg := _load()
	cfg.set_value("progress", "level", maxi(level_reached, int(cfg.get_value("progress", "level", 1))))
	cfg.set_value("progress", "best_score", maxi(score, int(cfg.get_value("progress", "best_score", 0))))
	cfg.save(PATH)
