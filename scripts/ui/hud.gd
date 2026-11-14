class_name GameHUD
extends CanvasLayer
## In-world operating-system readout. Polls player state for movement-critical
## displays and exposes explicit methods for world events.

var player: PlayerController
var world: Node
var root: Control
var speed_rect: ColorRect
var speed_mat: ShaderMaterial
var crosshair: SMDCrosshair
var gear_label: Label
var speed_label: Label
var speed_bar: ProgressBar
var gear_pips: Array[Label] = []
var mode_label: Label
var health_bar: SegmentedBar
var health_label: Label
var objective_label: Label
var wave_label: Label
var telemetry_label: Label
var boss_panel: PanelContainer
var boss_name: Label
var boss_phase: Label
var boss_bar: ProgressBar
var shutdown_panel: PanelContainer
var shutdown_label: Label
var one_hit_label: Label
var feedback_label: Label
var hint_label: Label
var banner_box: VBoxContainer
var banner_title: Label
var banner_sub: Label
var shift_panel: PanelContainer
var shift_title: Label
var shift_next: Label
var shift_rate_label: Label
var shift_meter: SpamMeter
var shift_hint_label: Label
var _ability_widgets: Dictionary = {}
var _health := 100.0
var _max_health := 100.0
var _damage_pulse := 0.0
var _flash := 0.0
var _one_hit := false
var _hint_time := 0.0
var _feedback_tween: Tween
var _banner_tween: Tween
var _gear_flash := 0.0
var _cinematic_bars: Array = []
var _cinematic_text: Label
var _cinematic_sub: Label
var _cinematic_dim: ColorRect
var _gameplay_root: Control
var _telemetry_timer := 0.0
var _last_gear := 0


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_build()


func _build() -> void:
	root = Control.new()
	root.name = "HUDRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = SMDTheme.get_theme()
	add_child(root)

	speed_rect = ColorRect.new()
	speed_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	speed_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	speed_mat = ShaderMaterial.new()
	speed_mat.shader = load("res://assets/shaders/speed_overlay.gdshader")
	speed_mat.set_shader_parameter("flash_color", Color("#2ce8ff"))
	speed_mat.set_shader_parameter("screen_size", Vector2(1600, 900))
	speed_mat.set_shader_parameter("pixel_size", 1.0)
	speed_mat.set_shader_parameter("color_levels", 8.0)
	speed_rect.material = speed_mat
	root.add_child(speed_rect)

	crosshair = SMDCrosshair.new()
	crosshair.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(crosshair)

	_build_objective()
	_build_health()
	_build_gear()
	_build_shift_panel()
	_build_abilities()
	_build_boss()
	_build_center_messages()
	_build_telemetry()
	_build_cinematic()
	_group_gameplay()


func _group_gameplay() -> void:
	_gameplay_root = Control.new()
	_gameplay_root.name = "GameplayLayer"
	_gameplay_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_gameplay_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_gameplay_root)
	for child in root.get_children().duplicate():
		if child == speed_rect or child == _gameplay_root:
			continue
		if child in _cinematic_bars or child == _cinematic_text or child == _cinematic_sub or child == _cinematic_dim:
			continue
		child.reparent(_gameplay_root)
	root.move_child(_gameplay_root, 1)


func _build_objective() -> void:
	var panel := PanelContainer.new()
	panel.anchor_left = 0.0
	panel.anchor_top = 0.0
	panel.offset_left = 30.0
	panel.offset_top = 26.0
	panel.offset_right = 400.0
	panel.offset_bottom = 138.0
	panel.add_theme_stylebox_override("panel", SMDTheme.style(Color(0.01, 0.03, 0.05, 0.74), SMDTheme.DIM, 1, 2, 16, 12))
	root.add_child(panel)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 5)
	panel.add_child(vbox)
	var header := HBoxContainer.new()
	vbox.add_child(header)
	var tag := SMDTheme.label("// ACTIVE OBJECTIVE", 11, SMDTheme.MAGENTA)
	tag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(tag)
	objective_label = SMDTheme.label("REACH THE CPU SOCKET", 18, SMDTheme.TEXT)
	objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	objective_label.custom_minimum_size = Vector2(340, 0)
	vbox.add_child(objective_label)
	wave_label = SMDTheme.label("", 12, SMDTheme.AMBER)
	vbox.add_child(wave_label)


