class_name PropBuilder
extends Node3D
## Populates the four districts with buildings, farms, landmarks, vegetation,
## street furniture, gas stations and the garage. Everything is instanced via
## MultiMesh for mobile performance; collisions are simple box shapes.

var rng: RandomNumberGenerator
var road_distance: Callable
var terrain_height: Callable

var _group_data := {}
var _collisions: StaticBody3D


func build_all(_districts: Array) -> void:
	_collisions = StaticBody3D.new()
	_collisions.name = "PropsCollision"
	add_child(_collisions)

	_build_valley()
	_build_village()
	_build_town()
	_build_mountains()
	_build_fields()
	_build_trees()
	_build_rocks()
	_build_lamps()
	_build_gas_station(Vector3(-95, 0, 9))
	_build_gas_station(Vector3(330, 0, -342))
	_build_garage(Vector3(-355, 0, 330))
	_build_church(Vector3(415, 0, -520))
	_build_water_tower(Vector3(-490, 0, -430))
	_build_lookout(Vector3(300, 0, 618))
	_build_clock_tower(Vector3(-455, 0, 395))
	_commit_all()


# ------------------------------------------------------------------ helpers

func _ground(p: Vector3) -> float:
	var v: float = terrain_height.call(p.x, p.z)
	return v


func _add_box_instance(group: String, pos: Vector3, size: Vector3, yaw: float, color: Color) -> void:
	if not _group_data.has(group):
		_group_data[group] = {"mesh": "box", "items": []}
	var basis := Basis(Vector3.UP, yaw).scaled(size)
	_group_data[group].items.append({"t": Transform3D(basis, pos), "c": color})


func _add_prism_instance(group: String, pos: Vector3, size: Vector3, yaw: float, color: Color) -> void:
	if not _group_data.has(group):
		_group_data[group] = {"mesh": "prism", "items": []}
	var basis := Basis(Vector3.UP, yaw).scaled(size)
	_group_data[group].items.append({"t": Transform3D(basis, pos), "c": color})


func _add_cyl_instance(group: String, pos: Vector3, size: Vector3, color: Color) -> void:
	if not _group_data.has(group):
		_group_data[group] = {"mesh": "cyl", "items": []}
	var basis := Basis().scaled(size)
	_group_data[group].items.append({"t": Transform3D(basis, pos), "c": color})


func _add_sphere_instance(group: String, pos: Vector3, size: Vector3, color: Color) -> void:
	if not _group_data.has(group):
		_group_data[group] = {"mesh": "sphere", "items": []}
	var basis := Basis().scaled(size)
	_group_data[group].items.append({"t": Transform3D(basis, pos), "c": color})


func _add_collision(pos: Vector3, size: Vector3, yaw: float = 0.0) -> void:
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	col.position = pos
	col.rotation.y = yaw
	_collisions.add_child(col)


func _commit_all() -> void:
	for group_name in _group_data:
		var data: Dictionary = _group_data[group_name]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		match data.mesh:
			"box":
				var box := BoxMesh.new()
				box.size = Vector3.ONE
				mm.mesh = box
			"prism":
				var prism := PrismMesh.new()
				prism.size = Vector3.ONE
				mm.mesh = prism
			"cyl":
				var cyl := CylinderMesh.new()
				cyl.top_radius = 0.5
				cyl.bottom_radius = 0.5
				cyl.height = 1.0
				cyl.radial_segments = 10
				mm.mesh = cyl
			"sphere":
				var sph := SphereMesh.new()
				sph.radius = 0.5
				sph.height = 1.0
				sph.radial_segments = 10
				sph.rings = 6
				mm.mesh = sph
		var items: Array = data.items
		mm.instance_count = items.size()
		for i in items.size():
			mm.set_instance_transform(i, items[i].t)
			mm.set_instance_color(i, items[i].c)
		var mmi := MultiMeshInstance3D.new()
		mmi.name = group_name
		mmi.multimesh = mm
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.roughness = 0.85
		mmi.material_override = mat
		add_child(mmi)


# ---------------------------------------------------------------- districts

