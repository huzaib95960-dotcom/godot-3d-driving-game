class_name Hud
extends CanvasLayer
## Mobile-first HUD: touch controls, speedometer, fuel/damage, minimap,
## mission board, garage, pause menu and toasts. All UI is built in code.

var world: World
var minimap: Minimap
var big_map: Control
var big_map_minimap: Minimap

var _money_label: Label
var _objective_label: Label
var _timer_label: Label
var _speed_label: Label
var _gear_label: Label
var _fuel_bar: ProgressBar
var _damage_bar: ProgressBar
var _prompt_label: Label
var _toast_label: Label
var _toast_tween: Tween
var _drive_panel: Control
var _walk_panel: Control
var _pause_menu: PauseMenu
var _mission_board: MissionBoard
var _garage_menu: GarageMenu

var _panel_style: StyleBoxFlat


func setup(world_ref: World) -> void:
	world = world_ref
	layer = 10

	_panel_style = StyleBoxFlat.new()
	_panel_style.bg_color = Color(0.05, 0.07, 0.1, 0.55)
	_panel_style.set_corner_radius_all(10)
	_panel_style.set_content_margin_all(10)

	_build_top_left()
	_build_top_right()
	_build_bottom_controls()
	_build_center()
	_build_popups()

	Game.money_changed.connect(_on_money_changed)
	_on_money_changed(Game.money)
	set_driving(true)


func _process(_delta: float) -> void:
	if world == null or world.player_vehicle == null:
		return
	if not world.on_foot:
		var v := world.player_vehicle
		_speed_label.text = str(int(v.speed_kmh))
		_gear_label.text = _gear_of(v)
	else:
		_speed_label.text = "0"
		_gear_label.text = "P"
	if world.missions != null and world.missions.has_active_mission():
		var t := world.missions.time_left
		_timer_label.text = "%d:%02d" % [int(t / 60.0), int(t) % 60]
		_timer_label.visible = true
	else:
		_timer_label.visible = false
	if minimap != null:
		minimap.queue_redraw()
	if big_map_minimap != null and big_map_minimap.is_visible_in_tree():
		big_map_minimap.queue_redraw()


func _gear_of(v: VehicleController) -> String:
	var fwd_speed := -v.global_transform.basis.z.dot(v.linear_velocity) * 3.6
	if fwd_speed < -1.5:
		return "R"
	if v.speed_kmh < 2.0:
		return "N"
	var frac := clampf(v.speed_kmh / maxf(v.def.max_speed_kmh, 1.0), 0.0, 1.0)
	return str(1 + int(frac * 4.99))


# ------------------------------------------------------------------ builders

func _label(text: String, size: int, color := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 6)
	return l


func _button(text: String, size: Vector2, font_size: int, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = size
	b.add_theme_font_size_override("font_size", font_size)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.1, 0.14, 0.2, 0.6)
	sb.set_corner_radius_all(14)
	sb.set_content_margin_all(8)
	b.add_theme_stylebox_override("normal", sb)
	var sbp := sb.duplicate()
	sbp.bg_color = Color(0.25, 0.45, 0.7, 0.75)
	b.add_theme_stylebox_override("pressed", sbp)
	b.add_theme_stylebox_override("hover", sb.duplicate())
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.pressed.connect(cb)
	return b


func _touch_button(text: String, size: Vector2, font_size: int, on_down: Callable, on_up: Callable) -> Button:
	var b := _button(text, size, font_size, func() -> void: pass)
	b.button_down.connect(on_down)
	b.button_up.connect(on_up)
	return b


func _panel_at(anchor_x: float, anchor_y: float, off: Vector2, size: Vector2) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _panel_style)
	p.anchor_left = anchor_x
	p.anchor_right = anchor_x
	p.anchor_top = anchor_y
	p.anchor_bottom = anchor_y
	p.offset_left = off.x
	p.offset_top = off.y
	p.offset_right = off.x + size.x
	p.offset_bottom = off.y + size.y
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(p)
	return p


