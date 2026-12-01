class_name TrafficCar
extends AnimatableBody3D
## Civilian traffic car that follows a lane loop, keeps its lane, slows for
## obstacles ahead and consumes almost no resources when far from the player.

const PALETTE := [
	Color(0.75, 0.75, 0.78), Color(0.3, 0.34, 0.4), Color(0.6, 0.2, 0.18),
	Color(0.24, 0.4, 0.55), Color(0.65, 0.6, 0.4), Color(0.5, 0.55, 0.5),
	Color(0.85, 0.82, 0.75), Color(0.35, 0.45, 0.35),
]

var loop_points: PackedVector3Array
var segment := 0
var max_speed := 11.0
var speed := 0.0
var active := true

var _heading := 0.0
var _obstacles: Array = []
var _player: Node3D
var _check_timer := 0.0
var _blocked := false


func setup(points: PackedVector3Array, start_idx: int, player: Node3D, obstacles: Array) -> void:
	loop_points = points
	segment = start_idx
	_player = player
	_obstacles = obstacles
	max_speed = rng_speed()


func rng_speed() -> float:
	return randf_range(8.5, 13.5)


func _ready() -> void:
	sync_to_physics = false
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.7, 1.35, 4.1)
	col.shape = shape
	col.position = Vector3(0, 0.75, 0)
	add_child(col)

	var paint := StandardMaterial3D.new()
	var body_color: Color = PALETTE[randi() % PALETTE.size()]
	paint.albedo_color = body_color
	paint.metallic = 0.4
	paint.roughness = 0.5

	var visuals := Node3D.new()
	add_child(visuals)
	var body_mi := MeshInstance3D.new()
	var body_box := BoxMesh.new()
	body_box.size = Vector3(1.7, 0.62, 4.0)
	body_mi.mesh = body_box
	body_mi.material_override = paint
	body_mi.position = Vector3(0, 0.65, 0)
	visuals.add_child(body_mi)

	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.12, 0.16, 0.2, 0.9)
	glass.metallic = 0.5
	var cabin := MeshInstance3D.new()
	var cabin_box := BoxMesh.new()
	cabin_box.size = Vector3(1.5, 0.5, 2.0)
	cabin.mesh = cabin_box
	cabin.material_override = glass
	cabin.position = Vector3(0, 1.18, 0.2)
	visuals.add_child(cabin)

	var tyre := StandardMaterial3D.new()
	tyre.albedo_color = Color(0.08, 0.08, 0.08)
	for wp in [Vector3(0.8, 0.32, -1.3), Vector3(-0.8, 0.32, -1.3), Vector3(0.8, 0.32, 1.3), Vector3(-0.8, 0.32, 1.3)]:
		var wheel := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.32
		cyl.bottom_radius = 0.32
		cyl.height = 0.22
		cyl.radial_segments = 8
		wheel.mesh = cyl
		wheel.material_override = tyre
		wheel.rotation_degrees = Vector3(0, 0, 90)
		wheel.position = wp
		visuals.add_child(wheel)

	var head := StandardMaterial3D.new()
	head.albedo_color = Color(1, 0.97, 0.85)
	head.emission_enabled = true
	head.emission = Color(1, 0.95, 0.75)
	head.emission_energy_multiplier = 1.2
	var tail := StandardMaterial3D.new()
	tail.albedo_color = Color(0.9, 0.1, 0.08)
	tail.emission_enabled = true
	tail.emission = Color(0.9, 0.1, 0.05)
	tail.emission_energy_multiplier = 1.0
	for i in 2:
		var x := 0.55 if i == 0 else -0.55
		var hl := MeshInstance3D.new()
		var hl_box := BoxMesh.new()
		hl_box.size = Vector3(0.28, 0.14, 0.06)
		hl.mesh = hl_box
		hl.material_override = head
		hl.position = Vector3(x, 0.72, -2.02)
		visuals.add_child(hl)
		var tl := MeshInstance3D.new()
		var tl_box := BoxMesh.new()
		tl_box.size = Vector3(0.26, 0.12, 0.06)
		tl.mesh = tl_box
		tl.material_override = tail
		tl.position = Vector3(x, 0.75, 2.02)
		visuals.add_child(tl)


func _physics_process(delta: float) -> void:
	if loop_points.size() < 2:
		return

	if not active:
		visible = false
		return
	visible = true

	_check_timer -= delta
	if _check_timer <= 0.0:
		_check_timer = 0.2
		_blocked = _obstacle_ahead()

	var target := loop_points[(segment + 1) % loop_points.size()]
	var to_target := target - global_position
	to_target.y = 0.0
	if to_target.length() < 3.0:
		segment = (segment + 1) % loop_points.size()

	var desired_heading := atan2(-to_target.x, -to_target.z)
	_heading = lerp_angle(_heading, desired_heading, 2.2 * delta)
	rotation.y = _heading

	var target_speed := 0.0 if _blocked else max_speed
	var heading_err := absf(wrapf(desired_heading - _heading, -PI, PI))
	var curve_speed := max_speed * clampf(1.0 - heading_err / PI, 0.45, 1.0)
	target_speed = minf(target_speed, curve_speed)
	speed = move_toward(speed, target_speed, (9.0 if target_speed > speed else 16.0) * delta)

	var fwd := Vector3(-sin(_heading), 0, -cos(_heading))
	global_position += fwd * speed * delta
	global_position.y = 0.0


func _obstacle_ahead() -> bool:
	var fwd := Vector3(-sin(_heading), 0, -cos(_heading))
	var origin := global_position + Vector3.UP * 0.8
	var candidates: Array = []
	if _player != null and is_instance_valid(_player):
		candidates.append(_player)
	candidates.append_array(_obstacles)
	for other in candidates:
		if other == self or not is_instance_valid(other):
			continue
		var rel: Vector3 = other.global_position - origin
		var dist := rel.length()
		if dist > 11.0:
			continue
		var along := rel.normalized().dot(fwd)
		if along > 0.75:
			return true
	return false
