class_name ControlsMenu
extends Control

signal back_requested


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
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 160)
	margin.add_theme_constant_override("margin_right", 160)
	margin.add_theme_constant_override("margin_top", 54)
	margin.add_theme_constant_override("margin_bottom", 48)
	add_child(margin)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	margin.add_child(v)
	v.add_child(SMDTheme.label("// INPUT CONFIGURATION", 11, SMDTheme.MAGENTA))
	v.add_child(SMDTheme.title("CONTROLS", 42, SMDTheme.TEXT))
	v.add_child(SMDTheme.label("The gear system lives on SHIFT and the two mouse buttons. Everything else is a verb.", 12, SMDTheme.MUTED))
	v.add_child(SMDTheme.separator(SMDTheme.DIM, 1))

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	var text := RichTextLabel.new()
	text.bbcode_enabled = true
	text.fit_content = true
	text.custom_minimum_size = Vector2(1000, 0)
	text.add_theme_font_size_override("normal_font_size", 19)
	text.add_theme_font_size_override("bold_font_size", 19)
	text.add_theme_constant_override("line_separation", 3)
	text.add_theme_color_override("default_color", SMDTheme.TEXT)
	text.text = _bbcode(InputSetup.get_controls_text())
	scroll.add_child(text)

	var footer := HBoxContainer.new()
	v.add_child(footer)
	var hint := SMDTheme.label("Bindings are registered by scripts/autoload/input_setup.gd and can be edited there.", 10, SMDTheme.DIM)
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(hint)
	var back := SMDTheme.button("BACK", 220)
	back.pressed.connect(_go_back)
	footer.add_child(back)


func _bbcode(raw: String) -> String:
	var lines := raw.split("\n")
	var out: Array[String] = []
	for line in lines:
		var trimmed := line.strip_edges(false, true)
		if trimmed.begins_with("KEYBOARD") or trimmed.begins_with("GEAR SHIFTING") or trimmed.begins_with("CONTROLLER"):
			out.append("[color=#ff2e88][b]// %s[/b][/color]" % trimmed)
		elif trimmed == "":
			out.append("")
		else:
			var split := trimmed.split(" ", false, 2)
			if split.size() >= 2 and line.length() > 18 and (line.find("  ") > 0):
				out.append("[color=#49f7ff]%s[/color]%s" % [line.strip_edges(false, true).substr(0, 18), line.strip_edges(false, true).substr(18)])
			else:
				out.append("[color=#658a9d]%s[/color]" % trimmed)
	return "\n".join(out)


func _go_back() -> void:
	AudioDirector.play_ui_back()
	back_requested.emit()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		_go_back()