func _build_top_left() -> void:
	var box := VBoxContainer.new()
	box.anchor_left = 0.0
	box.anchor_top = 0.0
	box.offset_left = 16
	box.offset_top = 12
	box.offset_right = 460
	box.offset_bottom = 130
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)

	_money_label = _label("$ 0", 30, Color(0.55, 0.9, 0.45))
	box.add_child(_money_label)
	_objective_label = _label("", 19, Color(1, 0.9, 0.6))
	_objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_objective_label.custom_minimum_size = Vector2(420, 0)
	box.add_child(_objective_label)
	_timer_label = _label("", 24, Color(1, 0.55, 0.45))
	box.add_child(_timer_label)

	var jobs_btn := _button("JOBS", Vector2(90, 44), 20, _toggle_mission_board)
	jobs_btn.anchor_top = 0.0
	jobs_btn.anchor_left = 0.0
	jobs_btn.offset_left = 16
	jobs_btn.offset_top = 132
	add_child(jobs_btn)


func _build_top_right() -> void:
	minimap = Minimap.new()
	minimap.name = "Minimap"
	minimap.world = world
	minimap.custom_minimum_size = Vector2(150, 150)
	minimap.anchor_left = 0.5
	minimap.anchor_right = 0.5
	minimap.offset_left = -85
	minimap.offset_top = 12
	minimap.offset_right = 85
	minimap.offset_bottom = 182
	minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(minimap)

	var btn_row := HBoxContainer.new()
	btn_row.anchor_left = 1.0
	btn_row.anchor_right = 1.0
	btn_row.offset_left = -330
	btn_row.offset_top = 168
	btn_row.offset_right = -20
	btn_row.offset_bottom = 216
	btn_row.alignment = BoxContainer.ALIGNMENT_END
	btn_row.add_theme_constant_override("separation", 8)
	add_child(btn_row)

	btn_row.add_child(_button("CAM", Vector2(64, 44), 18, func() -> void:
		if not world.on_foot:
			world.camera.cycle_mode()
	))
	btn_row.add_child(_button("HORN", Vector2(70, 44), 18, func() -> void:
		if not world.on_foot:
			world.player_vehicle.horn()
	))
	btn_row.add_child(_button("MAP", Vector2(64, 44), 18, toggle_map))
	btn_row.add_child(_button("II", Vector2(48, 44), 18, toggle_pause))

	big_map = PanelContainer.new()
	big_map.anchor_right = 1.0
	big_map.anchor_bottom = 1.0
	big_map.offset_left = 40
	big_map.offset_top = 40
	big_map.offset_right = -40
	big_map.offset_bottom = -40
	big_map.visible = false
	var bs := StyleBoxFlat.new()
	bs.bg_color = Color(0.04, 0.06, 0.09, 0.92)
	bs.set_corner_radius_all(16)
	bs.set_content_margin_all(16)
	big_map.add_theme_stylebox_override("panel", bs)
	add_child(big_map)

	var vbox := VBoxContainer.new()
	big_map.add_child(vbox)
	vbox.add_child(_label("COUNTRY ROADS - WORLD MAP", 22, Color(1, 0.9, 0.6)))
	big_map_minimap = Minimap.new()
	big_map_minimap.world = world
	big_map_minimap.custom_minimum_size = Vector2(900, 500)
	big_map_minimap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	big_map_minimap.show_labels = true
	vbox.add_child(big_map_minimap)
	vbox.add_child(_button("CLOSE MAP", Vector2(140, 40), 18, toggle_map))


