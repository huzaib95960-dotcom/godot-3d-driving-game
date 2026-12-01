class_name ChaseCamera
extends Camera3D
## Smooth third-person driving camera with three modes: chase, close and hood.

const MODE_CHASE := 0
const MODE_CLOSE := 1
const MODE_HOOD := 2

var target: Node3D
var mode := MODE_CHASE
var distance_scale := 1.0

var _current_pos := Vector3.ZERO
var _look_pos := Vector3.ZERO
var _started := false


func _ready() -> void:
	fov = 72.0
	near = 0.2
	far = 900.0


func set_target(new_target: Node3D) -> void:
	target = new_target
	_started = false


func cycle_mode() -> void:
	mode = (mode + 1) % 3
	_started = false


func cycle_reset() -> void:
	mode = MODE_CHASE
	_started = false


func _physics_process(delta: float) -> void:
	if target == null or not is_instance_valid(target):
		return
	var t_pos := target.global_position
	var t_basis := target.global_transform.basis
	var fwd := -t_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3.FORWARD

	if mode == MODE_HOOD:
		var offset := Vector3(0.3, 1.15, -0.25)
		var desired := target.to_global(offset)
		global_position = desired
		look_at(target.to_global(Vector3(0.0, 1.1, -12.0)), Vector3.UP)
		_started = true
		return

	var dist: float = (7.5 if mode == MODE_CHASE else 5.0) * distance_scale
	var height: float = (3.1 if mode == MODE_CHASE else 2.2) * distance_scale
	var desired := t_pos - fwd * dist + Vector3.UP * height
	var look_target := t_pos + Vector3.UP * 1.2 + fwd * 4.0

	desired = _avoid_walls(t_pos + Vector3.UP * 1.4, desired)

	if not _started:
		_current_pos = desired
		_look_pos = look_target
		_started = true
	else:
		var follow := 4.5 if mode == MODE_CHASE else 7.0
		var k := 1.0 - exp(-follow * delta)
		_current_pos = _current_pos.lerp(desired, k)
		_look_pos = _look_pos.lerp(look_target, clampf(k * 1.6, 0.0, 1.0))

	global_position = _current_pos
	if (_look_pos - _current_pos).length() > 0.5:
		look_at(_look_pos, Vector3.UP)


func _avoid_walls(from: Vector3, desired: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(from, desired)
	query.exclude = []
	if target is CollisionObject3D:
		query.exclude = [(target as CollisionObject3D).get_rid()]
	var hit := space.intersect_ray(query)
	if hit.has("position"):
		var hit_pos: Vector3 = hit.position
		var dir := (desired - from).normalized()
		return hit_pos - dir * 0.4 + Vector3.UP * 0.3
	return desired
