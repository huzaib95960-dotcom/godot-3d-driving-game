class_name VehicleController
extends VehicleBody3D
## Player-driven vehicle: input handling, engine/brake/reverse logic, handbrake,
## fuel consumption, impact damage, surface grip and engine audio.

signal fuel_changed(fuel: float, tank: float)
signal damage_changed(damage: float)
signal flipped_upright

const LOW_FUEL := 0.15

var def: Dictionary
var vehicle_id: String = "hatchback"
var fuel: float = 50.0
var fuel_tank: float = 50.0
var fuel_use: float = 0.2
var damage := 0.0

var speed_kmh := 0.0
var _signed_speed := 0.0
var _steer_current := 0.0
var _base_friction := 6.0
var _upside_down_time := 0.0
var _distance_accum := 0.0
var _road_check_timer := 0.0
var _on_road := true
var _engine_player: AudioStreamPlayer3D
var _passenger: Node3D

var input_enabled := true
var in_vehicle := true


func setup(id: String) -> void:
	vehicle_id = id
	def = VehicleDefs.get_def(id)
	fuel_tank = def.fuel_tank
	fuel = fuel_tank
	fuel_use = def.fuel_use
	_base_friction = def.friction_slip


func _ready() -> void:
	if def.is_empty():
		setup(vehicle_id)
	contact_monitor = true
	max_contacts_reported = 4
	body_entered.connect(_on_body_entered)
	_engine_player = AudioStreamPlayer3D.new()
	var stream: AudioStreamWAV = load("res://assets/audio/engine_loop.wav")
	if stream:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = int(stream.data.size() / 2.0) if not stream.stereo else int(stream.data.size() / 4.0)
	_engine_player.stream = stream
	_engine_player.volume_db = -14.0
	_engine_player.max_distance = 120.0
	add_child(_engine_player)


func _physics_process(delta: float) -> void:
	if not in_vehicle or not input_enabled:
		_apply_coast(delta)
		_update_engine_audio(delta, 0.0, false)
		return

	var throttle := _read_throttle()
	var brake_in := _read_brake()
	var steer_input := _read_steer()
	var handbrake: bool = Input.is_action_pressed("handbrake") or Game.touch.handbrake

	_signed_speed = _local_forward_speed()
	speed_kmh = absf(_signed_speed) * 3.6

	_update_steering(steer_input, delta)
	_update_drive(throttle, brake_in, handbrake, delta)
	_consume_fuel(throttle, delta)
	_check_surface(delta)
	_check_upside_down(delta)
	_accumulate_distance(delta)
	_update_engine_audio(delta, throttle, true)


func _read_throttle() -> float:
	if Input.is_action_pressed("accelerate"):
		return 1.0
	return clampf(Game.touch.throttle, 0.0, 1.0)


func _read_brake() -> float:
	if Input.is_action_pressed("brake"):
		return 1.0
	return clampf(Game.touch.brake, 0.0, 1.0)


func _read_steer() -> float:
	var key_axis := Input.get_axis("steer_right", "steer_left")
	if absf(key_axis) > 0.01:
		return clampf(key_axis * Game.settings.steering_sensitivity, -1.0, 1.0)
	return clampf(Game.touch.steer * Game.settings.steering_sensitivity, -1.0, 1.0)


func _local_forward_speed() -> float:
	return -global_transform.basis.z.dot(linear_velocity) if is_inside_tree() else 0.0


func _update_steering(steer_input: float, delta: float) -> void:
	var steer_max: float = deg_to_rad(def.steer_max_deg)
	var speed_factor := clampf(1.0 - speed_kmh / (def.max_speed_kmh * 1.6), 0.45, 1.0)
	var target := steer_input * steer_max * speed_factor
	_steer_current = move_toward(_steer_current, target, def.steer_speed * delta)
	steering = _steer_current


func _update_drive(throttle: float, brake_in: float, handbrake: bool, _delta: float) -> void:
	var damage_factor := clampf(1.0 - damage * 0.4, 0.6, 1.0)
	var max_speed: float = def.max_speed_kmh * damage_factor
	var has_fuel := fuel > 0.0
	var force := 0.0
	var brake_force := 0.0

	if throttle > 0.0 and has_fuel:
		if _signed_speed < -1.0:
			brake_force = def.brake_force * throttle
		else:
			var speed_frac := clampf(speed_kmh / max_speed, 0.0, 1.0)
			var falloff := 1.0 - speed_frac * speed_frac
			force = def.engine_force * throttle * maxf(falloff, 0.12) * damage_factor
	elif brake_in > 0.0:
		if _signed_speed > 1.0:
			brake_force = def.brake_force * brake_in
		elif has_fuel and _signed_speed > -max_speed * 0.3:
			force = -def.engine_force * 0.55 * brake_in * damage_factor

	if handbrake:
		brake_force = maxf(brake_force, def.brake_force * 1.4)
		_set_rear_friction(_base_friction * 0.45)
	else:
		_set_rear_friction(_base_friction)

	engine_force = force
	self.brake = brake_force