func _place_along_road(from: Vector2, to: Vector2, offset: float, spacing: float, place_cb: Callable) -> void:
	var a := Vector3(from.x, 0, from.y)
	var b := Vector3(to.x, 0, to.y)
	var len_ab := a.distance_to(b)
	var dir := (b - a).normalized()
	var side := Vector3(dir.z, 0, -dir.x)
	var count := int(len_ab / spacing)
	for i in count:
		var t := (i + 0.5) / count
		var base := a.lerp(b, t)
		for sgn in [1.0, -1.0]:
			var lateral := offset + rng.randf_range(0.0, 5.0)
			var p := base + side * (lateral * sgn)
			if road_distance.call(Vector2(p.x, p.z)) < 4.2:
				continue
			place_cb.call(p, atan2(dir.x, dir.z) + (0.0 if sgn > 0.0 else PI))


func _house(p: Vector3, yaw: float, body_color: Color, roof_color: Color, w: float, d: float, h: float, roof_h: float) -> void:
	var g := _ground(p)
	var center := Vector3(p.x, g + h * 0.5 - 0.2, p.z)
	_add_box_instance("houses", center, Vector3(w, h, d), yaw, body_color)
	_add_prism_instance("roofs", Vector3(p.x, g + h + roof_h * 0.5 - 0.25, p.z), Vector3(w * 1.1, roof_h, d * 1.08), yaw, roof_color)
	_add_box_instance("foundations", Vector3(p.x, g - 0.8, p.z), Vector3(w + 0.4, 1.6, d + 0.4), yaw, Color(0.5, 0.5, 0.48))
	_add_collision(center, Vector3(w, h + 1.0, d), yaw)


func _big_building(p: Vector3, yaw: float, body_color: Color, w: float, d: float, h: float) -> void:
	var g := _ground(p)
	var center := Vector3(p.x, g + h * 0.5 - 0.2, p.z)
	_add_box_instance("town_buildings", center, Vector3(w, h, d), yaw, body_color)
	_add_box_instance("town_roofs", Vector3(p.x, g + h + 0.25, p.z), Vector3(w + 0.6, 0.8, d + 0.6), yaw, Color(0.35, 0.36, 0.38))
	_add_box_instance("foundations", Vector3(p.x, g - 0.8, p.z), Vector3(w + 0.4, 1.6, d + 0.4), yaw, Color(0.48, 0.48, 0.47))
	_add_collision(center, Vector3(w, h + 1.0, d), yaw)


func _build_village() -> void:
	var palettes := [
		[Color(0.9, 0.86, 0.76), Color(0.55, 0.3, 0.22)],
		[Color(0.82, 0.75, 0.62), Color(0.4, 0.28, 0.2)],
		[Color(0.75, 0.62, 0.5), Color(0.35, 0.22, 0.16)],
		[Color(0.88, 0.8, 0.68), Color(0.5, 0.42, 0.3)],
		[Color(0.68, 0.74, 0.6), Color(0.42, 0.3, 0.22)],
	]
	var roads := [
		[Vector2(350, -580), Vector2(350, -170)],
		[Vector2(170, -350), Vector2(580, -350)],
		[Vector2(220, -450), Vector2(480, -450)],
	]
	for r in roads:
		_place_along_road(r[0], r[1], 8.0, 17.0, func(p: Vector3, yaw: float) -> void:
			var pal: Array = palettes[rng.randi_range(0, palettes.size() - 1)]
			var w := rng.randf_range(6.0, 9.0)
			var d := rng.randf_range(6.0, 8.5)
			var h := rng.randf_range(3.0, 3.8)
			_house(p, yaw, pal[0], pal[1], w, d, h, rng.randf_range(1.6, 2.4))
		)


func _build_town() -> void:
	var palette := [Color(0.72, 0.72, 0.74), Color(0.6, 0.66, 0.72), Color(0.78, 0.7, 0.6), Color(0.55, 0.6, 0.58), Color(0.8, 0.76, 0.7)]
	var roads := [
		[Vector2(-350, 170), Vector2(-350, 580)],
		[Vector2(-580, 350), Vector2(-170, 350)],
		[Vector2(-460, 460), Vector2(-240, 460)],
	]
	for r in roads:
		_place_along_road(r[0], r[1], 9.0, 21.0, func(p: Vector3, yaw: float) -> void:
			var col: Color = palette[rng.randi_range(0, palette.size() - 1)]
			var w := rng.randf_range(9.0, 15.0)
			var d := rng.randf_range(8.0, 13.0)
			var h := rng.randf_range(5.0, 11.0)
			_big_building(p, yaw, col, w, d, h)
		)


