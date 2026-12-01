class_name PauseMenu
extends Control
## Pause overlay: resume, garage, settings, save and exit to main menu.

var world: World


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_WHEN_PAUSED

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(560, 560)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.09, 0.13, 0.97)
	sb.set_corner_radius_all(16)
	sb.set_content_margin_all(24)
	panel.add_theme_stylebox_override("panel", sb)
	add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	panel.add_child(vbox)

	var title := Label.new()
	title.text = "PAUSED"
	title.add_theme_font_size_override("font_size", 32)
	title.add_theme_color_override("font_color", Color(1, 0.9, 0.6))
	vbox.add_child(title)

	vbox.add_child(_menu_button("RESUME", func() -> void: world.hud.toggle_pause()))
	vbox.add_child(_menu_button("GARAGE", func() -> void:
		world.hud.toggle_pause()
		world.hud.open_garage()
	))

	var stats := Label.new()
	stats.add_theme_font_size_override("font_size", 15)
	stats.add_theme_color_override("font_color", Color(0.75, 0.8, 0.85))
	stats.text = "Jobs completed: %d    Total earned: $%d    Distance: %.1f km" % [
		Game.stats.missions_completed, Game.stats.total_earned, Game.stats.distance_m / 1000.0,
	]
	vbox.add_child(stats)

	vbox.add_child(HSeparator.new())
	vbox.add_child(_settings_block(vbox))

	vbox.add_child(_menu_button("SAVE & MAIN MENU", func() -> void:
		Game.save_save()
		Game.save_settings()
		get_tree().paused = false
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
	))


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("pause"):
		world.hud.toggle_pause()


func _menu_button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 52)
	b.add_theme_font_size_override("font_size", 20)
	b.pressed.connect(cb)
	return b


func _slider_row(label_text: String, value: float, min_v: float, max_v: float, step: float, cb: Callable) -> VBoxContainer:
	var box := VBoxContainer.new()
	var l := Label.new()
	l.text = "%s: %.2f" % [label_text, value]
	l.add_theme_font_size_override("font_size", 15)
	box.add_child(l)
	var s := HSlider.new()
	s.min_value = min_v
	s.max_value = max_v
	s.step = step
	s.value = value
	s.custom_minimum_size = Vector2(0, 26)
	s.value_changed.connect(func(v: float) -> void:
		l.text = "%s: %.2f" % [label_text, v]
		cb.call(v)
	)
	box.add_child(s)
	return box


func _checkbox_row(label_text: String, value: bool, cb: Callable) -> CheckButton:
	var c := CheckButton.new()
	c.text = label_text
	c.button_pressed = value
	c.add_theme_font_size_override("font_size", 15)
	c.toggled.connect(func(on: bool) -> void: cb.call(on))
	return c


func _settings_block(_vbox: VBoxContainer) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	var title := Label.new()
	title.text = "SETTINGS"
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", Color(0.8, 0.85, 0.95))
	box.add_child(title)

	box.add_child(_slider_row("Steering sensitivity", Game.settings.steering_sensitivity, 0.4, 2.0, 0.05, func(v: float) -> void:
		Game.settings.steering_sensitivity = v
		Game.save_settings()
	))
	box.add_child(_slider_row("Volume", Game.settings.master_volume, 0.0, 1.0, 0.05, func(v: float) -> void:
		Game.settings.master_volume = v
		Game.save_settings()
	))
	box.add_child(_slider_row("Traffic density", Game.settings.traffic_density, 0.25, 1.5, 0.05, func(v: float) -> void:
		Game.settings.traffic_density = v
		Game.save_settings()
	))
	box.add_child(_slider_row("Camera distance", Game.settings.camera_distance, 0.7, 1.4, 0.05, func(v: float) -> void:
		Game.settings.camera_distance = v
		if world.camera != null:
			world.camera.distance_scale = v
		Game.save_settings()
	))
	box.add_child(_checkbox_row("Shadows", Game.settings.shadows, func(on: bool) -> void:
		Game.settings.shadows = on
		Game.save_settings()
		world._apply_quality()
	))
	box.add_child(_checkbox_row("High quality (MSAA)", Game.settings.high_quality, func(on: bool) -> void:
		Game.settings.high_quality = on
		Game.save_settings()
		world._apply_quality()
	))
	return box
