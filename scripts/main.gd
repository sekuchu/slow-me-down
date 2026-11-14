extends Node
## Application shell: menus, run lifecycle, pause, game over, ending, and
## developer capture/test entry points.

enum UIState { MENU, PLAYING, PAUSED, GAMEOVER, ENDING }

var state := UIState.MENU
var world: GameWorld
var hud: GameHUD
var ui_layer: CanvasLayer
var menu: MainMenu
var pause_menu: PauseMenu
var modal: Control
var modal_context := ""
var game_over: GameOverOverlay
var ending: EndingScreen
var _capture_mode := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	ui_layer = CanvasLayer.new()
	ui_layer.name = "UI"
	ui_layer.layer = 30
	add_child(ui_layer)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	show_main_menu()
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg == "--capture":
			_capture_mode = true
			call_deferred("_run_capture_sequence")
		elif arg.begins_with("--autostart="):
			var stage := arg.split("=", false, 1)[1]
			GameState.begin_new_run()
			call_deferred("_autostart_stage", stage)


func _autostart_stage(stage: String) -> void:
	start_game_at_stage(stage)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		if modal != null:
			return
		if state == UIState.PLAYING:
			pause_game()
			get_viewport().set_input_as_handled()
		elif state == UIState.PAUSED:
			resume_game()
			get_viewport().set_input_as_handled()


func _clear_held_inputs() -> void:
	for action in ["move_forward", "move_back", "move_left", "move_right", "jump", "slide", "gear_shift", "parry", "launch_back", "launch_forward", "shield_charge", "overclock", "phase_dash", "grapple"]:
		Input.action_release(action)
	if world != null and is_instance_valid(world) and world.player != null and is_instance_valid(world.player):
		world.player.gear_controller.cancel_shift_state()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if state == UIState.PLAYING:
			pause_game()
		elif state == UIState.MENU:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func show_main_menu() -> void:
	_clear_runtime()
	get_tree().paused = false
	state = UIState.MENU
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	AudioDirector.set_menu_mix(true)
	AudioDirector.play_music("menu", 0.8)
	menu = MainMenu.new()
	ui_layer.add_child(menu)
	menu.new_game_requested.connect(_on_new_game)
	menu.wave_requested.connect(_on_wave_mode)
	menu.leaderboards_requested.connect(_open_leaderboards_from_menu)
	menu.continue_requested.connect(_on_continue)
	menu.skills_requested.connect(_open_skills_from_menu)
	menu.settings_requested.connect(_open_settings_from_menu)
	menu.controls_requested.connect(_open_controls_from_menu)
	menu.quit_requested.connect(_on_quit)
	if GameState.has_continue():
		menu.continue_button.disabled = false


func _on_new_game() -> void:
	AudioDirector.play_ui_click()
	GameState.begin_new_run()
	start_game_at_stage("corridor")


func _on_wave_mode() -> void:
	AudioDirector.play_ui_click()
	GameState.begin_new_run()
	start_game_at_stage("wave")


func _on_continue() -> void:
	AudioDirector.play_ui_click()
	if not GameState.has_continue():
		return
	start_game_at_stage(GameState.checkpoint_stage)


func _on_quit() -> void:
	AudioDirector.play_ui_back()
	GameState.save_settings()
	GameState.abandon_to_menu()
	get_tree().quit()


func start_game_at_stage(stage: String) -> void:
	_clear_runtime()
	get_tree().paused = false
	state = UIState.PLAYING
	AudioDirector.set_menu_mix(false)
	world = GameWorld.new()
	world.name = "GameWorld"
	add_child(world)
	world.initialize(self, stage)
	hud = GameHUD.new()
	hud.name = "HUD"
	add_child(hud)
	hud.bind_player(world.player)
	hud.bind_world(world)
	world.hud = hud
	world.player_died.connect(_on_player_died)
	world.sequence_complete.connect(_on_sequence_complete)
	world.start()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if not GameState.automation_mode else Input.MOUSE_MODE_VISIBLE


