class_name WorldBuilder
extends Node3D
## Procedurally builds the 1400m x 1400m open world: terrain, road network,
## four districts, vegetation, landmarks and gameplay zones.
## Also publishes road data to Game for the traffic system and the minimap.

const MAP_HALF := 700.0
const DEFAULT_ROAD_W := 7.0

var rng := RandomNumberGenerator.new()
var zones: Array = []
var districts: Array = []

var _noise_base := FastNoiseLite.new()
var _noise_detail := FastNoiseLite.new()
var _road_segs: Array = []

var _prop_builder: PropBuilder


func _init() -> void:
	rng.seed = 20240517
	_noise_base.seed = 1337
	_noise_base.frequency = 0.0045
	_noise_base.fractal_octaves = 3
	_noise_detail.seed = 90210
	_noise_detail.frequency = 0.02
	_noise_detail.fractal_octaves = 2


func build() -> void:
	_define_road_data()
	_build_terrain()
	_build_roads()
	_prop_builder = PropBuilder.new()
	_prop_builder.rng = rng
	_prop_builder.road_distance = road_distance
	_prop_builder.terrain_height = terrain_height
	add_child(_prop_builder)
	_prop_builder.build_all(districts)
	_build_walls()
	Game.road_polylines = get_road_polylines_2d()
	Game.traffic_loops = get_traffic_loops()
	Game.mission_points = _generate_mission_points()
	Game.districts = districts
	Game.world_ready = true


# ------------------------------------------------------------------ road data

func _add_road(points: Array, width: float = DEFAULT_ROAD_W) -> void:
	var pts := PackedVector3Array()
	for p in points:
		pts.append(Vector3(p.x, 0.0, p.y))
	_road_segs.append({"points": pts, "w": width})


func _define_road_data() -> void:
	# Trunk roads.
	_add_road([Vector2(0, -700), Vector2(0, 700)])            # North-south main
	_add_road([Vector2(-700, 0), Vector2(700, 0)])            # East-west main
	# Outer ring.
	_add_road([Vector2(-600, -600), Vector2(600, -600)])
	_add_road([Vector2(-600, 600), Vector2(600, 600)])
	_add_road([Vector2(-600, -600), Vector2(-600, 600)])
	_add_road([Vector2(600, -600), Vector2(600, 600)])
	# Green Valley (north-west).
	_add_road([Vector2(-350, -600), Vector2(-350, -150)])
	_add_road([Vector2(-600, -350), Vector2(-150, -350)])
	# Old Village (north-east).
	_add_road([Vector2(350, -600), Vector2(350, -150)])
	_add_road([Vector2(150, -350), Vector2(600, -350)])
	_add_road([Vector2(200, -450), Vector2(500, -450)], 5.5)
	# Modern Town (south-west).
	_add_road([Vector2(-350, 150), Vector2(-350, 600)])
	_add_road([Vector2(-600, 350), Vector2(-150, 350)])
	_add_road([Vector2(-480, 460), Vector2(-220, 460)], 5.5)
	# Mountain Pass lowland (south-east).
	_add_road([Vector2(350, 150), Vector2(350, 600)])
	_add_road([Vector2(150, 350), Vector2(600, 350)])
	# Mountain scenic loop (south-east highlands).
	_add_road([
		Vector2(350, 350), Vector2(430, 425), Vector2(410, 540),
		Vector2(300, 625), Vector2(180, 600), Vector2(155, 470),
		Vector2(255, 395), Vector2(350, 350),
	], 6.0)

	districts = [
		{"name": "Green Valley", "rect": Rect2(-700, -700, 700, 700), "color": Color(0.45, 0.62, 0.35)},
		{"name": "Old Village", "rect": Rect2(0, -700, 700, 700), "color": Color(0.7, 0.55, 0.4)},
		{"name": "Modern Town", "rect": Rect2(-700, 0, 700, 700), "color": Color(0.45, 0.5, 0.6)},
		{"name": "Mountain Pass", "rect": Rect2(0, 0, 700, 700), "color": Color(0.55, 0.5, 0.45)},
	]

	zones = [
		{"type": "garage", "pos": Vector3(-355, 0, 330), "radius": 9.0, "label": "Town Garage"},
		{"type": "gas", "pos": Vector3(-95, 0, 9), "radius": 8.0, "label": "Gas Station"},
		{"type": "gas", "pos": Vector3(330, 0, -342), "radius": 8.0, "label": "Village Fuel Stop"},
	]


func get_road_polylines_2d() -> Array:
	var out: Array = []
	for seg in _road_segs:
		var poly := PackedVector2Array()
		for p in seg.points:
			poly.append(Vector2(p.x, p.z))
		out.append(poly)
	return out


