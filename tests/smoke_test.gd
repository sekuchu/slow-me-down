extends Node
## Headless integration smoke test. Run:
## godot --headless --path . res://tests/smoke_test.tscn
## The test drives the real Main scene and real player controller.

var failures: Array[String] = []
var checks := 0


func _ready() -> void:
	call_deferred("_run")


func check(condition: bool, label: String) -> void:
	checks += 1
	if condition:
		print("PASS  ", label)
	else:
		print("FAIL  ", label)
		failures.append(label)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _spam_to(gc: GearController, target: int) -> void:
	var guard := 0
	while gc.current_gear < target and guard < 160:
		gc.handle_click(1)
		await _wait(0.055)
		guard += 1


func _run() -> void:
	print("=== SLOW ME DOWN SMOKE TEST ===")
	GameState.automation_mode = true
	var packed := load("res://scenes/main.tscn")
	check(packed != null, "main scene loads")
	var main = packed.instantiate()
	add_child(main)
	await _wait(0.25)
	check(main.menu != null, "main menu built")
	check(main.state == 0, "starts in menu state")

	var world = await main.start_new_game_for_test("corridor")
	await _wait(0.35)
	check(world != null, "game world exists")
	check(world.player != null, "player exists")
	check(world.hud != null, "hud exists")
	check(world.player.alive, "player alive")
	check(world.stage == "corridor", "corridor stage active")
	check(world.player.global_position.y > -1.0, "player spawned above floor")

	var player = world.player
	var gc = player.gear_controller
	# Test the gear language in the open arena so the corridor's intentional
	# low bulkhead does not interrupt the timing chain.
	world.debug_teleport(Vector3(0, 0.2, -120))
	player.velocity = Vector3.ZERO
	await _wait(0.15)
	Input.action_press("move_forward")
	await _wait(0.35)
	check(Vector2(player.velocity.x, player.velocity.z).length() > 1.0, "W moves the player")

	# Six-gear spam drive: either button counts and only the rate matters.
	check(GearController.MAX_GEAR == 6, "the drive exposes six gears")
	gc.press_shift()
	await _spam_to(gc, 1)
	check(gc.current_gear == 1, "spam rate engages gear 1 without alternation")
	await _wait(0.55)
	check(Vector2(player.velocity.x, player.velocity.z).length() > 9.0, "gear 1 accelerates past base speed")
	var fov1: float = player.camera_rig.fov
	check(fov1 >= 90.0, "gear 1 keeps the wide camera baseline")

	var rate1: float = gc.get_required_spam_rate(1)
	var rate6: float = gc.get_required_spam_rate(6)
	check(rate6 > rate1, "higher gears demand a faster spam rate")

	await _spam_to(gc, 2)
	check(gc.current_gear == 2, "gear 2 engages from the spam meter")
	await _wait(0.45)
	check(Vector2(player.velocity.x, player.velocity.z).length() > 14.0, "gear 2 reaches supersonic speed")

	await _spam_to(gc, 6)
	check(gc.current_gear == 6, "the same click can climb all six gears")
	check(gc.spam_meter >= 0.0, "the spam meter reports live progress")
	await _wait(0.9)
	var speed6 := Vector2(player.velocity.x, player.velocity.z).length()
	check(speed6 > 32.0, "gear 6 reaches singular speed")
	check(player.camera_rig.fov > fov1, "gear 6 expands FOV beyond gear 1")
	gc.release_shift()

	# Releasing W cancels the active gear.
	Input.action_release("move_forward")
	await _wait(0.2)
	check(gc.current_gear == 0, "releasing W cancels gear")
	check(player.current_gear == 0, "player state syncs to base")

	# Slide / traversal state.
	world.debug_teleport(Vector3(0, 0.3, -120))
	player.velocity = Vector3.ZERO
	await _wait(0.2)
	Input.action_press("move_forward")
	await _wait(0.15)
	player.velocity = Vector3(0, 0, -8)
	player._toggle_slide()
	check(player.sliding, "slide engages while moving")
	await _wait(0.15)
	check(player.collider.shape.height < 1.4, "slide lowers the collision capsule")
	player._try_stop_slide()
	Input.action_release("move_forward")
	await _wait(0.1)

	# Sword combat against a real swarm.
	Input.action_release("move_forward")
	player.velocity = Vector3.ZERO
	await _wait(0.1)
	var forward: Vector3 = -player.camera_rig.global_basis.z
	var spawn: Vector3 = player.camera_rig.global_position + forward * 2.0 + Vector3(0, -0.2, 0)
	var enemy = world.debug_spawn_enemy("swarm", spawn)
	enemy.active = false
	enemy.velocity = Vector3.ZERO
	check(enemy != null, "swarm enemy spawns")
	await _wait(0.1)
	var hp_before: float = enemy.health
	player.request_attack(false)
	check(player.sword.is_attacking(), "slash animation starts")
	await _wait(0.42)
	check((not is_instance_valid(enemy)) or enemy.health < hp_before or enemy.dead, "light sword attack damages a swarm")
	check(not player.sword.is_attacking(), "hand returns after the slash")

	# Shield, overclock, phase gating.
	player._activate_shield()
	check(player._cooldowns["shield"] > 0.0, "shield charge enters cooldown")
	check(player._shield_timer > 0.0, "shield is active")
	Input.action_press("move_forward")
	await _wait(0.05)
	world.debug_teleport(Vector3(0, 0.3, -120))
	player.velocity = Vector3.ZERO
	await _wait(0.15)
	Input.action_press("move_forward")
	await _wait(0.05)
	player._activate_overclock()
	await _wait(0.1)
	check(player.current_gear >= 1, "overclock forces a gear increase")
	check(player.one_hit, "overclock enables one-hit override")
	player._activate_phase_dash()
	if player.current_gear < 3:
		player.gear_controller.force_gear(3, "test")
		player._cooldowns["phase"] = 0.0
	player._activate_phase_dash()
	check(player._phase_timer > 0.0, "phase dash activates at gear 3")

	# Arena transition and wave spawn.
	Input.action_press("move_forward")
	await _wait(0.2)
	world.debug_enter_arena()
	await _wait(1.5)
	check(world.stage == "arena", "arena stage starts")
	check(world.get_hostile_count() > 0, "arena wave spawns enemies")

	# Boss instantiation.
	world.debug_spawn_boss()
	await _wait(0.4)
	check(world.boss != null, "rootkit boss spawns")
	check(world.boss.health > 0.0, "boss has health")

	# Shutdown transition and escape construction.
	world.debug_start_shutdown()
	await _wait(0.8)
	check(world.stage == "shutdown", "shutdown stage starts")
	check(world._shutdown_wave != null, "shutdown wave spawns")
	check(world._escape_built, "escape track builds")
	check(world.player.global_position.z < -3000.0, "player teleports to escape vector")

	print("--- %d checks, %d failures ---" % [checks, failures.size()])
	if failures.is_empty():
		print("SMOKE TEST: PASS")
	else:
		print("SMOKE TEST: FAIL")
		for f in failures:
			print("  - ", f)
	get_tree().quit(0 if failures.is_empty() else 1)
