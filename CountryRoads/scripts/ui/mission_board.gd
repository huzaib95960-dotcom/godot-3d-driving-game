class_name MissionBoard
extends Control
## Popup listing all available jobs: taxi fares, food deliveries and tours.

var world: World

var _list: ItemList
var _detail: Label
var _start_btn: Button


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(720, 520)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.09, 0.13, 0.97)
	sb.set_corner_radius_all(16)
	sb.set_content_margin_all(20)
	panel.add_theme_stylebox_override("panel", sb)
	add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)

	var title := Label.new()
	title.text = "JOBS BOARD"
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color(1, 0.9, 0.6))
	vbox.add_child(title)

	_list = ItemList.new()
	_list.custom_minimum_size = Vector2(0, 300)
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.add_theme_font_size_override("font_size", 18)
	_list.item_selected.connect(_on_selected)
	vbox.add_child(_list)

	_detail = Label.new()
	_detail.text = "Select a job to see details."
	_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail.add_theme_font_size_override("font_size", 16)
	vbox.add_child(_detail)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 10)
	vbox.add_child(row)

	_start_btn = Button.new()
	_start_btn.text = "START JOB"
	_start_btn.custom_minimum_size = Vector2(150, 48)
	_start_btn.add_theme_font_size_override("font_size", 18)
	_start_btn.pressed.connect(_on_start)
	row.add_child(_start_btn)

	var close := Button.new()
	close.text = "CLOSE"
	close.custom_minimum_size = Vector2(110, 48)
	close.add_theme_font_size_override("font_size", 18)
	close.pressed.connect(func() -> void: visible = false)
	row.add_child(close)


func refresh() -> void:
	_list.clear()
	for i in world.missions.get_missions().size():
		var m: Dictionary = world.missions.get_missions()[i]
		var done := Game.mission_completions(m.id)
		var done_txt := "" if done == 0 else "  (x%d)" % done
		_list.add_item("[%s] %s - %s - $%d%s" % [m.type.to_upper(), m.title, m.district, m.reward, done_txt])
		_list.set_item_metadata(i, i)


func _on_selected(index: int) -> void:
	var m: Dictionary = world.missions.get_missions()[index]
	_detail.text = "%s\n%s\nDistance tip: follow the gold beacon. Reward $%d, time limit %d s." % [m.title, m.desc, m.reward, int(m.time_limit)]


func _on_start() -> void:
	var selected := _list.get_selected_items()
	if selected.is_empty():
		_detail.text = "Select a job first."
		return
	var m: Dictionary = world.missions.get_missions()[selected[0]]
	world.missions.start_mission(m)
	visible = false