func _build_valley() -> void:
	var barn_red := Color(0.6, 0.24, 0.18)
	var roads := [
		[Vector2(-350, -580), Vector2(-350, -170)],
		[Vector2(-580, -350), Vector2(-170, -350)],
	]
	for r in roads:
		_place_along_road(r[0], r[1], 10.0, 34.0, func(p: Vector3, yaw: float) -> void:
			if rng.randf() < 0.45:
				var g := _ground(p)
				_add_box_instance("barns", Vector3(p.x, g + 2.4, p.z), Vector3(9.0, 4.4, 13.0), yaw, barn_red)
				_add_prism_instance("roofs", Vector3(p.x, g + 5.4, p.z), Vector3(10.0, 2.6, 14.0), yaw, Color(0.35, 0.33, 0.32))
				_add_collision(Vector3(p.x, g + 2.4, p.z), Vector3(9.0, 6.0, 13.0), yaw)
			else:
				_house(p, yaw, Color(0.85, 0.8, 0.7), Color(0.45, 0.3, 0.22), 8.0, 7.0, 3.4, 2.2)
		)


func _build_mountains() -> void:
	var roads := [
		[Vector2(170, 350), Vector2(580, 350)],
		[Vector2(350, 170), Vector2(350, 580)],
	]
	for r in roads:
		_place_along_road(r[0], r[1], 9.0, 40.0, func(p: Vector3, yaw: float) -> void:
			if rng.randf() < 0.5:
				var g := _ground(p)
				var log_c := Color(0.42, 0.3, 0.2)
				_add_box_instance("cabins", Vector3(p.x, g + 1.5, p.z), Vector3(6.0, 3.0, 7.0), yaw, log_c)
				_add_prism_instance("roofs", Vector3(p.x, g + 3.6, p.z), Vector3(7.0, 1.8, 8.0), yaw, Color(0.3, 0.26, 0.22))
				_add_collision(Vector3(p.x, g + 1.5, p.z), Vector3(6.0, 4.0, 7.0), yaw)
		)


func _build_fields() -> void:
	var crops := [Color(0.78, 0.66, 0.3), Color(0.5, 0.6, 0.28), Color(0.45, 0.36, 0.26)]
	for i in 12:
		var ang := rng.randf_range(0.0, TAU)
		var cx := rng.randf_range(-560.0, -180.0)
		var cz := rng.randf_range(-560.0, -180.0)
		var p := Vector3(cx + cos(ang) * 30.0, 0, cz + sin(ang) * 30.0)
		if road_distance.call(Vector2(p.x, p.z)) < 3.0:
			continue
		var g := _ground(p)
		var fw := rng.randf_range(24.0, 42.0)
		var fd := rng.randf_range(18.0, 34.0)
		_add_box_instance("fields", Vector3(p.x, g + 0.06, p.z), Vector3(fw, 0.1, fd), rng.randf_range(0.0, TAU), crops[i % crops.size()])


# --------------------------------------------------------------- vegetation

func _build_trees() -> void:
	var trunk_items := []
	var foliage_items := []
	var placed := 0
	var guard := 0
	while placed < 620 and guard < 6000:
		guard += 1
		var x := rng.randf_range(-690.0, 690.0)
		var z := rng.randf_range(-690.0, 690.0)
		var rd: float = road_distance.call(Vector2(x, z))
		if rd < 7.0:
			continue
		var g := terrain_height.call(x, z)
		if g < 0.1 or g > 26.0:
			continue
		var mountain_side := x > 60.0 and z > 60.0
		if not mountain_side and rng.randf() > 0.35:
			continue
		var s := rng.randf_range(0.8, 1.5)
		var trunk_h := 3.2 * s
		var col := Color(0.24 + rng.randf() * 0.12, 0.42 + rng.randf() * 0.16, 0.2)
		trunk_items.append({"t": Transform3D(Basis().scaled(Vector3(0.42, trunk_h, 0.42)), Vector3(x, g + trunk_h * 0.5, z)), "c": Color(0.35, 0.25, 0.16)})
		var fs := rng.randf_range(2.6, 4.0) * s
		foliage_items.append({"t": Transform3D(Basis().scaled(Vector3(fs, fs * 1.15, fs)), Vector3(x, g + trunk_h + fs * 0.35, z)), "c": col})
		if rd < 26.0 and placed % 4 == 0:
			_add_collision(Vector3(x, g + 1.5, z), Vector3(0.7, 4.0, 0.7))
		placed += 1

	_group_data["tree_trunks"] = {"mesh": "cyl", "items": trunk_items}
	_group_data["tree_foliage"] = {"mesh": "sphere", "items": foliage_items}


