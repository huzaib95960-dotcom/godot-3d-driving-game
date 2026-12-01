class_name GarageMenu
extends Control
## Vehicle selection / purchase popup. Shows all 10 vehicles with stats and
## prices; buying and selecting are persisted by the Game autoload.

var world: World

var _grid: GridContainer
var _money_label: Label


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(860, 560)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.09, 0.13, 0.97)
	sb.set_corner_radius_all(16)
	sb.set_content_margin_all(20)
	panel.add_theme_stylebox_override("panel", sb)
	add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)

	var header := HBoxContainer.new()
	vbox.add_child(header)
	var title := Label.new()
	title.text = "GARAGE"
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color(1, 0.9, 0.6))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	_money_label = Label.new()
	_money_label.add_theme_font_size_override("font_size", 22)
	_money_label.add_theme_color_override("font_color", Color(0.55, 0.9, 0.45))
	header.add_child(_money_label)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 380)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(scroll)

	_grid = GridContainer.new()
	_grid.columns = 2
	_grid.add_theme_constant_override("h_separation", 12)
	_grid.add_theme_constant_override("v_separation", 12)
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_grid)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 10)
	vbox.add_child(row)
	var close := Button.new()
	close.text = "CLOSE"
	close.custom_minimum_size = Vector2(120, 48)
	close.add_theme_font_size_override("font_size", 18)
	close.pressed.connect(func() -> void: visible = false)
	row.add_child(close)


func refresh() -> void:
	for child in _grid.get_children():
		child.queue_free()
	_money_label.text = "$ %d" % Game.money
	for id in VehicleDefs.get_all_ids():
		_grid.add_child(_make_entry(id))


func _make_entry(id: String) -> PanelContainer:
	var def := VehicleDefs.get_def(id)
	var owned := Game.owns_vehicle(id)
	var selected := Game.selected_vehicle == id

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(390, 120)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.12, 0.16, 0.22, 0.9) if selected else Color(0.09, 0.11, 0.15, 0.9)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(10)
	panel.add_theme_stylebox_override("panel", sb)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 10)
	panel.add_child(hbox)

	var swatch := ColorRect.new()
	swatch.color = def.body_color
	swatch.custom_minimum_size = Vector2(26, 80)
	hbox.add_child(swatch)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_child(vbox)

	var name_l := Label.new()
	name_l.text = def.name + ("  [ACTIVE]" if selected else "")
	name_l.add_theme_font_size_override("font_size", 19)
	name_l.add_theme_color_override("font_color", Color(1, 0.95, 0.8))
	vbox.add_child(name_l)

	var stats := Label.new()
	stats.text = "Top: %d km/h   Power: %d   Grip: %.1f   AWD: %s" % [
		int(def.max_speed_kmh), int(def.engine_force), def.friction_slip,
		"Yes" if def.all_wheel_drive else "No",
	]
	stats.add_theme_font_size_override("font_size", 13)
	stats.add_theme_color_override("font_color", Color(0.75, 0.8, 0.85))
	vbox.add_child(stats)

	var desc := Label.new()
	desc.text = def.desc
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size = Vector2(280, 0)
	desc.add_theme_font_size_override("font_size", 12)
	desc.add_theme_color_override("font_color", Color(0.65, 0.68, 0.72))
	vbox.add_child(desc)

	var btn := Button.new()
	btn.custom_minimum_size = Vector2(100, 84)
	btn.add_theme_font_size_override("font_size", 15)
	if selected:
		btn.text = "ACTIVE"
		btn.disabled = true
	elif owned:
		btn.text = "DRIVE"
		btn.pressed.connect(func() -> void:
			_apply_selection(id)
			refresh()
		)
	else:
		btn.text = "BUY\n$%d" % def.price
		btn.disabled = Game.money < def.price
		btn.pressed.connect(func() -> void:
			if Game.buy_vehicle(id, def.price):
				_apply_selection(id)
				if world != null:
					world.hud.show_toast("Purchased %s!" % def.name)
			refresh()
		)
	hbox.add_child(btn)
	return panel


func _apply_selection(id: String) -> void:
	if world != null:
		world.swap_vehicle(id)
	else:
		Game.select_vehicle(id)