func get_traffic_loops() -> Array:
	var loops: Array = []
	# Each inner loop follows the actual district road grid. The former
	# rectangles ended at x/z = +/-150, where no matching road exists.
	var rects := [
		Rect2(-600, -600, 1200, 1200),
		Rect2(-600, -600, 250, 250),
		Rect2(350, -600, 250, 250),
		Rect2(-600, 350, 250, 250),
		Rect2(350, 350, 250, 250),
	]
	for r in rects:
		var lane := 1.8
		var pts := PackedVector3Array()
		pts.append(Vector3(r.position.x + lane, 0, r.position.y + lane))
		pts.append(Vector3(r.end.x - lane, 0, r.position.y + lane))
		pts.append(Vector3(r.end.x - lane, 0, r.end.y - lane))
		pts.append(Vector3(r.position.x + lane, 0, r.end.y - lane))
		loops.append(pts)
	return loops


func road_distance(p: Vector2) -> float:
	var best := 1e9
	var best_half_w := DEFAULT_ROAD_W * 0.5
	for seg in _road_segs:
		var pts: PackedVector3Array = seg.points
		var half_w: float = seg.w * 0.5
		for i in range(pts.size() - 1):
			var d := _dist_point_segment(p, Vector2(pts[i].x, pts[i].z), Vector2(pts[i + 1].x, pts[i + 1].z))
			if d < best:
				best = d
				best_half_w = half_w
		if pts.size() > 2:
			var dl := _dist_point_segment(p, Vector2(pts[pts.size() - 1].x, pts[pts.size() - 1].z), Vector2(pts[0].x, pts[0].z))
			if dl < best:
				best = dl
				best_half_w = half_w
	return maxf(best - best_half_w, 0.0)


func _dist_point_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var len_sq := ab.length_squared()
	if len_sq < 0.0001:
		return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / len_sq, 0.0, 1.0)
	return p.distance_to(a + ab * t)


func is_on_road(pos: Vector3) -> bool:
	return road_distance(Vector2(pos.x, pos.z)) < 1.6


# -------------------------------------------------------------------- terrain

func terrain_height(x: float, z: float) -> float:
	var mountain := clampf((maxf(x, z) - 60.0) / 560.0, 0.0, 1.0)
	var base := _noise_base.get_noise_2d(x, z)
	var detail := _noise_detail.get_noise_2d(x, z)
	var h := base * (2.0 + 5.0 * (1.0 - mountain)) + detail * 0.7
	h += mountain * mountain * (base * 0.5 + 0.5) * 30.0
	var d := road_distance(Vector2(x, z))
	var flat := clampf((d - 1.0) / 13.0, 0.0, 1.0)
	return h * smoothstep(0.0, 1.0, flat)


func _build_terrain() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 100
	var step := (MAP_HALF * 2.0) / n
	var grass_a := Color(0.38, 0.52, 0.27)
	var grass_b := Color(0.45, 0.58, 0.3)
	var rock := Color(0.46, 0.44, 0.42)
	var dirt := Color(0.55, 0.47, 0.34)

	var grid_h: Array = []
	for iz in n + 1:
		var row := PackedFloat32Array()
		row.resize(n + 1)
		for ix in n + 1:
			row[ix] = terrain_height(-MAP_HALF + ix * step, -MAP_HALF + iz * step)
		grid_h.append(row)

	for iz in n:
		for ix in n:
			var x0 := -MAP_HALF + ix * step
			var z0 := -MAP_HALF + iz * step
			var x1 := x0 + step
			var z1 := z0 + step
			var h00: float = grid_h[iz][ix]
			var h10: float = grid_h[iz][ix + 1]
			var h11: float = grid_h[iz + 1][ix + 1]
			var h01: float = grid_h[iz + 1][ix]
			_emit_terrain_tri(st, Vector3(x0, h00, z0), Vector3(x1, h10, z0), Vector3(x1, h11, z1), grass_a, grass_b, rock, dirt)
			_emit_terrain_tri(st, Vector3(x0, h00, z0), Vector3(x1, h11, z1), Vector3(x0, h01, z1), grass_a, grass_b, rock, dirt)

	st.generate_normals()
	var mesh := st.commit()
	var mi := MeshInstance3D.new()
	mi.name = "Terrain"
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 1.0
	mi.material_override = mat
	mi.create_trimesh_collision()
	add_child(mi)


func _emit_terrain_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ga: Color, gb: Color, rock: Color, dirt: Color) -> void:
	var colors := []
	for v in [a, b, c]:
		var t := clampf((v.y - 8.0) / 14.0, 0.0, 1.0)
		var col := ga.lerp(gb, _noise_detail.get_noise_2d(v.x * 3.0, v.z * 3.0) * 0.5 + 0.5)
		if v.y < 0.25:
			col = col.lerp(dirt, 0.5)
		col = col.lerp(rock, t)
		colors.append(col)
	st.set_color(colors[0])
	st.add_vertex(a)
	st.set_color(colors[1])
	st.add_vertex(b)
	st.set_color(colors[2])
	st.add_vertex(c)


# ---------------------------------------------------------------------- roads