func _build_rocks() -> void:
	for i in 36:
		var x := rng.randf_range(120.0, 680.0)
		var z := rng.randf_range(120.0, 680.0)
		if road_distance.call(Vector2(x, z)) < 6.0:
			continue
		var g := terrain_height.call(x, z)
		var s := rng.randf_range(1.0, 3.4)
		_add_sphere_instance("rocks", Vector3(x, g + s * 0.25, z), Vector3(s, s * 0.7, s * rng.randf_range(0.7, 1.2)), Color(0.48, 0.47, 0.45))


func _build_lamps() -> void:
	var poles := []
	var heads := []
	var mains := [
		[Vector2(0, -660), Vector2(0, 660)],
		[Vector2(-660, 0), Vector2(660, 0)],
		[Vector2(-580, 350), Vector2(-170, 350)],
		[Vector2(170, -350), Vector2(580, -350)],
	]
	for r in mains:
		var a := Vector3(r[0].x, 0, r[0].y)
		var b := Vector3(r[1].x, 0, r[1].y)
		var dir := (b - a).normalized()
		var side := Vector3(dir.z, 0, -dir.x)
		var count := int(a.distance_to(b) / 38.0)
		for i in count:
			var t := (i + 0.5) / count
			var p := a.lerp(b, t) + side * (5.0 if i % 2 == 0 else -5.0)
			var g := _ground(p)
			poles.append({"t": Transform3D(Basis().scaled(Vector3(0.22, 5.4, 0.22)), Vector3(p.x, g + 2.7, p.z)), "c": Color(0.3, 0.32, 0.34)})
			heads.append({"t": Transform3D(Basis().scaled(Vector3(0.7, 0.24, 0.7)), Vector3(p.x, g + 5.5, p.z)), "c": Color(1.0, 0.95, 0.75)})
	_group_data["lamp_poles"] = {"mesh": "cyl", "items": poles}
	_group_data["lamp_heads"] = {"mesh": "box", "items": heads}


# ---------------------------------------------------------------- landmarks

func _build_gas_station(pos: Vector3) -> void:
	var g := 0.0
	for i in 4:
		var px := pos.x + (-4.0 if i % 2 == 0 else 4.0)
		var pz := pos.z + (-3.0 if i < 2 else 3.0)
		_add_cyl_instance("gas_poles", Vector3(px, g + 2.5, pz), Vector3(0.3, 5.0, 0.3), Color(0.85, 0.85, 0.85))
	_add_box_instance("gas_canopy", Vector3(pos.x, g + 5.2, pos.z), Vector3(11.0, 0.5, 8.5), 0.0, Color(0.85, 0.2, 0.15))
	for i in 2:
		var pump_x := pos.x + (-1.6 if i == 0 else 1.6)
		_add_box_instance("gas_pumps", Vector3(pump_x, g + 0.8, pos.z), Vector3(0.9, 1.6, 0.7), 0.0, Color(0.9, 0.9, 0.88))
		_add_collision(Vector3(pump_x, g + 0.8, pos.z), Vector3(0.9, 1.6, 0.7))
	_add_box_instance("gas_sign", Vector3(pos.x + 6.5, g + 4.0, pos.z + 4.5), Vector3(0.4, 2.4, 3.2), 0.0, Color(0.95, 0.75, 0.1))
	_add_collision(Vector3(pos.x + 6.5, g + 2.0, pos.z + 4.5), Vector3(0.6, 4.0, 3.4))


func _build_garage(pos: Vector3) -> void:
	var g := 0.0
	var yaw := PI * 0.5
	_add_box_instance("garage_body", Vector3(pos.x, g + 3.0, pos.z), Vector3(16.0, 6.0, 11.0), yaw, Color(0.55, 0.58, 0.62))
	_add_box_instance("garage_door", Vector3(pos.x + 5.2, g + 1.7, pos.z), Vector3(0.3, 3.4, 7.0), yaw, Color(0.3, 0.42, 0.55))
	_add_box_instance("garage_sign", Vector3(pos.x + 5.4, g + 5.2, pos.z), Vector3(0.3, 1.4, 6.0), yaw, Color(0.95, 0.6, 0.1))
	_add_collision(Vector3(pos.x, g + 3.0, pos.z), Vector3(11.0, 6.0, 16.0), yaw)