func _build_health() -> void:
	var box := VBoxContainer.new()
	box.anchor_left = 0.0
	box.anchor_top = 1.0
	box.anchor_right = 0.0
	box.anchor_bottom = 1.0
	box.offset_left = 34.0
	box.offset_top = -122.0
	box.offset_right = 384.0
	box.offset_bottom = -34.0
	box.add_theme_constant_override("separation", 5)
	root.add_child(box)
	var row := HBoxContainer.new()
	box.add_child(row)
	var title := SMDTheme.label("SYSTEM INTEGRITY", 12, SMDTheme.MUTED)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title)
	health_label = SMDTheme.label("100", 16, SMDTheme.CYAN)
	row.add_child(health_label)
	health_bar = SegmentedBar.new()
	health_bar.custom_minimum_size = Vector2(330, 18)
	health_bar.segments = 16
	health_bar.low_threshold = 0.32
	box.add_child(health_bar)
	var hint := SMDTheme.label("MOTHER'S FILES // PROTECTED", 10, SMDTheme.DIM)
	box.add_child(hint)


func _build_gear() -> void:
	var box := VBoxContainer.new()
	box.anchor_left = 0.5
	box.anchor_top = 1.0
	box.anchor_right = 0.5
	box.anchor_bottom = 1.0
	box.offset_left = -260.0
	box.offset_top = -178.0
	box.offset_right = 260.0
	box.offset_bottom = -26.0
	box.alignment = BoxContainer.ALIGNMENT_END
	box.add_theme_constant_override("separation", -2)
	root.add_child(box)
	var top_row := HBoxContainer.new()
	top_row.alignment = BoxContainer.ALIGNMENT_CENTER
	top_row.add_theme_constant_override("separation", 14)
	box.add_child(top_row)
	gear_label = SMDTheme.title("BASE", 54, SMDTheme.TEXT)
	gear_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gear_label.add_theme_constant_override("outline_size", 6)
	gear_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	top_row.add_child(gear_label)
	speed_label = SMDTheme.label("000 KM/H", 32, SMDTheme.TEXT, SMDTheme.display_font())
	speed_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top_row.add_child(speed_label)
	speed_bar = ProgressBar.new()
	speed_bar.custom_minimum_size = Vector2(500, 4)
	speed_bar.show_percentage = false
	speed_bar.max_value = 1.0
	box.add_child(speed_bar)
	var gear_row := HBoxContainer.new()
	gear_row.alignment = BoxContainer.ALIGNMENT_CENTER
	gear_row.add_theme_constant_override("separation", 20)
	box.add_child(gear_row)
	for i in 6:
		var pip := SMDTheme.label("G%d" % (i + 1), 12, SMDTheme.DIM)
		gear_row.add_child(pip)
		gear_pips.append(pip)
	var label_row := HBoxContainer.new()
	label_row.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(label_row)
	mode_label = SMDTheme.label("MOMENTUM DRIVE // W TO MAINTAIN", 10, SMDTheme.MUTED)
	label_row.add_child(mode_label)


func _build_shift_panel() -> void:
	shift_panel = PanelContainer.new()
	shift_panel.anchor_left = 0.5
	shift_panel.anchor_top = 1.0
	shift_panel.anchor_right = 0.5
	shift_panel.anchor_bottom = 1.0
	shift_panel.offset_left = -290.0
	shift_panel.offset_top = -326.0
	shift_panel.offset_right = 290.0
	shift_panel.offset_bottom = -196.0
	shift_panel.visible = false
	shift_panel.add_theme_stylebox_override("panel", SMDTheme.style(Color(0.01, 0.02, 0.04, 0.90), SMDTheme.CYAN, 1, 2, 16, 12))
	root.add_child(shift_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 5)
	shift_panel.add_child(box)
	var header := HBoxContainer.new()
	box.add_child(header)
	shift_title = SMDTheme.label("SPAM DRIVE // GEAR 1", 12, SMDTheme.CYAN)
	shift_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(shift_title)
	shift_rate_label = SMDTheme.label("0.0 / 3.0 C/S", 11, SMDTheme.MUTED)
	header.add_child(shift_rate_label)
	shift_meter = SpamMeter.new()
	shift_meter.custom_minimum_size = Vector2(548, 24)
	box.add_child(shift_meter)
	var footer := HBoxContainer.new()
	box.add_child(footer)
	shift_hint_label = SMDTheme.label("MASH EITHER MOUSE BUTTON — NO ALTERNATION", 9, SMDTheme.DIM)
	shift_hint_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(shift_hint_label)
	shift_next = SMDTheme.label("REQ 3.0 C/S", 10, SMDTheme.AMBER)
	footer.add_child(shift_next)


