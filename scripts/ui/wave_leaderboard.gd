class_name WaveLeaderboardMenu
extends Control

signal back_requested

var _rows_box: VBoxContainer
var _clear_btn: Button
var _confirm_clear := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = SMDTheme.get_theme()
	_build()


func _build() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.01, 0.02, 0.015, 0.96)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)
	var panel := PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_top = 0.5
	panel.anchor_right = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -500.0
	panel.offset_top = -340.0
	panel.offset_right = 500.0
	panel.offset_bottom = 340.0
	panel.add_theme_stylebox_override("panel", SMDTheme.style(Color(0.012, 0.03, 0.016, 0.98), SMDTheme.AMBER, 1, 2, 34, 28))
	add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	panel.add_child(v)
	v.add_child(SMDTheme.label("// LOCAL SURVIVAL RECORDS", 11, SMDTheme.RED))
	v.add_child(SMDTheme.title("WAVE LEADERBOARDS", 40, SMDTheme.AMBER))
	v.add_child(SMDTheme.label("Top 10 local runs. The highest wave reached wins; kills and clear time break ties.", 11, SMDTheme.MUTED))
	v.add_child(SMDTheme.separator(SMDTheme.DIM, 1))
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	v.add_child(header)
	header.add_child(_cell("RANK", 90, SMDTheme.DIM))
	header.add_child(_cell("WAVE", 170, SMDTheme.DIM))
	header.add_child(_cell("KILLS", 190, SMDTheme.DIM))
	header.add_child(_cell("TIME", 220, SMDTheme.DIM))
	header.add_child(_cell("DATE", 150, SMDTheme.DIM))
	_rows_box = VBoxContainer.new()
	_rows_box.add_theme_constant_override("separation", 4)
	v.add_child(_rows_box)
	_populate()
	v.add_child(SMDTheme.separator(SMDTheme.DIM, 1))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	_clear_btn = SMDTheme.button("CLEAR LOCAL SCORES", 300)
	_clear_btn.pressed.connect(_on_clear_pressed)
	row.add_child(_clear_btn)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	var back := SMDTheme.button("BACK", 220)
	back.pressed.connect(func() -> void:
		AudioDirector.play_ui_back()
		back_requested.emit()
	)
	row.add_child(back)
	v.add_child(SMDTheme.label("Local records persist in user://wave_scores.cfg. An Itch.io Windows build keeps them per installation.", 9, SMDTheme.DIM))


func _cell(text: String, width: float, color: Color, size: int = 12) -> Label:
	var l := SMDTheme.label(text, size, color)
	l.custom_minimum_size = Vector2(width, 0)
	return l


func _populate() -> void:
	for child in _rows_box.get_children():
		child.queue_free()
	if GameState.wave_scores.is_empty():
		_rows_box.add_child(SMDTheme.label("NO RECORDED WAVES YET. START WAVE SURVIVAL AND SURVIVE.", 14, SMDTheme.MUTED))
		return
	for i in GameState.wave_scores.size():
		var entry: Dictionary = GameState.wave_scores[i]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		_rows_box.add_child(row)
		var rank_color := SMDTheme.AMBER if i == 0 else SMDTheme.TEXT
		row.add_child(_cell("#%02d" % (i + 1), 90, rank_color, 14))
		row.add_child(_cell("WAVE %02d" % int(entry.get("wave", 0)), 170, rank_color, 14))
		row.add_child(_cell("%03d" % int(entry.get("kills", 0)), 190, SMDTheme.TEXT, 14))
		row.add_child(_cell(GameState.format_time(float(entry.get("time", 0.0))), 220, SMDTheme.MUTED, 13))
		row.add_child(_cell(String(entry.get("date", "")), 150, SMDTheme.DIM, 11))


func _on_clear_pressed() -> void:
	AudioDirector.play_ui_click()
	if not _confirm_clear:
		_confirm_clear = true
		_clear_btn.text = "CONFIRM CLEAR?"
		return
	GameState.clear_wave_scores()
	_confirm_clear = false
	_clear_btn.text = "CLEAR LOCAL SCORES"
	_populate()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		back_requested.emit()
