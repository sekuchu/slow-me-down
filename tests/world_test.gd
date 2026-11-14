extends Node
## Geometry and enemy behavior tests against the actual corridor/arena.

var checks := 0
var failures: Array[String] = []
var main: Node
var world: GameWorld
var player: PlayerController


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


func _place(pos: Vector3) -> void:
	Input.action_release("move_forward")
	player.respawn(pos)
	player._invuln = 0.0
	await _wait(0.15)


func _run() -> void:
	print("=== SLOW ME DOWN WORLD TEST ===")
	GameState.automation_mode = true
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _wait(0.25)
	world = await main.start_new_game_for_test("corridor")
	await _wait(0.3)
	player = world.player

	# Slide clears the low pixel gate.
	await _place(Vector3(0, 0.3, 96.0))
	player.velocity = Vector3(0, 0, -18)
	player._toggle_slide()
	await _wait(0.75)
	check(player.global_position.z < 84.0, "slide clears the low pixel gate")
	check(player.alive, "player survives the slide")
	player._try_stop_slide()

	# Without a slide, the gate is solid.
	await _place(Vector3(0, 0.3, 96.0))
	Input.action_press("move_forward")
	player.gear_controller.force_gear(1, "test")
	player.velocity = Vector3(0, 0, -18)
	await _wait(0.55)
	check(player.global_position.z > 88.5, "low gate blocks a runner who does not slide")
	check(player.current_gear < 1 or player.health < player.max_health, "gate collision has a speed/integrity consequence")
	Input.action_release("move_forward")

	# Jump the 30 m unallocated sector and enter the arena. Disable the Area3D so
	# this also verifies the continuous crossing fallback.
	if world._base_data.has("arena_trigger"):
		(world._base_data["arena_trigger"] as Area3D).monitoring = false
	await _place(Vector3(0, 0.3, -27.0))
	Input.action_press("move_forward")
	player.gear_controller.force_gear(6, "test")
	player.velocity = Vector3(0, 0, -82)
	player._jump_buffer = 0.14
	await _wait(1.2)
	check(player.alive, "player survives the arena gap jump")
	check(player.global_position.z < -60.0, "player clears the 30 m gap at Gear 6")
	check(world.stage == "arena", "crossing the gap triggers the arena")
	Input.action_release("move_forward")
	await _wait(0.4)

	# High-speed wall collision does not tunnel through the back wall.
	await _place(Vector3(0, 0.4, -424.0))
	Input.action_press("move_forward")
	player.gear_controller.force_gear(6, "test")
	player.velocity = Vector3(0, 0, -82)
	await _wait(0.7)
	check(player.global_position.z > -440.5, "gear 6 player is stopped by the arena wall (no tunneling)")
	check(player.gear_controller.current_gear < 6 or player.health < player.max_health, "gear 6 wall impact is punished")
	Input.action_release("move_forward")

	# Clear the area, then inspect distinct AI tiers.
	for e in world.enemies.duplicate():
		if is_instance_valid(e):
			e._die()
	world.enemies.clear()
	world.wave_active = false
	world._pending_wave = 0
	await _wait(0.2)
	await _place(Vector3(0, 0.3, -120.0))
	player._invuln = 5.0
	check(not world._spawn_point_clear(Vector3(-68, 10, -200)), "solid monolith rejects an enemy spawn")
	check(world._spawn_point_clear(Vector3(0, 4.0, -100)), "open arena point accepts an enemy spawn")
	var blocked_spawn := Vector3(-68, 10, -200)
	var relocated := world._safe_enemy_spawn(blocked_spawn)
	check(relocated.distance_to(blocked_spawn) > 2.0, "blocked enemy spawn relocates to open space")

	# Dash steering must pick a clear launch direction around the arena gate pylon.
	var dash_probe := world.debug_spawn_enemy("hunter", Vector3(42, 2.0, -120.0))
	await _wait(0.08)
	var safe_dash: Vector3 = dash_probe.safe_dash_direction(Vector3.LEFT, 8.0)
	check(safe_dash.angle_to(Vector3.LEFT) > 0.10, "hunter dash steers around a solid pylon")
	dash_probe.velocity = Vector3(-8, 0, 0)
	dash_probe._avoid_cooldown = 0.0
	dash_probe._unstuck_timer = 0.0
	dash_probe._avoid_timer = 0.0
	dash_probe._avoid_dir = Vector3.ZERO
	dash_probe._avoid_geometry(0.016)
	check(dash_probe._avoid_dir.length() > 0.1 or absf(dash_probe.velocity.z) > 0.05, "local steering deflects away from a wall")
	dash_probe._die()
	await _wait(0.1)

	var tracker := world.debug_spawn_enemy("tracker", Vector3(0, 7.0, -150.0))
	tracker.attack_cooldown = 0.05
	await _wait(1.0)
	var projectile_count := get_tree().get_nodes_in_group("projectile").size()
	check(projectile_count > 0 or tracker._charge > 0.0 or tracker._firing, "predictive tracker charges and fires projectiles")
	var hunter := world.debug_spawn_enemy("hunter", Vector3(0, 2.0, -135.0))
	hunter.attack_cooldown = 0.0
	var hunter_start := hunter.global_position
	await _wait(1.0)
	check(hunter.global_position.distance_to(hunter_start) > 2.0 or hunter.state != "stalk", "hunter actively closes and telegraphs a dash")

	# Low-speed time raises adaptive aggression.
	player.current_gear = 0
	player.gear_controller.force_gear(0, "test")
	Input.action_release("move_forward")
	player.velocity = Vector3.ZERO
	await _wait(2.2)
	var swarm := world.debug_spawn_enemy("swarm", Vector3(8, 2.0, -110.0))
	await _wait(0.2)
	check(swarm.aggression > 1.0, "enemy aggression rises after the player stalls")

	GameState.automation_mode = false
	GameState.reset_records()
	print("--- %d checks, %d failures ---" % [checks, failures.size()])
	if failures.is_empty():
		print("WORLD TEST: PASS")
	else:
		print("WORLD TEST: FAIL")
		for f in failures:
			print("  - ", f)
	get_tree().quit(0 if failures.is_empty() else 1)