func _build_abilities() -> void:
	var panel := PanelContainer.new()
	panel.anchor_left = 1.0
	panel.anchor_top = 1.0
	panel.anchor_right = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = -256.0
	panel.offset_top = -238.0
	panel.offset_right = -30.0
	panel.offset_bottom = -32.0
	panel.add_theme_stylebox_override("panel", SMDTheme.style(Color(0.01, 0.025, 0.04, 0.72), SMDTheme.DIM, 1, 2, 14, 10))
	root.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	panel.add_child(box)
	var header := HBoxContainer.new()
	box.add_child(header)
	var tag := SMDTheme.label("// ABILITY BUS", 10, SMDTheme.MAGENTA)
	tag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(tag)
	var key := SMDTheme.label("COOLDOWN", 9, SMDTheme.MUTED)
	header.add_child(key)
	var defs := [
		["shield", "R", "SHIELD CHARGE"],
		["overclock", "F", "OVERCLOCK"],
		["grapple", "G", "GRAPPLE PIVOT"],
		["phase", "C+E", "PHASE DASH"],
	]
	for entry in defs:
		var id: String = entry[0]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 7)
		box.add_child(row)
		var key_label := SMDTheme.label("[%s]" % entry[1], 11, SMDTheme.CYAN)
		key_label.custom_minimum_size = Vector2(46, 0)
		row.add_child(key_label)
		var name_label := SMDTheme.label(entry[2], 10, SMDTheme.TEXT)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_label)
		var state_label := SMDTheme.label("READY", 9, SMDTheme.GREEN)
		state_label.custom_minimum_size = Vector2(46, 0)
		state_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(state_label)
		var bar := ProgressBar.new()
		bar.custom_minimum_size = Vector2(0, 2)
		bar.show_percentage = false
		bar.max_value = 1.0
		bar.value = 1.0
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_child(bar)
		_ability_widgets[id] = {"bar": bar, "label": state_label}


