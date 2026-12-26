class_name AudioManager
extends Node

var _sounds: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []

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
