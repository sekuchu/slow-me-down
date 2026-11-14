class_name GameWorld
extends Node3D
## Owns the playable run: level construction, enemy waves, the Warden encounter,
## and the shutdown escape. Presentation is routed through GameHUD; run outcomes
## are emitted to Main.

signal player_died(reason: String)
signal sequence_complete

const PLAYER_SCENE := preload("res://scenes/player.tscn")
const WAVE_COUNTS := {
	1: {"swarm": 24, "tracker": 0, "hunter": 0, "beamer": 0},
	2: {"swarm": 24, "tracker": 9, "hunter": 0, "beamer": 0},
	3: {"swarm": 18, "tracker": 9, "hunter": 6, "beamer": 2},
}

var main: Node
var hud: GameHUD
var player: PlayerController
var builder: LevelBuilder
var boss: RootkitBoss
var stage := "corridor"
var run_time := 0.0
var enemies: Array[EnemyBase] = []
var wave_active := false
var wave_index := 0

var _base_data: Dictionary = {}
var _escape_data: Dictionary = {}
var _escape_built := false
var _was_started := false
var _dead := false
var _pending_wave := 0
var _wave_gap := 0.0
var _last_safe_position := Vector3.ZERO
var _last_player_z := 0.0
var _safe_timer := 0.0
var _low_speed_time := 0.0
var _tutorial_flags: Dictionary = {}
var _transition_timer := 0.0
var _apparition: Node3D
var _apparition_mat: StandardMaterial3D
var _apparition_light: OmniLight3D
var _shutdown_wave: ShutdownWave
var _portal: EscapePortal
var _rng := RandomNumberGenerator.new()
var _boss_max := 950.0
var _shutdown_alarm := 0.0


func _ready() -> void:
	add_to_group("game_world")
	_rng.randomize()


func initialize(main_ref: Node, requested_stage: String) -> void:
	main = main_ref
	stage = requested_stage if requested_stage in ["corridor", "arena", "boss", "shutdown", "wave"] else "corridor"
	builder = LevelBuilder.new()
	builder.name = "Level"
	add_child(builder)
	run_time = GameState.run_time
	_tutorial_flags = {}

	if stage == "shutdown":
		builder.build_environment()
		_escape_data = builder.build_escape()
		_escape_built = true
		_portal = _escape_data["portal"]
		_portal.reached.connect(_on_escape_reached)
		_spawn_player(_escape_data["player_spawn"])
	elif stage == "wave":
		_base_data = builder.build_wave_arena()
		_spawn_player(_base_data["player_spawn"])
	else:
		_base_data = builder.build_base()
		var spawn := Vector3(GameState.START_POSITION)
		match stage:
			"arena":
				spawn = Vector3(0, 0.2, -66.0)
			"boss":
				spawn = Vector3(0, 0.2, -80.0)
			_:
				spawn = _base_data["player_spawn"]
		_spawn_player(spawn)
		builder.add_corridor_hazards(player)
		if _base_data.has("arena_trigger"):
			var trigger: Area3D = _base_data["arena_trigger"]
			trigger.body_entered.connect(_on_arena_trigger)
	_last_safe_position = player.global_position + Vector3(0, 0.2, 1.0)
	_last_player_z = player.global_position.z
	_connect_player()


func _spawn_player(pos: Vector3) -> void:
	player = PLAYER_SCENE.instantiate()
	add_child(player)
	player.global_position = pos
	player.rotation.y = 0.0


func _connect_player() -> void:
	player.died.connect(_on_player_died)
	player.fell_out_of_world.connect(_on_player_fell)


func start() -> void:
	if _was_started:
		return
	_was_started = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	match stage:
		"corridor":
			hud.set_objective("REACH THE CPU SOCKET")
			hud.show_banner("MOTHER'S PC // INFECTED", "You are inside. The rootkit is eating her files. Move.", SMDTheme.MAGENTA, 4.0)
			hud.show_hint("W RUN // S BRAKE // Q/E BODY-THROW // CTRL+LMB WAVE // CTRL+RMB FREEZE", 7.0)
			hud.set_wave("", -1)
			GameState.save_checkpoint("corridor", player.global_position, run_time)
			AudioDirector.play_music("game", 1.0)
		"arena":
			_begin_arena(true)
		"boss":
			_begin_boss(true)
		"wave":
			_begin_wave_mode()
		"shutdown":
			_begin_shutdown_run(true)