func _build_boss() -> void:
	boss_panel = PanelContainer.new()
	boss_panel.anchor_left = 0.5
	boss_panel.anchor_top = 0.0
	boss_panel.anchor_right = 0.5
	boss_panel.anchor_bottom = 0.0
	boss_panel.offset_left = -380.0
	boss_panel.offset_top = 24.0
	boss_panel.offset_right = 380.0
	boss_panel.offset_bottom = 118.0
	boss_panel.visible = false
	boss_panel.add_theme_stylebox_override("panel", SMDTheme.style(Color(0.03, 0.005, 0.015, 0.88), SMDTheme.MAGENTA, 1, 2, 16, 10))
	root.add_child(boss_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	boss_panel.add_child(box)
	var row := HBoxContainer.new()
	box.add_child(row)
	boss_name = SMDTheme.label("ROOTKIT // WARDEN", 18, SMDTheme.TEXT, SMDTheme.display_font())
	boss_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(boss_name)
	boss_phase = SMDTheme.label("PHASE I", 11, SMDTheme.MAGENTA)
	row.add_child(boss_phase)
	boss_bar = ProgressBar.new()
	boss_bar.custom_minimum_size = Vector2(720, 10)
	boss_bar.show_percentage = false
	boss_bar.max_value = 950.0
	boss_bar.value = 950.0
	boss_bar.add_theme_stylebox_override("fill", SMDTheme.style(SMDTheme.MAGENTA, SMDTheme.MAGENTA, 0, 1, 0, 0))
	boss_bar.add_theme_stylebox_override("background", SMDTheme.style(Color(0.05, 0.005, 0.02, 0.9), SMDTheme.DIM, 1, 1, 0, 0))
	box.add_child(boss_bar)

	shutdown_panel = PanelContainer.new()
	shutdown_panel.anchor_left = 0.5
	shutdown_panel.anchor_top = 0.0
	shutdown_panel.anchor_right = 0.5
	shutdown_panel.anchor_bottom = 0.0
	shutdown_panel.offset_left = -310.0
	shutdown_panel.offset_top = 26.0
	shutdown_panel.offset_right = 310.0
	shutdown_panel.offset_bottom = 98.0
	shutdown_panel.visible = false
	shutdown_panel.add_theme_stylebox_override("panel", SMDTheme.style(Color(0.08, 0.0, 0.01, 0.9), SMDTheme.RED, 2, 2, 16, 10))
	root.add_child(shutdown_panel)
	var sv := VBoxContainer.new()
	shutdown_panel.add_child(sv)
	var stitle := SMDTheme.label("SHUTDOWN WAVE", 14, SMDTheme.RED, SMDTheme.display_font())
	sv.add_child(stitle)
	shutdown_label = SMDTheme.label("DISTANCE 000m", 25, SMDTheme.WHITE, SMDTheme.display_font())
	sv.add_child(shutdown_label)


func _build_center_messages() -> void:
	one_hit_label = SMDTheme.label("ONE-HIT OVERRIDE // HEAL OR RETURN TO BASE", 13, SMDTheme.RED, SMDTheme.display_font())
	one_hit_label.anchor_left = 0.5
	one_hit_label.anchor_top = 0.0
	one_hit_label.anchor_right = 0.5
	one_hit_label.anchor_bottom = 0.0
	one_hit_label.offset_left = -350.0
	one_hit_label.offset_top = 132.0
	one_hit_label.offset_right = 350.0
	one_hit_label.offset_bottom = 158.0
	one_hit_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	one_hit_label.visible = false
	root.add_child(one_hit_label)

	banner_box = VBoxContainer.new()
	banner_box.anchor_left = 0.5
	banner_box.anchor_top = 0.24
	banner_box.anchor_right = 0.5
	banner_box.anchor_bottom = 0.24
	banner_box.offset_left = -560.0
	banner_box.offset_top = 0.0
	banner_box.offset_right = 560.0
	banner_box.offset_bottom = 200.0
	banner_box.alignment = BoxContainer.ALIGNMENT_CENTER
	banner_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner_box.modulate.a = 0.0
	root.add_child(banner_box)
	banner_title = SMDTheme.title("", 44, SMDTheme.CYAN)
	banner_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	banner_title.add_theme_constant_override("outline_size", 8)
	banner_title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	banner_box.add_child(banner_title)
	banner_sub = SMDTheme.label("", 15, SMDTheme.TEXT)
	banner_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	banner_box.add_child(banner_sub)

	feedback_label = SMDTheme.label("", 16, SMDTheme.CYAN, SMDTheme.display_font())
	feedback_label.anchor_left = 0.5
	feedback_label.anchor_top = 0.5
	feedback_label.anchor_right = 0.5
	feedback_label.anchor_bottom = 0.5
	feedback_label.offset_left = -450.0
	feedback_label.offset_top = 76.0
	feedback_label.offset_right = 450.0
	feedback_label.offset_bottom = 110.0
	feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	feedback_label.modulate.a = 0.0
	root.add_child(feedback_label)

	hint_label = SMDTheme.label("", 14, SMDTheme.AMBER)
	hint_label.anchor_left = 0.5
	hint_label.anchor_top = 1.0
	hint_label.anchor_right = 0.5
	hint_label.anchor_bottom = 1.0
	hint_label.offset_left = -500.0
	hint_label.offset_top = -328.0
	hint_label.offset_right = 500.0
	hint_label.offset_bottom = -306.0
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_label.modulate.a = 0.0
	root.add_child(hint_label)


func _build_telemetry() -> void:
	telemetry_label = SMDTheme.label("RUN 00:00.00 // HOSTILES 0", 10, SMDTheme.MUTED)
	telemetry_label.anchor_left = 1.0
	telemetry_label.anchor_top = 0.0
	telemetry_label.anchor_right = 1.0
	telemetry_label.anchor_bottom = 0.0
	telemetry_label.offset_left = -370.0
	telemetry_label.offset_top = 30.0
	telemetry_label.offset_right = -30.0
	telemetry_label.offset_bottom = 52.0
	telemetry_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	root.add_child(telemetry_label)


func _build_cinematic() -> void:
	_cinematic_dim = ColorRect.new()
	_cinematic_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cinematic_dim.color = Color(0.0, 0.0, 0.0, 0.46)
	_cinematic_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cinematic_dim.visible = false
	root.add_child(_cinematic_dim)
	for i in 2:
		var bar := ColorRect.new()
		bar.color = Color(0.0, 0.0, 0.0, 0.96)
		bar.anchor_left = 0.0
		bar.anchor_right = 1.0
		if i == 0:
			bar.anchor_top = 0.0
			bar.anchor_bottom = 0.0
			bar.offset_top = 0.0
			bar.offset_bottom = 0.0
			bar.grow_vertical = Control.GROW_DIRECTION_END
		else:
			bar.anchor_top = 1.0
			bar.anchor_bottom = 1.0
			bar.offset_top = -0.0
			bar.offset_bottom = 0.0
			bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.visible = false
		root.add_child(bar)
		_cinematic_bars.append(bar)
	_cinematic_text = SMDTheme.title("", 34, SMDTheme.TEXT)
	_cinematic_text.anchor_left = 0.0
	_cinematic_text.anchor_right = 1.0
	_cinematic_text.anchor_top = 0.68
	_cinematic_text.anchor_bottom = 0.68
	_cinematic_text.offset_top = 0.0
	_cinematic_text.offset_bottom = 60.0
	_cinematic_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cinematic_text.visible = false
	root.add_child(_cinematic_text)
	_cinematic_sub = SMDTheme.label("", 16, SMDTheme.MUTED)
	_cinematic_sub.anchor_left = 0.0
	_cinematic_sub.anchor_right = 1.0
	_cinematic_sub.anchor_top = 0.74
	_cinematic_sub.anchor_bottom = 0.74
	_cinematic_sub.offset_top = 8.0
	_cinematic_sub.offset_bottom = 40.0
	_cinematic_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cinematic_sub.visible = false
	root.add_child(_cinematic_sub)


func bind_player(p: PlayerController) -> void:
	player = p
	_health = p.health
	_max_health = p.max_health
	set_health(_health, _max_health)
	p.health_changed.connect(set_health)
	p.gear_changed.connect(_on_gear_changed)
	p.shift_failed.connect(on_shift_failed)
	p.ability_feedback.connect(ability_feedback)
	p.damage_taken.connect(on_damage_taken)
	p.one_hit_changed.connect(_on_one_hit_changed)
	p.hit_confirmed.connect(_on_hit_confirmed)
	p.parry_success.connect(_on_parry_success)
	p.shift_activated.connect(_on_shift_activated)
	p.attack_started.connect(_on_attack_started)
	set_health(_health, _max_health)


func bind_world(w: Node) -> void:
	world = w


func _process(delta: float) -> void:
	_hint_time = maxf(0.0, _hint_time - delta)
	if _hint_time <= 0.0:
		hint_label.modulate.a = move_toward(hint_label.modulate.a, 0.0, delta * 3.0)
	_damage_pulse = maxf(0.0, _damage_pulse - delta * 2.4)
	_flash = maxf(0.0, _flash - delta * 5.0)
	_gear_flash = maxf(0.0, _gear_flash - delta * 4.0)
	if player == null or not is_instance_valid(player):
		return
	_update_speed()
	_update_shift()
	_update_abilities()
	_update_effects(delta)
	if _one_hit_label_visible():
		one_hit_label.modulate.a = 0.55 + 0.45 * sin(Time.get_ticks_msec() * 0.009)
	_telemetry_timer -= delta
	if _telemetry_timer <= 0.0:
		_telemetry_timer = 0.12
		if world != null and is_instance_valid(world):
			var kills := int(GameState.kills)
			telemetry_label.text = "RUN %s  //  KILLS %02d" % [GameState.format_time(float(world.get_run_time())), kills]


func _update_speed() -> void:
	var gear := player.current_gear
	var speed := player.get_speed_kmh()
	var ratio := clampf(player.get_speed_ratio(), 0.0, 1.0)
	if gear == 0:
		gear_label.text = "BASE"
		gear_label.add_theme_color_override("font_color", SMDTheme.TEXT)
	else:
		gear_label.text = "G%d" % gear
		gear_label.add_theme_color_override("font_color", SMDTheme.gear_color(gear))
	speed_label.text = "%03d KM/H" % int(round(speed))
	speed_label.add_theme_color_override("font_color", SMDTheme.gear_color(gear))
	if mode_label != null:
		if player.overheated:
			mode_label.text = "OVERHEAT // GEAR LOCK // COOLING"
			mode_label.add_theme_color_override("font_color", SMDTheme.RED)
		elif player.reversing:
			mode_label.text = "REVERSE // S"
			mode_label.add_theme_color_override("font_color", SMDTheme.AMBER)
		elif player.braking:
			mode_label.text = "BRAKE // S"
			mode_label.add_theme_color_override("font_color", SMDTheme.AMBER)
		elif gear >= 6:
			mode_label.text = "SINGULARITY // G6 // S TO BRAKE"
			mode_label.add_theme_color_override("font_color", SMDTheme.RED)
		elif gear >= 5:
			mode_label.text = "REDLINE // G5 // S TO BRAKE"
			mode_label.add_theme_color_override("font_color", SMDTheme.MAGENTA)
		elif gear >= 4:
			mode_label.text = "OVERDRIVE // G4 // S TO BRAKE"
			mode_label.add_theme_color_override("font_color", Color("#ff9d2e"))
		elif gear >= 3:
			mode_label.text = "HYPER-DRIVE // S TO BRAKE"
			mode_label.add_theme_color_override("font_color", SMDTheme.AMBER)
		else:
			mode_label.text = "MOMENTUM DRIVE // W HOLD // S BRAKE"
			mode_label.add_theme_color_override("font_color", SMDTheme.MUTED)
	speed_bar.value = lerpf(speed_bar.value, clampf(speed / 305.0, 0.0, 1.0), 0.35)
	for i in gear_pips.size():
		var pip := gear_pips[i]
		var color := SMDTheme.DIM
		if i < gear:
			color = SMDTheme.gear_color(i + 1)
		elif i == gear:
			color = SMDTheme.MUTED
		pip.add_theme_color_override("font_color", color)
	crosshair.gear = gear
	crosshair.shift_active = player.is_shifting()
	crosshair.speed_ratio = ratio
	crosshair.parry_ready = player.parry_active
	var target := player.get_aim_target()
	crosshair.target_locked = target != null and is_instance_valid(target)


func _update_shift() -> void:
	var gc := player.get_gear_controller()
	shift_panel.visible = gc.shift_held
	if not gc.shift_held:
		hint_label.visible = _hint_time > 0.0
		return
	var target := gc.get_target_gear()
	var at_max := gc.current_gear >= 6
	shift_title.text = "SPAM DRIVE // GEAR %s" % ("MAX" if at_max else str(target))
	shift_rate_label.text = "%.1f / %.1f C/S" % [gc.spam_rate, gc.required_rate]
	shift_meter.set_reading(gc.spam_meter, gc.spam_rate, gc.required_rate)
	shift_rate_label.add_theme_color_override("font_color", SMDTheme.RED if gc.spam_meter >= 0.995 else SMDTheme.MUTED)
	shift_next.text = "MAX" if at_max else "REQ %.1f C/S" % gc.required_rate
	shift_hint_label.text = "HOLD W + MASH EITHER MOUSE BUTTON" if not Input.is_action_pressed("move_forward") else "MASH EITHER MOUSE BUTTON — NO ALTERNATION"
	shift_hint_label.add_theme_color_override("font_color", SMDTheme.AMBER if not Input.is_action_pressed("move_forward") else SMDTheme.DIM)
	hint_label.visible = false


func _update_abilities() -> void:
	var cooldowns := player.get_ability_cooldowns()
	for id in _ability_widgets.keys():
		var widget: Dictionary = _ability_widgets[id]
		var remaining := float(cooldowns.get(id, 0.0))
		var maximum := player.get_cooldown_max(id)
		var bar: ProgressBar = widget["bar"]
		var label: Label = widget["label"]
		bar.value = 1.0 - clampf(remaining / maxf(maximum, 0.001), 0.0, 1.0)
		if remaining <= 0.01:
			label.text = "READY"
			label.add_theme_color_override("font_color", SMDTheme.GREEN)
		else:
			label.text = "%.1fs" % remaining
			label.add_theme_color_override("font_color", SMDTheme.AMBER)


func _update_effects(delta: float) -> void:
	var motion := clampf(float(GameState.settings.get("motion", 1.0)), 0.0, 1.5)
	var ratio := clampf(player.get_speed_ratio(), 0.0, 1.0)
	var gearf := clampf(float(player.current_gear) / 6.0, 0.0, 1.0)
	# Base cruising should feel clean. Speed lines/distortion only ramp in after
	# the player has committed to a gear and real velocity.
	var speed_fx := clampf((ratio - 0.14) / 0.86, 0.0, 1.0)
	var gear_fx := clampf((float(player.current_gear) - 1.0) / 5.0, 0.0, 1.0)
	var intensity := (0.015 + speed_fx * 0.62 + gear_fx * 0.16) * motion
	var aberration := (speed_fx * 0.62 + gear_fx * 0.12) * motion
	var vig := (speed_fx * 0.48 + gear_fx * 0.12) * motion
	var glitch := (speed_fx * 0.22 + gear_fx * 0.10 + (0.10 if player.sliding else 0.0)) * motion
	var streaks := (speed_fx * 0.86 + gear_fx * 0.18) * motion
	speed_mat.set_shader_parameter("intensity", intensity)
	speed_mat.set_shader_parameter("aberration", aberration)
	speed_mat.set_shader_parameter("vignette", vig)
	speed_mat.set_shader_parameter("glitch", glitch)
	speed_mat.set_shader_parameter("streaks", streaks)
	speed_mat.set_shader_parameter("flash", _flash + _gear_flash * 0.25)
	speed_mat.set_shader_parameter("damage_pulse", _damage_pulse)
	speed_mat.set_shader_parameter("one_hit_pulse", (0.35 + 0.35 * sin(Time.get_ticks_msec() * 0.007)) if _one_hit else 0.0)
	speed_mat.set_shader_parameter("screen_size", get_viewport().get_visible_rect().size)
	speed_mat.set_shader_parameter("pixel_size", 1.0)
	if player.health / maxf(player.max_health, 0.001) < 0.3:
		speed_mat.set_shader_parameter("damage_pulse", maxf(_damage_pulse, 0.10 + 0.07 * sin(Time.get_ticks_msec() * 0.006)))


func set_health(current: float, maximum: float) -> void:
	_health = current
	_max_health = maximum
	if health_bar:
		health_bar.set_values(current, maximum, SMDTheme.CYAN)
	if health_label:
		health_label.text = "%d" % int(ceil(current))
		var color := SMDTheme.CYAN
		if current / maxf(maximum, 0.001) < 0.3:
			color = SMDTheme.RED
		elif current / maxf(maximum, 0.001) < 0.6:
			color = SMDTheme.AMBER
		health_label.add_theme_color_override("font_color", color)


func set_objective(text: String) -> void:
	objective_label.text = text


func set_wave(text: String, hostiles: int = -1) -> void:
	wave_label.text = text if hostiles < 0 else "%s // HOSTILES %02d" % [text, hostiles]


func show_banner(title: String, subtitle: String, color: Color = SMDTheme.CYAN, duration: float = 2.4) -> void:
	banner_title.text = title
	banner_sub.text = subtitle
	banner_title.add_theme_color_override("font_color", color)
	banner_box.modulate.a = 0.0
	if _banner_tween != null and _banner_tween.is_valid():
		_banner_tween.kill()
	_banner_tween = create_tween()
	_banner_tween.tween_property(banner_box, "modulate:a", 1.0, 0.18)
	_banner_tween.tween_interval(duration)
	_banner_tween.tween_property(banner_box, "modulate:a", 0.0, 0.6)


func clear_banner() -> void:
	if _banner_tween != null and _banner_tween.is_valid():
		_banner_tween.kill()
	if banner_box != null:
		banner_box.modulate.a = 0.0


func ability_feedback(text: String) -> void:
	feedback_label.text = text
	feedback_label.add_theme_color_override("font_color", SMDTheme.CYAN)
	feedback_label.modulate.a = 0.0
	if _feedback_tween != null and _feedback_tween.is_valid():
		_feedback_tween.kill()
	_feedback_tween = create_tween()
	_feedback_tween.tween_property(feedback_label, "modulate:a", 1.0, 0.08)
	_feedback_tween.tween_interval(0.8)
	_feedback_tween.tween_property(feedback_label, "modulate:a", 0.0, 0.45)


func on_shift_failed(reason: String) -> void:
	feedback_label.text = reason
	feedback_label.add_theme_color_override("font_color", SMDTheme.RED)
	feedback_label.modulate.a = 0.0
	if _feedback_tween != null and _feedback_tween.is_valid():
		_feedback_tween.kill()
	_feedback_tween = create_tween()
	_feedback_tween.tween_property(feedback_label, "modulate:a", 1.0, 0.05)
	_feedback_tween.tween_interval(0.65)
	_feedback_tween.tween_property(feedback_label, "modulate:a", 0.0, 0.35)


func on_damage_taken(_amount: float) -> void:
	_damage_pulse = 1.0
	_flash = 0.16


func _on_one_hit_changed(active: bool) -> void:
	_one_hit = active
	one_hit_label.visible = active


func _one_hit_label_visible() -> bool:
	return one_hit_label.visible


func _on_hit_confirmed(kind: String) -> void:
	crosshair.hit_flash = 1.0
	if kind == "parry":
		ability_feedback("PERFECT PARITY // COUNTER")
	elif kind == "heavy":
		ability_feedback("IMPACT // HEAVY")


func _on_parry_success() -> void:
	_flash = 0.28
	speed_mat.set_shader_parameter("flash_color", SMDTheme.GREEN)
	create_tween().tween_callback(func() -> void: speed_mat.set_shader_parameter("flash_color", SMDTheme.CYAN)).set_delay(0.3)


func _on_gear_changed(gear: int) -> void:
	if gear != _last_gear:
		_gear_flash = 0.42
		_last_gear = gear


func _on_shift_activated(gear: int, _source: String) -> void:
	_flash = 0.10 + float(gear) * 0.05
	speed_mat.set_shader_parameter("flash_color", SMDTheme.gear_color(gear))


func _on_attack_started(_kind: String, _combo: int) -> void:
	crosshair.hit_flash = maxf(crosshair.hit_flash, 0.12)


func show_hint(text: String, duration: float = 5.0) -> void:
	hint_label.text = text
	hint_label.modulate.a = 1.0
	_hint_time = duration


func set_boss(name: String, maximum: float) -> void:
	boss_panel.visible = true
	boss_name.text = name
	boss_bar.max_value = maximum
	boss_bar.value = maximum
	boss_phase.text = "PHASE I"


func update_boss(current: float, maximum: float, phase: int = 1) -> void:
	if not boss_panel.visible:
		boss_panel.visible = true
	boss_bar.max_value = maximum
	boss_bar.value = current
	boss_phase.text = "PHASE %s" % ("I" if phase == 1 else "II")


func hide_boss() -> void:
	boss_panel.visible = false


func set_shutdown(distance: float, active: bool) -> void:
	shutdown_panel.visible = active
	if active:
		shutdown_label.text = "DISTANCE %03dm" % int(maxf(distance, 0.0))
		var pulse := 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.012)
		shutdown_panel.modulate = Color(1, 1, 1, pulse)


