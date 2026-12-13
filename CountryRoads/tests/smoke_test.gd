# Smoke and data-contract checks for Country Roads.
# Run after importing the project with:
#   godot --headless --editor --path . --quit
#   godot --headless --path . --script res://tests/smoke_test.gd
#
# This checks script/resource loading and deterministic world data only.
# It does not prove rendered visuals, physics feel, touch input or device QA.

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
		if load(path) == null:
			push_error("FAILED to load script: " + path)
			failed = true

	for path in SOUNDS:
		if not ResourceLoader.exists(path):
			push_error("Missing audio asset: " + path)
			failed = true

	var ids: Array = VehicleDefs.get_all_ids()
	if ids.size() != 10:
		push_error("Expected 10 vehicle definitions, got %d" % ids.size())
		failed = true
	for id in ids:
		var def: Dictionary = VehicleDefs.get_def(id)
		for key in ["name", "price", "dims", "engine_force", "max_speed_kmh", "wheel_radius"]:
			if not def.has(key):
				push_error("Vehicle '%s' missing key '%s'" % [id, key])
				failed = true
		if float(def.get("max_speed_kmh", 0.0)) <= 0.0 or float(def.get("wheel_radius", 0.0)) <= 0.0:
			push_error("Vehicle '%s' has invalid movement values" % id)
			failed = true

	for path in ["res://scenes/main_menu.tscn", "res://scenes/world.tscn"]:
		if not ResourceLoader.exists(path):
			push_error("Missing scene: " + path)
			failed = true

	var road_builder := WorldBuilder.new()
	road_builder._define_road_data()
	var loops: Array = road_builder.get_traffic_loops()
	if loops.size() != 5:
		push_error("Expected five traffic loops, got %d" % loops.size())
		failed = true
	for loop_index in loops.size():
		var loop: PackedVector3Array = loops[loop_index]
		if loop.size() != 4:
			push_error("Traffic loop %d should have four corners" % loop_index)
			failed = true
		for point in loop:
			if not road_builder.is_on_road(point):
				push_error("Traffic waypoint is outside road network: %s" % point)
				failed = true

	var mission_points: Dictionary = road_builder._generate_mission_points()
	var expected_counts := {
		"taxi_pickups": 14,
		"taxi_dropoffs": 14,
		"restaurants": 4,
		"customers": 12,
	}
	for key in expected_counts:
		var actual: int = mission_points.get(key, []).size()
		if actual != expected_counts[key]:
			push_error("Mission pool '%s': expected %d, got %d" % [key, expected_counts[key], actual])
			failed = true
	if mission_points.get("tour", []).size() < 4:
		push_error("Tour route must contain at least four checkpoints")
		failed = true

	var mission_source := FileAccess.get_file_as_string("res://scripts/missions/mission_manager.gd")
	if not mission_source.contains("var completed_mission: Dictionary = active_mission.duplicate(true)"):
		push_error("Completed mission copy is missing")
		failed = true
	if not mission_source.contains("mission_completed.emit(completed_mission, reward)"):
		push_error("Completion signal must emit the preserved mission record")
		failed = true

	var world_source := FileAccess.get_file_as_string("res://scripts/world/world.gd")
	if not world_source.contains("NOTIFICATION_APPLICATION_PAUSED"):
		push_error("Android suspension save hook is missing")
		failed = true

	if failed:
		print("SMOKE_TEST_FAILED")
		quit(1)
	else:
		print("SMOKE_TEST_OK (%d vehicles, %d scripts, %d sounds, %d traffic loops, %d taxi pickups, %d delivery customers)" % [
			ids.size(), SCRIPTS.size(), SOUNDS.size(), loops.size(),
			mission_points.taxi_pickups.size(), mission_points.customers.size(),
		])
		quit(0)
