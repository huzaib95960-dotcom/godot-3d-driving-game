# Static project/resource contract smoke test.
# Godot import and main-scene launch are separate CI steps; this script does
# not claim to compile scripts or simulate gameplay.

extends SceneTree

const REQUIRED_SCRIPTS := [
	"res://scripts/systems/globals.gd",
	"res://scripts/systems/sfx.gd",
	"res://scripts/vehicles/vehicle_defs.gd",
	"res://scripts/vehicles/vehicle_factory.gd",
	"res://scripts/vehicles/vehicle_controller.gd",
	"res://scripts/player/chase_camera.gd",
	"res://scripts/player/walk_controller.gd",
	"res://scripts/world/world_builder.gd",
	"res://scripts/world/prop_builder.gd",
	"res://scripts/world/world.gd",
	"res://scripts/traffic/traffic_car.gd",
	"res://scripts/traffic/traffic_manager.gd",
	"res://scripts/missions/mission_manager.gd",
	"res://scripts/ui/hud.gd",
	"res://scripts/ui/minimap.gd",
	"res://scripts/ui/mission_board.gd",
	"res://scripts/ui/garage_menu.gd",
	"res://scripts/ui/pause_menu.gd",
	"res://scripts/main_menu.gd",
]

const REQUIRED_AUDIO := [
	"res://assets/audio/engine_loop.wav",
	"res://assets/audio/click.wav",
	"res://assets/audio/cash.wav",
	"res://assets/audio/mission_complete.wav",
	"res://assets/audio/mission_fail.wav",
	"res://assets/audio/horn.wav",
	"res://assets/audio/pickup.wav",
]

const VEHICLE_IDS := [
	'"hatchback":', '"sedan":', '"sports_coupe":', '"pickup":', '"suv":',
	'"delivery_van":', '"classic":', '"offroader":', '"luxury":', '"performance":',
]

func _initialize() -> void:
	var failed := false
	for path in REQUIRED_SCRIPTS + REQUIRED_AUDIO + [
		"res://scenes/main_menu.tscn",
		"res://scenes/world.tscn",
		"res://project.godot",
	]:
		if not FileAccess.file_exists(path):
			push_error("Missing required project file: " + path)
			failed = true

	var defs := FileAccess.get_file_as_string("res://scripts/vehicles/vehicle_defs.gd")
	for vehicle_id in VEHICLE_IDS:
		if not defs.contains(vehicle_id):
			push_error("Missing vehicle definition: " + vehicle_id)
			failed = true

	var mission_source := FileAccess.get_file_as_string("res://scripts/missions/mission_manager.gd")
	if not mission_source.contains("var completed_mission: Dictionary = active_mission.duplicate(true)"):
		push_error("Completed mission copy is missing")
		failed = true
	if not mission_source.contains("mission_completed.emit(completed_mission, reward)"):
		push_error("Mission completion must emit the preserved record")
		failed = true

	var world_source := FileAccess.get_file_as_string("res://scripts/world/world.gd")
	if not world_source.contains("NOTIFICATION_APPLICATION_PAUSED"):
		push_error("Android suspension save hook is missing")
		failed = true
	if not world_source.contains("if d < 4.5:"):
		push_error("Vehicle re-entry range check is missing")
		failed = true

	var sfx_source := FileAccess.get_file_as_string("res://scripts/systems/sfx.gd")
	if sfx_source.contains("preload("):
		push_error("SFX must not preload imported WAV files during clean editor startup")
		failed = true
	if not sfx_source.contains("_stream_cache"):
		push_error("SFX stream cache is missing")
		failed = true

	if failed:
		print("SMOKE_TEST_FAILED")
		quit(1)
	else:
		print("SMOKE_TEST_OK (19 scripts, 7 audio files, 10 vehicle definitions)")
		quit(0)
