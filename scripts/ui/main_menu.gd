class_name MainMenu
extends Control
## Title-call screen. The machine is already infected; the only way out is speed.

signal new_game_requested
signal wave_requested
signal leaderboards_requested
signal continue_requested
signal skills_requested
signal settings_requested
signal controls_requested
signal quit_requested

var continue_button: Button
var _t := 0.0
var _status_bars: Array[ProgressBar] = []
var _readout: Label
var _title_top: Label
var _title_bottom: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = SMDTheme.get_theme()
	_build()
	set_process(true)


func _build() -> void:
	var backdrop := ColorRect.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/menu_bg.gdshader")
	backdrop.material = mat
	add_child(backdrop)

	var scan := ColorRect.new()
	scan.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scan.color = Color(0.0, 0.02, 0.03, 0.16)
	scan.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(scan)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 96)
	margin.add_theme_constant_override("margin_right", 96)
	margin.add_theme_constant_override("margin_top", 56)
	margin.add_theme_constant_override("margin_bottom", 42)
	add_child(margin)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 56)
	margin.add_child(columns)

	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 2)
	columns.add_child(left)

	var tag := SMDTheme.label("// PERSONAL COMPUTER 0x00A1 // BREACH DETECTED", 12, SMDTheme.MAGENTA)
	left.add_child(tag)
	var spacer_top := Control.new()
	spacer_top.custom_minimum_size = Vector2(0, 22)
	left.add_child(spacer_top)

	_title_top = SMDTheme.title("SLOW", 118, SMDTheme.TEXT)
	_title_top.add_theme_constant_override("outline_size", 0)
	_title_top.add_theme_color_override("font_shadow_color", Color(0.0, 0.7, 0.9, 0.35))
	_title_top.add_theme_constant_override("shadow_offset_x", 4)
	_title_top.add_theme_constant_override("shadow_offset_y", 4)
	left.add_child(_title_top)
	_title_bottom = SMDTheme.title("ME DOWN", 118, SMDTheme.CYAN)
	_title_bottom.add_theme_color_override("font_shadow_color", Color(1.0, 0.1, 0.4, 0.25))
	_title_bottom.add_theme_constant_override("shadow_offset_x", 4)
	_title_bottom.add_theme_constant_override("shadow_offset_y", 4)
	left.add_child(_title_bottom)

	var rule := ColorRect.new()
	rule.color = SMDTheme.CYAN
	rule.custom_minimum_size = Vector2(410, 2)
	rule.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	left.add_child(rule)
	var sub := SMDTheme.label("MOMENTUM IS THE ONLY WAY OUT.", 16, SMDTheme.MUTED)
	left.add_child(sub)
	var sub2 := SMDTheme.label("A high-speed movement experiment in six dimensions of bad decisions.", 12, SMDTheme.DIM)
	left.add_child(sub2)
	var spacer_menu := Control.new()
	spacer_menu.custom_minimum_size = Vector2(0, 26)
	left.add_child(spacer_menu)

	var buttons := VBoxContainer.new()
	buttons.add_theme_constant_override("separation", 7)
	buttons.custom_minimum_size = Vector2(360, 0)
	left.add_child(buttons)
	var new_btn := _button("NEW GAME", "01")
	new_btn.pressed.connect(func() -> void: new_game_requested.emit())
	buttons.add_child(new_btn)
	var wave_btn := _button("WAVE SURVIVAL", "02")
	wave_btn.pressed.connect(func() -> void: wave_requested.emit())
	buttons.add_child(wave_btn)
	var ranks_btn := _button("WAVE RANKS", "03")
	ranks_btn.pressed.connect(func() -> void: leaderboards_requested.emit())
	buttons.add_child(ranks_btn)
	continue_button = _button("CONTINUE", "04")
	continue_button.disabled = not GameState.has_continue()
	if GameState.has_continue():
		continue_button.text = "CONTINUE // %s" % String(GameState.checkpoint_stage).to_upper()
	else:
		continue_button.text = "CONTINUE // NO SIGNAL"
	continue_button.pressed.connect(func() -> void: continue_requested.emit())
	buttons.add_child(continue_button)
	var skill_btn := _button("MOVEMENT SYSTEMS", "05")
	skill_btn.pressed.connect(func() -> void: skills_requested.emit())
	buttons.add_child(skill_btn)
	var settings_btn := _button("SETTINGS", "06")
	settings_btn.pressed.connect(func() -> void: settings_requested.emit())
	buttons.add_child(settings_btn)
	var controls_btn := _button("CONTROLS", "07")
	controls_btn.pressed.connect(func() -> void: controls_requested.emit())
	buttons.add_child(controls_btn)
	var quit_btn := _button("DISCONNECT", "08")
	quit_btn.pressed.connect(func() -> void: quit_requested.emit())
	buttons.add_child(quit_btn)

	var footer := SMDTheme.label("GODOT 4.7  //  KEYBOARD + MOUSE  //  BUILD 1.0-PIXEL", 10, SMDTheme.DIM)
	left.add_child(footer)

	var spacer_mid := Control.new()
	spacer_mid.custom_minimum_size = Vector2(28, 0)
	columns.add_child(spacer_mid)

	var right_wrap := VBoxContainer.new()
	right_wrap.custom_minimum_size = Vector2(390, 0)
	right_wrap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	columns.add_child(right_wrap)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", SMDTheme.style(Color(0.01, 0.025, 0.045, 0.82), SMDTheme.DIM, 1, 2, 20, 18))
	right_wrap.add_child(panel)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 10)
	panel.add_child(rv)
	var head := HBoxContainer.new()
	rv.add_child(head)
	var head_label := SMDTheme.label("MACHINE STATUS", 13, SMDTheme.CYAN, SMDTheme.display_font())
	head_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(head_label)
	var live := SMDTheme.label("● LIVE", 10, SMDTheme.MAGENTA)
	head.add_child(live)
	rv.add_child(SMDTheme.separator(SMDTheme.DIM, 1))
	var rows := [
		["SYSTEM INTEGRITY", 0.11, SMDTheme.MAGENTA, "11%"],
		["ROOTKIT MASS", 0.87, SMDTheme.RED, "87%"],
		["MOTHER'S FILES", 0.64, SMDTheme.CYAN, "64%"],
	]
	for row_data in rows:
		var label_row := HBoxContainer.new()
		rv.add_child(label_row)
		var l := SMDTheme.label(row_data[0], 10, SMDTheme.MUTED)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label_row.add_child(l)
		var value := SMDTheme.label(row_data[3], 10, row_data[2])
		label_row.add_child(value)
		var bar := ProgressBar.new()
		bar.custom_minimum_size = Vector2(0, 4)
		bar.show_percentage = false
		bar.max_value = 1.0
		bar.value = row_data[1]
		bar.add_theme_stylebox_override("fill", SMDTheme.style(row_data[2], row_data[2], 0, 2, 0, 0))
		rv.add_child(bar)
		_status_bars.append(bar)
	rv.add_child(SMDTheme.separator(SMDTheme.DIM, 1))
	_readout = SMDTheme.label("", 11, SMDTheme.CYAN)
	rv.add_child(_readout)
	rv.add_child(SMDTheme.label("BEST RUN   %s" % GameState.format_time(GameState.best_time), 11, SMDTheme.TEXT))
	rv.add_child(SMDTheme.label("ATTEMPTS   %03d      ESCAPES   %02d" % [GameState.total_runs, GameState.wins], 11, SMDTheme.TEXT))
	var note := SMDTheme.label("THE MACHINE IS RUNNING OUT OF TIME.\nSO ARE YOU.", 10, SMDTheme.DIM)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rv.add_child(note)

	var tip_panel := PanelContainer.new()
	tip_panel.add_theme_stylebox_override("panel", SMDTheme.style(Color(0.01, 0.02, 0.03, 0.6), SMDTheme.DIM, 1, 2, 16, 12))
	right_wrap.add_child(tip_panel)
	var tip := SMDTheme.label("TIP // Hold SHIFT + W, then mash either mouse button.\nSix gears, faster meters, camera-exact steering. S brakes and reverses.", 10, SMDTheme.MUTED)
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip_panel.add_child(tip)

	# Bottom instrumentation strip; it anchors the otherwise airy title screen.
	var bottom := HBoxContainer.new()
	bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_left = 96.0
	bottom.offset_right = -96.0
	bottom.offset_top = -42.0
	bottom.offset_bottom = -20.0
	bottom.add_theme_constant_override("separation", 28)
	add_child(bottom)
	bottom.add_child(SMDTheme.label("CORE TEMP 064C", 10, SMDTheme.DIM))
	bottom.add_child(SMDTheme.label("RAM 87%", 10, SMDTheme.DIM))
	bottom.add_child(SMDTheme.label("ROOTKIT ACTIVE", 10, SMDTheme.MAGENTA))
	var bottom_spacer := Control.new()
	bottom_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(bottom_spacer)
	bottom.add_child(SMDTheme.label("MOMENTUM DRIVE // STANDBY", 10, SMDTheme.CYAN))
	bottom.add_child(SMDTheme.label("ESC // DISCONNECT", 10, SMDTheme.MUTED))

	set_process(true)


func _button(text: String, index: String) -> Button:
	var b := Button.new()
	b.text = "%s   %s" % [index, text]
	b.custom_minimum_size = Vector2(360, 42)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.mouse_entered.connect(AudioDirector.play_ui_hover)
	b.pressed.connect(AudioDirector.play_ui_click)
	return b


func _process(delta: float) -> void:
	_t += delta
	if _readout != null:
		var pulse := int((sin(_t * 2.4) * 0.5 + 0.5) * 99.0)
		_readout.text = "BUS SATURATION  %02d%%\nINFECTION VECTOR  ROOT/0x7F" % pulse
	if _title_bottom != null:
		_title_bottom.modulate = Color(1, 1, 1, 0.93 + 0.07 * sin(_t * 1.8))