func _clear_runtime() -> void:
	if world != null and is_instance_valid(world):
		remove_child(world)
		world.queue_free()
	world = null
	if hud != null and is_instance_valid(hud):
		remove_child(hud)
		hud.queue_free()
	hud = null
	if menu != null and is_instance_valid(menu):
		ui_layer.remove_child(menu)
		menu.queue_free()
	menu = null
	if pause_menu != null and is_instance_valid(pause_menu):
		ui_layer.remove_child(pause_menu)
		pause_menu.queue_free()
	pause_menu = null
	if modal != null and is_instance_valid(modal):
		ui_layer.remove_child(modal)
		modal.queue_free()
	modal = null
	if game_over != null and is_instance_valid(game_over):
		ui_layer.remove_child(game_over)
		game_over.queue_free()
	game_over = null
	if ending != null and is_instance_valid(ending):
		ui_layer.remove_child(ending)
		ending.queue_free()
	ending = null


# ---------------------------------------------------------------------------
# Pause and modal navigation
# ---------------------------------------------------------------------------

func pause_game() -> void:
	if state != UIState.PLAYING:
		return
	state = UIState.PAUSED
	_clear_held_inputs()
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	pause_menu = PauseMenu.new()
	ui_layer.add_child(pause_menu)
	pause_menu.resume_requested.connect(resume_game)
	pause_menu.skills_requested.connect(_open_skills_from_pause)
	pause_menu.settings_requested.connect(_open_settings_from_pause)
	pause_menu.controls_requested.connect(_open_controls_from_pause)
	pause_menu.retry_requested.connect(_retry_from_pause)
	pause_menu.menu_requested.connect(_return_to_menu_from_pause)
	pause_menu.on_shown()


func resume_game() -> void:
	if state != UIState.PAUSED:
		return
	_close_modal()
	get_tree().paused = false
	state = UIState.PLAYING
	if pause_menu != null and is_instance_valid(pause_menu):
		ui_layer.remove_child(pause_menu)
		pause_menu.queue_free()
	pause_menu = null
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if not GameState.automation_mode else Input.MOUSE_MODE_VISIBLE


func _retry_from_pause() -> void:
	resume_game()
	var stage := GameState.checkpoint_stage
	start_game_at_stage(stage)


func _return_to_menu_from_pause() -> void:
	get_tree().paused = false
	GameState.abandon_to_menu()
	show_main_menu()


func _open_skills_from_menu() -> void:
	AudioDirector.play_ui_click()
	_open_modal(SkillsMenu.new(), "menu")


func _open_leaderboards_from_menu() -> void:
	AudioDirector.play_ui_click()
	_open_modal(WaveLeaderboardMenu.new(), "menu")


func _open_settings_from_menu() -> void:
	AudioDirector.play_ui_click()
	_open_modal(SettingsMenu.new(), "menu")


func _open_controls_from_menu() -> void:
	AudioDirector.play_ui_click()
	_open_modal(ControlsMenu.new(), "menu")


func _open_skills_from_pause() -> void:
	AudioDirector.play_ui_click()
	_open_modal(SkillsMenu.new(), "pause")


func _open_settings_from_pause() -> void:
	AudioDirector.play_ui_click()
	_open_modal(SettingsMenu.new(), "pause")


func _open_controls_from_pause() -> void:
	AudioDirector.play_ui_click()
	_open_modal(ControlsMenu.new(), "pause")


func _open_modal(control: Control, context: String) -> void:
	_close_modal()
	modal = control
	modal_context = context
	ui_layer.add_child(modal)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if modal.has_signal("back_requested"):
		modal.connect("back_requested", _close_modal)


func _close_modal() -> void:
	if modal == null:
		return
	if is_instance_valid(modal):
		ui_layer.remove_child(modal)
		modal.queue_free()
	modal = null
	if modal_context == "pause":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		modal_context = ""
		if pause_menu != null and is_instance_valid(pause_menu):
			pause_menu.on_shown()
	else:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		modal_context = ""


# ---------------------------------------------------------------------------
# Run outcomes
# ---------------------------------------------------------------------------

func _on_player_died(reason: String) -> void:
	if state != UIState.PLAYING:
		return
	state = UIState.GAMEOVER
	_clear_held_inputs()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = false
	AudioDirector.play_music("menu", 1.4)
	game_over = GameOverOverlay.new()
	ui_layer.add_child(game_over)
	game_over.configure(reason, GameState.run_time, GameState.kills, GameState.checkpoint_stage)
	game_over.retry_requested.connect(_retry_from_game_over)
	game_over.menu_requested.connect(_return_to_menu_from_game_over)
	if hud != null:
		hud.visible = false


