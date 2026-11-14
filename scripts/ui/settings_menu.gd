class_name SettingsMenu
extends Control

signal back_requested

var _value_labels: Dictionary = {}
var _building := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = SMDTheme.get_theme()
	_build()


func _build() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.0, 0.008, 0.016, 1.0)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)
	var panel := PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_top = 0.5
	panel.anchor_right = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -460.0
	panel.offset_top = -330.0
	panel.offset_right = 460.0
	panel.offset_bottom = 330.0
	panel.add_theme_stylebox_override("panel", SMDTheme.style(Color(0.01, 0.025, 0.045, 0.98), SMDTheme.CYAN, 1, 2, 32, 26))
	add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 9)
	panel.add_child(v)
	v.add_child(SMDTheme.label("// SYSTEM PREFERENCES", 11, SMDTheme.MAGENTA))
	v.add_child(SMDTheme.title("SETTINGS", 42, SMDTheme.TEXT))
	v.add_child(SMDTheme.label("Tune the machine to your tolerance for speed.", 12, SMDTheme.MUTED))
	v.add_child(SMDTheme.separator(SMDTheme.DIM, 1))

	_building = true
	_add_slider(v, "mouse_sensitivity", "MOUSE SENSITIVITY", 0.35, 3.0, 0.05, func(x: float) -> String: return "%.2fx" % x)
	_add_slider(v, "fov", "FIELD OF VIEW", 70.0, 110.0, 1.0, func(x: float) -> String: return "%d°" % int(x))
	_add_slider(v, "motion", "MOTION EFFECTS", 0.0, 1.5, 0.05, func(x: float) -> String: return "%d%%" % int(x * 100.0))
	_add_slider(v, "shake", "CAMERA SHAKE", 0.0, 1.5, 0.05, func(x: float) -> String: return "%d%%" % int(x * 100.0))
	_add_slider(v, "master_volume", "MASTER VOLUME", 0.0, 1.0, 0.01, func(x: float) -> String: return "%d%%" % int(x * 100.0))
	_add_toggle(v, "fullscreen", "FULLSCREEN", "Borderless display")
	_add_toggle(v, "invert_y", "INVERT VERTICAL LOOK", "Reverse mouse pitch")
	_building = false

	v.add_child(SMDTheme.separator(SMDTheme.DIM, 1))
	var note := SMDTheme.label("Motion effects scale chromatic aberration, radial blur, glitch, and tunnel vision. The speed readout and hazard silhouettes stay readable at any setting.", 10, SMDTheme.DIM)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(note)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	var reset := SMDTheme.button("RESTORE DEFAULTS", 250)
	reset.pressed.connect(_reset_defaults)
	row.add_child(reset)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	var back := SMDTheme.button("BACK", 220)
	back.pressed.connect(_go_back)
	row.add_child(back)


func _add_slider(parent: VBoxContainer, key: String, label_text: String, min_value: float, max_value: float, step: float, formatter: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	parent.add_child(row)
	var label := SMDTheme.label(label_text, 12, SMDTheme.TEXT)
	label.custom_minimum_size = Vector2(260, 30)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(label)
	var slider := HSlider.new()
	slider.min_value = min_value
	slider.max_value = max_value
	slider.step = step
	slider.value = float(GameState.settings.get(key, min_value))
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.custom_minimum_size = Vector2(360, 28)
	row.add_child(slider)
	var value_label := SMDTheme.label(formatter.call(slider.value), 12, SMDTheme.CYAN)
	value_label.custom_minimum_size = Vector2(76, 0)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(value_label)
	_value_labels[key] = value_label
	slider.value_changed.connect(func(value: float) -> void:
		value_label.text = formatter.call(value)
		if _building:
			return
		GameState.settings[key] = value
		GameState.apply_settings()
		AudioDirector.play_ui_hover()
	)


func _add_toggle(parent: VBoxContainer, key: String, label_text: String, description: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	parent.add_child(row)
	var label := SMDTheme.label(label_text, 12, SMDTheme.TEXT)
	label.custom_minimum_size = Vector2(260, 30)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(label)
	var check := CheckButton.new()
	check.button_pressed = bool(GameState.settings.get(key, false))
	check.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(check)
	var desc := SMDTheme.label(description, 10, SMDTheme.DIM)
	desc.custom_minimum_size = Vector2(270, 0)
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(desc)
	check.toggled.connect(func(pressed: bool) -> void:
		if _building:
			return
		GameState.settings[key] = pressed
		GameState.apply_settings()
		AudioDirector.play_ui_click()
	)


func _reset_defaults() -> void:
	for key in GameState.DEFAULT_SETTINGS.keys():
		GameState.settings[key] = GameState.DEFAULT_SETTINGS[key]
	GameState.apply_settings()
	GameState.save_settings()
	AudioDirector.play_ui_click()
	_refresh()


func _refresh() -> void:
	# Rebuild the panel so all controls reflect the defaults.
	for child in get_children():
		child.queue_free()
	await get_tree().process_frame
	_build()


func _go_back() -> void:
	GameState.save_settings()
	AudioDirector.play_ui_back()
	back_requested.emit()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		_go_back()