func _process(delta: float) -> void:
	if not _was_started or player == null or not is_instance_valid(player):
		return
	if player != null:
		var current_z := player.global_position.z
		var distance_moved := absf(current_z - _last_player_z)
		# A position fallback catches boosted jumps that skip the arena Area3D.
		# Ignore teleport-sized jumps so debug/test placement cannot force a
		# stage transition.
		if stage == "corridor" and player.alive and distance_moved < 8.0 \
				and _last_player_z > LevelBuilder.ARENA_START_Z - 0.5 \
				and current_z < LevelBuilder.ARENA_START_Z - 0.5 \
				and player.global_position.y > -4.0:
			_begin_arena(false)
		_last_player_z = current_z
	if not _dead and stage != "complete":
		run_time += delta
		GameState.run_time = run_time
	_update_safe_position(delta)
	if stage == "transition":
		_process_transition(delta)
		return
	if stage == "corridor":
		_process_tutorials()
	if stage == "arena" or stage == "boss" or stage == "wave":
		_update_enemy_aggression(delta)
	_process_pending_waves(delta)
	if stage == "shutdown":
		_process_shutdown(delta)
	_clean_enemy_list()


func _process_pending_waves(delta: float) -> void:
	if _pending_wave == 0:
		return
	_wave_gap -= delta
	if _wave_gap > 0.0:
		return
	var pending := _pending_wave
	_pending_wave = 0
	if pending == 4 and stage == "arena":
		spawn_boss()
	else:
		_start_wave(pending)


func _process_tutorials() -> void:
	if player == null or not is_instance_valid(player):
		return
	var z := player.global_position.z
	if not _tutorial_flags.has("gear") and z < 207.0:
		_tutorial_flags["gear"] = true
		hud.show_banner("MOMENTUM DRIVE", "Hold SHIFT + W. Mash either mouse button. Fill the yellow-to-red meter.", SMDTheme.CYAN, 3.2)
		hud.show_hint("MASH EITHER L / R // NO ALTERNATION // S BRAKES", 5.0)
	if not _tutorial_flags.has("slide") and z < 112.0:
		_tutorial_flags["slide"] = true
		hud.show_hint("LOW GATE AHEAD // PRESS C TO SLIDE  OR  STEER AROUND", 5.0)
	if not _tutorial_flags.has("wall") and z < 70.0:
		_tutorial_flags["wall"] = true
		hud.show_hint("JUMP NEAR A WALL TO WALL-RUN // SPACE TO KICK OFF", 5.0)
	if not _tutorial_flags.has("gate") and z < 34.0:
		_tutorial_flags["gate"] = true
		hud.show_hint("CORRUPTED BUS SIGNAL // PASS LEFT OR SLIDE THROUGH", 4.0)
	if not _tutorial_flags.has("gap") and z < -14.0:
		_tutorial_flags["gap"] = true
		hud.show_banner("30 METRE GAP", "Gear 6 is the bridge. Release W or tap S to brake, then commit.", SMDTheme.AMBER, 3.0)
		hud.show_hint("GEAR 6 THEN JUMP // DO NOT ENTER THE GAP SLOW", 6.0)


