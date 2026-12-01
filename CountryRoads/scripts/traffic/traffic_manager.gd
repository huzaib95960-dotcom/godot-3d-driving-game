class_name TrafficManager
extends Node3D
## Spawns and supervises civilian traffic on the lane loops.
## Distance-based updates: cars far from the player are frozen, and stale cars
## are recycled closer to the player so density stays constant.

const ACTIVE_RANGE := 260.0
const RECYCLE_RANGE := 420.0

var player: Node3D
var _cars: Array = []
var _recycle_timer := 0.0
var _density := 1.0


func setup(player_node: Node3D) -> void:
	player = player_node
	_density = clampf(Game.settings.traffic_density, 0.25, 1.5)
	_spawn_fleet()


func _spawn_fleet() -> void:
	var loops: Array = Game.traffic_loops
	if loops.is_empty():
		return
	var total := int(round(16.0 * _density))
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	for i in total:
		var loop: PackedVector3Array = loops[i % loops.size()]
		var car := TrafficCar.new()
		var start_idx := rng.randi_range(0, loop.size() - 1)
		var offset := rng.randf_range(0.0, 1.0)
		var a := loop[start_idx]
		var b := loop[(start_idx + 1) % loop.size()]
		car.position = a.lerp(b, offset)
		car.rotation.y = atan2(-(b.x - a.x), -(b.z - a.z))
		add_child(car)
		_cars.append(car)
		car.setup(loop, start_idx, player, _cars)
	_apply_activity()


func _physics_process(delta: float) -> void:
	_recycle_timer -= delta
	if _recycle_timer <= 0.0:
		_recycle_timer = 1.5
		_apply_activity()
		_recycle_far_cars()


func _apply_activity() -> void:
	if player == null:
		return
	for car in _cars:
		if not is_instance_valid(car):
			continue
		var d: float = car.global_position.distance_to(player.global_position)
		car.active = d < ACTIVE_RANGE


func _recycle_far_cars() -> void:
	if player == null:
		return
	var loops: Array = Game.traffic_loops
	if loops.is_empty():
		return
	for car in _cars:
		if not is_instance_valid(car):
			continue
		var d: float = car.global_position.distance_to(player.global_position)
		if d < RECYCLE_RANGE:
			continue
		var loop: PackedVector3Array = loops[randi_range(0, loops.size() - 1)]
		var best_idx := 0
		var best_dist := 1e9
		for i in loop.size():
			var pd := loop[i].distance_to(player.global_position)
			if pd < best_dist:
				best_dist = pd
				best_idx = i
		var next_idx := (best_idx + 1) % loop.size()
		car.global_position = loop[best_idx].lerp(loop[next_idx], randf_range(0.1, 0.9))
		car.segment = best_idx
		car.speed = 0.0
		car.active = car.global_position.distance_to(player.global_position) < ACTIVE_RANGE


func get_cars() -> Array:
	return _cars
