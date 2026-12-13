extends Control
## Main menu: start driving, garage, settings and quit. Built entirely in code.

var _stats_label: Label
var _settings_box: VBoxContainer


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_background()
	_build_ui()


func _build_background() -> void:
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color(0.35, 0.6, 0.85), Color(0.85, 0.9, 0.95), Color(0.55, 0.65, 0.45)])
	gradient.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	var tex := GradientTexture2D.new()
	tex.gradient = gradient
	tex.fill_from = Vector2(0, 0)
	tex.fill_to = Vector2(0, 1)
	var bg := TextureRect.new()
	bg.texture = tex
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var sun := ColorRect.new()
	sun.color = Color(1, 0.95, 0.7, 0.9)
	sun.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	sun.offset_left = -160
	sun.offset_top = 40
	sun.offset_right = -80
	sun.offset_bottom = 120
	add_child(sun)

	var hills := Polygon2D.new()
	hills.polygon = PackedVector2Array([
		Vector2(0, 900), Vector2(200, 640), Vector2(420, 760), Vector2(640, 600),
		Vector2(900, 740), Vector2(1140, 620), Vector2(1280, 720), Vector2(1280, 900),
	])
	hills.color = Color(0.35, 0.5, 0.32)
	add_child(hills)

	var road := Polygon2D.new()
	road.polygon = PackedVector2Array([
		Vector2(430, 900), Vector2(560, 900), Vector2(690, 560), Vector2(640, 560),
	])
	road.color = Color(0.2, 0.2, 0.22)
	add_child(road)

	for i in 5:
		var dash := Polygon2D.new()
		var y0 := 580.0 + i * 66.0
		var w := 6.0 + i * 3.0
		dash.polygon = PackedVector2Array([
			Vector2(655 - w, y0), Vector2(655 + w, y0), Vector2(657 + w * 1.3, y0 + 34), Vector2(653 - w * 1.3, y0 + 34),
		])
		dash.color = Color(0.95, 0.85, 0.5)
		add_child(dash)


func _build_ui() -> void:
	var title := Label.new()
	title.text = "COUNTRY ROADS"
	title.add_theme_font_size_override("font_size", 74)
	title.add_theme_color_override("font_color", Color(1, 0.98, 0.9))
	title.add_theme_color_override("font_outline_color", Color(0.1, 0.2, 0.15))
	title.add_theme_constant_override("outline_size", 14)
	title.anchor_left = 0.06
	title.anchor_top = 0.1
	title.offset_left = 0
	title.offset_top = 0
	add_child(title)

	var subtitle := Label.new()
	subtitle.text = "OPEN WORLD"
	subtitle.add_theme_font_size_override("font_size", 30)
	subtitle.add_theme_color_override("font_color", Color(1, 0.85, 0.4))
	subtitle.add_theme_color_override("font_outline_color", Color(0.1, 0.2, 0.15))
	subtitle.add_theme_constant_override("outline_size", 8)
	subtitle.anchor_left = 0.062
	subtitle.anchor_top = 0.1
	subtitle.offset_top = 86
	add_child(subtitle)

	var box := VBoxContainer.new()
	box.anchor_left = 0.06
	box.anchor_top = 0.42
	box.add_theme_constant_override("separation", 14)
	add_child(box)

	box.add_child(_menu_button("START DRIVING", _start_game, 240))
	box.add_child(_menu_button("GARAGE", _open_garage, 240))
	box.add_child(_menu_button("SETTINGS", _toggle_settings, 240))
	box.add_child(_menu_button("QUIT", _quit, 240))

	_stats_label = Label.new()
	_stats_label.add_theme_font_size_override("font_size", 18)
	_stats_label.add_theme_color_override("font_color", Color(0.15, 0.25, 0.2))
	_stats_label.anchor_top = 1.0
	_stats_label.anchor_bottom = 1.0
	_stats_label.anchor_left = 0.06
	_stats_label.offset_top = -60
	_stats_label.text = "$ %d    Jobs completed: %d    Distance: %.1f km" % [
		Game.money, Game.stats.missions_completed, Game.stats.distance_m / 1000.0,
	]
	add_child(_stats_label)

	_build_settings()


