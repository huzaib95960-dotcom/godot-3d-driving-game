class_name MissionManager
extends Node3D
## Data-driven mission system: taxi fares, food deliveries and timed tours.
## Missions are generated from world location pools, so the same pipeline
## supports any number of jobs without per-mission code.

signal mission_started(mission: Dictionary)
signal mission_objective(text: String)
signal mission_completed(mission: Dictionary, reward: int)
signal mission_failed(reason: String)
signal toast(text: String)

enum State { IDLE, TO_PICKUP, TO_DROPOFF, TO_CHECKPOINT }

const ARRIVE_DIST := 7.0
const ARRIVE_SPEED := 3.0

var missions: Array = []
var active_mission := {}
var state := State.IDLE
var checkpoint_idx := 0
var time_left := 0.0
var player: Node3D

var _beacon: Node3D
var _bob_t := 0.0


func _ready() -> void:
	_build_beacon()
	_generate_missions()


func set_player(p: Node3D) -> void:
	player = p


func _build_beacon() -> void:
	_beacon = Node3D.new()
	_beacon.name = "ObjectiveBeacon"
	var cyl := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 2.2
	mesh.bottom_radius = 2.2
	mesh.height = 14.0
	mesh.radial_segments = 16
	cyl.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.85, 0.2, 0.35)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.8, 0.15)
	mat.emission_energy_multiplier = 1.4
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_FRONT
	cyl.material_override = mat
	cyl.position = Vector3(0, 7.0, 0)
	_beacon.add_child(cyl)
	var arrow := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 1.2
	cone.height = 2.4
	cone.radial_segments = 12
	arrow.mesh = cone
	arrow.material_override = mat
	arrow.position = Vector3(0, 16.5, 0)
	_beacon.add_child(arrow)
	_beacon.visible = false
	add_child(_beacon)


# ------------------------------------------------------------- definitions

func _generate_missions() -> void:
	var mp: Dictionary = Game.mission_points
	var taxi_titles_fixed := [
		"Fare to the Farm Road", "Village Shopper", "Late for the Bus",
		"Doctor's Appointment", "Businessman to Town", "Tourist Detour",
		"School Run", "Cross-Town Fare", "Night Owl Fare", "Sunday Driver",
		"Market Day Passenger", "Quiet Countryside Fare", "Commuter Express",
		"Grandma's Ride Home",
	]
	var pickups: Array = mp.taxi_pickups
	var dropoffs: Array = mp.taxi_dropoffs
	for i in pickups.size():
		var pickup: Vector3 = pickups[i]
		var dropoff: Vector3 = dropoffs[i % dropoffs.size()]
		if pickup.distance_to(dropoff) < 80.0:
			dropoff = dropoffs[(i + 3) % dropoffs.size()]
		var dist := pickup.distance_to(dropoff)
		missions.append({
			"id": "taxi_%02d" % (i + 1),
			"type": "taxi",
			"title": taxi_titles_fixed[i % taxi_titles_fixed.size()],
			"desc": "Pick up the passenger and drive them to the destination.",
			"pickup": pickup,
			"dropoff": dropoff,
			"checkpoints": [],
			"reward": int(round((60.0 + dist * 0.14) / 5.0) * 5),
			"time_limit": dist / 8.0 + 80.0,
			"district": _district_of(pickup),
		})

	var food_names := [
		"Bella Pizza Run", "Golden Wok Delivery", "Burger Barn Order",
		"Fresh Sub Express", "Curry Corner Delivery", "Noodle Bowl Rush",
		"Bakery Box Drop", "Sushi to the Valley", "Family Feast Delivery",
		"Late-Night Snack Run", "Double Order Delivery", "VIP Dinner Delivery",
	]
	var restaurants: Array = mp.restaurants
	var customers: Array = mp.customers
	for i in customers.size():
		var restaurant: Vector3 = restaurants[i % restaurants.size()]
		var customer: Vector3 = customers[i]
		if restaurant.distance_to(customer) < 60.0:
			customer = customers[(i + 5) % customers.size()]
		var dist := restaurant.distance_to(customer)
		missions.append({
			"id": "food_%02d" % (i + 1),
			"type": "delivery",
			"title": food_names[i % food_names.size()],
			"desc": "Collect the food order and deliver it before it gets cold.",
			"pickup": restaurant,
			"dropoff": customer,
			"checkpoints": [],
			"reward": int(round((45.0 + dist * 0.12) / 5.0) * 5),
			"time_limit": dist / 7.0 + 95.0,
			"district": _district_of(restaurant),
		})

	var tour_defs := [
		{"title": "Mountain Pass Grand Tour", "reward": 400, "time": 420.0, "key": "tour"},
		{"title": "Valley Sightseeing Loop", "reward": 220, "time": 260.0, "key": "valley"},
		{"title": "Village Errand Circuit", "reward": 220, "time": 260.0, "key": "village"},
		{"title": "Town Hot Laps", "reward": 240, "time": 240.0, "key": "town"},
	]
	var pools := {
		"valley": [Vector3(-350, 0, -560), Vector3(-560, 0, -350), Vector3(-350, 0, -180), Vector3(-180, 0, -350), Vector3(-500, 0, -450)],
		"village": [Vector3(350, 0, -560), Vector3(560, 0, -350), Vector3(350, 0, -180), Vector3(180, 0, -350), Vector3(415, 0, -520)],
		"town": [Vector3(-350, 0, 180), Vector3(-560, 0, 350), Vector3(-350, 0, 560), Vector3(-180, 0, 350), Vector3(-455, 0, 395)],
	}
	for i in tour_defs.size():
		var td: Dictionary = tour_defs[i]
		var cps: Array = []
		if td.key == "tour":
			cps = mp.tour.duplicate()
		else:
			cps = pools[td.key].duplicate()
		if cps.is_empty():
			continue
		missions.append({
			"id": "tour_%02d" % (i + 1),
			"type": "tour",
			"title": td.title,
			"desc": "Drive through every checkpoint before time runs out.",
			"pickup": cps[0],
			"dropoff": cps[cps.size() - 1],
			"checkpoints": cps,
			"reward": td.reward,
			"time_limit": td.time,
			"district": _district_of(cps[0]),
		})


