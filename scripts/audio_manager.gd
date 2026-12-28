class_name AudioManager
extends Node

var _sounds: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _ambience_player: AudioStreamPlayer

# Attenuazione globale per mantenere gli effetti morbidi ed equilibrati sotto telecronaca e inni
const SFX_GAIN_DB := -10.0

func _ready() -> void:
	var files := {
		"click": "res://assets/audio_pro/click.wav",
		"select": "res://assets/audio_pro/select.wav",
		"pass": "res://assets/audio_pro/pass.wav",
		"shoot": "res://assets/audio_pro/shoot.wav",
		"splash": "res://assets/audio_pro/splash_big.wav",
		"dash": "res://assets/audio_pro/splash_light.wav",
		"tackle": "res://assets/audio_pro/tackle.wav",
		"save": "res://assets/audio_pro/save.wav",
		"special": "res://assets/audio_pro/special.wav",
		"goal": "res://assets/audio_pro/goal.wav",
		"whistle": "res://assets/audio_pro/whistle.wav",
		"hit": "res://assets/audio_pro/buzzer.wav",
		"tick": "res://assets/audio_pro/tick.wav",
	}
	for k in files.keys():
		if ResourceLoader.exists(files[k]):
			_sounds[k] = load(files[k])

	for i in range(12):
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_players.append(p)

	# Sottofondo morbido 44.1kHz di piscina olimpica
	if ResourceLoader.exists("res://assets/audio_pro/ambience.wav"):
		var amb := load("res://assets/audio_pro/ambience.wav") as AudioStreamWAV
		if amb != null:
			amb.loop_mode = AudioStreamWAV.LOOP_FORWARD
			amb.loop_begin = 0
			amb.loop_end = int(amb.get_length() * amb.mix_rate)
			_ambience_player = AudioStreamPlayer.new()
			_ambience_player.stream = amb
			_ambience_player.volume_db = -28.0
			_ambience_player.bus = "Master"
			add_child(_ambience_player)
			_ambience_player.play()

func play(sound_name: String, volume_db: float = -3.0, pitch: float = 1.0) -> void:
	if not _sounds.has(sound_name):
		return
	var stream: AudioStream = _sounds[sound_name]
	var final_db := volume_db + SFX_GAIN_DB
	for p in _players:
		if not p.playing:
			p.stream = stream
			p.volume_db = final_db
			p.pitch_scale = pitch
			p.play()
			return
	_players[0].stream = stream
	_players[0].volume_db = final_db
	_players[0].pitch_scale = pitch
	_players[0].play()