func _build_bottom_controls() -> void:
	_drive_panel = Control.new()
	_drive_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_drive_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_drive_panel)

	var steer_l := _touch_button("<", Vector2(120, 120), 40, func() -> void: Game.touch.steer = 1.0, func() -> void: Game.touch.steer = 0.0)
	_steer_place(steer_l, Vector2(24, -160))
	var steer_r := _touch_button(">", Vector2(120, 120), 40, func() -> void: Game.touch.steer = -1.0, func() -> void: Game.touch.steer = 0.0)
	_steer_place(steer_r, Vector2(160, -160))

	var brake := _touch_button("BRAKE", Vector2(120, 110), 20, func() -> void: Game.touch.brake = 1.0, func() -> void: Game.touch.brake = 0.0)
	_steer_place(brake, Vector2(-160, -150), true)
	var throttle := _touch_button("GAS", Vector2(130, 130), 26, func() -> void: Game.touch.throttle = 1.0, func() -> void: Game.touch.throttle = 0.0)
	_steer_place(throttle, Vector2(-310, -160), true)
	var handbrake := _touch_button("HAND", Vector2(100, 64), 18, func() -> void: Game.touch.handbrake = true, func() -> void: Game.touch.handbrake = false)
	_steer_place(handbrake, Vector2(-160, -230), true)

	var interact := _button("INTERACT (E)", Vector2(180, 54), 18, func() -> void: world._do_interact())
	interact.anchor_left = 0.5
	interact.anchor_right = 0.5
	interact.anchor_top = 1.0
	interact.anchor_bottom = 1.0
	interact.offset_left = -90
	interact.offset_right = 90
	interact.offset_top = -230
	interact.offset_bottom = -176
	_drive_panel.add_child(interact)

	# On-foot controls are separate from the driving panel so the player can
	# still walk and re-enter the car on Android touch screens.
	_walk_panel = Control.new()
	_walk_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_walk_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_walk_panel.visible = false
	add_child(_walk_panel)

	var walk_left := _touch_button("◀", Vector2(104, 104), 34, func() -> void: Game.touch.steer = 1.0, func() -> void: Game.touch.steer = 0.0)
	_walk_place(walk_left, Vector2(24, -130))
	var walk_right := _touch_button("▶", Vector2(104, 104), 34, func() -> void: Game.touch.steer = -1.0, func() -> void: Game.touch.steer = 0.0)
	_walk_place(walk_right, Vector2(136, -130))
	var walk_forward := _touch_button("▲", Vector2(104, 104), 34, func() -> void: Game.touch.throttle = 1.0, func() -> void: Game.touch.throttle = 0.0)
	_walk_place(walk_forward, Vector2(-230, -130), true)
	var walk_backward := _touch_button("▼", Vector2(104, 104), 34, func() -> void: Game.touch.brake = 1.0, func() -> void: Game.touch.brake = 0.0)
	_walk_place(walk_backward, Vector2(-118, -130), true)
	var walk_interact := _button("INTERACT", Vector2(180, 54), 18, func() -> void: world._do_interact())
	walk_interact.anchor_left = 0.5
	walk_interact.anchor_right = 0.5
	walk_interact.anchor_top = 1.0
	walk_interact.anchor_bottom = 1.0
	walk_interact.offset_left = -90
	walk_interact.offset_right = 90
	walk_interact.offset_top = -230
	walk_interact.offset_bottom = -176
	_walk_panel.add_child(walk_interact)


func _steer_place(ctrl: Control, offset: Vector2, right_side := false) -> void:
	ctrl.anchor_left = 1.0 if right_side else 0.0
	ctrl.anchor_right = 1.0 if right_side else 0.0
	ctrl.anchor_top = 1.0
	ctrl.anchor_bottom = 1.0
	ctrl.offset_left = offset.x if right_side else offset.x
	ctrl.offset_right = offset.x + ctrl.custom_minimum_size.x
	ctrl.offset_top = offset.y
	ctrl.offset_bottom = offset.y + ctrl.custom_minimum_size.y
	_drive_panel.add_child(ctrl)


func _walk_place(ctrl: Control, offset: Vector2, right_side := false) -> void:
	ctrl.anchor_left = 1.0 if right_side else 0.0
	ctrl.anchor_right = 1.0 if right_side else 0.0
	ctrl.anchor_top = 1.0
	ctrl.anchor_bottom = 1.0
	ctrl.offset_left = offset.x
	ctrl.offset_right = offset.x + ctrl.custom_minimum_size.x
	ctrl.offset_top = offset.y
	ctrl.offset_bottom = offset.y + ctrl.custom_minimum_size.y
	_walk_panel.add_child(ctrl)


