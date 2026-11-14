class_name PauseMenu
extends Control

signal resume_requested
signal skills_requested
signal settings_requested
signal controls_requested
signal retry_requested
signal menu_requested

var _panel: PanelContainer
var _time_label: Label
var _checkpoint_label: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = SMDTheme.get_theme()
	_build()


func _build() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.0, 0.01, 0.02, 0.72)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(func(event: InputEvent) -> void: pass)
	add_child(dim)

	_panel = PanelContainer.new()
	_panel.anchor_left = 0.5
	_panel.anchor_top = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_bottom = 0.5
	_panel.offset_left = -270.0
	_panel.offset_top = -270.0
	_panel.offset_right = 270.0
	_panel.offset_bottom = 270.0
	_panel.add_theme_stylebox_override("panel", SMDTheme.style(Color(0.01, 0.025, 0.045, 0.97), SMDTheme.CYAN, 1, 2, 30, 26))
	add_child(_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	_panel.add_child(v)
	var tag := SMDTheme.label("// EXECUTION PAUSED", 11, SMDTheme.MAGENTA)
	v.add_child(tag)
	var title := SMDTheme.title("HOLDING PATTERN", 38, SMDTheme.TEXT)
	v.add_child(title)
	_time_label = SMDTheme.label("", 11, SMDTheme.MUTED)
	v.add_child(_time_label)
	_checkpoint_label = SMDTheme.label("", 10, SMDTheme.DIM)
	v.add_child(_checkpoint_label)
	v.add_child(SMDTheme.separator(SMDTheme.DIM, 1))
	_menu_button(v, 1, "RESUME", resume_requested)
	_menu_button(v, 2, "MOVEMENT SYSTEMS", skills_requested)
	_menu_button(v, 3, "SETTINGS", settings_requested)
	_menu_button(v, 4, "CONTROLS", controls_requested)
	_menu_button(v, 5, "RETRY CHECKPOINT", retry_requested)
	_menu_button(v, 6, "RETURN TO SYSTEM MENU", menu_requested)
	var hint := SMDTheme.label("ESC  RESUME", 10, SMDTheme.DIM)
	v.add_child(hint)


func _menu_button(parent: VBoxContainer, index: int, text: String, sig: Signal) -> void:
	var b := SMDTheme.button("%02d   %s" % [index, text], 470)
	b.custom_minimum_size = Vector2(470, 42)
	b.mouse_entered.connect(AudioDirector.play_ui_hover)
	b.pressed.connect(AudioDirector.play_ui_click)
	b.pressed.connect(func() -> void: sig.emit())
	parent.add_child(b)


func refresh() -> void:
	_time_label.text = "RUN TIME   %s" % GameState.format_time(GameState.run_time)
	_checkpoint_label.text = "CHECKPOINT   %s" % String(GameState.checkpoint_stage).to_upper()


func on_shown() -> void:
	refresh()
	var buttons := _panel.find_children("*", "Button", true, false)
	if not buttons.is_empty():
		(buttons[0] as Button).grab_focus()
