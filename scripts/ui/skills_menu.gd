class_name SkillsMenu
extends Control

signal back_requested

var _group_colors := {
	"GEAR SYSTEMS": SMDTheme.CYAN,
	"TIER ONE": SMDTheme.GREEN,
	"TIER TWO": SMDTheme.AMBER,
	"TIER THREE": SMDTheme.MAGENTA,
	"OVERCLOCK": SMDTheme.RED,
	"DEFENSE": SMDTheme.CYAN,
}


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
	margin.add_theme_constant_override("margin_left", 150)
	margin.add_theme_constant_override("margin_right", 150)
	margin.add_theme_constant_override("margin_top", 48)
	margin.add_theme_constant_override("margin_bottom", 42)
	add_child(margin)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	margin.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(left)
	left.add_child(SMDTheme.label("// DRIVER AND COMBAT FIRMWARE", 11, SMDTheme.MAGENTA))
	left.add_child(SMDTheme.title("MOVEMENT SYSTEMS", 40, SMDTheme.TEXT))
	left.add_child(SMDTheme.label("Every system is pre-authorized in this prototype build. All ten movement skills are fully functional.", 12, SMDTheme.MUTED))
	var status := VBoxContainer.new()
	head.add_child(status)
	status.add_child(SMDTheme.label("AUTHORIZATION", 9, SMDTheme.DIM))
	var all_on := SMDTheme.label("ALL ONLINE", 18, SMDTheme.GREEN, SMDTheme.display_font())
	all_on.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	status.add_child(all_on)
	v.add_child(SMDTheme.separator(SMDTheme.DIM, 1))

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	scroll.add_child(list)

	var entries := Skills.get_all_entries()
	var current_group := ""
	for entry in entries:
		var group: String = entry["group"]
		if group != current_group:
			current_group = group
			var spacer := Control.new()
			spacer.custom_minimum_size = Vector2(0, 8)
			list.add_child(spacer)
			var group_header := HBoxContainer.new()
			list.add_child(group_header)
			var color: Color = _group_colors.get(group, SMDTheme.CYAN)
			var gtitle := SMDTheme.label("// %s" % group, 13, color)
			gtitle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			group_header.add_child(gtitle)
			group_header.add_child(SMDTheme.label("STATUS", 9, SMDTheme.DIM))
		var panel := PanelContainer.new()
		panel.add_theme_stylebox_override("panel", SMDTheme.style(Color(0.012, 0.028, 0.05, 0.72), SMDTheme.DIM, 1, 2, 16, 10))
		list.add_child(panel)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		panel.add_child(row)
		var stripe := ColorRect.new()
		stripe.color = _group_colors.get(group, SMDTheme.CYAN)
		stripe.custom_minimum_size = Vector2(3, 0)
		row.add_child(stripe)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 2)
		row.add_child(info)
		var title_row := HBoxContainer.new()
		info.add_child(title_row)
		var name_label := SMDTheme.label(entry["name"], 16, SMDTheme.TEXT, SMDTheme.display_font())
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title_row.add_child(name_label)
		var key_label := SMDTheme.label(entry["key"], 11, SMDTheme.AMBER)
		title_row.add_child(key_label)
		var desc := SMDTheme.label(entry["desc"], 13, SMDTheme.MUTED)
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.custom_minimum_size = Vector2(860, 0)
		info.add_child(desc)
		var st := SMDTheme.label("UNLOCKED" if entry["unlocked"] else "LOCKED", 10, SMDTheme.GREEN if entry["unlocked"] else SMDTheme.DIM)
		st.custom_minimum_size = Vector2(88, 0)
		st.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(st)

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 10)
	v.add_child(footer)
	var hint := SMDTheme.label("Six-gear spam drive: mash either mouse button while SHIFT + W are held. Each gear needs a faster sustained rate. S brakes, then reverses.", 10, SMDTheme.DIM)
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(hint)
	var back := SMDTheme.button("BACK", 220)
	back.pressed.connect(_go_back)
	footer.add_child(back)


func _go_back() -> void:
	AudioDirector.play_ui_back()
	back_requested.emit()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		_go_back()