func _retry_from_game_over() -> void:
	if game_over != null and is_instance_valid(game_over):
		ui_layer.remove_child(game_over)
		game_over.queue_free()
	game_over = null
	start_game_at_stage(GameState.checkpoint_stage)


func _return_to_menu_from_game_over() -> void:
	GameState.abandon_to_menu()
	show_main_menu()


func _on_sequence_complete() -> void:
	if state != UIState.PLAYING:
		return
	state = UIState.ENDING
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if hud != null:
		hud.visible = false
	ending = EndingScreen.new()
	ui_layer.add_child(ending)
	ending.configure(GameState.run_time, GameState.kills, GameState.deaths)
	ending.finish_requested.connect(func() -> void:
		GameState.abandon_to_menu()
		show_main_menu()
	)
	AudioDirector.play_music("menu", 2.0)


# ---------------------------------------------------------------------------
# Developer capture and test helpers
# ---------------------------------------------------------------------------

func get_world() -> GameWorld:
	return world


func get_hud() -> GameHUD:
	return hud


func start_new_game_for_test(stage: String = "corridor") -> GameWorld:
	GameState.automation_mode = true
	GameState.begin_new_run()
	start_game_at_stage(stage)
	await get_tree().process_frame
	return world


func _run_capture_sequence() -> void:
	await get_tree().create_timer(1.0).timeout
	await _save_screenshot("01_menu")
	_open_skills_from_menu()
	await get_tree().create_timer(0.25).timeout
	await _save_screenshot("01a_skills")
	modal.back_requested.emit()
	await get_tree().create_timer(0.15).timeout
	_open_settings_from_menu()
	await get_tree().create_timer(0.25).timeout
	await _save_screenshot("01b_settings")
	modal.back_requested.emit()
	await get_tree().create_timer(0.15).timeout
	_open_controls_from_menu()
	await get_tree().create_timer(0.25).timeout
	await _save_screenshot("01c_controls")
	modal.back_requested.emit()
	await get_tree().create_timer(0.15).timeout
	GameState.clear_wave_scores()
	GameState.record_wave_score(7, 143, 188.4)
	GameState.record_wave_score(4, 81, 96.2)
	var ranks_preview := WaveLeaderboardMenu.new()
	ui_layer.add_child(ranks_preview)
	await get_tree().create_timer(0.25).timeout
	await _save_screenshot("01d_wave_ranks")
	ui_layer.remove_child(ranks_preview)
	ranks_preview.queue_free()
	GameState.clear_wave_scores()
	await get_tree().create_timer(0.1).timeout
	GameState.automation_mode = true
	GameState.begin_new_run()
	start_game_at_stage("corridor")
	await get_tree().create_timer(1.2).timeout
	Input.action_press("move_forward")
	await get_tree().create_timer(0.7).timeout
	await _save_screenshot("02_corridor")
	world.player.gear_controller.press_shift()
	world.player.gear_controller.handle_click(1)
	await get_tree().create_timer(0.12).timeout
	await _save_screenshot("03_shift")
	world.player.gear_controller.handle_click(2)
	world.player.gear_controller.release_shift()
	Input.action_release("move_forward")
	await get_tree().create_timer(0.2).timeout
	Input.action_press("move_forward")
	world.debug_teleport(Vector3(0, 0.2, 160))
	world.player.gear_controller.force_gear(2, "capture")
	world.player.velocity = Vector3(0, 0, -24)
	await get_tree().create_timer(0.30).timeout
	await _save_screenshot("04_gear2")
	Input.action_release("move_forward")
	await get_tree().create_timer(0.18).timeout
	Input.action_press("move_forward")
	world.player.gear_controller.force_gear(6, "capture")
	await get_tree().create_timer(0.30).timeout
	world.player.request_attack(false)
	await get_tree().create_timer(0.34).timeout
	await _save_screenshot("04b_slash")
	Input.action_release("move_forward")
	await get_tree().create_timer(0.45).timeout
	world.debug_enter_arena()
	await get_tree().create_timer(1.4).timeout
	Input.action_press("move_forward")
	world.player.gear_controller.force_gear(6, "capture")
	world.player.velocity = Vector3(0, 0, -82)
	await get_tree().create_timer(0.40).timeout
	await _save_screenshot("05_arena_gear6")
	Input.action_release("move_forward")
	world.player.gear_controller.force_gear(0, "capture")

	# Enemy-design showcase: one of each tier in the same frame.
	for e in get_tree().get_nodes_in_group("enemies"):
		e.queue_free()
	await get_tree().create_timer(0.15).timeout
	world.player.respawn(Vector3(0, 0.2, -120))
	world.player._invuln = 4.0
	world.player.reset_look()
	var lineup := [
		["swarm", Vector3(-5.0, 0.2, -127.0)],
		["tracker", Vector3(-1.7, 0.2, -127.5)],
		["hunter", Vector3(1.7, 0.2, -127.0)],
		["beamer", Vector3(7.0, 0.2, -136.0)],
	]
	for entry in lineup:
		var kind: String = entry[0]
		var pos: Vector3 = entry[1]
		var foe = world.debug_spawn_enemy(kind, pos)
		if foe != null:
			foe.active = false
			foe.velocity = Vector3.ZERO
			foe._visual_root.rotation.y = PI
	await get_tree().create_timer(0.45).timeout
	await _save_screenshot("05b_enemy_lineup")
	# Freeze execution showcase: mark the lineup, then unfreeze.
	world.player._start_time_freeze()
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e):
			world.player._frozen_marks[e.get_instance_id()] = e
	world.player._finish_time_freeze()
	await get_tree().create_timer(0.8).timeout
	await _save_screenshot("05c_freeze_execution")
	await get_tree().create_timer(2.6).timeout
	for e in get_tree().get_nodes_in_group("enemies"):
		e.queue_free()
	await get_tree().create_timer(0.15).timeout

	world.debug_skip_waves()
	await get_tree().create_timer(0.2).timeout
	world.player.respawn(Vector3(0, 0.2, -275))
	world.player._invuln = 2.0
	world.player.reset_look()
	await get_tree().create_timer(0.3).timeout
	world.debug_spawn_boss()
	await get_tree().create_timer(0.15).timeout
	if world.boss != null:
		world.boss.global_position = Vector3(0, 6.0, -310)
	world.player.cinematic_look_at(Vector3(0, 6.0, -310))
	await get_tree().create_timer(0.45).timeout
	await _save_screenshot("06_boss")
	world.begin_shutdown()
	await get_tree().create_timer(1.1).timeout
	await _save_screenshot("07_mother")
	world.debug_enter_shutdown_now()
	await get_tree().create_timer(0.55).timeout
	await _save_screenshot("08_shutdown")
	# Red floating warning before the first shutdown gap.
	world.player.respawn(Vector3(0, 0.2, -3428.0))
	world.player._invuln = 3.0
	world.player.reset_look()
	await get_tree().create_timer(0.3).timeout
	await _save_screenshot("08b_gap_warning")
	if world._shutdown_wave != null:
		world._shutdown_wave.global_position.z = world.player.global_position.z + 30.0
	world.player.rotation.y = PI
	world.player.reset_look()
	await get_tree().create_timer(0.15).timeout
	await _save_screenshot("09_shutdown_wave")
	world.player.rotation.y = 0.0
	world.player.reset_look()
	show_main_menu()
	await get_tree().create_timer(0.3).timeout
	if menu != null:
		menu.wave_requested.emit()
	await get_tree().create_timer(1.8).timeout
	await _save_screenshot("10_wave_mode")
	world.player.throw_bomb()
	await get_tree().create_timer(1.55).timeout
	await _save_screenshot("10b_bomb")
	# Clean key-art plate: no HUD and no world-space labels, then a fresh bomb
	# detonation for the cover background.
	await get_tree().create_timer(1.6).timeout
	if hud != null:
		hud.visible = false
	_hide_cover_labels(world)
	world.player.throw_bomb()
	await get_tree().create_timer(1.55).timeout
	await _save_screenshot("cover_bg")
	GameState.reset_records()
	GameState.automation_mode = false
	print("CAPTURE COMPLETE")
	get_tree().quit()


func _hide_cover_labels(node: Node) -> void:
	for child in node.get_children():
		if child is Label3D:
			child.visible = false
		_hide_cover_labels(child)


func _save_screenshot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var dir := ProjectSettings.globalize_path("res://captures")
	DirAccess.make_dir_recursive_absolute(dir)
	var image := get_viewport().get_texture().get_image()
	var path := dir.path_join("%s.png" % name)
	var err := image.save_png(path)
	print("SHOT %s -> %s (err=%d)" % [name, path, err])