func _district_of(p: Vector3) -> String:
	if p.x < 0.0 and p.z < 0.0:
		return "Green Valley"
	if p.x >= 0.0 and p.z < 0.0:
		return "Old Village"
	if p.x < 0.0 and p.z >= 0.0:
		return "Modern Town"
	return "Mountain Pass"


func get_missions() -> Array:
	return missions


# ------------------------------------------------------------------ runtime

func start_mission(mission: Dictionary) -> void:
	if state != State.IDLE:
		toast.emit("Finish or abandon your current job first!")
		return
	active_mission = mission
	time_left = mission.time_limit
	if mission.type == "tour":
		checkpoint_idx = 0
		state = State.TO_CHECKPOINT
		_place_beacon(mission.checkpoints[0])
		mission_objective.emit("Checkpoint 1/%d - %s" % [mission.checkpoints.size(), mission.title])
	else:
		state = State.TO_PICKUP
		_place_beacon(mission.pickup)
		if mission.type == "taxi":
			mission_objective.emit("Pick up the passenger - %s" % mission.title)
		else:
			mission_objective.emit("Collect the order - %s" % mission.title)
	mission_started.emit(active_mission)
	toast.emit("Job started: %s (+$%d)" % [mission.title, mission.reward])


func abandon_mission() -> void:
	if state == State.IDLE:
		return
	_end_mission_common()
	mission_failed.emit("Job abandoned")
	toast.emit("Job abandoned")


func current_target() -> Variant:
	match state:
		State.TO_PICKUP:
			return active_mission.pickup
		State.TO_DROPOFF:
			return active_mission.dropoff
		State.TO_CHECKPOINT:
			if active_mission.checkpoints.size() > checkpoint_idx:
				return active_mission.checkpoints[checkpoint_idx]
	return null


func _process(delta: float) -> void:
	_bob_t += delta
	if _beacon.visible:
		_beacon.rotate_y(delta * 1.2)
		_beacon.position.y = sin(_bob_t * 2.0) * 0.4
	if state == State.IDLE or player == null or not is_instance_valid(player):
		return

	if state == State.TO_DROPOFF or state == State.TO_CHECKPOINT:
		time_left -= delta
		if time_left <= 0.0:
			_end_mission_common()
			Sfx.play("fail", -4.0)
			mission_failed.emit("Out of time!")
			toast.emit("Job failed: out of time")
			return

	var target: Variant = current_target()
	if target == null:
		return
	var t: Vector3 = target
	var dist := Vector2(player.global_position.x - t.x, player.global_position.z - t.z).length()
	var speed := 2.0
	if player is RigidBody3D:
		speed = (player as RigidBody3D).linear_velocity.length()
	if dist < ARRIVE_DIST and speed < ARRIVE_SPEED:
		_advance_stage()


func _advance_stage() -> void:
	match state:
		State.TO_PICKUP:
			if active_mission.type == "taxi":
				_set_passenger(true)
				Sfx.play("pickup", -4.0)
				state = State.TO_DROPOFF
				_place_beacon(active_mission.dropoff)
				mission_objective.emit("Drop off the passenger - %s" % active_mission.title)
				toast.emit("Passenger aboard - drive to the destination")
			else:
				Sfx.play("pickup", -4.0)
				state = State.TO_DROPOFF
				_place_beacon(active_mission.dropoff)
				mission_objective.emit("Deliver the order - %s" % active_mission.title)
				toast.emit("Order collected - deliver it in time!")
		State.TO_DROPOFF:
			_complete()
		State.TO_CHECKPOINT:
			checkpoint_idx += 1
			var cps: Array = active_mission.checkpoints
			if checkpoint_idx >= cps.size():
				_complete()
			else:
				_place_beacon(cps[checkpoint_idx])
				mission_objective.emit("Checkpoint %d/%d - %s" % [checkpoint_idx + 1, cps.size(), active_mission.title])
				Sfx.play("pickup", -6.0, 1.2)


func _complete() -> void:
	# Preserve the completed record before _end_mission_common clears the
	# active mission state. Listeners need the actual job that was completed.
	var completed_mission: Dictionary = active_mission.duplicate(true)
	var reward := int(completed_mission.reward)
	var title := str(completed_mission.title)
	var mission_id := str(completed_mission.id)
	_end_mission_common()
	Game.record_mission(mission_id, reward)
	Sfx.play("complete", -3.0)
	Sfx.play("cash", -5.0, 1.1)
	mission_completed.emit(completed_mission, reward)
	toast.emit("Job complete: %s  +$%d" % [title, reward])


func _end_mission_common() -> void:
	state = State.IDLE
	active_mission = {}
	_beacon.visible = false
	_set_passenger(false)
	mission_objective.emit("")


func _place_beacon(pos: Vector3) -> void:
	_beacon.visible = true
	_beacon.position = Vector3(pos.x, 0.0, pos.z)


func _set_passenger(visible_passenger: bool) -> void:
	if player != null and is_instance_valid(player) and player.has_method("set_passenger_visible"):
		player.set_passenger_visible(visible_passenger)


func has_active_mission() -> bool:
	return state != State.IDLE
