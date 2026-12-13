extends Node
## Sound-effect player. Loads audio lazily after Godot's first import scan,
## avoiding editor autoload parse failures on a clean checkout.
## Each play call uses a fresh player so sounds can overlap.

const SOUNDS := {
	"click": "res://assets/audio/click.wav",
	"cash": "res://assets/audio/cash.wav",
	"complete": "res://assets/audio/mission_complete.wav",
	"fail": "res://assets/audio/mission_fail.wav",
	"horn": "res://assets/audio/horn.wav",
	"pickup": "res://assets/audio/pickup.wav",
}

var _players: Array = []
var _stream_cache: Dictionary = {}


func play(sound_name: String, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	if not SOUNDS.has(sound_name):
		return
	var stream: AudioStream = _stream_cache.get(sound_name)
	if stream == null:
		stream = load(SOUNDS[sound_name]) as AudioStream
		if stream == null:
			push_warning("Could not load sound: " + SOUNDS[sound_name])
			return
		_stream_cache[sound_name] = stream
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = pitch
	player.bus = "Master"
	add_child(player)
	_players.append(player)
	player.finished.connect(_on_player_finished.bind(player))
	player.play()


func _on_player_finished(player: AudioStreamPlayer) -> void:
	_players.erase(player)
	player.queue_free()