func _update_safe_position(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	_safe_timer -= delta
	if _safe_timer > 0.0:
		return
	_safe_timer = 0.45
	if not player.alive or player.global_position.y < -0.5:
		return
	if player.is_on_floor():
		_last_safe_position = player.global_position + Vector3(0, 0.3, 2.0)


func _update_enemy_aggression(delta: float) -> void:
	var speed := player.get_speed_ratio() * 58.0
	if player.current_gear == 0 and speed < 8.0:
		_low_speed_time += delta
	else:
		_low_speed_time = maxf(0.0, _low_speed_time - delta * 0.7)
	var aggression := 1.0 + clampf(_low_speed_time * 0.035, 0.0, 0.42)
	if stage == "wave":
		aggression += minf(float(wave_index - 1) * 0.025, 0.35)
	for e in enemies:
		if is_instance_valid(e):
			e.set_aggression(aggression)


func _on_arena_trigger(body: Node3D) -> void:
	if body != player or stage != "corridor":
		return
	_begin_arena(false)


func _begin_arena(from_checkpoint: bool) -> void:
	if stage == "arena" and wave_index > 0:
		return
	stage = "arena"
	wave_active = false
	wave_index = 0
	var arena_entry := Vector3(0, 0.2, -66.0)
	if not from_checkpoint:
		# Only nudge back to the entry line if the player is still near it. A
		# boosted/phase jump can land deep in the arena; never teleport them back.
		if player.global_position.z > -74.0:
			player.global_position = arena_entry
	_last_safe_position = player.global_position + Vector3(0, 0.3, 2.0)
	GameState.save_checkpoint("arena", player.global_position, run_time)
	hud.set_objective("CLEAR THE INFECTION SURGE")
	hud.show_banner("CPU SOCKET // 0x7F", "A 340 metre arena. Long acceleration. Nowhere to hide.", SMDTheme.CYAN, 3.2)
	hud.show_hint("G6 OPEN STRETCH // WALL-RUN THE MONOLITHS // S TO BRAKE", 6.0)
	AudioDirector.play_music("game", 1.0)
	_pending_wave = 1
	_wave_gap = 1.1
	wave_index = 0


func _safe_enemy_spawn(candidate: Vector3) -> Vector3:
	var pos := candidate
	for attempt in 14:
		if _spawn_point_clear(pos):
			return pos
		var angle := _rng.randf() * TAU
		var radius := _rng.randf_range(10.0, 24.0)
		pos = player.global_position + Vector3(cos(angle) * radius, _rng.randf_range(2.5, 6.0), sin(angle) * radius)
		pos.x = clampf(pos.x, -LevelBuilder.ARENA_HALF_X + 25.0, LevelBuilder.ARENA_HALF_X - 25.0)
		pos.z = clampf(pos.z, LevelBuilder.ARENA_END_Z + 28.0, LevelBuilder.ARENA_START_Z - 18.0)
	return candidate


func _spawn_point_clear(pos: Vector3) -> bool:
	if player == null or not is_instance_valid(player):
		return true
	var space := get_world_3d().direct_space_state
	var shape := SphereShape3D.new()
	shape.radius = 1.35
	var params := PhysicsShapeQueryParameters3D.new()
	params.shape = shape
	params.transform = Transform3D(Basis(), pos)
	params.collision_mask = 1
	params.collide_with_areas = false
	if not space.intersect_shape(params, 1).is_empty():
		return false
	var eye := player.global_position + Vector3(0, 1.2, 0)
	var query := PhysicsRayQueryParameters3D.create(eye, pos, 1)
	query.exclude = [player.get_rid()]
	query.collide_with_areas = false
	var hit := space.intersect_ray(query)
	if not hit.is_empty():
		var hit_pos: Vector3 = hit.get("position", pos)
		if eye.distance_to(hit_pos) < eye.distance_to(pos) - 1.5:
			return false
	return true


func _start_wave(index: int) -> void:
	if stage != "arena" and stage != "wave":
		return
	wave_index = index
	wave_active = true
	var data: Dictionary = _wave_mode_data(index) if stage == "wave" else WAVE_COUNTS.get(index, WAVE_COUNTS[1])
	var scale := 1.0 + float(index - 1) * 0.055 if stage == "wave" else 1.0
	var total_spawned := 0
	for kind in ["swarm", "tracker", "hunter", "beamer"]:
		var count := int(data.get(kind, 0))
		for i in count:
			total_spawned += 1
			var angle := TAU * (float(i) + 0.5) / maxf(float(count), 1.0) + _rng.randf_range(-0.22, 0.22)
			var radius := _rng.randf_range(36.0, 66.0)
			if kind != "swarm":
				radius = _rng.randf_range(55.0, 86.0)
			var pos: Vector3
			if stage == "wave":
				# Spawn in a forward arc so a new surge appears in front of the
				# player instead of silently clumping behind the camera.
				var forward := -player.camera_rig.global_basis.z
				forward.y = 0.0
				forward = forward.normalized()
				var aim := forward.rotated(Vector3.UP, _rng.randf_range(-1.05, 1.05))
				pos = player.global_position + aim * radius + Vector3(0, _rng.randf_range(2.0, 5.0), 0)
			else:
				pos = player.global_position + Vector3(cos(angle) * radius, _rng.randf_range(2.0, 5.0), sin(angle) * radius)
			if stage == "wave":
				var flat := Vector2(pos.x, pos.z)
				if flat.length() > 132.0:
					flat = flat.normalized() * 132.0
					pos.x = flat.x
					pos.z = flat.y
			else:
				pos.x = clampf(pos.x, -LevelBuilder.ARENA_HALF_X + 25.0, LevelBuilder.ARENA_HALF_X - 25.0)
				pos.z = clampf(pos.z, LevelBuilder.ARENA_END_Z + 28.0, LevelBuilder.ARENA_START_Z - 18.0)
			pos = _safe_enemy_spawn(pos)
			if stage == "wave":
				var flat_safe := Vector2(pos.x, pos.z)
				if flat_safe.length() > 132.0:
					flat_safe = flat_safe.normalized() * 132.0
					pos.x = flat_safe.x
					pos.z = flat_safe.y
			var enemy = debug_spawn_enemy(kind, pos)
			if enemy != null and stage == "wave":
				enemy.max_health *= scale
				enemy.health = enemy.max_health
				enemy.set_aggression(1.0 + minf(float(index - 1) * 0.025, 0.35))
	if stage == "wave":
		hud.set_objective("SURVIVE THE INFECTION // WAVE %02d" % index)
		hud.set_wave("WAVE %02d" % index, total_spawned)
		hud.show_banner("WAVE %02d" % index, "More of them. Keep them in front of you.", SMDTheme.RED, 2.2)
	else:
		var roman: String = ["I", "II", "III"][clampi(index - 1, 0, 2)]
		hud.set_objective("CLEAR INFECTION WAVE %s" % roman)
		hud.set_wave("INFECTION WAVE %s" % roman, enemies.size())
		hud.show_banner("INFECTION WAVE %s" % roman, "They adapt to speed. Do not give them a stationary target.", SMDTheme.MAGENTA, 2.6)
	AudioDirector.play_sfx("alarm", 0.0, 0.8)
	for e in enemies:
		if is_instance_valid(e):
			e.set_aggression(1.0 + clampf(_low_speed_time * 0.035, 0.0, 0.42))


func _begin_wave_mode() -> void:
	stage = "wave"
	wave_active = false
	wave_index = 0
	player.global_position = _base_data.get("player_spawn", Vector3(0, 0.2, 108.0))
	_last_safe_position = player.global_position + Vector3(0, 0.3, 2.0)
	GameState.save_checkpoint("wave", player.global_position, run_time)
	hud.set_objective("SURVIVE THE INFECTION")
	hud.show_banner("WAVE MODE // ENDLESS INFECTION", "Each surge is larger. Stay in the camera cone and keep cutting.", SMDTheme.RED, 3.4)
	hud.show_hint("Q/E BODY-THROW // CTRL+LMB WAVE // CTRL+RMB TIME FRACTURE", 7.0)
	hud.set_wave("WAVE 01", -1)
	_pending_wave = 1
	_wave_gap = 1.2


func _wave_mode_data(index: int) -> Dictionary:
	var swarm := mini(24 + (index - 1) * 4, 96)
	var tracker := clampi((index - 2) * 3, 0, 24)
	var hunter := clampi((index - 4) * 2, 0, 18)
	var beamer := clampi(index - 5, 0, 8)
	return {"swarm": swarm, "tracker": tracker, "hunter": hunter, "beamer": beamer}


func _on_enemy_died(enemy: EnemyBase) -> void:
	enemies.erase(enemy)
	GameState.kills += 1
	if enemy == boss:
		_on_boss_died()
		return
	if hud != null:
		if stage == "wave":
			hud.set_wave("WAVE %02d" % wave_index, _live_enemy_count())
		elif stage == "arena" and wave_index > 0:
			var roman: String = ["I", "II", "III"][clampi(wave_index - 1, 0, 2)]
			hud.set_wave("INFECTION WAVE %s" % roman, _live_enemy_count())
		elif stage == "boss":
			hud.set_wave("", -1)
	if wave_active and _live_enemy_count() == 0:
		wave_active = false
		_on_wave_cleared()


func _on_wave_cleared() -> void:
	if stage == "wave":
		var cleared := wave_index
		hud.show_banner("WAVE %02d CLEARED" % cleared, "The next surge is larger. Keep moving.", SMDTheme.GREEN, 1.8)
		AudioDirector.play_sfx("checkpoint", 0.0, 1.0)
		hud.set_objective("SURVIVE THE INFECTION // WAVE %02d" % (cleared + 1))
		_pending_wave = cleared + 1
		_wave_gap = 1.35
		return
	if stage != "arena":
		return
	var roman: String = ["I", "II", "III"][clampi(wave_index - 1, 0, 2)]
	hud.show_banner("WAVE %s CLEARED" % roman, "The infection regroups. Stay at speed.", SMDTheme.GREEN, 2.0)
	AudioDirector.play_sfx("checkpoint", 0.0, 1.0)
	if wave_index < 3:
		_pending_wave = wave_index + 1
		_wave_gap = 2.1
	else:
		_pending_wave = 4
		_wave_gap = 2.3
		hud.set_objective("ROOTKIT SIGNATURE DETECTED // BRACE")


func _begin_boss(from_checkpoint: bool) -> void:
	if stage == "boss" and boss != null and is_instance_valid(boss):
		return
	stage = "arena"
	spawn_boss()


func spawn_boss() -> void:
	if boss != null and is_instance_valid(boss):
		return
	if stage == "corridor":
		stage = "arena"
	if stage != "arena":
		return
	stage = "boss"
	wave_active = false
	_pending_wave = 0
	hud.set_objective("DELETE THE ROOTKIT WARDEN")
	hud.show_banner("ROOTKIT // WARDEN", "A mirror with better reflexes. Parry its dash. Punish the recovery.", SMDTheme.RED, 3.6)
	hud.show_hint("V PARRY // Q / E BODY-THROW // CTRL+LMB WAVE // CTRL+RMB FREEZE", 7.0)
	hud.set_wave("", -1)
	GameState.save_checkpoint("boss", Vector3(0, 0.2, -80.0), run_time)
	AudioDirector.play_music("boss", 1.2)
	boss = RootkitBoss.new()
	boss.player = player
	boss.arena_center = Vector3(0, 0, -300)
	add_child(boss)
	boss.global_position = Vector3(0, 6.0, -330)
	boss.enemy_died.connect(_on_enemy_died)
	boss.health_changed.connect(_on_boss_health_changed)
	boss.phase_changed.connect(_on_boss_phase_changed)
	_boss_max = boss.max_health
	hud.set_boss("ROOTKIT // WARDEN", boss.max_health)
	VFX.explosion(self, boss.global_position, SMDTheme.MAGENTA, 10.0)
	AudioDirector.play_sfx("boss_roar", 2.0, 0.8)
	_boss_intro_cutscene()


func _boss_intro_cutscene() -> void:
	if boss == null or not is_instance_valid(boss):
		return
	var b := boss
	b.active = false
	player.set_control_enabled(false)
	player.velocity = Vector3.ZERO
	player.cinematic_look_at(b.global_position)
	hud.show_cinematic("ROOTKIT // WARDEN", "It has been waiting inside the board. Cut it out.", 2.4)
	VFX.explosion(self, b.global_position, SMDTheme.RED, 8.0)
	await get_tree().create_timer(2.4).timeout
	if stage == "boss" and boss != null and is_instance_valid(boss):
		hud.clear_cinematic()
		player.set_control_enabled(true)
		boss.active = true
		hud.show_banner("ROOTKIT // WARDEN", "PREDICTIVE DASH // FAN // SHOCKWAVE", SMDTheme.RED, 2.4)


func _on_boss_health_changed(current: float, maximum: float) -> void:
	if boss != null and is_instance_valid(boss):
		hud.update_boss(current, maximum, boss.phase)


func _on_boss_phase_changed(phase: int) -> void:
	hud.update_boss(boss.health, _boss_max, phase)
	hud.show_banner("ROOTKIT PHASE %s" % ("I" if phase == 1 else "II"), "The arena is no longer on your side.", SMDTheme.RED, 2.2)
	AudioDirector.play_sfx("boss_roar", 1.0, 1.1)
	if boss != null and is_instance_valid(boss):
		player.cinematic_look_at(boss.global_position)
		VFX.explosion(self, boss.global_position, SMDTheme.RED, 10.0)
		VFX.ring_pulse(self, boss.global_position, SMDTheme.RED, 7.0, 0.6)
		player.camera_rig.add_trauma(0.35)
	# Second phase destabilises the arena with extra hazards.
	if builder != null:
		for i in 2:
			var vent := SteamVent.new()
			builder.add_child(vent)
			vent.global_position = Vector3(-95.0 + float(i) * 190.0, 0, -220.0 + float(i) * -160.0)
			vent.setup(player)


func _on_boss_died() -> void:
	var death_pos := Vector3(0, 6.0, -330)
	if boss != null and is_instance_valid(boss):
		death_pos = boss.global_position
		hud.hide_boss()
		hud.update_boss(0, _boss_max, 2)
		boss = null
	player.cinematic_look_at(death_pos)
	for i in 3:
		VFX.explosion(self, death_pos + Vector3(randf_range(-4, 4), randf_range(-2, 4), randf_range(-4, 4)), SMDTheme.RED, 9.0 + float(i) * 2.0)
	VFX.ring_pulse(self, death_pos, SMDTheme.RED, 14.0, 1.0)
	player.camera_rig.add_trauma(0.6)
	AudioDirector.play_sfx("boss_roar", 4.0, 0.6)
	AudioDirector.play_sfx("shutdown", 0.0, 0.55)
	hud.show_banner("ROOTKIT // PURGED", "Core collapse. The shutdown begins.", SMDTheme.RED, 2.0)
	begin_shutdown()


func begin_shutdown() -> void:
	if stage == "transition" or stage == "shutdown" or stage == "complete":
		return
	stage = "transition"
	_transition_timer = 4.4
	player.set_control_enabled(false)
	player.velocity = Vector3.ZERO
	for e in enemies:
		if is_instance_valid(e):
			e.active = false
			e.queue_free()
	enemies.clear()
	for p in get_tree().get_nodes_in_group("projectile"):
		if is_instance_valid(p):
			p.queue_free()
	hud.hide_boss()
	hud.set_wave("", -1)
	hud.set_objective("OUTRUN THE SHUTDOWN")
	hud.set_wave("REACH THE ESCAPE VECTOR", -1)
	hud.set_shutdown(0.0, false)
	hud.show_cinematic("MOTHER // REALITY LEAK", "She is at the computer. Her hand is on the power button.", 4.2)
	AudioDirector.play_sfx("shutdown", 3.0, 0.7)
	AudioDirector.play_music("boss", 0.8)
	_spawn_apparition()
	_prepare_escape()
	GameState.save_checkpoint("shutdown", _escape_data.get("player_spawn", Vector3.ZERO), run_time)


func _spawn_apparition() -> void:
	if _apparition != null:
		return
	_apparition = Node3D.new()
	_apparition.name = "MotherApparition"
	add_child(_apparition)
	_apparition.global_position = Vector3(0, 32, -410)
	_apparition_mat = StandardMaterial3D.new()
	_apparition_mat.albedo_color = Color(1.0, 0.86, 0.72, 0.14)
	_apparition_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_apparition_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_apparition_mat.emission_enabled = true
	_apparition_mat.emission = Color("#ffc59e")
	_apparition_mat.emission_energy_multiplier = 0.45
	_apparition_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_apparition_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_apparition_mat.disable_receive_shadows = true

	var head := MeshInstance3D.new()
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 7.5
	head_mesh.height = 18.0
	head_mesh.radial_segments = 32
	head_mesh.rings = 16
	head.mesh = head_mesh
	head.material_override = _apparition_mat
	head.position = Vector3(0, 17, 0)
	head.scale = Vector3(1.0, 1.15, 0.82)
	_apparition.add_child(head)
	# A face pulls the silhouette out of abstraction without losing the dreamlike material.
	var face_mat := StandardMaterial3D.new()
	face_mat.albedo_color = Color(0.10, 0.035, 0.025, 0.72)
	face_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	face_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	face_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for eye_x in [-2.25, 2.25]:
		var eye := MeshInstance3D.new()
		var eye_mesh := SphereMesh.new()
		eye_mesh.radius = 0.55
		eye_mesh.height = 0.55
		eye_mesh.radial_segments = 12
		eye_mesh.rings = 6
		eye.mesh = eye_mesh
		eye.material_override = face_mat
		eye.position = Vector3(float(eye_x), 19.0, 5.45)
		eye.scale = Vector3(1.0, 0.55, 0.22)
		_apparition.add_child(eye)
	var mouth := MeshInstance3D.new()
	var mouth_mesh := BoxMesh.new()
	mouth_mesh.size = Vector3(3.0, 0.16, 0.10)
	mouth.mesh = mouth_mesh
	mouth.material_override = face_mat
	mouth.position = Vector3(0, 13.6, 5.75)
	_apparition.add_child(mouth)
	var halo := MeshInstance3D.new()
	var halo_mesh := TorusMesh.new()
	halo_mesh.inner_radius = 9.4
	halo_mesh.outer_radius = 9.7
	halo_mesh.rings = 48
	halo_mesh.ring_segments = 4
	halo.mesh = halo_mesh
	halo.position = Vector3(0, 17, -3.5)
	halo.rotation_degrees.x = 90.0
	halo.material_override = VFX.emissive(Color("#ffd6b8"), 1.8, true)
	_apparition.add_child(halo)
	var shoulders := MeshInstance3D.new()
	var shoulders_mesh := CapsuleMesh.new()
	shoulders_mesh.radius = 11.0
	shoulders_mesh.height = 24.0
	shoulders.mesh = shoulders_mesh
	shoulders.material_override = _apparition_mat
	shoulders.rotation_degrees.z = 90.0
	shoulders.position = Vector3(0, 0, 2.0)
	shoulders.scale = Vector3(1.0, 1.0, 0.55)
	_apparition.add_child(shoulders)
	# A hand descending toward the machine.
	var arm := Node3D.new()
	arm.position = Vector3(15, 1, 3)
	arm.rotation_degrees = Vector3(18, 0, 34)
	_apparition.add_child(arm)
	var forearm := MeshInstance3D.new()
	var fore_mesh := CapsuleMesh.new()
	fore_mesh.radius = 2.6
	fore_mesh.height = 22.0
	forearm.mesh = fore_mesh
	forearm.material_override = _apparition_mat
	forearm.position = Vector3(0, -9, 0)
	arm.add_child(forearm)
	var palm := MeshInstance3D.new()
	var palm_mesh := SphereMesh.new()
	palm_mesh.radius = 3.4
	palm_mesh.height = 4.0
	palm.mesh = palm_mesh
	palm.material_override = _apparition_mat
	palm.position = Vector3(0, -21, 0)
	arm.add_child(palm)
	for i in 5:
		var finger := MeshInstance3D.new()
		var finger_mesh := CapsuleMesh.new()
		finger_mesh.radius = 0.65
		finger_mesh.height = 6.0 - absf(float(i) - 2.0) * 0.7
		finger.mesh = finger_mesh
		finger.material_override = _apparition_mat
		finger.position = Vector3(-2.1 + float(i) * 1.05, -24.5, 0)
		finger.rotation_degrees.z = -6.0 + float(i) * 3.0
		arm.add_child(finger)
	# The real-world power button, abstracted into a ring.
	var button := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 4.2
	torus.outer_radius = 4.6
	torus.rings = 48
	torus.ring_segments = 8
	button.mesh = torus
	button.material_override = VFX.emissive(Color("#ffb08d"), 2.2, true)
	button.position = Vector3(0, -10.0, 30.0)
	button.rotation_degrees.x = 90.0
	_apparition.add_child(button)
	var button_core := MeshInstance3D.new()
	var core := CylinderMesh.new()
	core.top_radius = 3.2
	core.bottom_radius = 3.2
	core.height = 0.25
	button_core.mesh = core
	button_core.material_override = VFX.emissive(Color("#ff3b5e"), 1.8, true)
	button_core.position = Vector3(0, -10.0, 30.0)
	button_core.rotation_degrees.x = 90.0
	_apparition.add_child(button_core)
	_apparition_light = OmniLight3D.new()
	_apparition_light.light_color = Color("#ffc49d")
	_apparition_light.light_energy = 5.0
	_apparition_light.omni_range = 140.0
	_apparition_light.position = Vector3(0, 55, -390)
	add_child(_apparition_light)
	_apparition.scale = Vector3(1.45, 1.45, 1.45)
	var tw := create_tween()
	tw.tween_property(_apparition, "scale", Vector3(2.0, 2.0, 2.0), 2.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	player.cinematic_look_at(_apparition.global_position + Vector3(0, 34, 0))


func _prepare_escape() -> void:
	if _escape_built:
		return
	_escape_data = builder.build_escape()
	_escape_built = true
	_portal = _escape_data.get("portal")
	if _portal != null:
		_portal.reached.connect(_on_escape_reached)


func _process_transition(delta: float) -> void:
	_transition_timer -= delta
	if _apparition != null and is_instance_valid(_apparition):
		_apparition.rotation.y += delta * 0.04
		if _apparition_mat != null:
			_apparition_mat.albedo_color.a = 0.11 + 0.05 * sin(Time.get_ticks_msec() * 0.0015)
		if _apparition_light != null:
			_apparition_light.light_energy = 1.4 + 0.7 * sin(Time.get_ticks_msec() * 0.002)
	if _transition_timer <= 0.0:
		_enter_shutdown()


func _enter_shutdown() -> void:
	if stage == "shutdown":
		return
	stage = "shutdown"
	if _apparition != null and is_instance_valid(_apparition):
		_apparition.queue_free()
		_apparition = null
	if _apparition_light != null and is_instance_valid(_apparition_light):
		_apparition_light.queue_free()
		_apparition_light = null
	hud.clear_cinematic()
	hud.clear_banner()
	hud.set_objective("OUTRUN THE SHUTDOWN")
	hud.set_wave("REACH THE ESCAPE VECTOR", -1)
	hud.show_hint("DO NOT SLOW DOWN // G6 OR DIE", 7.0)
	_player_to_escape_start()
	GameState.save_checkpoint("shutdown", _escape_data["player_spawn"], run_time)


func _begin_shutdown_run(from_checkpoint: bool) -> void:
	stage = "shutdown"
	_was_started = true
	if not _escape_built:
		_prepare_escape()
	hud.set_objective("OUTRUN THE SHUTDOWN")
	hud.set_wave("REACH THE ESCAPE VECTOR", -1)
	hud.show_banner("SHUTDOWN SEQUENCE", "The computer is powering down. The wave does not negotiate.", SMDTheme.RED, 4.0)
	hud.show_hint("DO NOT SLOW DOWN // G6 OR DIE", 6.0)
	hud.set_wave("", -1)
	hud.hide_boss()
	AudioDirector.play_music("boss", 0.8)
	if from_checkpoint:
		_player_to_escape_start()
	else:
		_player_to_escape_start()
	GameState.save_checkpoint("shutdown", _escape_data["player_spawn"], run_time)


func _player_to_escape_start() -> void:
	player.respawn(_escape_data["player_spawn"])
	player.rotation.y = 0.0
	player.reset_look()
	player.set_control_enabled(true)
	_last_safe_position = _escape_data["player_spawn"]
	if _shutdown_wave != null and is_instance_valid(_shutdown_wave):
		_shutdown_wave.queue_free()
		_shutdown_wave = null
	_shutdown_wave = ShutdownWave.new()
	add_child(_shutdown_wave)
	_shutdown_wave.setup(player, _escape_data["wave_start"])
	_shutdown_wave.caught.connect(_on_shutdown_caught)
	_shutdown_wave.activate()
	hud.set_shutdown(_shutdown_wave.distance_to_player(), true)
	_shutdown_alarm = 0.0
	if _portal != null and not _portal.reached.is_connected(_on_escape_reached):
		_portal.reached.connect(_on_escape_reached)


func _process_shutdown(delta: float) -> void:
	if _shutdown_wave == null or not is_instance_valid(_shutdown_wave):
		hud.set_shutdown(0.0, false)
		return
	var distance := _shutdown_wave.distance_to_player()
	hud.set_shutdown(distance, true)
	_shutdown_alarm -= delta
	if distance < 12.0 and _shutdown_alarm <= 0.0:
		_shutdown_alarm = 0.75
		AudioDirector.play_sfx("alarm", -6.0, 1.3)
		hud.ability_feedback("SHUTDOWN WAVE // %03dm" % int(maxf(distance, 0.0)))


func _on_shutdown_caught() -> void:
	if stage != "shutdown" or _dead:
		return
	player.set_control_enabled(false)
	hud.set_shutdown(0.0, false)
	AudioDirector.play_sfx("shutdown", 5.0, 0.6)
	player._die("SHUTDOWN WAVE")


func _on_escape_reached() -> void:
	if stage != "shutdown" or _dead:
		return
	stage = "complete"
	if _shutdown_wave != null and is_instance_valid(_shutdown_wave):
		_shutdown_wave.active = false
	player.set_control_enabled(false)
	player.velocity = Vector3.ZERO
	hud.set_shutdown(0.0, false)
	hud.show_banner("ESCAPE VECTOR REACHED", "The system holds. You are still inside it.", SMDTheme.CYAN, 3.0)
	AudioDirector.play_sfx("portal", 2.0, 1.0)
	GameState.save_checkpoint("complete", player.global_position, run_time)
	GameState.finish_run()
	AudioDirector.play_music("menu", 2.0)
	emit_signal("sequence_complete")


func _on_player_died(reason: String) -> void:
	if _dead or stage == "complete":
		return
	_dead = true
	if stage == "wave":
		GameState.record_wave_score(maxi(1, wave_index), GameState.kills, run_time)
	if _shutdown_wave != null and is_instance_valid(_shutdown_wave):
		_shutdown_wave.active = false
	for e in enemies:
		if is_instance_valid(e):
			e.active = false
	if boss != null and is_instance_valid(boss):
		boss.active = false
	GameState.record_death(reason)
	hud.set_shutdown(0.0, false)
	hud.set_wave("", -1)
	emit_signal("player_died", reason)


func _on_player_fell() -> void:
	if _dead or stage == "complete":
		return
	GameState.record_death("UNALLOCATED SECTOR")
	if stage == "shutdown":
		# Falling into a deallocated sector costs the entire escape attempt.
		hud.show_banner("SIGNAL LOST", "Shutdown reclaimed you. Restarting the escape vector.", SMDTheme.RED, 2.6)
		_player_to_escape_start()
		player.health = player.max_health
		player.health_changed.emit(player.health, player.max_health)
		GameState.save_checkpoint("shutdown", _escape_data["player_spawn"], run_time)
		return
	var respawn_pos := _last_safe_position
	if respawn_pos == Vector3.ZERO:
		respawn_pos = _base_data.get("player_spawn", Vector3(0, 0.5, 43))
	player.respawn(respawn_pos)
	player.health = maxf(35.0, player.max_health * 0.42)
	player.health_changed.emit(player.health, player.max_health)
	hud.show_banner("SIGNAL RESTORED", "Recovered at the last stable sector. Integrity reduced.", SMDTheme.AMBER, 2.5)
	hud.set_shutdown(0.0, false)


func _clean_enemy_list() -> void:
	var kept: Array[EnemyBase] = []
	for e in enemies:
		if is_instance_valid(e) and not e.dead:
			kept.append(e)
	enemies = kept


func _live_enemy_count() -> int:
	var count := 0
	for e in enemies:
		if is_instance_valid(e) and not e.dead:
			count += 1
	return count


func get_hostile_count() -> int:
	var count := _live_enemy_count()
	if boss != null and is_instance_valid(boss) and not boss.dead:
		count += 1
	return count


func get_run_time() -> float:
	return run_time


func get_stage() -> String:
	return stage


func spawn_boss_adds(_boss_ref: RootkitBoss) -> void:
	if stage != "boss":
		return
	hud.show_banner("ROOTKIT SPAWN", "The infection is copying itself.", SMDTheme.MAGENTA, 1.6)
	for i in 3:
		var angle := TAU * float(i) / 3.0
		debug_spawn_enemy("swarm", boss.global_position + Vector3(cos(angle) * 6.0, -1.0, sin(angle) * 6.0))
	debug_spawn_enemy("tracker", boss.global_position + Vector3(8, 3, 8))


func debug_spawn_enemy(kind: String, pos: Vector3) -> EnemyBase:
	var e: EnemyBase
	match kind:
		"tracker":
			e = TrackerEnemy.new()
		"hunter":
			e = HunterEnemy.new()
		"beamer":
			e = BeamerEnemy.new()
		_:
			e = SwarmEnemy.new()
	e.player = player
	e.aggression = 1.0 + clampf(_low_speed_time * 0.035, 0.0, 0.42)
	add_child(e)
	e.global_position = pos
	e.enemy_died.connect(_on_enemy_died)
	enemies.append(e)
	VFX.decoy_burst(self, pos, e.color)
	return e


func debug_enter_arena() -> void:
	_begin_arena(false)


func debug_spawn_boss() -> void:
	if stage == "corridor":
		stage = "arena"
	spawn_boss()


func debug_start_shutdown() -> void:
	begin_shutdown()
	_transition_timer = 0.0
	_enter_shutdown()


func debug_enter_shutdown_now() -> void:
	if stage == "transition":
		_transition_timer = 0.0
		_enter_shutdown()
	elif stage == "shutdown":
		hud.clear_cinematic()
		hud.clear_banner()


func debug_teleport(pos: Vector3) -> void:
	player.global_position = pos


func debug_skip_waves() -> void:
	for e in enemies.duplicate():
		if is_instance_valid(e):
			e._die()
	enemies.clear()
	wave_active = false
	_pending_wave = 0

