class_name EndingScreen
extends Control

signal finish_requested

var _stats: Label
var _button: Button
var _lines: Array[Label] = []
var _panel: VBoxContainer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = SMDTheme.get_theme()
	_build()


func _build() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.003, 0.006, 0.012, 1.0)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var warm := ColorRect.new()
	warm.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	warm.color = Color(0.10, 0.06, 0.03, 0.10)
	warm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(warm)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 190)
	margin.add_theme_constant_override("margin_right", 190)
	margin.add_theme_constant_override("margin_top", 120)
	margin.add_theme_constant_override("margin_bottom", 90)
	add_child(margin)
	_panel = VBoxContainer.new()
	_panel.add_theme_constant_override("separation", 12)
	margin.add_child(_panel)
	var tag := SMDTheme.label("// SYSTEM STATE: SAFE", 11, SMDTheme.GREEN)
	_panel.add_child(tag)
	_panel.add_child(SMDTheme.title("SLEEP MODE", 64, SMDTheme.TEXT))
	_panel.add_child(SMDTheme.label("THE FAN STOPS. THE ROOM IS QUIET.", 15, SMDTheme.CYAN))
	_panel.add_child(SMDTheme.separator(SMDTheme.DIM, 1))
	var narrative := [
		"You surface in your chair, cheek against the desk.",
		"The screen is asleep. The little drive light has stopped blinking.",
		"Your mother's files are intact. The virus is gone. She closes the laptop and walks away.",
		"You go back to sleep.",
	]
	for line in narrative:
		var label := SMDTheme.label(line, 16, SMDTheme.MUTED)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.modulate.a = 0.0
		_panel.add_child(label)
		_lines.append(label)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 22)
	_panel.add_child(spacer)
	_stats = SMDTheme.label("", 11, SMDTheme.AMBER)
	_panel.add_child(_stats)
	_button = SMDTheme.button("WAKE UP", 300)
	_button.pressed.connect(func() -> void:
		AudioDirector.play_ui_click()
		finish_requested.emit()
	)
	_button.modulate.a = 0.0
	_panel.add_child(_button)
	_animate()


func _animate() -> void:
	var tw := create_tween()
	for label in _lines:
		tw.tween_property(label, "modulate:a", 1.0, 0.65)
		tw.tween_interval(0.20)
	tw.tween_property(_button, "modulate:a", 1.0, 0.5)


func configure(run_time: float, kills: int, deaths: int) -> void:
	if _stats:
		_stats.text = "ESCAPE TIME  %s    //    INFECTIONS DELETED  %03d    //    DEATHS  %02d\nBEST  %s" % [
			GameState.format_time(run_time), kills, deaths, GameState.format_time(GameState.best_time)
		]


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart"):
		get_viewport().set_input_as_handled()
		finish_requested.emit()
