extends Node
## Simple UI/world sound player. Autoloaded as "Sfx".
## Streams are preloaded; each play call uses a fresh player so sounds overlap.

const SOUNDS := {
	"click": preload("res://assets/audio/click.wav"),
	"cash": preload("res://assets/audio/cash.wav"),
	"complete": preload("res://assets/audio/mission_complete.wav"),
	"fail": preload("res://assets/audio/mission_fail.wav"),
	"horn": preload("res://assets/audio/horn.wav"),
	"pickup": preload("res://assets/audio/pickup.wav"),
}

var _players: Array = []


func play(sound_name: String, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	if not SOUNDS.has(sound_name):
		return
	var player := AudioStreamPlayer.new()
	player.stream = SOUNDS[sound_name]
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
