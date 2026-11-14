class_name GameOverOverlay
extends Control

signal retry_requested
signal menu_requested

var _reason: Label
var _stats: Label
var _panel: PanelContainer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = SMDTheme.get_theme()
	_build()


func _build() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.04, 0.0, 0.008, 0.88)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)
	var glow := ColorRect.new()
	glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	glow.color = Color(0.6, 0.0, 0.08, 0.08)
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(glow)
	_panel = PanelContainer.new()
	_panel.anchor_left = 0.5
	_panel.anchor_top = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_bottom = 0.5
	_panel.offset_left = -420.0
	_panel.offset_top = -230.0
	_panel.offset_right = 420.0
	_panel.offset_bottom = 230.0
	_panel.add_theme_stylebox_override("panel", SMDTheme.style(Color(0.04, 0.005, 0.012, 0.96), SMDTheme.RED, 1, 2, 34, 28))
	add_child(_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 9)
	_panel.add_child(v)
	v.add_child(SMDTheme.label("// PROCESS TERMINATED", 11, SMDTheme.RED))
	v.add_child(SMDTheme.title("SYSTEM FAILURE", 48, SMDTheme.RED))
	_reason = SMDTheme.label("INTEGRITY LOST", 16, SMDTheme.TEXT)
	v.add_child(_reason)
	_stats = SMDTheme.label("", 12, SMDTheme.MUTED)
	v.add_child(_stats)
	v.add_child(SMDTheme.separator(SMDTheme.RED, 1))
	var line := SMDTheme.label("The virus is still in the system. Your mother is still at the keyboard.", 12, SMDTheme.TEXT)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(line)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	var retry := SMDTheme.button("RETRY CHECKPOINT", 320)
	retry.pressed.connect(func() -> void:
		AudioDirector.play_ui_click()
		retry_requested.emit()
	)
	row.add_child(retry)
	var menu := SMDTheme.button("SYSTEM MENU", 250)
	menu.pressed.connect(func() -> void:
		AudioDirector.play_ui_back()
		menu_requested.emit()
	)
	row.add_child(menu)
	v.add_child(SMDTheme.label("CHECKPOINT DATA IS PRESERVED.", 9, SMDTheme.DIM))
	_panel.scale = Vector2(0.96, 0.96)
	_panel.pivot_offset = _panel.size * 0.5
	var tw := create_tween()
	tw.tween_property(_panel, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func configure(reason: String, run_time: float, kills: int, checkpoint: String) -> void:
	if _reason != null:
		_reason.text = reason.to_upper()
	if _stats != null:
		_stats.text = "RUN TIME  %s     KILLS  %03d\nCHECKPOINT  %s     ATTEMPTS  %03d" % [GameState.format_time(run_time), kills, checkpoint.to_upper(), GameState.deaths]
		if checkpoint == "wave" and GameState.last_wave_rank > 0:
			_stats.text += "\nWAVE  %02d          LOCAL RANK  #%d" % [GameState.last_wave_score, GameState.last_wave_rank]


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart"):
		get_viewport().set_input_as_handled()
		retry_requested.emit()