func _apply_coast(delta: float) -> void:
	engine_force = 0.0
	brake = def.brake_force * 0.4 if def else 30.0
	_signed_speed = _local_forward_speed()
	speed_kmh = absf(_signed_speed) * 3.6
	_update_engine_audio(delta, 0.0, false)


func _set_rear_friction(value: float) -> void:
	for child in get_children():
		if child is VehicleWheel3D and child.position.z > 0.0:
			(child as VehicleWheel3D).friction_slip = value


func _consume_fuel(throttle: float, delta: float) -> void:
	if fuel <= 0.0:
		return
	var idle_use := fuel_use * 0.15
	var drive_use := fuel_use * throttle * (0.4 + speed_kmh / maxf(def.max_speed_kmh, 1.0) * 0.8)
	fuel = maxf(0.0, fuel - (idle_use + drive_use) * delta)
	fuel_changed.emit(fuel, fuel_tank)


func refill_fuel() -> void:
	fuel = fuel_tank
	fuel_changed.emit(fuel, fuel_tank)


func _check_surface(delta: float) -> void:
	_road_check_timer -= delta
	if _road_check_timer > 0.0:
		return
	_road_check_timer = 0.25
	var world := get_tree().get_first_node_in_group("world") as Node
	if world != null and world.has_method("is_on_road"):
		_on_road = world.is_on_road(global_position)
		if not _on_road:
			var speed_frac := clampf(speed_kmh / 60.0, 0.0, 1.0)
			linear_damp = 0.05 + speed_frac * 0.9
		else:
			linear_damp = 0.05


func _check_upside_down(delta: float) -> void:
	if global_transform.basis.y.y < 0.1 and speed_kmh < 8.0:
		_upside_down_time += delta
		if _upside_down_time > 3.0:
			var yaw := global_rotation.y
			global_transform = Transform3D(Basis(Vector3.UP, yaw), global_position + Vector3.UP * 1.2)
			linear_velocity = Vector3.ZERO
			angular_velocity = Vector3.ZERO
			_upside_down_time = 0.0
			flipped_upright.emit()
	else:
		_upside_down_time = 0.0


func _accumulate_distance(delta: float) -> void:
	_distance_accum += speed_kmh / 3.6 * delta
	if _distance_accum >= 25.0:
		Game.add_distance(_distance_accum)
		_distance_accum = 0.0


func _update_engine_audio(_delta: float, throttle: float, running: bool) -> void:
	if _engine_player == null:
		return
	if not running or fuel <= 0.0:
		_engine_player.pitch_scale = 0.65
		_engine_player.volume_db = -30.0
		return
	var rev := clampf(speed_kmh / maxf(def.max_speed_kmh, 1.0), 0.0, 1.0)
	_engine_player.pitch_scale = 0.7 + rev * 1.1 + throttle * 0.25
	_engine_player.volume_db = -14.0 + rev * 6.0 + throttle * 3.0


func _on_body_entered(_other: Node) -> void:
	var impact := linear_velocity.length()
	if impact < 3.0:
		return
	var dmg := clampf((impact - 3.0) * 0.55, 0.0, 18.0)
	damage = clampf(damage + dmg, 0.0, 100.0)
	damage_changed.emit(damage)


func repair() -> void:
	damage = 0.0
	damage_changed.emit(damage)


func set_passenger_visible(show_passenger: bool) -> void:
	if show_passenger and _passenger == null:
		_passenger = Node3D.new()
		var torso := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.32, 0.42, 0.24)
		torso.mesh = box
		torso.material_override = VehicleFactory._mat("passenger", Color(0.85, 0.7, 0.55), 0.0, 0.8)
		torso.position = Vector3(0, 0.21, 0)
		_passenger.add_child(torso)
		var head := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.12
		sphere.height = 0.24
		head.mesh = sphere
		head.material_override = VehicleFactory._mat("passenger_head", Color(0.55, 0.4, 0.3), 0.0, 0.85)
		head.position = Vector3(0, 0.55, 0)
		_passenger.add_child(head)
		var w: float = def.dims.x if not def.is_empty() else 1.7
		var l: float = def.dims.z if not def.is_empty() else 4.0
		_passenger.position = Vector3(-w * 0.22, 0.25, -l * 0.1)
		add_child(_passenger)
	elif not show_passenger and _passenger != null:
		_passenger.queue_free()
		_passenger = null


func horn() -> void:
	Sfx.play("horn", -4.0, randf_range(0.95, 1.05))