func show_cinematic(title: String, subtitle: String, duration: float = 3.5) -> void:
	if _gameplay_root != null:
		_gameplay_root.visible = false
	if _cinematic_dim != null:
		_cinematic_dim.visible = true
	for i in _cinematic_bars.size():
		var bar: ColorRect = _cinematic_bars[i]
		bar.visible = true
		if i == 0:
			bar.offset_top = 0.0
			bar.offset_bottom = 100.0
		else:
			bar.offset_top = -100.0
			bar.offset_bottom = 0.0
	_cinematic_text.text = title
	_cinematic_text.visible = true
	_cinematic_text.modulate.a = 0.0
	_cinematic_sub.text = subtitle
	_cinematic_sub.visible = true
	_cinematic_sub.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_cinematic_text, "modulate:a", 1.0, 0.3)
	tw.parallel().tween_property(_cinematic_sub, "modulate:a", 1.0, 0.45)
	tw.tween_interval(duration)
	tw.tween_callback(func() -> void:
		_cinematic_text.visible = false
		_cinematic_sub.visible = false
		_cinematic_dim.visible = false
		for bar in _cinematic_bars:
			bar.visible = false
		if _gameplay_root != null:
			_gameplay_root.visible = true
	)


func set_cinematic_text(text: String) -> void:
	_cinematic_text.text = text


func clear_cinematic() -> void:
	_cinematic_text.visible = false
	_cinematic_sub.visible = false
	_cinematic_dim.visible = false
	for bar in _cinematic_bars:
		bar.visible = false
	if _gameplay_root != null:
		_gameplay_root.visible = true


func set_gameplay_visible(value: bool) -> void:
	if _gameplay_root != null:
		_gameplay_root.visible = value

