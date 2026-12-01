# Smoke test for Country Roads: Open World.
# Run from the project root with:
#   godot --headless --script tests/smoke_test.gd
#
# Verifies that every script parses and loads, that vehicle data is complete,
# and that the audio assets exist.

extends SceneTree

const SCRIPTS := [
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

const SOUNDS := [
	"res://assets/audio/engine_loop.wav",
	"res://assets/audio/click.wav",
	"res://assets/audio/cash.wav",
	"res://assets/audio/mission_complete.wav",
	"res://assets/audio/mission_fail.wav",
	"res://assets/audio/horn.wav",
	"res://assets/audio/pickup.wav",
]


func _initialize() -> void:
	var failed := false

	for path in SCRIPTS:
		var res: Variant = load(path)
		if res == null:
			push_error("FAILED to load script: " + path)
			failed = true

	for path in SOUNDS:
		if not ResourceLoader.exists(path):
			push_error("Missing audio asset: " + path)
			failed = true

	var ids: Array = VehicleDefs.get_all_ids()
	if ids.size() < 10:
		push_error("Expected at least 10 vehicles, got %d" % ids.size())
		failed = true
	for id in ids:
		var def: Dictionary = VehicleDefs.get_def(id)
		for key in ["name", "price", "dims", "engine_force", "max_speed_kmh", "wheel_radius"]:
			if not def.has(key):
				push_error("Vehicle '%s' missing key '%s'" % [id, key])
				failed = true

	var scenes := ["res://scenes/main_menu.tscn", "res://scenes/world.tscn"]
	for path in scenes:
		if not ResourceLoader.exists(path):
			push_error("Missing scene: " + path)
			failed = true

	if failed:
		print("SMOKE_TEST_FAILED")
		quit(1)
	else:
		print("SMOKE_TEST_OK  (%d vehicles, %d scripts, %d sounds)" % [ids.size(), SCRIPTS.size(), SOUNDS.size()])
		quit(0)
