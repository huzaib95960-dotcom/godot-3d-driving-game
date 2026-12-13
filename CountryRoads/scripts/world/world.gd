class_name World
extends Node3D
## Main gameplay scene: builds the world, spawns the player vehicle, and
## coordinates camera, traffic, missions, zones, HUD and pause handling.

const SPAWN_POS := Vector3(-348.0, 1.0, 420.0)

var player_vehicle: VehicleController
var walker: WalkController
var camera: ChaseCamera
var hud: Hud
var builder: WorldBuilder
var traffic: TrafficManager
var missions: MissionManager
var sun: DirectionalLight3D

var on_foot := false
var _near_zone := {}
var _distance_save_timer := 0.0


func _ready() -> void:
	add_to_group("world")
	_setup_environment()

	builder = WorldBuilder.new()
	builder.name = "WorldBuilder"
	add_child(builder)
	builder.build()

	missions = MissionManager.new()
	missions.name = "MissionManager"
	add_child(missions)

	hud = Hud.new()
	hud.name = "HUD"
	add_child(hud)
	hud.setup(self)

	_spawn_vehicle(Game.selected_vehicle, SPAWN_POS, 0.0)

	traffic = TrafficManager.new()
	traffic.name = "TrafficManager"
	add_child(traffic)
	traffic.setup(player_vehicle)

	missions.set_player(player_vehicle)

	camera = ChaseCamera.new()
	camera.name = "ChaseCamera"
	camera.distance_scale = Game.settings.camera_distance
	add_child(camera)
	camera.set_target(player_vehicle)
	camera.make_current()

	missions.toast.connect(hud.show_toast)
	missions.mission_objective.connect(hud.set_objective)
	missions.mission_completed.connect(_on_mission_completed)


func _setup_environment() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.3, 0.55, 0.85)
	sky_mat.sky_horizon_color = Color(0.72, 0.82, 0.9)
	sky_mat.ground_bottom_color = Color(0.35, 0.4, 0.35)
	sky_mat.ground_horizon_color = Color(0.68, 0.76, 0.82)
	sky_mat.sun_angle_max = 25.0
	var sky := Sky.new()
	sky.sky_material = sky_mat

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 1.0
	env.ambient_light_energy = 1.05
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 5.0
	env.fog_enabled = true
	env.fog_light_color = Color(0.75, 0.82, 0.9)
	env.fog_density = 0.0009
	env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	sun = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-48.0, -32.0, 0.0)
	sun.light_energy = 1.25
	sun.light_color = Color(1.0, 0.97, 0.9)
	sun.shadow_enabled = Game.settings.shadows
	sun.directional_shadow_max_distance = 150.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	add_child(sun)

	_apply_quality()


func _apply_quality() -> void:
	if sun != null:
		sun.shadow_enabled = Game.settings.shadows
	var vp := get_viewport()
	if vp != null:
		vp.msaa_3d = Viewport.MSAA_2X if Game.settings.high_quality else Viewport.MSAA_DISABLED


func _spawn_vehicle(id: String, pos: Vector3, yaw: float) -> void:
	if player_vehicle != null and is_instance_valid(player_vehicle):
		player_vehicle.queue_free()
	var car := VehicleFactory.create(id)
	car.set_script(load("res://scripts/vehicles/vehicle_controller.gd"))
	player_vehicle = car as VehicleController
	player_vehicle.setup(id)
	player_vehicle.global_position = pos
	player_vehicle.global_rotation = Vector3(0, yaw, 0)
	add_child(player_vehicle)
	if hud != null:
		player_vehicle.fuel_changed.connect(hud.update_fuel)
		player_vehicle.damage_changed.connect(hud.update_damage)
	if missions != null:
		missions.set_player(player_vehicle)
	if camera != null:
		camera.set_target(player_vehicle)
	if traffic != null:
		traffic.player = player_vehicle
	on_foot = false


func respawn_vehicle(id: String) -> void:
	var pos := player_vehicle.global_position if player_vehicle != null else SPAWN_POS
	var yaw := player_vehicle.global_rotation.y if player_vehicle != null else 0.0
	pos.y = 1.0
	_spawn_vehicle(id, pos, yaw)
	hud.set_driving(true)
	hud.show_toast("Vehicle changed: %s" % VehicleDefs.get_def(id).name)


# ------------------------------------------------------------------ runtime

func _notification(what: int) -> void:
	# Android can suspend the process without a normal close request.
	if what == NOTIFICATION_APPLICATION_PAUSED:
		Game.reset_touch()
		Game.save_save()
		Game.save_settings()


