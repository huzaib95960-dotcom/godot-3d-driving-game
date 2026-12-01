class_name Minimap
extends Control
## Draws roads, districts, the player arrow and the current objective on a
## top-down map of the world. Used both as HUD minimap and full-screen map.

var world: World
var show_labels := false

const WORLD_HALF := 700.0


func _draw() -> void:
	var size_px := size
	var center := size_px * 0.5
	var scale_px: float = minf(size_px.x, size_px.y) / (WORLD_HALF * 2.0)
	if show_labels:
		scale_px = minf(size_px.x, size_px.y) / (WORLD_HALF * 2.0)

	draw_rect(Rect2(Vector2.ZERO, size_px), Color(0.12, 0.16, 0.12, 0.9))

	for d in Game.districts:
		var r: Rect2 = d.rect
		var top_left := _world_to_map(Vector2(r.position.x, r.position.y), center, scale_px)
		var sz := Vector2(r.size.x, r.size.y) * scale_px
		draw_rect(Rect2(top_left, sz), Color(d.color, 0.14))
		if show_labels:
			draw_string(ThemeDB.fallback_font, top_left + Vector2(10, 24), d.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1, 1, 1, 0.75))

	for poly in Game.road_polylines:
		if poly.size() < 2:
			continue
		for i in poly.size() - 1:
			draw_line(_world_to_map(poly[i], center, scale_px), _world_to_map(poly[i + 1], center, scale_px), Color(0.85, 0.85, 0.8), 3.0 if not show_labels else 5.0)

	if world != null and is_instance_valid(world):
		var target: Variant = null
		if world.missions != null:
			target = world.missions.current_target()
		if target != null:
			var t: Vector3 = target
			var mp := _world_to_map(Vector2(t.x, t.z), center, scale_px)
			draw_circle(mp, 7.0 if not show_labels else 10.0, Color(1.0, 0.8, 0.15))
			draw_arc(mp, 10.0 if not show_labels else 14.0, 0, TAU, 24, Color(1, 0.8, 0.15, 0.7), 2.0)

		var player: Node3D = null
		if world.on_foot and world.walker != null:
			player = world.walker
		else:
			player = world.player_vehicle
		if player != null and is_instance_valid(player):
			var pp := _world_to_map(Vector2(player.global_position.x, player.global_position.z), center, scale_px)
			var fwd := -player.global_transform.basis.z
			var ang := Vector2(fwd.x, fwd.z).angle()
			var col := Color(0.3, 0.75, 1.0)
			var pts := PackedVector2Array([Vector2(10, 0), Vector2(-7, 6), Vector2(-7, -6)])
			var xform := Transform2D(ang, pp)
			var transformed := PackedVector2Array()
			for p in pts:
				transformed.append(xform * p)
			draw_colored_polygon(transformed, col)

	if show_labels:
		draw_string(ThemeDB.fallback_font, Vector2(12, size.y - 12), "Player: blue arrow   Objective: gold circle", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 1, 1, 0.6))


func _world_to_map(p: Vector2, center: Vector2, scale_px: float) -> Vector2:
	return center + p * scale_px
