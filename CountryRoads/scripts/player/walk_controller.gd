class_name WalkController
extends CharacterBody3D
## Simple on-foot character used when leaving the vehicle.

const WALK_SPEED := 4.2

var input_enabled := true


func _ready() -> void:
	var col := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.3
	capsule.height = 1.7
	col.shape = capsule
	col.position = Vector3(0, 0.85, 0)
	add_child(col)

	var visual := Node3D.new()
	visual.name = "Visuals"
	add_child(visual)
	var body := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.42, 0.65, 0.26)
	body.mesh = box
	body.material_override = StandardMaterial3D.new()
	(body.material_override as StandardMaterial3D).albedo_color = Color(0.3, 0.45, 0.65)
	body.position = Vector3(0, 0.95, 0)
	visual.add_child(body)
	var head := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.16
	sphere.height = 0.32
	head.mesh = sphere
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color(0.85, 0.68, 0.55)
	head.material_override = skin
	head.position = Vector3(0, 1.48, 0)
	visual.add_child(head)
	var legs := MeshInstance3D.new()
	var leg_box := BoxMesh.new()
	leg_box.size = Vector3(0.36, 0.6, 0.24)
	legs.mesh = leg_box
	var leg_mat := StandardMaterial3D.new()
	leg_mat.albedo_color = Color(0.2, 0.22, 0.28)
	legs.material_override = leg_mat
	legs.position = Vector3(0, 0.3, 0)
	visual.add_child(legs)


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta

	var input_vec := Vector2.ZERO
	if input_enabled:
		var left: float = Input.get_action_strength("steer_left") + maxf(Game.touch.steer, 0.0)
		var right: float = Input.get_action_strength("steer_right") + maxf(-Game.touch.steer, 0.0)
		var fwd_in: float = Input.get_action_strength("accelerate") + Game.touch.throttle
		var back_in: float = Input.get_action_strength("brake") + Game.touch.brake
		input_vec = Vector2(right - left, fwd_in - back_in).limit_length(1.0)

	var cam := get_viewport().get_camera_3d()
	var dir := Vector3.ZERO
	if cam != null:
		var cam_fwd := -cam.global_transform.basis.z
		cam_fwd.y = 0.0
		cam_fwd = cam_fwd.normalized()
		var cam_right := cam.global_transform.basis.x
		cam_right.y = 0.0
		cam_right = cam_right.normalized()
		dir = (cam_right * input_vec.x + cam_fwd * input_vec.y)
		dir.y = 0.0
		if dir.length() > 0.01:
			dir = dir.normalized()
			var target_rot := atan2(-dir.x, -dir.z)
			rotation.y = lerp_angle(rotation.y, target_rot, 10.0 * delta)

	velocity.x = dir.x * WALK_SPEED
	velocity.z = dir.z * WALK_SPEED
	move_and_slide()