func _physics_process(delta: float) -> void:
	if player_vehicle == null:
		return
	var active_player: Node3D = walker if on_foot and walker != null else player_vehicle
	_check_zones(active_player, delta)
	_distance_save_timer += delta
	if _distance_save_timer > 90.0:
		_distance_save_timer = 0.0
		Game.save_save()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		hud.toggle_pause()
	elif event.is_action_pressed("camera_toggle") and not on_foot:
		camera.cycle_mode()
		hud.show_toast(["Chase camera", "Close camera", "Hood camera"][camera.mode])
	elif event.is_action_pressed("map"):
		hud.toggle_map()
	elif event.is_action_pressed("horn") and not on_foot:
		player_vehicle.horn()
	elif event.is_action_pressed("interact"):
		_do_interact()


func _check_zones(active_player: Node3D, _delta: float) -> void:
	_near_zone = {}
	var best_dist := 1e9
	for zone in builder.get_zones():
		var d := active_player.global_position.distance_to(zone.pos)
		if d < zone.radius and d < best_dist:
			best_dist = d
			_near_zone = zone

	if _near_zone.is_empty():
		if on_foot:
			var veh_dist := active_player.global_position.distance_to(player_vehicle.global_position) if player_vehicle != null else 1e9
			if veh_dist < 4.5:
				hud.set_prompt("Enter vehicle")
			else:
				hud.set_prompt("")
		elif active_player == player_vehicle and player_vehicle.speed_kmh < 3.0:
			hud.set_prompt("Exit vehicle")
		else:
			hud.set_prompt("")
		return

	var moving: bool = (not on_foot) and player_vehicle.speed_kmh > 3.0
	if moving:
		hud.set_prompt("")
		return
	match _near_zone.type:
		"gas":
			if player_vehicle.fuel >= player_vehicle.fuel_tank - 0.5:
				hud.set_prompt("Tank is full")
			else:
				hud.set_prompt("Refuel (~$%d)" % int(ceil((player_vehicle.fuel_tank - player_vehicle.fuel) * 1.4)))
		"garage":
			hud.set_prompt("Open garage (repair & change vehicle)")
		"repair":
			hud.set_prompt("Repair vehicle")


func _do_interact() -> void:
	if on_foot:
		# Re-entry must remain available even when standing inside a garage or
		# fuel-station interaction radius.
		if player_vehicle != null and walker != null:
			var d := walker.global_position.distance_to(player_vehicle.global_position)
			if d < 4.5:
				_enter_vehicle()
		return

	if player_vehicle.speed_kmh > 3.0:
		return

	if not _near_zone.is_empty():
		match _near_zone.type:
			"gas":
				_refuel()
			"garage":
				hud.open_garage()
			"repair":
				_repair()
		return

	_exit_to_foot()


func _refuel() -> void:
	var missing: float = player_vehicle.fuel_tank - player_vehicle.fuel
	if missing < 0.5:
		hud.show_toast("Tank is already full")
		return
	var cost := int(ceil(missing * 1.4))
	if Game.money < cost:
		hud.show_toast("Not enough money to refuel (need $%d)" % cost)
		return
	Game.add_money(-cost)
	player_vehicle.refill_fuel()
	Sfx.play("pickup", -6.0, 0.8)
	hud.show_toast("Refueled for $%d" % cost)


func _repair() -> void:
	var cost := int(ceil(player_vehicle.damage * 2.0))
	if cost <= 0:
		hud.show_toast("Vehicle is in perfect condition")
		return
	if Game.money < cost:
		hud.show_toast("Not enough money for repairs (need $%d)" % cost)
		return
	Game.add_money(-cost)
	player_vehicle.repair()
	hud.show_toast("Vehicle repaired for $%d" % cost)


func _exit_to_foot() -> void:
	if on_foot or player_vehicle == null:
		return
	walker = WalkController.new()
	var side := player_vehicle.global_transform.basis.x.normalized()
	walker.global_position = player_vehicle.global_position + side * 2.2 + Vector3.UP * 0.5
	add_child(walker)
	player_vehicle.input_enabled = false
	player_vehicle.in_vehicle = false
	on_foot = true
	camera.set_target(walker)
	hud.set_driving(false)
	hud.show_toast("On foot - walk to the vehicle and interact to drive again")


func _enter_vehicle() -> void:
	if not on_foot:
		return
	if walker != null:
		walker.queue_free()
		walker = null
	player_vehicle.input_enabled = true
	player_vehicle.in_vehicle = true
	on_foot = false
	camera.set_target(player_vehicle)
	camera.cycle_reset()
	hud.set_driving(true)


func open_garage_from_prompt() -> void:
	hud.open_garage()


func swap_vehicle(id: String) -> void:
	if on_foot:
		if walker != null:
			walker.queue_free()
			walker = null
		on_foot = false
	Game.select_vehicle(id)
	respawn_vehicle(id)


func is_on_road(pos: Vector3) -> bool:
	if builder == null:
		return true
	return builder.is_on_road(pos)


func _on_mission_completed(_mission: Dictionary, _reward: int) -> void:
	pass
