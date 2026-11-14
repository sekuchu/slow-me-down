extends Node
## Deep integration test for traversal, skills, combat interactions, boss and
## shutdown flow. Exercises the actual scenes and player controller.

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


func _reset(pos: Vector3 = Vector3(0, 0.2, -100)) -> void:
	Input.action_release("move_forward")
	player.respawn(pos)
	player._invuln = 0.0
	await _wait(0.18)


func _clean_enemies() -> void:
	for e in world.enemies.duplicate():
		if is_instance_valid(e):
			e._die()
	world.enemies.clear()
	await _wait(0.05)


func _run() -> void:
	print("=== SLOW ME DOWN FEATURE TEST ===")
	GameState.automation_mode = true
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _wait(0.2)
	world = await main.start_new_game_for_test("corridor")
	await _wait(0.3)
	player = world.player

	# Audio assets.
	check(AudioDirector._streams.has("main_theme"), "main theme music loaded")
	check(AudioDirector._music != null and AudioDirector._music.playing, "main theme is playing as a loop")
	if AudioDirector._streams.get("main_theme") is AudioStreamMP3:
		check((AudioDirector._streams["main_theme"] as AudioStreamMP3).loop, "main theme MP3 is configured to loop")
	check(AudioDirector._streams.has("wind_loop"), "speed-reactive wind loop loaded")
	check(AudioDirector._streams.has("shift_3"), "gear shift sound loaded")
	if AudioDirector._streams.get("wind_loop") is AudioStreamWAV:
		check((AudioDirector._streams["wind_loop"] as AudioStreamWAV).loop_mode != AudioStreamWAV.LOOP_DISABLED, "wind loop configured to loop")

	# Spam-rate calibration lowers the required clicks per second.
	var calibrated_rate: float = player.gear_controller.get_required_spam_rate()
	Skills.unlocked["rhythm_calibration"] = false
	var raw_rate: float = player.gear_controller.get_required_spam_rate()
	check(calibrated_rate < raw_rate, "rhythm calibration lowers the required spam rate")
	check(is_equal_approx(raw_rate, GearController.SPAM_RATES[1]), "without calibration the raw spam rate is used")
	Skills.unlocked["rhythm_calibration"] = true

	# Shift tap downshifts, holding SHIFT does not.
	await _reset()
	Input.action_press("move_forward")
	player.gear_controller.force_gear(3, "test")
	await _wait(0.05)
	player.gear_controller.press_shift()
	await _wait(0.05)
	player.gear_controller.release_shift()
	await _wait(0.08)
	check(player.gear_controller.current_gear == 2, "quick SHIFT tap downshifts one gear")
	player.gear_controller.press_shift()
	await _wait(0.30)
	player.gear_controller.release_shift()
	await _wait(0.08)
	check(player.gear_controller.current_gear == 2, "holding SHIFT without clicks does not downshift")
	Input.action_release("move_forward")

	# Braking: releasing W stops hard, S stops immediately.
	await _wait(0.9)
	check(Vector2(player.velocity.x, player.velocity.z).length() < 6.0, "releasing W brakes to a stop")
	Input.action_press("move_forward")
	player.gear_controller.force_gear(2, "test")
	await _wait(0.2)
	Input.action_press("move_back")
	await _wait(0.55)
	check(player.gear_controller.current_gear == 0, "S cancels the active gear")
	check(Vector2(player.velocity.x, player.velocity.z).length() < 6.0, "S brakes to a stop")
	check(player.braking, "HUD brake state is active")
	Input.action_release("move_back")
	Input.action_release("move_forward")
	await _wait(0.1)

	# Stationary S backs the player up along the look direction.
	await _reset(Vector3(0, 0.2, -100))
	var reverse_start := player.global_position.z
	Input.action_press("move_back")
	await _wait(0.6)
	check(player.reversing, "S reverses when the player is stationary")
	check(player.global_position.z > reverse_start + 0.35, "reverse moves opposite the look direction")
	Input.action_release("move_back")
	await _wait(0.25)

	# Right-click attract bomb: pulls a cluster and detonates.
	await _reset(Vector3(0, 0.2, -100))
	var bomb_targets: Array = []
	for i in 8:
		var angle := TAU * float(i) / 8.0
		bomb_targets.append(world.debug_spawn_enemy("swarm", player.camera_rig.global_position + Vector3(cos(angle) * 6.0, 0.2, -9.0 + sin(angle) * 6.0)))
	await _wait(0.05)
	var bomb_hp: float = bomb_targets[0].health
	player.throw_bomb()
	check(get_tree().get_nodes_in_group("player_bomb").size() > 0, "right click creates an attract bomb")
	await _wait(0.55)
	var bomb_nodes := get_tree().get_nodes_in_group("player_bomb")
	var pulled := 0
	if not bomb_nodes.is_empty():
		pulled = bomb_nodes[0]._attracted.size()
	check(pulled >= 4 and pulled <= 10, "bomb pulls 4–10 nearby enemies")
	await _wait(1.8)
	check(not is_instance_valid(bomb_targets[0]) or bomb_targets[0].health < bomb_hp or bomb_targets[0].dead, "bomb explosion damages the pulled cluster")
	await _clean_enemies()

	# Tall beamer laser applies OVERHEAT and temporarily locks gear entry.
	await _reset(Vector3(0, 0.2, -100))
	await _wait(1.5)
	var beam := LaserBeam.new()
	world.add_child(beam)
	beam.setup(player, player.global_position + Vector3(0, 4.0, 0), player.global_position + Vector3(0.0, 0.0, 0.0))
	await _wait(1.1)
	check(player.overheated and not player.gear_controller.enabled, "laser hit applies overheat and locks higher gears")
	await _wait(6.2)
	check(not player.overheated and player.gear_controller.enabled, "gear lock clears after cooling")
	var beamer = world.debug_spawn_enemy("beamer", player.global_position + Vector3(0, 1.0, -25.0))
	check(beamer != null and beamer.visual_scale >= 3.0, "tall laser beamer spawns")
	var moth = world.debug_spawn_enemy("tracker", player.global_position + Vector3(0, 1.0, -45.0))
	moth._begin_blink()
	await _wait(0.55)
	check(moth.global_position.distance_to(player.global_position) < 24.0, "Signal Moth blink animation completes in front")
	await _clean_enemies()

	# Widened slash reach.
	await _reset(Vector3(0, 0.2, -100))
	var far_swarm = world.debug_spawn_enemy("swarm", player.camera_rig.global_position + Vector3(0, 0.2, -5.0))
	far_swarm.active = false
	far_swarm.velocity = Vector3.ZERO
	await _wait(0.05)
	var far_hp: float = far_swarm.health
	player.request_attack(false)
	await _wait(0.4)
	check(not is_instance_valid(far_swarm) or far_swarm.health < far_hp or far_swarm.dead, "wide slash reaches an enemy five metres away")
	await _clean_enemies()

	# Camera-precise movement and full-strength strafing.
	await _reset(Vector3(0, 0.2, -100))
	Input.action_press("move_forward")
	Input.action_press("move_right")
	await _wait(0.25)
	check(player.velocity.x > 3.5, "A/D strafe at full strength while W is held")
	Input.action_release("move_right")
	Input.action_release("move_forward")
	await _reset(Vector3(0, 0.2, -100))
	player.rotation.y = PI * 0.5
	Input.action_press("move_forward")
	await _wait(0.25)
	check(player.velocity.x < -3.0 and absf(player.velocity.z) < 2.0, "W follows the camera look direction exactly")
	Input.action_release("move_forward")

	# A stale S-release brake must not cancel lateral movement.
	await _reset(Vector3(0, 0.2, -100))
	player._begin_brake("s_test")
	Input.action_press("move_right")
	await _wait(0.22)
	check(player.velocity.x > 3.0, "A/D recovers movement after a brake")
	Input.action_release("move_right")

	# Grounded enemies and speed-scaled jump.
	await _reset(Vector3(0, 0.2, -100))
	var grounded_enemy = world.debug_spawn_enemy("swarm", player.global_position + Vector3(2.0, 6.0, -5.0))
	await _wait(0.9)
	check(grounded_enemy != null and grounded_enemy.global_position.y < 1.8, "tier 1 fights on the ground")
	await _clean_enemies()
	await _reset(Vector3(0, 0.2, -100))
	player.gear_controller.force_gear(6, "test")
	player.velocity = Vector3(0, 0, -70)
	player._try_jump()
	check(player.velocity.y > 13.0, "jump height scales with speed")

	# Holding attack while falling triggers a landing stomp.
	await _reset(Vector3(0, 0.2, -100))
	var stomp_target = world.debug_spawn_enemy("swarm", player.global_position + Vector3(0, 0.2, -4.0))
	Input.action_press("attack_light")
	player.global_position.y = 3.5
	await _wait(0.8)
	check(not is_instance_valid(stomp_target) or stomp_target.dead or stomp_target.health <= 0.0, "landing attack stomps the ground")
	Input.action_release("attack_light")
	await _clean_enemies()

	# Q / E body-throws.
	await _reset(Vector3(0, 0.2, -100))
	player._launch_player(1)
	await _wait(0.10)
	check(player.velocity.z < -5.0 and player.velocity.y > 4.0, "E throws the player along a forward arc")
	await _reset(Vector3(0, 0.2, -100))
	player._launch_player(-1)
	await _wait(0.10)
	check(player.velocity.z > 5.0 and player.velocity.y > 4.0, "Q throws the player along a backward arc")

	# Ctrl+LMB air-cut wave.
	await _reset(Vector3(0, 0.2, -100))
	var wave_target = world.debug_spawn_enemy("swarm", player.camera_rig.global_position + Vector3(0, 0.2, -9.0))
	wave_target.active = false
	wave_target.velocity = Vector3.ZERO
	await _wait(0.05)
	var wave_hp: float = wave_target.health
	player.cast_wave_slash()
	await _wait(0.65)
	check(not is_instance_valid(wave_target) or wave_target.health < wave_hp, "air-cut wave cleaves the enemies in front")
	await _clean_enemies()

	# Grapple an enemy, reel it in, and auto-slash.
	await _reset(Vector3(0, 0.2, -100))
	var grapple_target = world.debug_spawn_enemy("swarm", player.camera_rig.global_position + Vector3(0, 0.2, -8.0))
	await _wait(0.05)
	var grapple_hp: float = grapple_target.health
	player._activate_grapple()
	await _wait(0.14)
	check(grapple_target.grappled or grapple_target.dead, "grapple attaches to an enemy and reels it")
	await _wait(0.7)
	check(not is_instance_valid(grapple_target) or grapple_target.health < grapple_hp or grapple_target.dead, "grapple auto-slashes the reeled enemy")
	await _clean_enemies()

	# Ctrl+RMB freeze marks and execution.
	await _reset(Vector3(0, 0.2, -100))
	var frozen_target = world.debug_spawn_enemy("swarm", player.camera_rig.global_position + Vector3(0, 0.2, -4.5))
	frozen_target.active = false
	frozen_target.velocity = Vector3.ZERO
	var frozen_projectile := EnemyProjectile.new()
	world.add_child(frozen_projectile)
	frozen_projectile.global_position = player.camera_rig.global_position + Vector3(0, 0.2, -3.2)
	frozen_projectile.setup(player, Vector3.ZERO, 0.0, 1.0, Color("#ffb347"), "test")
	await _wait(0.05)
	player._start_time_freeze()
	await _wait(0.05)
	player.request_attack(false)
	await _wait(0.12)
	check(player.time_freeze_active and player._frozen_marks.size() > 0, "freeze marks a hit without killing")
	var only_enemies := true
	for marked in player._frozen_marks.values():
		if not is_instance_valid(marked) or not marked.is_in_group("enemies"):
			only_enemies = false
	check(only_enemies, "freeze never marks projectile colliders")
	if is_instance_valid(frozen_projectile):
		frozen_projectile.queue_free()
	check(frozen_target.health >= frozen_target.max_health - 0.01, "marked enemy survives the frozen cuts")
	player._finish_time_freeze()
	await _wait(0.55)
	check(not is_instance_valid(frozen_target) or frozen_target.dead, "unfreeze executes the marked enemy")
	check(get_tree().get_nodes_in_group("gore").size() > 0, "enemy death spawns ragdoll gore")
	await _wait(2.9)
	await _clean_enemies()

	# Wall impact tears away a gear.
	await _reset(Vector3(0, 0.4, -435))
	Input.action_press("move_forward")
	player.gear_controller.force_gear(2, "test")
	player.velocity = Vector3(0, 0, -35)
	await _wait(0.5)
	check(player.gear_controller.current_gear < 2 or player.health < player.max_health, "wall impact punishes high-speed contact")
	Input.action_release("move_forward")

	# Wall-run and wall-jump.
	await _reset(Vector3(52.3, 10.0, -200))
	Input.action_press("move_forward")
	player.gear_controller.force_gear(1, "test")
	player.velocity = Vector3(0, 0, -18)
	await _wait(0.15)
	check(player.wall_running, "wall-run attaches when airborne beside a wall at speed")
	var gear_before_wall_jump: int = player.gear_controller.current_gear
	player._jump_buffer = 0.14
	await _wait(0.08)
	check(not player.wall_running and player.velocity.y > 4.0, "wall jump kicks up and away")
	check(player.gear_controller.current_gear == gear_before_wall_jump, "wall jump preserves gear")
	Input.action_release("move_forward")

	# Slide + slide jump.
	await _reset(Vector3(0, 0.2, -100))
	Input.action_press("move_forward")
	player.gear_controller.force_gear(1, "test")
	player.velocity = Vector3(0, 0, -15)
	await _wait(0.08)
	player._toggle_slide()
	await _wait(0.08)
	check(player.sliding, "slide engages at gear speed")
	var gear_before_slide_jump: int = player.gear_controller.current_gear
	player._jump_buffer = 0.14
	await _wait(0.08)
	check(not player.sliding and player.velocity.y > 4.0, "slide jump launches from the slide")
	check(player.gear_controller.current_gear == gear_before_slide_jump, "slide jump preserves gear")
	Input.action_release("move_forward")

	# Parry.
	await _reset()
	var hunter = world.debug_spawn_enemy("hunter", player.camera_rig.global_position + Vector3(0, 0, -3))
	hunter.active = false
	hunter.velocity = Vector3.ZERO
	await _wait(0.05)
	player._start_parry()
	var hp_before_parry: float = player.health
	player.take_damage(20.0, hunter, true)
	await _wait(0.05)
	check(player.health == hp_before_parry, "parry negates a parryable hit")
	check(hunter.stun_timer > 0.0, "parry stuns the attacker")
	await _clean_enemies()

	# Shield: tier 1 / projectiles only.
	await _reset()
	player._invuln = 0.0
	player._activate_shield()
	var swarm = world.debug_spawn_enemy("swarm", player.camera_rig.global_position + Vector3(0, 0, -3))
	swarm.active = false
	var hp_before_shield: float = player.health
	player.take_damage(12.0, swarm, false)
	check(player.health == hp_before_shield, "shield absorbs tier 1 swarm damage")
	var hunter2 = world.debug_spawn_enemy("hunter", player.camera_rig.global_position + Vector3(0, 0, -3))
	hunter2.active = false
	player.take_damage(12.0, hunter2, false)
	check(player.health < hp_before_shield, "shield does not absorb tier 3 damage")
	await _clean_enemies()

	# Kinetic shockwave.
	await _reset()
	Input.action_press("move_forward")
	player.gear_controller.force_gear(2, "test")
	player.velocity = Vector3(0, 0, -22)
	await _wait(0.12)
	var target = world.debug_spawn_enemy("swarm", player.global_position + Vector3(0, 1.0, -4))
	target.active = false
	player._activate_shockwave()
	await _wait(0.05)
	check(not is_instance_valid(target) or target.dead, "kinetic shockwave clears nearby enemies")
	check(player.gear_controller.current_gear == 0, "kinetic shockwave drops the player to base")
	Input.action_release("move_forward")
	await _clean_enemies()

	# Grapple pivot.
	await _reset(Vector3(0, 0.2, -410))
	player.velocity = Vector3(0, 0, -20)
	player._grapple_cooldown = 0.0
	player._activate_grapple()
	await _wait(0.05)
	check(player._grapple_cooldown > 0.0, "grapple pivot enters cooldown")
	check(absf(player.velocity.x) > 4.0, "grapple pivot turns the velocity through 90 degrees")
	Input.action_release("move_forward")

	# Digital decoys.
	await _reset()
	var decoys_before := get_tree().get_nodes_in_group("decoy").size()
	player._on_shift_activated(1, "spam")
	await _wait(0.05)
	check(get_tree().get_nodes_in_group("decoy").size() > decoys_before, "gear shift leaves digital decoys")
	for d in get_tree().get_nodes_in_group("decoy"):
		d.queue_free()
	await _wait(0.05)

	# Flow state.
	await _reset(Vector3(52.2, 0.3, -200))
	await _wait(0.15)
	check(player._flow_bonus > 1.0, "flow state grants proximity speed bonus")

	# Phase dash.
	await _reset()
	Input.action_press("move_forward")
	player.gear_controller.force_gear(3, "test")
	player._cooldowns["phase"] = 0.0
	player._activate_phase_dash()
	check(player._phase_timer > 0.0, "phase dash activates at gear 3")
	await _wait(0.5)

	# Sonic barrier deletes a projectile.
	var projectile := EnemyProjectile.new()
	world.add_child(projectile)
	projectile.global_position = player.global_position + Vector3(0, 1.2, -6)
	projectile.setup(player, Vector3(0, 0, 0), 0.01, 1.0, Color("#ffb347"), "test")
	player._sonic_timer = 0.01
	await _wait(0.15)
	check(not is_instance_valid(projectile), "sonic barrier deletes nearby light projectiles")
	Input.action_release("move_forward")

	# Kinetic discharge from a manual G3 -> base downshift.
	await _reset()
	player.gear_controller.force_gear(3, "test")
	player._had_gear3 = true
	var beam_target = world.debug_spawn_enemy("swarm", player.camera_rig.global_position + Vector3(0, 0.2, -12))
	beam_target.active = false
	player.gear_controller.downshift("tap")
	player.gear_controller.downshift("tap")
	player.gear_controller.downshift("tap")
	await _wait(0.05)
	check(not is_instance_valid(beam_target) or beam_target.dead, "kinetic discharge clears the beam line")
	await _clean_enemies()

	# Overclock forcing a locked gear costs 85% health and applies one-hit.
	await _reset()
	Skills.unlocked["gear3"] = false
	Skills.unlocked["gear4"] = false
	Skills.unlocked["gear5"] = false
	Skills.unlocked["gear6"] = false
	player.health = 100.0
	player.gear_controller.force_gear(2, "test")
	player._cooldowns["overclock"] = 0.0
	player._activate_overclock()
	check(player.gear_controller.current_gear == 3, "overclock forces an unlocked-ineligible gear")
	check(player.health <= 20.0, "forced overclock sacrifices approximately 85% integrity")
	check(player.one_hit, "forced overclock applies one-hit override")
	Skills.unlocked["gear3"] = true
	Skills.unlocked["gear4"] = true
	Skills.unlocked["gear5"] = true
	Skills.unlocked["gear6"] = true
	await _reset()

	# Cinematic HUD isolation.
	world.hud.show_cinematic("TEST CAPTION", "test subtitle", 0.2)
	await _wait(0.05)
	check(not world.hud._gameplay_root.visible, "cinematic hides the gameplay HUD")
	world.hud.clear_cinematic()
	check(world.hud._gameplay_root.visible, "ending the cinematic restores the gameplay HUD")

	# Arena wave, boss, shutdown and portal.
	Input.action_release("move_forward")
	world.debug_enter_arena()
	await _wait(1.6)
	check(world.stage == "arena", "arena stage activates")
	check(world.get_hostile_count() > 0, "first wave spawns hostile enemies")
	world.debug_skip_waves()
	await _wait(0.2)
	world.spawn_boss()
	await _wait(0.2)
	check(world.boss != null and is_instance_valid(world.boss), "rootkit boss spawns")
	check(world.boss.health > 0.0, "rootkit boss has health")
	check(world.boss.move_speed >= 40.0, "rootkit boss keeps pace with the player")
	check(player.time_fracture_damage(world.boss) < world.boss.health, "time fracture cannot instant-kill the boss")
	world.boss.take_damage(9999.0, Vector3.FORWARD, player)
	await _wait(0.2)
	check(world.stage == "transition", "boss death starts the shutdown cinematic")
	world.debug_enter_shutdown_now()
	await _wait(0.3)
	check(world.stage == "shutdown", "shutdown escape stage activates")
	check(world._shutdown_wave != null, "shutdown wave exists")
	check(world._shutdown_wave.distance_to_player() > 80.0, "shutdown wave gives a real head start")
	check(world.player.global_position.z < -3000.0, "player is placed on the escape vector")
	var portal = world._portal
	check(portal != null, "escape portal exists")
	player.global_position = portal.global_position + Vector3(0, 0.2, 2.0)
	player.velocity = Vector3.ZERO
	await _wait(0.5)
	if world.stage != "complete":
		portal._on_body_entered(player)
		await _wait(0.2)
	check(world.stage == "complete", "reaching the portal completes the shutdown escape")
	check(main.state == 4, "ending screen opens after escape")

	print("--- %d checks, %d failures ---" % [checks, failures.size()])
	if failures.is_empty():
		print("FEATURE TEST: PASS")
	else:
		print("FEATURE TEST: FAIL")
		for f in failures:
			print("  - ", f)
	GameState.automation_mode = false
	GameState.reset_records()
	get_tree().quit(0 if failures.is_empty() else 1)
