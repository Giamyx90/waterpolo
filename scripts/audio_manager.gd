class_name AudioManager
extends Node

var _sounds: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _ambience_player: AudioStreamPlayer

func _ready() -> void:
	var files := {
		"click": "res://assets/audio/click_001.wav",
		"select": "res://assets/audio/select_001.wav",
		"pass": "res://assets/audio/pluck_001.wav",
		"shoot": "res://assets/audio/drop_002.wav",
		"splash": "res://assets/audio/drop_001.wav",
		"dash": "res://assets/audio/drop_003.wav",
		"tackle": "res://assets/audio/bong_001.wav",
		"save": "res://assets/audio/glass_001.wav",
		"special": "res://assets/audio/maximize_001.wav",
		"goal": "res://assets/audio/confirmation_002.wav",
		"whistle": "res://assets/audio/confirmation_001.wav",
		"hit": "res://assets/audio/error_001.wav",
		"tick": "res://assets/audio/tick_001.wav",
	}
	for k in files.keys():
		if ResourceLoader.exists(files[k]):
			_sounds[k] = load(files[k])

	for i in range(10):
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_players.append(p)

	# Sottofondo realistico di piscina olimpica + brusio pubblico (generato in loop leggero 16-bit)
	_ambience_player = AudioStreamPlayer.new()
	_ambience_player.stream = _build_pool_ambience()
	_ambience_player.volume_db = -22.0
	_ambience_player.bus = "Master"
	add_child(_ambience_player)
	_ambience_player.play()

func _build_pool_ambience() -> AudioStreamWAV:
	var sr := 11025
	var n := sr * 2 # 2 secondi in loop morbido
	var data := PackedByteArray()
	data.resize(n * 2)
	var lp1 := 0.0
	var lp2 := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	for i in range(n):
		var white := rng.randf_range(-1.0, 1.0)
		lp1 = lp1 * 0.96 + white * 0.04
		lp2 = lp2 * 0.985 + lp1 * 0.015
		var swell := 0.78 + 0.22 * sin(float(i) / float(n) * TAU)
		var sample := clampf((lp1 * 0.6 + lp2 * 2.2) * swell * 0.48, -1.0, 1.0)
		var pcm := int(sample * 32767.0)
		data.encode_s16(i * 2, pcm)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sr
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = n
	wav.data = data
	return wav

func play(sound_name: String, volume_db: float = -4.0, pitch: float = 1.0) -> void:
	if not _sounds.has(sound_name):
		return
	var stream: AudioStream = _sounds[sound_name]
	for p in _players:
		if not p.playing:
			p.stream = stream
			p.volume_db = volume_db
			p.pitch_scale = pitch
			p.play()
			return
	_players[0].stream = stream
	_players[0].volume_db = volume_db
	_players[0].pitch_scale = pitch
	_players[0].play()