func _build_church(pos: Vector3) -> void:
	var g := _ground(pos)
	_add_box_instance("church", Vector3(pos.x, g + 3.5, pos.z), Vector3(9.0, 7.0, 14.0), 0.35, Color(0.88, 0.86, 0.8))
	_add_prism_instance("roofs", Vector3(pos.x, g + 8.2, pos.z), Vector3(10.0, 2.6, 15.0), 0.35, Color(0.4, 0.25, 0.2))
	_add_box_instance("church_tower", Vector3(pos.x + 5.0, g + 6.0, pos.z - 5.5), Vector3(3.4, 12.0, 3.4), 0.35, Color(0.88, 0.86, 0.8))
	_add_prism_instance("roofs", Vector3(pos.x + 5.0, g + 13.2, pos.z - 5.5), Vector3(3.8, 2.6, 3.8), 0.35, Color(0.35, 0.22, 0.18))
	_add_collision(Vector3(pos.x, g + 3.5, pos.z), Vector3(9.0, 7.5, 14.0), 0.35)
	_add_collision(Vector3(pos.x + 5.0, g + 6.0, pos.z - 5.5), Vector3(3.4, 12.5, 3.4), 0.35)


func _build_water_tower(pos: Vector3) -> void:
	var g := _ground(pos)
	for i in 4:
		var px := pos.x + (-2.0 if i % 2 == 0 else 2.0)
		var pz := pos.z + (-2.0 if i < 2 else 2.0)
		_add_cyl_instance("tower_legs", Vector3(px, g + 6.0, pz), Vector3(0.35, 12.0, 0.35), Color(0.45, 0.4, 0.38))
	_add_cyl_instance("tower_tank", Vector3(pos.x, g + 14.5, pos.z), Vector3(5.0, 5.0, 5.0), Color(0.6, 0.62, 0.6))
	_add_box_instance("tower_cap", Vector3(pos.x, g + 17.4, pos.z), Vector3(5.6, 0.5, 5.6), 0.0, Color(0.45, 0.3, 0.25))
	_add_collision(Vector3(pos.x, g + 6.0, pos.z), Vector3(4.6, 12.0, 4.6))


func _build_lookout(pos: Vector3) -> void:
	var g := _ground(pos)
	for i in 4:
		var px := pos.x + (-2.5 if i % 2 == 0 else 2.5)
		var pz := pos.z + (-2.5 if i < 2 else 2.5)
		_add_box_instance("lookout_legs", Vector3(px, g + 5.0, pz), Vector3(0.4, 10.0, 0.4), 0.0, Color(0.4, 0.3, 0.22))
	_add_box_instance("lookout_cabin", Vector3(pos.x, g + 10.8, pos.z), Vector3(6.0, 2.6, 6.0), 0.0, Color(0.5, 0.36, 0.24))
	_add_prism_instance("roofs", Vector3(pos.x, g + 12.9, pos.z), Vector3(7.0, 2.0, 7.0), 0.0, Color(0.3, 0.26, 0.22))
	_add_collision(Vector3(pos.x, g + 5.0, pos.z), Vector3(5.4, 10.0, 5.4))


func _build_clock_tower(pos: Vector3) -> void:
	var g := _ground(pos)
	_add_box_instance("clock_tower", Vector3(pos.x, g + 9.0, pos.z), Vector3(5.0, 18.0, 5.0), 0.0, Color(0.7, 0.68, 0.64))
	_add_box_instance("clock_face", Vector3(pos.x, g + 15.0, pos.z - 2.6), Vector3(3.0, 3.0, 0.2), 0.0, Color(0.95, 0.93, 0.85))
	_add_prism_instance("roofs", Vector3(pos.x, g + 19.2, pos.z), Vector3(5.8, 2.4, 5.8), 0.0, Color(0.35, 0.3, 0.3))
	_add_collision(Vector3(pos.x, g + 9.0, pos.z), Vector3(5.0, 18.5, 5.0))
