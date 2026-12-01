class_name GameAudio
extends Node
## Efeitos sonoros e música do menu. Tudo vem de arquivos locais em res://assets/audio.

const NAMES := ["tiro", "portao", "morte", "torre", "canhao_defesa", "clique", "moeda", "vitoria", "derrota"]

var enabled := true
var _sfx := {}
var _pool: Array[AudioStreamPlayer] = []
var _music := AudioStreamPlayer.new()
var _last := {}
var _shot_count := 0

func _ready() -> void:
	for n in NAMES:
		_sfx[n] = load("res://assets/audio/%s.wav" % n)
	for i in 10:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)
	_music.stream = load("res://assets/audio/musica_menu.wav")
	_music.volume_db = -8.0
	_music.finished.connect(func() -> void:
		if enabled and _music_wanted:
			_music.play())
	add_child(_music)

var _music_wanted := false

func play(name: String, pitch: float = 1.0, db: float = 0.0, min_gap: float = 0.0) -> void:
	if not enabled:
		return
	var now := Time.get_ticks_msec() / 1000.0
	if min_gap > 0.0 and now - float(_last.get(name, -10.0)) < min_gap:
		return
	_last[name] = now
	for p in _pool:
		if not p.playing:
			p.stream = _sfx[name]
			p.pitch_scale = pitch
			p.volume_db = db
			p.play()
			return

## Consome os contadores de eventos da batalha e toca os sons correspondentes.
func play_battle(b: Battle) -> void:
	if b.ev_shot > 0:
		_shot_count += b.ev_shot
		play("tiro", 0.9 + float(_shot_count % 4) * 0.08, -12.0, 0.07)
	if b.ev_gate > 0:
		play("portao", 1.0, -10.0, 0.08)
	if b.ev_kill > 0:
		play("morte", randf_range(0.9, 1.15), -8.0, 0.05)
	if b.ev_tower > 0:
		play("torre", randf_range(0.95, 1.1), -9.0, 0.09)
	if b.ev_turret > 0:
		play("canhao_defesa", 1.0, -8.0, 0.1)
	b.ev_shot = 0
	b.ev_gate = 0
	b.ev_kill = 0
	b.ev_tower = 0
	b.ev_turret = 0

func music(on: bool) -> void:
	_music_wanted = on
	if on and enabled:
		if not _music.playing:
			_music.play()
	else:
		_music.stop()

func set_enabled(on: bool) -> void:
	enabled = on
	if not on:
		_music.stop()
		for p in _pool:
			p.stop()
	elif _music_wanted:
		_music.play()
