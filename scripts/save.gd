class_name SaveData
extends RefCounted
## Progresso local (user://), sem nenhuma rede. Mantém o arquivo em memória.

const PATH := "user://loosecontrol.cfg"
const MAX_UPGRADE := 6
const UPGRADES := ["fire", "hp", "power"]

static var _cfg: ConfigFile

static func _c() -> ConfigFile:
	if _cfg == null:
		_cfg = ConfigFile.new()
		_cfg.load(PATH)
	return _cfg

static func _put(section: String, key: String, value: Variant) -> void:
	_c().set_value(section, key, value)
	_c().save(PATH)

static func level() -> int:
	return int(_c().get_value("progress", "level", 1))

static func best_score() -> int:
	return int(_c().get_value("progress", "best_score", 0))

static func coins() -> int:
	return int(_c().get_value("progress", "coins", 0))

static func sound_on() -> bool:
	return bool(_c().get_value("settings", "sound", true))

static func set_sound(on: bool) -> void:
	_put("settings", "sound", on)

static func upgrade(id: String) -> int:
	return int(_c().get_value("upgrades", id, 0))

static func upgrades() -> Dictionary:
	var d := {}
	for id in UPGRADES:
		d[id] = upgrade(id)
	return d

static func upgrade_cost(id: String) -> int:
	return 40 + 35 * upgrade(id) * upgrade(id) + 40 * upgrade(id)

static func buy_upgrade(id: String) -> bool:
	var lvl := upgrade(id)
	var cost := upgrade_cost(id)
	if lvl >= MAX_UPGRADE or coins() < cost:
		return false
	_c().set_value("progress", "coins", coins() - cost)
	_put("upgrades", id, lvl + 1)
	return true

static func record(level_reached: int, score: int, earned_coins: int) -> void:
	_c().set_value("progress", "level", maxi(level_reached, level()))
	_c().set_value("progress", "best_score", maxi(score, best_score()))
	_put("progress", "coins", coins() + earned_coins)