func _build_roads() -> void:
	var asphalt := StandardMaterial3D.new()
	asphalt.albedo_color = Color(0.16, 0.16, 0.18)
	asphalt.roughness = 0.95

	var dash_mesh := BoxMesh.new()
	dash_mesh.size = Vector3(0.16, 0.02, 2.0)
	var dash_mm := MultiMesh.new()
	dash_mm.transform_format = MultiMesh.TRANSFORM_3D
	dash_mm.mesh = dash_mesh
	var dash_count := 0
	var dash_transforms: Array = []

	for seg in _road_segs:
		var pts: PackedVector3Array = seg.points
		var w: float = seg.w
		for i in range(pts.size() - 1):
			var a := pts[i]
			var b := pts[i + 1]
			var mid := (a + b) * 0.5
			var len_ab := a.distance_to(b)
			var dir := (b - a).normalized()
			var road := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(w, 0.12, len_ab + w * 0.5)
			road.mesh = box
			road.material_override = asphalt
			road.position = Vector3(mid.x, -0.04, mid.z)
			var yaw := atan2(dir.x, dir.z)
			road.rotation.y = yaw
			add_child(road)
			# Center dashes on straight sections.
			if w >= DEFAULT_ROAD_W:
				var dashes := int(len_ab / 7.0)
				for d in dashes:
					var t := (d + 0.5) / dashes
					var p := a.lerp(b, t)
					dash_transforms.append(Transform3D(Basis(Vector3.UP, yaw), Vector3(p.x, 0.028, p.z)))
					dash_count += 1

	dash_mm.instance_count = dash_transforms.size()
	for i in dash_transforms.size():
		dash_mm.set_instance_transform(i, dash_transforms[i])
	var dash_mi := MultiMeshInstance3D.new()
	dash_mi.multimesh = dash_mm
	var dash_mat := StandardMaterial3D.new()
	dash_mat.albedo_color = Color(0.9, 0.82, 0.45)
	dash_mat.roughness = 0.9
	dash_mi.material_override = dash_mat
	add_child(dash_mi)


# --------------------------------------------------------------------- extras

func _build_walls() -> void:
	var body := StaticBody3D.new()
	body.name = "MapBounds"
	var off := MAP_HALF + 3.0
	var walls := [
		{"size": Vector3(MAP_HALF * 2.0 + 40.0, 40.0, 6.0), "pos": Vector3(0, 20, off)},
		{"size": Vector3(MAP_HALF * 2.0 + 40.0, 40.0, 6.0), "pos": Vector3(0, 20, -off)},
		{"size": Vector3(6.0, 40.0, MAP_HALF * 2.0 + 40.0), "pos": Vector3(off, 20, 0)},
		{"size": Vector3(6.0, 40.0, MAP_HALF * 2.0 + 40.0), "pos": Vector3(-off, 20, 0)},
	]
	for w in walls:
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = w.size
		col.shape = shape
		col.position = w.pos
		body.add_child(col)
	add_child(body)


func _generate_mission_points() -> Dictionary:
	var points := {
		"taxi_pickups": [],
		"taxi_dropoffs": [],
		"restaurants": [],
		"customers": [],
		"tour": [],
	}
	var village_rect := Rect2(150, -600, 450, 450)
	var town_rect := Rect2(-600, 150, 450, 450)
	var valley_rect := Rect2(-600, -600, 450, 450)
	var east_rect := Rect2(150, 150, 450, 450)

	for i in 6:
		points.taxi_pickups.append(_roadside_point_in(village_rect))
		points.taxi_dropoffs.append(_roadside_point_in([village_rect, town_rect, valley_rect][i % 3]))
	for i in 5:
		points.taxi_pickups.append(_roadside_point_in(town_rect))
		points.taxi_dropoffs.append(_roadside_point_in([town_rect, valley_rect, east_rect][i % 3]))
	for i in 3:
		points.taxi_pickups.append(_roadside_point_in(valley_rect))
		points.taxi_dropoffs.append(_roadside_point_in(east_rect))
	for i in 4:
		points.restaurants.append(_roadside_point_in(town_rect))
	for i in 12:
		points.customers.append(_roadside_point_in([village_rect, town_rect, valley_rect, east_rect][i % 4]))
	for p in _road_segs[_road_segs.size() - 1].points:
		points.tour.append(p)
	points.tour.append(Vector3(300, 0, 625))
	points.tour.append(Vector3(430, 0, 425))
	return points


func _roadside_point_in(rects: Variant) -> Vector3:
	if rects is Rect2:
		rects = [rects]
	var rect: Rect2 = rects[rng.randi_range(0, (rects as Array).size() - 1)]
	for attempt in 40:
		var seg: Dictionary = _road_segs[rng.randi_range(0, _road_segs.size() - 1)]
		var pts: PackedVector3Array = seg.points
		var i := rng.randi_range(0, pts.size() - 2)
		var a := pts[i]
		var b := pts[i + 1]
		if not (rect.has_point(Vector2(a.x, a.z)) and rect.has_point(Vector2(b.x, b.z))):
			continue
		var t := rng.randf_range(0.15, 0.85)
		var p := a.lerp(b, t)
		var dir := (b - a).normalized()
		var side := Vector3(dir.z, 0, -dir.x) * (5.5 if rng.randf() < 0.5 else -5.5)
		var candidate := Vector3(p.x, 0, p.z) + side
		if rect.has_point(Vector2(candidate.x, candidate.z)):
			return candidate
	return Vector3(rect.get_center().x, 0, rect.get_center().y)


func get_zones() -> Array:
	return zones