func _build_center() -> void:
	var panel := _panel_at(0.5, 1.0, Vector2(-110, -110), Vector2(220, 96))
	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 14)
	panel.add_child(hbox)

	var vbox := VBoxContainer.new()
	hbox.add_child(vbox)
	_speed_label = _label("0", 40, Color(1, 1, 1))
	_speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_speed_label)
	var kmh := _label("km/h", 14, Color(0.8, 0.85, 0.9))
	kmh.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(kmh)

	_gear_label = _label("N", 34, Color(1, 0.85, 0.4))
	_gear_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hbox.add_child(_gear_label)

	var bars := VBoxContainer.new()
	bars.add_theme_constant_override("separation", 4)
	hbox.add_child(bars)
	bars.add_child(_label("FUEL", 12, Color(0.8, 0.85, 0.9)))
	_fuel_bar = ProgressBar.new()
	_fuel_bar.custom_minimum_size = Vector2(90, 14)
	_fuel_bar.show_percentage = false
	_fuel_bar.modulate = Color(0.5, 0.85, 0.4)
	bars.add_child(_fuel_bar)
	bars.add_child(_label("DMG", 12, Color(0.8, 0.85, 0.9)))
	_damage_bar = ProgressBar.new()
	_damage_bar.custom_minimum_size = Vector2(90, 14)
	_damage_bar.show_percentage = false
	_damage_bar.max_value = 100.0
	_damage_bar.modulate = Color(0.9, 0.35, 0.3)
	bars.add_child(_damage_bar)

	_prompt_label = _label("", 22, Color(1, 0.95, 0.75))
	_prompt_label.anchor_left = 0.5
	_prompt_label.anchor_right = 0.5
	_prompt_label.anchor_top = 1.0
	_prompt_label.anchor_bottom = 1.0
	_prompt_label.offset_left = -300
	_prompt_label.offset_right = 300
	_prompt_label.offset_top = -280
	_prompt_label.offset_bottom = -240
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_prompt_label)

	_toast_label = _label("", 22, Color(1, 1, 1))
	_toast_label.anchor_left = 0.5
	_toast_label.anchor_right = 0.5
	_toast_label.anchor_top = 0.0
	_toast_label.anchor_bottom = 0.0
	_toast_label.offset_left = -400
	_toast_label.offset_right = 400
	_toast_label.offset_top = 230
	_toast_label.offset_bottom = 290
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.modulate.a = 0.0
	_toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_toast_label)


func _build_popups() -> void:
	_pause_menu = PauseMenu.new()
	_pause_menu.world = world
	_pause_menu.visible = false
	add_child(_pause_menu)

	_mission_board = MissionBoard.new()
	_mission_board.world = world
	_mission_board.visible = false
	add_child(_mission_board)

	_garage_menu = GarageMenu.new()
	_garage_menu.world = world
	_garage_menu.visible = false
	add_child(_garage_menu)


# ------------------------------------------------------------------- actions

func _on_money_changed(amount: int) -> void:
	if _money_label != null:
		_money_label.text = "$ %d" % amount


func set_objective(text: String) -> void:
	if _objective_label != null:
		_objective_label.text = text


func update_fuel(fuel: float, tank: float) -> void:
	if _fuel_bar != null:
		_fuel_bar.max_value = tank
		_fuel_bar.value = fuel
		_fuel_bar.modulate = Color(0.9, 0.3, 0.25) if fuel < tank * 0.15 else Color(0.5, 0.85, 0.4)


func update_damage(damage: float) -> void:
	if _damage_bar != null:
		_damage_bar.value = damage


func set_prompt(text: String) -> void:
	if _prompt_label != null:
		_prompt_label.text = text


func set_driving(driving: bool) -> void:
	Game.reset_touch()
	if _drive_panel != null:
		_drive_panel.visible = driving
	if _walk_panel != null:
		_walk_panel.visible = not driving


func show_toast(text: String) -> void:
	if _toast_label == null:
		return
	_toast_label.text = text
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast_label.modulate.a = 1.0
	_toast_tween = create_tween()
	_toast_tween.tween_interval(2.2)
	_toast_tween.tween_property(_toast_label, "modulate:a", 0.0, 0.6)


func toggle_pause() -> void:
	Game.reset_touch()
	_close_all_popups()
	_pause_menu.visible = not _pause_menu.visible
	get_tree().paused = _pause_menu.visible
	if _pause_menu.visible:
		Game.save_save()


func toggle_map() -> void:
	if _pause_menu.visible:
		return
	var show := not big_map.visible
	big_map.visible = show
	if show:
		get_tree().paused = false


func open_garage() -> void:
	_close_all_popups()
	_garage_menu.visible = true
	_garage_menu.refresh()


func _toggle_mission_board() -> void:
	if _mission_board.visible:
		_mission_board.visible = false
	else:
		_close_all_popups()
		_mission_board.visible = true
		_mission_board.refresh()


func _close_all_popups() -> void:
	_mission_board.visible = false
	_garage_menu.visible = false