func _build_settings() -> void:
	_settings_box = VBoxContainer.new()
	_settings_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_settings_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_settings_box.add_theme_constant_override("separation", 8)
	_settings_box.visible = false

	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.09, 0.14, 0.75)
	sb.set_corner_radius_all(12)
	sb.set_content_margin_all(16)
	var panel := PanelContainer.new()
	panel.anchor_left = 0.58
	panel.anchor_top = 0.34
	panel.anchor_right = 0.96
	panel.anchor_bottom = 0.94
	panel.offset_left = 0
	panel.offset_top = 0
	panel.offset_right = 0
	panel.offset_bottom = 0
	panel.custom_minimum_size = Vector2(360, 360)
	panel.add_theme_stylebox_override("panel", sb)
	add_child(panel)
	panel.visible = false

	var title := Label.new()
	title.text = "SETTINGS"
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(1, 0.9, 0.6))
	_settings_box.add_child(title)

	_settings_box.add_child(_slider("Steering sensitivity", Game.settings.steering_sensitivity, 0.4, 2.0, func(v: float) -> void:
		Game.settings.steering_sensitivity = v
		Game.save_settings()
	))
	_settings_box.add_child(_slider("Volume", Game.settings.master_volume, 0.0, 1.0, func(v: float) -> void:
		Game.settings.master_volume = v
		Game.save_settings()
	))
	_settings_box.add_child(_slider("Traffic density", Game.settings.traffic_density, 0.25, 1.5, func(v: float) -> void:
		Game.settings.traffic_density = v
		Game.save_settings()
	))

	var shadows := CheckButton.new()
	shadows.text = "Shadows"
	shadows.button_pressed = Game.settings.shadows
	shadows.toggled.connect(func(on: bool) -> void:
		Game.settings.shadows = on
		Game.save_settings()
	)
	_settings_box.add_child(shadows)

	var hq := CheckButton.new()
	hq.text = "High quality (MSAA)"
	hq.button_pressed = Game.settings.high_quality
	hq.toggled.connect(func(on: bool) -> void:
		Game.settings.high_quality = on
		Game.save_settings()
	)
	_settings_box.add_child(hq)

	panel.add_child(_settings_box)


func _slider(label_text: String, value: float, min_v: float, max_v: float, cb: Callable) -> VBoxContainer:
	var box := VBoxContainer.new()
	var l := Label.new()
	l.text = "%s: %.2f" % [label_text, value]
	l.add_theme_font_size_override("font_size", 15)
	l.add_theme_color_override("font_color", Color(0.9, 0.93, 0.95))
	box.add_child(l)
	var s := HSlider.new()
	s.min_value = min_v
	s.max_value = max_v
	s.step = 0.05
	s.value = value
	s.value_changed.connect(func(v: float) -> void:
		l.text = "%s: %.2f" % [label_text, v]
		cb.call(v)
	)
	box.add_child(s)
	return box


func _menu_button(text: String, cb: Callable, min_width := 220.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(min_width, 56)
	b.add_theme_font_size_override("font_size", 22)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.16, 0.12, 0.85)
	sb.set_corner_radius_all(12)
	b.add_theme_stylebox_override("normal", sb)
	var sbp := sb.duplicate()
	sbp.bg_color = Color(0.15, 0.35, 0.22, 0.95)
	b.add_theme_stylebox_override("pressed", sbp)
	var sbh := sb.duplicate()
	sbh.bg_color = Color(0.12, 0.24, 0.17, 0.9)
	b.add_theme_stylebox_override("hover", sbh)
	b.pressed.connect(cb)
	return b


func _start_game() -> void:
	Sfx.play("click")
	get_tree().change_scene_to_file("res://scenes/world.tscn")


func _open_garage() -> void:
	Sfx.play("click")
	var garage := GarageMenu.new()
	garage.world = null
	add_child(garage)
	garage.refresh()
	garage.visibility_changed.connect(func() -> void:
		if not garage.visible:
			garage.queue_free()
	)


func _toggle_settings() -> void:
	Sfx.play("click")
	_settings_box.get_parent().visible = not _settings_box.get_parent().visible
	_settings_box.visible = _settings_box.get_parent().visible


func _quit() -> void:
	Game.save_save()
	Game.save_settings()
	get_tree().quit()
