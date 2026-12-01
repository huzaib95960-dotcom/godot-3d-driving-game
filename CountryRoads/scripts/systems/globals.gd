extends Node
## Global game state, economy, save/load and settings.
## Autoloaded as "Game".

signal money_changed(amount: int)

const SAVE_PATH := "user://country_roads_save.json"
const SETTINGS_PATH := "user://country_roads_settings.json"

const STARTING_MONEY := 500

var money: int = STARTING_MONEY
var owned_vehicles: Array = ["hatchback"]
var selected_vehicle: String = "hatchback"

var stats := {
	"missions_completed": 0,
	"missions_completed_by_id": {},
	"distance_m": 0.0,
	"total_earned": 0,
}

var settings := {
	"steering_sensitivity": 1.0,
	"master_volume": 0.8,
	"shadows": true,
	"high_quality": true,
	"traffic_density": 1.0,
	"camera_distance": 1.0,
}

## Live touch input state written by HUD buttons, read by the vehicle controller.
## Keys: steer (-1..1), throttle (0..1), brake (0..1), handbrake (bool).
var touch := {"steer": 0.0, "throttle": 0.0, "brake": 0.0, "handbrake": false}

## Filled by the world builder after the map is generated: road center lines in
## XZ space (PackedVector2Array) used by the minimap and the traffic system.
var road_polylines: Array = []
var traffic_loops: Array = []
var mission_points := {}
var districts := []

var world_ready := false


func _ready() -> void:
	load_settings()
	load_save()


func reset_touch() -> void:
	touch.steer = 0.0
	touch.throttle = 0.0
	touch.brake = 0.0
	touch.handbrake = false


func add_money(amount: int) -> void:
	if amount == 0:
		return
	money = maxi(0, money + amount)
	if amount > 0:
		stats.total_earned += amount
	money_changed.emit(money)
	save_save()


func can_afford(amount: int) -> bool:
	return money >= amount


func owns_vehicle(id: String) -> bool:
	return owned_vehicles.has(id)


func buy_vehicle(id: String, price: int) -> bool:
	if owns_vehicle(id) or not can_afford(price):
		return false
	money -= price
	owned_vehicles.append(id)
	money_changed.emit(money)
	select_vehicle(id)
	save_save()
	return true


func select_vehicle(id: String) -> void:
	if owned_vehicles.has(id):
		selected_vehicle = id
		save_save()


func record_mission(mission_id: String, reward: int) -> void:
	stats.missions_completed += 1
	if not stats.missions_completed_by_id.has(mission_id):
		stats.missions_completed_by_id[mission_id] = 0
	stats.missions_completed_by_id[mission_id] += 1
	add_money(reward)


func mission_completions(mission_id: String) -> int:
	return int(stats.missions_completed_by_id.get(mission_id, 0))


func add_distance(meters: float) -> void:
	stats.distance_m += meters


func save_save() -> void:
	var data := {
		"version": 1,
		"money": money,
		"owned_vehicles": owned_vehicles,
		"selected_vehicle": selected_vehicle,
		"stats": stats,
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))


func load_save() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	money = int(parsed.get("money", STARTING_MONEY))
	var owned: Variant = parsed.get("owned_vehicles", ["hatchback"])
	if typeof(owned) == TYPE_ARRAY and not (owned as Array).is_empty():
		owned_vehicles = owned
	selected_vehicle = str(parsed.get("selected_vehicle", "hatchback"))
	if not owned_vehicles.has(selected_vehicle):
		selected_vehicle = owned_vehicles[0]
	var st: Variant = parsed.get("stats", {})
	if typeof(st) == TYPE_DICTIONARY:
		for key in stats.keys():
			if st.has(key):
				stats[key] = st[key]


func save_settings() -> void:
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(settings))
	apply_audio_settings()


func load_settings() -> void:
	if not FileAccess.file_exists(SETTINGS_PATH):
		return
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	for key in settings.keys():
		if parsed.has(key):
			settings[key] = parsed[key]
	apply_audio_settings()


func apply_audio_settings() -> void:
	var bus := AudioServer.get_bus_index("Master")
	AudioServer.set_bus_volume_db(bus, linear_to_db(clampf(settings.master_volume, 0.0, 1.0)))
	AudioServer.set_bus_mute(bus, settings.master_volume <= 0.001)


func reset_progress() -> void:
	money = STARTING_MONEY
	owned_vehicles = ["hatchback"]
	selected_vehicle = "hatchback"
	stats = {
		"missions_completed": 0,
		"missions_completed_by_id": {},
		"distance_m": 0.0,
		"total_earned": 0,
	}
	save_save()
