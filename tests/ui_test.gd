extends Node
## Menu, pause, modal, and state-transition integration test.

var checks := 0
var failures: Array[String] = []
var main: Node


func _ready() -> void:
	call_deferred("_run")


func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS  ", label)
	else:
		print("FAIL  ", label)
		failures.append(label)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _run() -> void:
	print("=== SLOW ME DOWN UI TEST ===")
	GameState.reset_records()
	GameState.automation_mode = true
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _wait(0.25)
	check(main.menu != null, "main menu appears")
	check(main.state == 0, "app starts in menu state")
	check(main.menu.continue_button.disabled, "continue disabled without a run")
	check(Skills.get_all_entries().size() == 17, "skill catalogue contains six gears, ten skills and shield")
	check(AudioDirector._current_track == "main", "menu main theme is active")
	check(AudioDirector._streams.has("main_theme") and AudioDirector._music.playing, "menu loops the main theme")

	# Wave mode starts directly in the arena and escalates between surges.
	main.menu.wave_requested.emit()
	await _wait(1.7)
	check(main.state == 1 and main.world.stage == "wave", "wave mode starts directly in the arena")
	check(int(main.world._base_data.get("arena_radius", 0)) == 150, "wave mode uses its own circular arena")
	var wave_one_count: int = main.world.enemies.size()
	check(wave_one_count >= 8, "wave one spawns a full surge")
	var wave_targets: Array = main.world.enemies.duplicate()
	for e in wave_targets:
		if is_instance_valid(e):
			e.take_damage(99999.0, Vector3.FORWARD, main.world.player)
	await _wait(2.4)
	check(main.world.wave_index >= 2, "clearing a wave starts the next one")
	check(main.world.enemies.size() > wave_one_count, "later waves spawn more enemies")
	# Keep clearing until the old bug's wave-4 boundary.
	for step in 2:
		var targets: Array = main.world.enemies.duplicate()
		for e in targets:
			if is_instance_valid(e):
				e.take_damage(99999.0, Vector3.FORWARD, main.world.player)
		await _wait(2.4)
	check(main.world.wave_index >= 4 and main.world.enemies.size() > 0, "wave 4 keeps spawning enemies")
	GameState.record_wave_score(main.world.wave_index, GameState.kills, GameState.run_time)
	check(GameState.wave_scores.size() > 0 and GameState.last_wave_rank > 0, "wave score is recorded locally")
	main.show_main_menu()
	await _wait(0.3)
	main.menu.leaderboards_requested.emit()
	await _wait(0.2)
	check(main.modal is WaveLeaderboardMenu, "wave leaderboard opens from the menu")
	main._close_modal()
	await _wait(0.15)

	main.menu.new_game_requested.emit()
	await _wait(0.5)
	check(main.state == 1, "new game enters playing state")
	check(main.hud.gear_pips.size() == 6, "HUD renders six gear pips")
	check(main.hud.shift_meter is SpamMeter, "HUD uses the horizontal spam meter")
	check(main.world != null and main.hud != null, "world and HUD created")
	check(main.hud._gameplay_root != null and main.hud._gameplay_root.visible, "HUD gameplay layer visible")
	check(AudioDirector._current_track == "main" and AudioDirector._music.playing, "gameplay keeps the looping main theme")
	check(AudioDirector._wind != null and AudioDirector._wind.playing, "speed wind loop is playing")

	# Pause via the real method, then use the pause menu signals.
	main.pause_game()
	check(main.state == 2, "pause enters paused state")
	check(get_tree().paused, "SceneTree is paused")
	check(main.pause_menu != null, "pause menu constructed")
	check(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "pause releases the mouse")

	main.pause_menu.skills_requested.emit()
	await _wait(0.1)
	check(main.modal is SkillsMenu, "pause skills button opens the skill screen")
	check(get_tree().paused, "skill modal keeps the game paused")
	main.modal.back_requested.emit()
	await _wait(0.1)
	check(main.modal == null, "skill screen closes")
	check(main.pause_menu != null, "closing a modal returns to the pause menu")

	main.pause_menu.settings_requested.emit()
	await _wait(0.1)
	check(main.modal is SettingsMenu, "pause settings button opens settings")
	var sliders: Array = main.modal.find_children("*", "HSlider", true, false)
	check(sliders.size() >= 5, "settings exposes all primary sliders")
	if not sliders.is_empty():
		var old_sens: float = float(GameState.settings["mouse_sensitivity"])
		(sliders[0] as HSlider).value = 1.75
		check(not is_equal_approx(float(GameState.settings["mouse_sensitivity"]), old_sens), "settings sliders apply immediately")
		GameState.settings["mouse_sensitivity"] = old_sens
	main.modal.back_requested.emit()
	await _wait(0.1)
	check(main.modal == null and main.pause_menu != null, "settings closes back to pause")

	main.pause_menu.controls_requested.emit()
	await _wait(0.1)
	check(main.modal is ControlsMenu, "pause controls button opens controls")
	main.modal.back_requested.emit()
	await _wait(0.1)

	main.pause_menu.resume_requested.emit()
	await _wait(0.1)
	check(main.state == 1 and not get_tree().paused, "resume returns to gameplay")
	check(main.pause_menu == null, "resume removes the pause menu")

	# Game-over overlay and checkpoint retry.
	main.world.player._die("TEST FAILURE")
	await _wait(0.2)
	check(main.state == 3, "death enters game over state")
	check(main.game_over != null, "game over overlay appears")
	check(GameState.last_death_reason == "TEST FAILURE", "death reason stored")
	main.game_over.retry_requested.emit()
	await _wait(0.5)
	check(main.state == 1, "retry returns to playing")
	check(main.world != null, "retry rebuilds the world")

	# Pause -> menu with an active run -> continue.
	main.pause_game()
	main.pause_menu.menu_requested.emit()
	await _wait(0.3)
	check(main.state == 0, "return to system menu works")
	check(main.menu != null, "system menu restored")
	check(not main.menu.continue_button.disabled, "continue enabled after abandoning an active run")
	main.menu.continue_requested.emit()
	await _wait(0.5)
	check(main.state == 1, "continue restores the run")

	# Pause menu signal isolation (each button emits its own action).
	var standalone := PauseMenu.new()
	main.ui_layer.add_child(standalone)
	await _wait(0.05)
	var counts := {"resume": 0, "skills": 0, "settings": 0, "controls": 0, "retry": 0, "menu": 0}
	standalone.resume_requested.connect(func() -> void: counts["resume"] += 1)
	standalone.skills_requested.connect(func() -> void: counts["skills"] += 1)
	standalone.settings_requested.connect(func() -> void: counts["settings"] += 1)
	standalone.controls_requested.connect(func() -> void: counts["controls"] += 1)
	standalone.retry_requested.connect(func() -> void: counts["retry"] += 1)
	standalone.menu_requested.connect(func() -> void: counts["menu"] += 1)
	var buttons: Array = standalone.find_children("*", "Button", true, false)
	check(buttons.size() == 6, "pause menu has six actions")
	for i in mini(buttons.size(), 6):
		(buttons[i] as Button).pressed.emit()
	await _wait(0.05)
	check(counts["resume"] == 1 and counts["skills"] == 1 and counts["settings"] == 1 and counts["controls"] == 1 and counts["retry"] == 1 and counts["menu"] == 1, "pause menu signals are isolated per button")
	standalone.queue_free()

	GameState.settings = GameState.DEFAULT_SETTINGS.duplicate(true)
	GameState.apply_settings()
	GameState.save_settings()
	GameState.reset_records()
	GameState.automation_mode = false
	print("--- %d checks, %d failures ---" % [checks, failures.size()])
	if failures.is_empty():
		print("UI TEST: PASS")
	else:
		print("UI TEST: FAIL")
		for f in failures:
			print("  - ", f)
	get_tree().quit(0 if failures.is_empty() else 1)
