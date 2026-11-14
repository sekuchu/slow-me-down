class_name PlayerController
extends CharacterBody3D
## First-person momentum controller. The gear controller owns the rhythm; this
## script turns gear state into movement, collision consequences, traversal,
## sword combat, and the ten movement skills.

signal health_changed(current: float, maximum: float)
signal gear_changed(gear: int)
signal shift_activated(gear: int, source: String)
signal shift_failed(reason: String)
signal downshifted(gear: int, source: String)
signal damage_taken(amount: float)
signal parry_success
signal one_hit_changed(active: bool)
signal hit_confirmed(kind: String)
signal died(reason: String)
signal fell_out_of_world
signal wallrun_changed(active: bool)
signal slide_changed(active: bool)
signal ability_feedback(text: String)
signal attack_started(kind: String, combo: int)

enum AttackKind { NONE, LIGHT, HEAVY }

const WALK_SPEED := 8.5
const GEAR_SPEEDS := [18.0, 28.0, 40.0, 52.0, 66.0, 82.0]
const GEAR_ACCEL := [0.0, 30.0, 32.0, 34.0, 24.0, 22.0, 20.0]
const BRAKE_DECEL := 120.0
const RELEASE_DRAG := 82.0
const REVERSE_SPEED := 5.2
const REVERSE_ACCEL := 32.0
const JUMP_VELOCITY := 9.2
const DOUBLE_JUMP_VELOCITY := 8.4
const WALL_JUMP_UP := 8.6
const WALL_JUMP_OUT := 8.0
const GRAVITY := 25.0
const COYOTE_TIME := 0.12
const JUMP_BUFFER_TIME := 0.14
const WALL_RUN_TIME := 1.7
const SLIDE_MAX_TIME := 1.55
const SLIDE_HEIGHT := 0.92
const ATTACK_DURATIONS := [0.0, 0.22, 0.24, 0.30]
const ATTACK_DAMAGE := [0.0, 30.0, 36.0, 46.0]
const HEAVY_DURATION := 0.72
const HEAVY_DAMAGE := 80.0
const THROW_COOLDOWN := 2.8
const THROW_RANGE := 48.0
const THROW_CONE_DOT := 0.82
const LAUNCH_COOLDOWN := 0.55
const WAVE_COOLDOWN := 0.85
const FREEZE_DURATION := 3.2
const FREEZE_COOLDOWN := 10.0
const COOLDOWN_MAX := {
	"shield": 5.0,
	"grapple": 5.5,
	"phase": 4.5,
	"overclock": 13.0,
	"parry": 0.42,
}

@onready var head: Node3D = $Head
@onready var camera_rig: PlayerCamera = $Head/Camera
@onready var sword: PlayerSword = $Head/Camera/Weapon
@onready var gear_controller: GearController = $GearController
@onready var collider: CollisionShape3D = $Collision

var max_health := 160.0
var health := 160.0
var alive := true
var active := true
var movement_enabled := true
var current_gear := 0
var gravity_enabled := true

var _pitch := 0.0
var _jump_buffer := 0.0
var _coyote := 0.0
var _air_jumps_used := 0
var _wall_cooldown := 0.0
var _slide_cooldown := 0.0
var _wall_impact_cooldown := 0.0
var _invuln := 0.0
var _fall_reported := false
var _wall_jump_lock := 0.0

var sliding := false
var slide_timer := 0.0
var wall_running := false
var wall_run_timer := 0.0
var wall_normal := Vector3.ZERO
var wall_side := 1.0
var wall_dir := Vector3.ZERO
var _normal_shape: CapsuleShape3D
var _slide_shape: CapsuleShape3D
var _camera_slide_offset := 0.0

var attack_kind := AttackKind.NONE
var attack_timer := 0.0
var attack_duration := 0.0
var attack_damage := 0.0
var attack_hit_start := 0.0
var attack_hit_end := 0.0
var attack_combo := 0
var _attack_hit_targets: Dictionary = {}
var _queued_attack := 0
var _combo_reset := 0.0
var _last_attack_was_light := false
var _attack_gear := 0

var _parry_timer := 0.0
var _parry_cooldown := 0.0
var parry_active := false
var _shield_timer := 0.0
var _phase_timer := 0.0
var _phase_damage_id := 0
var _sonic_timer := 0.0
var _grapple_cooldown := 0.0
var _shockwave_cooldown := 0.0
var _discharge_ready := false
var _had_gear3 := false
var one_hit := false
var invulnerable := false
var _overclock_active := false
var _flow_bonus := 1.0
var _boost_timer := 0.0
var _boost_amount := 1.0
var _cooldowns: Dictionary = {}
var _shield_mesh: MeshInstance3D
var _shield_material: ShaderMaterial
var _strafe := 0.0
var _current_speed := 0.0
var _target_enemy: Node3D
var _target_check := 0.0
var _stun_timer := 0.0
var _brake_timer := 0.0
var braking := false
var reversing := false
var _brake_feedback_shown := false
var _throw_cooldown := 0.0
var _launch_cooldown := 0.0
var _wave_cooldown := 0.0
var time_freeze_active := false
var _freeze_timer := 0.0
var _freeze_cooldown := 0.0
var _frozen_marks: Dictionary = {}
var _freeze_cutscene := false
var _grapple_target: Node3D
var _grapple_auto_timer := 0.0
var _stomp_armed := false
var overheated := false
var _overheat_timer := 0.0
var _rng := RandomNumberGenerator.new()
var _last_grounded := true


func _ready() -> void:
	_rng.randomize()
	add_to_group("player")
	_normal_shape = collider.shape.duplicate()
	_slide_shape = _normal_shape.duplicate()
	_slide_shape.height = SLIDE_HEIGHT
	for key in COOLDOWN_MAX.keys():
		_cooldowns[key] = 0.0
	gear_controller.gear_changed.connect(_on_gear_changed)
	gear_controller.shift_activated.connect(_on_shift_activated)
	gear_controller.shift_failed.connect(_on_shift_failed)
	gear_controller.downshifted.connect(_on_downshifted)
	gear_controller.shift_sequence_changed.connect(_on_sequence_changed)
	_build_shield()
	health_changed.emit(health, max_health)
	one_hit_changed.emit(false)


func _build_shield() -> void:
	_shield_mesh = MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(2.5, 1.5)
	_shield_mesh.mesh = quad
	_shield_material = ShaderMaterial.new()
	_shield_material.shader = load("res://assets/shaders/shield.gdshader")
	_shield_mesh.material_override = _shield_material
	_shield_mesh.position = Vector3(0, -0.12, -1.55)
	_shield_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shield_mesh.visible = false
	camera_rig.add_child(_shield_mesh)


func _unhandled_input(event: InputEvent) -> void:
	if not _accepts_input():
		return
	if event is InputEventMouseMotion:
		_apply_look(event.relative)
		get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("gear_shift"):
		gear_controller.press_shift()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_released("gear_shift"):
		gear_controller.release_shift()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_released("move_forward"):
		_begin_brake("w_released")
	if event.is_action_pressed("move_back"):
		_begin_brake("brake")

	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT or event.button_index == MOUSE_BUTTON_RIGHT:
			var ctrl := Input.is_key_pressed(KEY_CTRL)
			if gear_controller.shift_held:
				gear_controller.handle_click(1 if event.button_index == MOUSE_BUTTON_LEFT else 2)
			elif ctrl and event.button_index == MOUSE_BUTTON_LEFT:
				cast_wave_slash()
			elif ctrl and event.button_index == MOUSE_BUTTON_RIGHT:
				_start_time_freeze()
			elif event.button_index == MOUSE_BUTTON_LEFT:
				request_attack(false)
			else:
				throw_bomb()
			get_viewport().set_input_as_handled()
			return

	if event is InputEventJoypadButton and event.pressed and gear_controller.shift_held:
		if event.button_index == JOY_BUTTON_X:
			gear_controller.handle_click(1)
			get_viewport().set_input_as_handled()
			return
		elif event.button_index == JOY_BUTTON_Y:
			gear_controller.handle_click(2)
			get_viewport().set_input_as_handled()
			return

	if event.is_action_pressed("attack_light") and not gear_controller.shift_held:
		request_attack(false)
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("throw_bomb") and not gear_controller.shift_held:
		throw_bomb()
		get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("jump"):
		if Input.is_action_pressed("move_back") and Skills.is_unlocked("kinetic_shockwave"):
			_activate_shockwave()
		else:
			_jump_buffer = JUMP_BUFFER_TIME
		get_viewport().set_input_as_handled()
		return
	if event.is_action_released("jump"):
		if velocity.y > 2.0:
			velocity.y *= 0.56
		return
	if event.is_action_pressed("slide"):
		_toggle_slide()
		return
	if event.is_action_pressed("parry"):
		_start_parry()
		return
	if event.is_action_pressed("shield_charge"):
		_activate_shield()
		return
	if event.is_action_pressed("overclock"):
		_activate_overclock()
		return
	if event.is_action_pressed("phase_dash"):
		_activate_phase_dash()
		return
	if event.is_action_pressed("launch_forward"):
		_launch_player(1)
		return
	if event.is_action_pressed("launch_back"):
		_launch_player(-1)
		return
	if event.is_action_pressed("grapple"):
		_activate_grapple()
		return


func _accepts_input() -> bool:
	if not active or not alive or not movement_enabled or _stun_timer > 0.0:
		return false
	if get_tree().paused:
		return false
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		return true
	return GameState.automation_mode


func _apply_look(relative: Vector2) -> void:
	var sens := 0.00215 * float(GameState.settings.get("mouse_sensitivity", 1.0))
	sens *= 1.0 - 0.12 * clampf(float(current_gear) / 3.0, 0.0, 1.0)
	rotate_y(-relative.x * sens)
	var invert := bool(GameState.settings.get("invert_y", false))
	var dy := relative.y * (1.0 if invert else -1.0)
	_pitch = clampf(_pitch + dy * sens, -1.42, 1.30)
	head.rotation.x = _pitch


func _physics_process(delta: float) -> void:
	_tick_timers(delta)
	_tick_abilities(delta)
	_tick_combat(delta)

	if not active:
		return
	if not alive:
		velocity.x = move_toward(velocity.x, 0.0, 14.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 14.0 * delta)
		velocity.y -= GRAVITY * delta
		move_and_slide()
		return
	if _stun_timer > 0.0:
		_stun_timer -= delta
		reversing = false
		velocity.x = move_toward(velocity.x, 0.0, 28.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 28.0 * delta)
		velocity.y -= GRAVITY * delta
		move_and_slide()
		_current_speed = Vector2(velocity.x, velocity.z).length()
		camera_rig.update_effects(delta, _current_speed, current_gear, is_on_floor(), sliding, wall_running, wall_side, 0.0)
		AudioDirector.set_speed(current_gear, _current_speed)
		return

	if movement_enabled:
		_read_gamepad_look(delta)
	var input2 := Vector2.ZERO
	if movement_enabled:
		input2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	_strafe = input2.x
	var attack_held := Input.is_action_pressed("attack_light")
	if not is_on_floor() and attack_held and velocity.y < 3.0:
		_stomp_armed = true
	elif is_on_floor() and not attack_held:
		_stomp_armed = false
	var forward_held := Input.is_action_pressed("move_forward")
	var back_held := Input.is_action_pressed("move_back")
	if (forward_held or absf(input2.x) > 0.15) and not back_held:
		# Any deliberate travel input cancels a stale release brake. A/D must be
		# able to recover from an S tap just as W can.
		_brake_timer = 0.0
	if movement_enabled and back_held:
		_begin_brake("brake")
	elif movement_enabled and current_gear > 0 and not forward_held:
		_begin_brake("w_released")
	braking = movement_enabled and (back_held or _brake_timer > 0.0)
	reversing = false
	if not braking:
		_brake_feedback_shown = false

	var pre_velocity := velocity
	var pre_speed := Vector2(velocity.x, velocity.z).length()

	_update_flow_state()
	if wall_running:
		if braking:
			_stop_wallrun(false)
			_update_brake(delta)
		else:
			_update_wallrun(delta, input2)
	elif sliding:
		if braking:
			_update_brake(delta)
		else:
			_update_slide(delta, input2)
	else:
		if braking:
			_update_brake(delta)
		else:
			_update_ground_or_air(delta, input2)

	if not wall_running:
		if is_on_floor():
			_coyote = COYOTE_TIME
			_air_jumps_used = 0
		else:
			_coyote = maxf(0.0, _coyote - delta)
			velocity.y -= GRAVITY * delta
			velocity.y = maxf(velocity.y, -58.0)
	else:
		_coyote = COYOTE_TIME

	if _jump_buffer > 0.0 and not wall_running:
		_try_jump()
	_jump_buffer = maxf(0.0, _jump_buffer - delta)

	if not wall_running and not is_on_floor():
		_try_start_wallrun(pre_speed)

	move_and_slide()
	_after_move(pre_velocity, pre_speed)
	_current_speed = Vector2(velocity.x, velocity.z).length()
	camera_rig.update_effects(delta, _current_speed, current_gear, is_on_floor(), sliding, wall_running, wall_side, _strafe)
	AudioDirector.set_speed(current_gear, _current_speed)
	_target_check -= delta
	if _target_check <= 0.0:
		_target_check = 0.08
		_target_enemy = _raycast_enemy()


func _tick_timers(delta: float) -> void:
	_wall_cooldown = maxf(0.0, _wall_cooldown - delta)
	_wall_jump_lock = maxf(0.0, _wall_jump_lock - delta)
	_slide_cooldown = maxf(0.0, _slide_cooldown - delta)
	_wall_impact_cooldown = maxf(0.0, _wall_impact_cooldown - delta)
	_invuln = maxf(0.0, _invuln - delta)
	_brake_timer = maxf(0.0, _brake_timer - delta)
	_boost_timer = maxf(0.0, _boost_timer - delta)
	_combo_reset = maxf(0.0, _combo_reset - delta)
	_parry_cooldown = maxf(0.0, _parry_cooldown - delta)
	_throw_cooldown = maxf(0.0, _throw_cooldown - delta)
	_launch_cooldown = maxf(0.0, _launch_cooldown - delta)
	_wave_cooldown = maxf(0.0, _wave_cooldown - delta)
	_freeze_cooldown = maxf(0.0, _freeze_cooldown - delta)
	if _overheat_timer > 0.0:
		_overheat_timer = maxf(0.0, _overheat_timer - delta)
		if _overheat_timer <= 0.0 and overheated:
			overheated = false
			gear_controller.enabled = true
			ability_feedback.emit("COOLANT // GEARS ONLINE")
	if _grapple_target != null:
		if not is_instance_valid(_grapple_target) or _grapple_target.get("dead") == true:
			_grapple_target = null
			_grapple_auto_timer = 0.0
		else:
			_grapple_auto_timer -= delta
			if _grapple_auto_timer <= 0.0:
				var target := _grapple_target
				_grapple_target = null
				if is_instance_valid(target):
					target.set("grappled", false)
					if global_position.distance_to(target.global_position) < 7.5:
						if attack_kind == AttackKind.NONE:
							_start_attack(false)
						else:
							request_attack(false)
						ability_feedback.emit("GRAPPLE // AUTO-SLASH")
	if time_freeze_active:
		_freeze_timer -= delta
		if _freeze_timer <= 0.0:
			_finish_time_freeze()
	_grapple_cooldown = maxf(0.0, _grapple_cooldown - delta)
	_shockwave_cooldown = maxf(0.0, _shockwave_cooldown - delta)
	for key in _cooldowns.keys():
		_cooldowns[key] = maxf(0.0, _cooldowns[key] - delta)


func _begin_brake(source: String) -> void:
	if current_gear > 0:
		gear_controller.reset_to_base(source)
	if sliding:
		_try_stop_slide()
	if wall_running:
		_stop_wallrun(false)
	_brake_timer = maxf(_brake_timer, 0.85)
	if not _brake_feedback_shown:
		_brake_feedback_shown = true
		ability_feedback.emit("S // BRAKE // REVERSE WHEN SLOW" if Input.is_action_pressed("move_back") else "BRAKE // S TO STOP")


func _update_brake(delta: float) -> void:
	var back_held := Input.is_action_pressed("move_back")
	var forward_held := Input.is_action_pressed("move_forward")
	var camera_forward := -camera_rig.global_basis.z
	camera_forward.y = 0.0
	if camera_forward.length_squared() < 0.001:
		camera_forward = Vector3.FORWARD
	camera_forward = camera_forward.normalized()
	var camera_right := camera_rig.global_basis.x
	camera_right.y = 0.0
	camera_right = camera_right.normalized()
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	var forward_speed := horizontal.dot(camera_forward)

	# Holding S while stationary backs the player up along the look direction.
	# While still carrying forward speed (or holding W as well) S remains a brake.
	if back_held and not forward_held and is_on_floor() and not sliding and not wall_running and forward_speed < 0.5:
		var steer := camera_right * Input.get_axis("move_left", "move_right") * 0.32
		var target := (-camera_forward + steer).normalized() * REVERSE_SPEED
		horizontal = horizontal.move_toward(target, REVERSE_ACCEL * delta)
		reversing = horizontal.dot(-camera_forward) > 0.55 and horizontal.length() > 0.5
		velocity.x = horizontal.x
		velocity.z = horizontal.z
		return

	var decel := BRAKE_DECEL if back_held else RELEASE_DRAG
	horizontal = horizontal.move_toward(Vector3.ZERO, decel * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z
	reversing = false


func _read_gamepad_look(delta: float) -> void:
	var look := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	if look.length_squared() < 0.02:
		return
	var sens := 2.25 * float(GameState.settings.get("mouse_sensitivity", 1.0))
	sens *= 1.0 - 0.12 * clampf(float(current_gear) / 3.0, 0.0, 1.0)
	rotate_y(-look.x * sens * delta)
	var invert := bool(GameState.settings.get("invert_y", false))
	_pitch = clampf(_pitch + look.y * sens * delta * (1.0 if invert else -1.0), -1.42, 1.30)
	head.rotation.x = _pitch


func _update_flow_state() -> void:
	_flow_bonus = 1.0
	if not Skills.is_unlocked("flow_state"):
		return
	if _boost_timer > 0.0:
		_flow_bonus = _boost_amount
		return
	var near_wall := false
	var space := get_world_3d().direct_space_state
	for side in [-1, 1]:
		var query := PhysicsRayQueryParameters3D.create(
			global_position + Vector3(0, 1.0, 0),
			global_position + Vector3(0, 1.0, 0) + camera_rig.global_basis.x * float(side) * 1.7,
			1
		)
		query.exclude = [get_rid()]
		near_wall = near_wall or not space.intersect_ray(query).is_empty()
	var near_enemy := false
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e) and global_position.distance_squared_to(e.global_position) < 16.0:
			near_enemy = true
			break
	if near_wall or near_enemy:
		_boost_timer = 0.35
		_boost_amount = 1.075
		_flow_bonus = _boost_amount


func _update_ground_or_air(delta: float, input2: Vector2) -> void:
	var camera_forward := -camera_rig.global_basis.z
	camera_forward.y = 0.0
	camera_forward = camera_forward.normalized()
	var camera_right := camera_rig.global_basis.x
	camera_right.y = 0.0
	camera_right = camera_right.normalized()
	# Full-strength strafe. A/D are not a gentle suggestion; W+A moves at full
	# speed along the diagonal, and camera rotation immediately reorients travel.
	var forward_input := maxf(0.0, -input2.y)
	var wish := camera_forward * forward_input + camera_right * input2.x
	wish.y = 0.0
	if wish.length_squared() > 0.001:
		wish = wish.normalized()

	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	var speed := horizontal.length()

	if current_gear > 0:
		var target_speed: float = GEAR_SPEEDS[current_gear - 1] * _flow_bonus
		target_speed *= 1.0 + (0.08 if _phase_timer > 0.0 else 0.0)
		if _boost_timer > 0.0:
			target_speed *= 1.03
		if speed < target_speed:
			speed = move_toward(speed, target_speed, GEAR_ACCEL[current_gear] * delta)
		else:
			speed = move_toward(speed, target_speed, 26.0 * delta)
		var desired_dir := wish
		if desired_dir.length_squared() < 0.01:
			desired_dir = camera_forward
		var desired_velocity := desired_dir * speed
		if is_on_floor():
			# Ground travel is camera-exact: no turn radius, no ice.
			horizontal = desired_velocity
		else:
			horizontal = horizontal.move_toward(desired_velocity, 260.0 * delta)
		velocity.x = horizontal.x
		velocity.z = horizontal.z
		return

	# Base run: tight acceleration/friction and full-strength strafing.
	var target := wish * WALK_SPEED
	if wish.length_squared() < 0.001:
		var friction := 160.0 if is_on_floor() else 4.0
		horizontal = horizontal.move_toward(Vector3.ZERO, friction * delta)
	else:
		var accel := 180.0 if is_on_floor() else 34.0
		horizontal = horizontal.move_toward(target, accel * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z


func _try_start_wallrun(pre_speed: float) -> void:
	if wall_running or sliding or _wall_cooldown > 0.0 or _wall_jump_lock > 0.0:
		return
	if pre_speed < 9.0 or is_on_floor():
		return
	var found := _find_wall()
	if found.is_empty():
		return
	_start_wallrun(found["normal"], found["side"])


func _find_wall() -> Dictionary:
	var space := get_world_3d().direct_space_state
	var origin := global_position + Vector3(0, 1.05, 0)
	for side in [-1, 1]:
		var dir := camera_rig.global_basis.x * float(side)
		dir.y = 0.0
		dir = dir.normalized()
		var query := PhysicsRayQueryParameters3D.create(origin, origin + dir * 0.78, 1)
		query.exclude = [get_rid()]
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			continue
		var normal: Vector3 = hit.get("normal", Vector3.UP)
		if absf(normal.y) > 0.34:
			continue
		if normal.dot(dir) > -0.55:
			continue
		return {"normal": normal, "side": float(side), "point": hit.get("position")}
	return {}


func _start_wallrun(normal: Vector3, side: float) -> void:
	wall_running = true
	wall_normal = normal.normalized()
	wall_side = side
	wall_run_timer = WALL_RUN_TIME
	var along := Vector3.UP.cross(wall_normal).normalized()
	if along.dot(Vector3(velocity.x, 0, velocity.z)) < 0.0:
		along = -along
	wall_dir = along
	_air_jumps_used = 0
	velocity.y = maxf(velocity.y, 0.0) * 0.25
	wallrun_changed.emit(true)
	ability_feedback.emit("WALL-RUN // SPACE TO KICK OFF")
	AudioDirector.play_sfx("ui_click", -6.0, 0.55)
	VFX.spark_burst(get_parent(), global_position + Vector3(0, 0.9, 0) - wall_normal * 0.4, SMDTheme.CYAN, 8, 3.0)


func _update_wallrun(delta: float, input2: Vector2) -> void:
	wall_run_timer -= delta
	if wall_run_timer <= 0.0 or is_on_floor():
		_stop_wallrun(false)
		return
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(
		global_position + Vector3(0, 1.0, 0),
		global_position + Vector3(0, 1.0, 0) - wall_normal * 1.0,
		1
	)
	query.exclude = [get_rid()]
	if space.intersect_ray(query).is_empty():
		_stop_wallrun(false)
		return

	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	var speed := maxf(horizontal.length(), 9.5)
	if current_gear > 0:
		var target: float = GEAR_SPEEDS[current_gear - 1] * 0.98
		if speed < target:
			speed = move_toward(speed, target, 38.0 * delta)
		elif speed > target:
			speed = move_toward(speed, target, 12.0 * delta)
	else:
		speed = move_toward(speed, 9.5, 8.0 * delta)
	speed *= _flow_bonus
	velocity.x = wall_dir.x * speed
	velocity.z = wall_dir.z * speed
	velocity.y = move_toward(velocity.y, -1.6, delta * 16.0)
	if input2.x != 0.0:
		# Leaning away from the wall kicks the player off early.
		if (input2.x < 0.0 and wall_side > 0.0) or (input2.x > 0.0 and wall_side < 0.0):
			_stop_wallrun(true)
			return

	if _jump_buffer > 0.0:
		vent_wall_jump()
		return

	if not Input.is_action_pressed("move_forward") and current_gear > 0:
		_stop_wallrun(false)


func vent_wall_jump() -> void:
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	var speed := maxf(horizontal.length(), 10.0)
	velocity = wall_normal * WALL_JUMP_OUT + Vector3.UP * WALL_JUMP_UP + wall_dir * speed * 0.88
	_jump_buffer = 0.0
	_air_jumps_used = 0
	_wall_jump_lock = 0.24
	wall_running = false
	wallrun_changed.emit(false)
	camera_rig.add_trauma(0.22)
	AudioDirector.play_sfx("phase_dash", -17.0, 0.9)
	ability_feedback.emit("WALL JUMP")
	VFX.ring_pulse(get_parent(), global_position - wall_normal * 0.4, SMDTheme.CYAN, 2.0, 0.26, wall_normal)


func _stop_wallrun(jumped: bool) -> void:
	if not wall_running:
		return
	wall_running = false
	wall_run_timer = 0.0
	_wall_cooldown = 0.28
	if not jumped:
		camera_rig.add_trauma(0.04)
	wallrun_changed.emit(false)


func _toggle_slide() -> void:
	if sliding:
		_try_stop_slide()
	elif is_on_floor() and _slide_cooldown <= 0.0:
		_start_slide()


func _start_slide() -> void:
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	if horizontal.length() < 3.0:
		return
	sliding = true
	slide_timer = SLIDE_MAX_TIME
	collider.shape = _slide_shape
	collider.position.y = SLIDE_HEIGHT * 0.5
	_camera_slide_offset = -0.70
	velocity += horizontal.normalized() * 1.35
	slide_changed.emit(true)
	AudioDirector.play_sfx("ui_click", -12.0, 0.7)
	VFX.spark_burst(get_parent(), global_position + Vector3(0, 0.12, 0), SMDTheme.CYAN, 8, 3.0)


func _try_stop_slide() -> void:
	if not sliding:
		return
	if not _has_headroom():
		slide_timer = maxf(slide_timer, 0.12)
		return
	sliding = false
	collider.shape = _normal_shape
	collider.position.y = 0.9
	_camera_slide_offset = 0.0
	_slide_cooldown = 0.32
	slide_changed.emit(false)


func _has_headroom() -> bool:
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(
		global_position + Vector3(0, 0.55, 0),
		global_position + Vector3(0, 1.96, 0),
		1
	)
	query.exclude = [get_rid()]
	return space.intersect_ray(query).is_empty()


func _update_slide(delta: float, input2: Vector2) -> void:
	slide_timer -= delta
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	var speed := horizontal.length()
	if input2.x != 0.0:
		horizontal += camera_rig.global_basis.x * input2.x * 7.0 * delta
		horizontal.y = 0.0
		speed = horizontal.length()
	if is_on_floor():
		var floor_n := get_floor_normal()
		if floor_n.y < 0.995:
			speed += (1.0 - floor_n.y) * 22.0 * delta
		if current_gear == 0:
			speed = move_toward(speed, 4.0, 2.2 * delta)
		else:
			speed = move_toward(speed, GEAR_SPEEDS[current_gear - 1] * _flow_bonus, 15.0 * delta)
	else:
		speed = move_toward(speed, 5.0, 3.0 * delta)
	if horizontal.length_squared() > 0.001:
		horizontal = horizontal.normalized() * speed
	velocity.x = horizontal.x
	velocity.z = horizontal.z
	if slide_timer <= 0.0:
		_try_stop_slide()
	if speed < 2.0 and current_gear == 0:
		_try_stop_slide()


func _try_jump() -> void:
	var speed_ratio := clampf(get_speed_ratio(), 0.0, 1.0)
	var jump_boost := 1.0 + speed_ratio * 0.75 + float(current_gear) * 0.03
	if sliding:
		var speed := Vector2(velocity.x, velocity.z).length()
		var forward := -camera_rig.global_basis.z
		forward.y = 0.0
		forward = forward.normalized()
		if Skills.is_unlocked("slide_jump"):
			_try_stop_slide()
			velocity.x = forward.x * maxf(speed * 1.02, 11.0)
			velocity.z = forward.z * maxf(speed * 1.02, 11.0)
			velocity.y = JUMP_VELOCITY * jump_boost + 0.4
			camera_rig.kick_fov(4.0)
			AudioDirector.play_sfx("phase_dash", -15.0, 1.15)
			VFX.ring_pulse(get_parent(), global_position, SMDTheme.CYAN, 2.2, 0.3)
		else:
			_try_stop_slide()
			velocity.y = JUMP_VELOCITY * jump_boost * 0.82
			velocity.x *= 0.75
			velocity.z *= 0.75
		_jump_buffer = 0.0
		_air_jumps_used = 0
		return
	if is_on_floor() or _coyote > 0.0:
		velocity.y = JUMP_VELOCITY * jump_boost
		_jump_buffer = 0.0
		_coyote = 0.0
		_air_jumps_used = 0
		AudioDirector.play_sfx("ui_click", -15.0, 0.6)
		return
	if _air_jumps_used < 1:
		_air_jumps_used += 1
		velocity.y = DOUBLE_JUMP_VELOCITY * jump_boost
		_jump_buffer = 0.0
		camera_rig.add_trauma(0.12)
		AudioDirector.play_sfx("phase_dash", -19.0, 1.3)
		VFX.ring_pulse(get_parent(), global_position, SMDTheme.CYAN, 1.4, 0.24)


func _after_move(pre_velocity: Vector3, pre_speed: float) -> void:
	_current_speed = Vector2(velocity.x, velocity.z).length()
	if _wall_impact_cooldown <= 0.0 and current_gear > 0 and pre_speed > 11.0:
		for i in get_slide_collision_count():
			var collision := get_slide_collision(i)
			var normal := collision.get_normal()
			if absf(normal.y) > 0.45:
				continue
			var inward := -pre_velocity.normalized().dot(normal)
			if inward > 0.58:
				_on_wall_impact(normal, pre_speed)
				break
	if _current_speed > 13.0 and current_gear > 0:
		_ram_enemies()
	if global_position.y < -24.0 and not _fall_reported:
		_fall_reported = true
		fell_out_of_world.emit()
	# Keep the floor state sane while the camera effects read it.
	var landed := is_on_floor() and not _last_grounded
	if landed and _stomp_armed:
		_perform_stomp()
	_last_grounded = is_on_floor()


func _perform_stomp() -> void:
	_stomp_armed = false
	var radius := 8.0 + float(current_gear) * 0.8
	var damage := 45.0 + _current_speed * 0.9
	var hit_count := 0
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or e.get("dead") == true:
			continue
		if global_position.distance_to(e.global_position) > radius:
			continue
		if e.has_method("take_damage"):
			var dir: Vector3 = (e.global_position - global_position).normalized()
			e.take_damage(damage, dir, self)
			hit_count += 1
	VFX.ring_pulse(get_parent(), global_position, SMDTheme.AMBER, radius, 0.45)
	VFX.explosion(get_parent(), global_position + Vector3(0, 0.2, 0), SMDTheme.AMBER, 5.0)
	AudioDirector.play_sfx("shockwave", -2.0, 0.78)
	camera_rig.add_trauma(0.34)
	camera_rig.kick_fov(5.0)
	ability_feedback.emit("STOMP // %d HIT" % hit_count)


func _on_wall_impact(normal: Vector3, speed: float) -> void:
	_wall_impact_cooldown = 0.55
	gear_controller.force_downshift("wall")
	camera_rig.add_trauma(0.65 + clampf(speed / 60.0, 0.0, 0.4))
	AudioDirector.play_sfx("hit_heavy", -3.0, 0.8)
	VFX.impact(get_parent(), global_position + -normal * 0.45 + Vector3(0, 1.0, 0), normal, SMDTheme.MAGENTA)
	var dmg := 0.0
	if speed > 37.0:
		dmg = 13.0
	elif speed > 27.0:
		dmg = 7.0
	elif speed > 18.0:
		dmg = 3.0
	if dmg > 0.0:
		take_damage(dmg, null, false)
	ability_feedback.emit("WALL STRIKE // GEAR LOST")


func _ram_enemies() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(enemy) or not enemy.has_method("take_damage"):
			continue
		if global_position.distance_to(enemy.global_position) > 1.9:
			continue
		var last: float = float(enemy.get_meta("last_ram", -10.0))
		if now - last < 0.7:
			continue
		enemy.set_meta("last_ram", now)
		var dir := Vector3(velocity.x, 0, velocity.z).normalized()
		var dmg := 26.0 + _current_speed * 1.7
		if int(enemy.get("tier")) == 1:
			dmg = 999.0
		enemy.take_damage(dmg, dir, self)
		VFX.impact(get_parent(), enemy.global_position, -dir, SMDTheme.MAGENTA)
		AudioDirector.play_sfx("hit_flesh", -3.0, 0.85)
		hit_confirmed.emit("ram")
		if not (Skills.is_unlocked("shield_charge") and _shield_timer > 0.0) and _phase_timer <= 0.0:
			take_damage(2.0, enemy, false)


func _raycast_enemy() -> Node3D:
	var space := get_world_3d().direct_space_state
	var from := camera_rig.global_position
	var to := from - camera_rig.global_basis.z * 30.0
	var query := PhysicsRayQueryParameters3D.create(from, to, 4)
	query.exclude = [get_rid()]
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return null
	var collider = hit.get("collider")
	if collider is Node3D:
		return collider
	return null


# ---------------------------------------------------------------------------
# Combat
# ---------------------------------------------------------------------------

func request_attack(heavy: bool = false) -> void:
	if not movement_enabled or not alive:
		return
	if attack_kind != AttackKind.NONE:
		if attack_timer > attack_duration * 0.48:
			_queued_attack = 2 if heavy else 1
		return
	_start_attack(heavy)


func throw_bomb() -> void:
	if not movement_enabled or not alive or _throw_cooldown > 0.0:
		return
	_throw_cooldown = THROW_COOLDOWN
	var forward := -camera_rig.global_basis.z
	forward.y = clampf(forward.y, -0.25, 0.25)
	forward = forward.normalized()
	var target := _aim_assist_target(forward)
	if target != null:
		var aim := target.global_position + Vector3(0, 0.8, 0)
		var to_target := aim - camera_rig.global_position
		if to_target.length_squared() > 0.01:
			forward = to_target.normalized()
	var bomb := AttractBomb.new()
	get_parent().add_child(bomb)
	bomb.global_position = camera_rig.global_position + forward * 1.0
	bomb.setup(self, forward)
	AudioDirector.play_sfx("heavy_swing", -3.0, 0.82)
	camera_rig.add_trauma(0.06)
	ability_feedback.emit("ATTRACT BOMB // 4–10 TARGETS")


func throw_projectile() -> void:
	# Compatibility alias for older tests/debug callers.
	throw_bomb()


func cast_wave_slash() -> void:
	if not movement_enabled or not alive or _wave_cooldown > 0.0:
		return
	_wave_cooldown = WAVE_COOLDOWN
	var forward := -camera_rig.global_basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var wave := WaveSlash.new()
	get_parent().add_child(wave)
	wave.global_position = camera_rig.global_position + forward * 2.8 + Vector3(0, -0.4, 0)
	wave.setup(self, forward)
	AudioDirector.play_sfx("shockwave", -5.0, 1.35)
	AudioDirector.play_sfx("swing_3", -4.0, 0.85)
	camera_rig.add_trauma(0.10)
	camera_rig.kick_fov(2.5)
	ability_feedback.emit("AIR-CUT WAVE")


func _start_time_freeze() -> void:
	if not movement_enabled or not alive or time_freeze_active or _freeze_cooldown > 0.0:
		return
	time_freeze_active = true
	_freeze_timer = FREEZE_DURATION
	_freeze_cutscene = false
	_frozen_marks.clear()
	AudioDirector.play_sfx("overclock", -8.0, 0.62)
	AudioDirector.play_sfx("phase_dash", -12.0, 0.55)
	camera_rig.add_trauma(0.08)
	ability_feedback.emit("TIME FRACTURE // CUT TO MARK")


func _finish_time_freeze() -> void:
	if not time_freeze_active:
		return
	time_freeze_active = false
	_freeze_timer = 0.0
	_freeze_cooldown = FREEZE_COOLDOWN
	if _frozen_marks.is_empty():
		ability_feedback.emit("TIME FRACTURE // NO MARKS")
		return
	if not _freeze_cutscene:
		_freeze_cutscene = true
		_play_freeze_cutscene()


func _play_freeze_cutscene() -> void:
	var marks: Array = []
	for key in _frozen_marks.keys():
		var e = _frozen_marks[key]
		if is_instance_valid(e) and e.is_in_group("enemies") and e.get("dead") != true:
			marks.append(e)
	_frozen_marks.clear()
	if marks.is_empty():
		return
	set_control_enabled(false)
	velocity = Vector3.ZERO
	_invuln = maxf(_invuln, 4.0)
	var avatar := _build_cutscene_avatar()
	var cam := Camera3D.new()
	cam.fov = 66.0
	get_parent().add_child(cam)
	var side := camera_rig.global_basis.x.normalized()
	var back := camera_rig.global_basis.z.normalized()
	cam.global_position = global_position + back * 7.0 + side * 4.6 + Vector3(0, 4.0, 0)
	cam.look_at(global_position + Vector3(0, 1.15, 0), Vector3.UP)
	cam.current = true
	camera_rig.current = false
	hud_freeze_cinematic()
	AudioDirector.play_sfx("shutdown", -8.0, 1.4)
	await get_tree().create_timer(0.35).timeout
	for e in marks:
		if not is_instance_valid(e):
			continue
		var dir: Vector3 = (e.global_position - global_position).normalized()
		var dealt := time_fracture_damage(e)
		var tier := int(e.get("tier"))
		if e.has_method("take_damage"):
			e.take_damage(dealt, dir, self)
		if tier >= 3 and is_instance_valid(e):
			e.set("stun_timer", 1.5)
		VFX.explosion(get_parent(), e.global_position, SMDTheme.RED, 5.0)
		VFX.ring_pulse(get_parent(), e.global_position, SMDTheme.RED, 4.0, 0.4)
	await get_tree().create_timer(2.2).timeout
	if is_instance_valid(cam):
		cam.queue_free()
	camera_rig.current = true
	if is_instance_valid(avatar):
		avatar.queue_free()
	hud_clear_freeze_cinematic()
	set_control_enabled(true)


func time_fracture_damage(enemy: Node) -> float:
	if enemy == null or not is_instance_valid(enemy) or not enemy.is_in_group("enemies"):
		return 0.0
	var tier := int(enemy.get("tier"))
	if tier >= 4:
		# Bosses and other tier-4 bodies survive: tear a huge chunk, stagger them.
		return maxf(1.0, minf(float(enemy.get("health")) - 1.0, float(enemy.get("max_health")) * 0.22))
	if tier >= 3:
		# Tier 3 survives one fracture with heavy damage.
		return maxf(1.0, minf(float(enemy.get("health")) - 1.0, float(enemy.get("max_health")) * 0.65))
	return 99999.0


func _build_cutscene_avatar() -> Node3D:
	var avatar := Node3D.new()
	get_parent().add_child(avatar)
	avatar.global_position = global_position
	avatar.rotation.y = rotation.y
	var dark := VFX.emissive(Color("#101a24"), 1.5)
	var gold := VFX.emissive(SMDTheme.AMBER, 4.0)
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.75, 1.05, 0.44)
	body.mesh = bm
	body.position.y = 1.05
	body.material_override = dark
	avatar.add_child(body)
	var head := MeshInstance3D.new()
	var hm := BoxMesh.new()
	hm.size = Vector3(0.42, 0.42, 0.42)
	head.mesh = hm
	head.position.y = 1.82
	head.material_override = gold
	avatar.add_child(head)
	for side in [-1, 1]:
		var leg := MeshInstance3D.new()
		var lm := BoxMesh.new()
		lm.size = Vector3(0.24, 0.8, 0.26)
		leg.mesh = lm
		leg.position = Vector3(float(side) * 0.22, 0.42, 0)
		leg.material_override = dark
		avatar.add_child(leg)
		var arm := MeshInstance3D.new()
		var am := BoxMesh.new()
		am.size = Vector3(0.18, 0.62, 0.2)
		arm.mesh = am
		arm.position = Vector3(float(side) * 0.48, 1.15, 0)
		arm.rotation_degrees.z = float(side) * -12.0
		arm.material_override = gold
		avatar.add_child(arm)
	var blade := MeshInstance3D.new()
	var swm := BoxMesh.new()
	swm.size = Vector3(0.10, 1.5, 0.08)
	blade.mesh = swm
	blade.position = Vector3(0.62, 1.28, -0.2)
	blade.rotation_degrees.z = 24.0
	blade.material_override = VFX.emissive(Color.WHITE, 9.0)
	avatar.add_child(blade)
	return avatar


func hud_freeze_cinematic() -> void:
	var world := get_parent()
	if world != null and world.get("hud") != null:
		world.hud.show_cinematic("TIME FRACTURE // EXECUTION", "Every marked cut lands at once.", 2.6)


func hud_clear_freeze_cinematic() -> void:
	var world := get_parent()
	if world != null and world.get("hud") != null:
		world.hud.clear_cinematic()


func _launch_player(direction: int) -> void:
	if not movement_enabled or not alive or _launch_cooldown > 0.0 or _stun_timer > 0.0:
		return
	_launch_cooldown = LAUNCH_COOLDOWN
	var forward := -camera_rig.global_basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var dir := forward if direction > 0 else -forward
	var current_speed := Vector2(velocity.x, velocity.z).length()
	var horizontal := maxf(19.0, minf(current_speed + 7.0, 36.0))
	velocity.x = dir.x * horizontal
	velocity.z = dir.z * horizontal
	velocity.y = maxf(velocity.y, 7.4 + current_speed * 0.035)
	_coyote = 0.0
	camera_rig.add_trauma(0.12)
	camera_rig.kick_fov(4.0)
	VFX.ring_pulse(get_parent(), global_position + Vector3(0, 1.0, 0), SMDTheme.AMBER if direction > 0 else SMDTheme.CYAN, 2.8, 0.36)
	VFX.spark_burst(get_parent(), global_position + Vector3(0, 1.0, 0), SMDTheme.AMBER if direction > 0 else SMDTheme.CYAN, 18, 7.0)
	AudioDirector.play_sfx("phase_dash", -4.0, 0.82 if direction < 0 else 1.05)
	ability_feedback.emit("Q // BACK-THROW" if direction < 0 else "E // FORWARD-THROW")


func _aim_assist_target(forward: Vector3) -> Node3D:
	var best: Node3D = null
	var best_score := INF
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or e.get("dead") == true:
			continue
		var to_target: Vector3 = e.global_position + Vector3(0, 0.8, 0) - camera_rig.global_position
		var dist := to_target.length()
		if dist > THROW_RANGE or dist < 0.01:
			continue
		var dot := forward.dot(to_target / dist)
		if dot < THROW_CONE_DOT:
			continue
		# Prefer the target closest to the reticle, then the closer one.
		var score := (1.0 - dot) * 8.0 + dist / THROW_RANGE
		if score < best_score:
			best_score = score
			best = e
	return best


func _start_attack(heavy: bool) -> void:
	_queued_attack = 0
	attack_timer = 0.0
	_attack_hit_targets.clear()
	_attack_gear = current_gear
	var forward := -camera_rig.global_basis.z
	if heavy:
		attack_kind = AttackKind.HEAVY
		attack_duration = HEAVY_DURATION
		attack_hit_start = 0.18
		attack_hit_end = 0.42
		attack_damage = HEAVY_DAMAGE
		attack_combo = 0
		sword.play_heavy()
		AudioDirector.play_sfx("heavy_swing", -3.0, _rng.randf_range(0.96, 1.04))
		camera_rig.add_trauma(0.18)
		velocity += forward * 3.0
		attack_started.emit("heavy", 0)
	else:
		if _combo_reset > 0.0 and _last_attack_was_light:
			attack_combo = (attack_combo % 3) + 1
		else:
			attack_combo = 1
		attack_kind = AttackKind.LIGHT
		attack_duration = ATTACK_DURATIONS[attack_combo]
		attack_hit_start = 0.04
		attack_hit_end = 0.12 if attack_combo < 3 else 0.18
		attack_damage = ATTACK_DAMAGE[attack_combo]
		sword.play_light(attack_combo)
		AudioDirector.play_sfx("swing_%d" % attack_combo, -5.0, _rng.randf_range(0.97, 1.05))
		camera_rig.add_trauma(0.07)
		velocity += forward * (1.6 + float(attack_combo) * 0.45)
		attack_started.emit("light", attack_combo)
	_last_attack_was_light = not heavy
	_combo_reset = 0.85


func _tick_combat(delta: float) -> void:
	if attack_kind != AttackKind.NONE:
		attack_timer += delta
		if attack_timer >= attack_hit_start and attack_timer <= attack_hit_end:
			_attack_hit_check()
		if attack_timer >= attack_duration:
			attack_kind = AttackKind.NONE
			attack_timer = 0.0
			if _queued_attack != 0:
				var heavy := _queued_attack == 2
				_queued_attack = 0
				_start_attack(heavy)
	if _parry_timer > 0.0:
		_parry_timer -= delta
		parry_active = _parry_timer > 0.20 and _parry_timer < 0.43
		if parry_active:
			_parry_projectiles()
		if _parry_timer <= 0.0:
			parry_active = false


func _attack_hit_check() -> void:
	var forward := -camera_rig.global_basis.z
	var heavy := attack_kind == AttackKind.HEAVY
	var gear_reach := maxf(0.0, float(_attack_gear) - 1.0) * 0.38
	var gear_power := 1.0 + maxf(0.0, float(_attack_gear) - 1.0) * 0.30
	var space := get_world_3d().direct_space_state
	var params := PhysicsShapeQueryParameters3D.new()
	var sphere := SphereShape3D.new()
	# Wide, forgiving first-person arc. Gear 0/1 is the baseline cut; every
	# higher gear widens the crescent and increases damage.
	sphere.radius = (3.75 if heavy else 3.55) + gear_reach
	params.shape = sphere
	params.transform = Transform3D(Basis(), camera_rig.global_position + forward * ((4.2 if heavy else 3.9) + gear_reach * 0.45))
	params.collision_mask = 4 | 8
	params.collide_with_areas = true
	params.collide_with_bodies = true
	params.exclude = [get_rid()]
	var hits := space.intersect_shape(params, 32)
	var connected := false
	for hit in hits:
		var collider = hit.get("collider")
		if collider == null or not is_instance_valid(collider):
			continue
		var id: int = collider.get_instance_id()
		if _attack_hit_targets.has(id):
			continue
		var target_pos: Vector3
		if collider is Node3D:
			target_pos = collider.global_position + Vector3(0, 0.8, 0)
		else:
			continue
		var to_target := (target_pos - camera_rig.global_position)
		if to_target.length_squared() < 0.01:
			continue
		var dot := to_target.normalized().dot(forward)
		if dot < (-0.30 if heavy else -0.15):
			continue
		if collider.has_method("take_damage"):
			_attack_hit_targets[id] = true
			if time_freeze_active:
				# Only actual enemies get execution marks. Projectile colliders
				# also expose take_damage(), but they have no `dead`/`tier`
				# fields; marking one used to crash the execution cutscene with
				# bool(null) / int(null).
				if not collider.is_in_group("enemies"):
					continue
				_frozen_marks[id] = collider
				sword.play_hitstop()
				camera_rig.add_trauma(0.09)
				AudioDirector.play_sfx("hit_flesh", -3.0, _rng.randf_range(0.9, 1.2))
				VFX.impact(get_parent(), collider.global_position, -forward, SMDTheme.CYAN)
				VFX.spark_burst(get_parent(), collider.global_position, SMDTheme.CYAN, 14, 7.0)
				connected = true
				continue
			var dealt := attack_damage * gear_power
			if collider is RootkitBoss:
				dealt *= 1.55
			collider.take_damage(dealt, forward, self)
			connected = true
			# Every connected cut sells the hit: a short flash, blood, a slash
			# sound and a little camera shake.
			sword.play_hitstop()
			camera_rig.add_trauma(0.11)
			AudioDirector.play_sfx("hit_flesh", -2.0, _rng.randf_range(0.88, 1.18))
			if heavy:
				AudioDirector.play_sfx("hit_heavy", -5.0, _rng.randf_range(0.9, 1.05))
			VFX.impact(get_parent(), collider.global_position, -forward, SMDTheme.RED)
			VFX.spark_burst(get_parent(), collider.global_position, SMDTheme.RED, 16, 8.0)
			VFX.impact(get_parent(), target_pos, -forward, SMDTheme.MAGENTA if heavy else SMDTheme.CYAN)
	if connected:
		AudioDirector.play_sfx("hit_heavy" if heavy else "hit_flesh", -3.0, _rng.randf_range(0.94, 1.06))
		camera_rig.add_trauma(0.30 if heavy else 0.12)
		hit_confirmed.emit("heavy" if heavy else "light")
		sword.play_hitstop()


func _start_parry() -> void:
	if _parry_cooldown > 0.0 or _parry_timer > 0.0:
		return
	_parry_timer = 0.46
	_parry_cooldown = COOLDOWN_MAX["parry"]
	parry_active = true
	sword.play_parry()
	AudioDirector.play_sfx("parry", -12.0, 1.4)


func _parry_projectiles() -> void:
	var space := get_world_3d().direct_space_state
	var params := PhysicsShapeQueryParameters3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 2.4
	params.shape = sphere
	params.transform = Transform3D(Basis(), camera_rig.global_position - camera_rig.global_basis.z * 1.4)
	params.collision_mask = 8
	params.collide_with_areas = true
	params.collide_with_bodies = false
	params.exclude = [get_rid()]
	for hit in space.intersect_shape(params, 16):
		var collider = hit.get("collider")
		if collider != null and collider.has_method("deflect"):
			collider.deflect(-camera_rig.global_basis.z)


func _parry_success(source: Node) -> void:
	_parry_timer = 0.0
	parry_active = false
	_parry_cooldown = 0.35
	camera_rig.add_trauma(0.35)
	camera_rig.kick_fov(3.0)
	AudioDirector.play_sfx("parry", 1.0, 1.0)
	VFX.ring_pulse(get_parent(), global_position + Vector3(0, 1.2, 0), SMDTheme.GREEN, 3.2, 0.34)
	parry_success.emit()
	hit_confirmed.emit("parry")
	if source != null and source.has_method("on_parried"):
		source.on_parried()
	if source is Node3D and _current_speed > 20.0:
		velocity += (-camera_rig.global_basis.z) * 3.0


func _tick_abilities(delta: float) -> void:
	if _shield_timer > 0.0:
		_shield_timer -= delta
		_shield_mesh.visible = true
		_shield_material.set_shader_parameter("intensity", 1.7 + sin(Time.get_ticks_msec() * 0.04) * 0.3)
		_shield_charge_damage()
		if _shield_timer <= 0.0:
			_shield_mesh.visible = false
	else:
		_shield_mesh.visible = false
	if _phase_timer > 0.0:
		_phase_timer -= delta
		invulnerable = true
		_phase_damage()
		if _phase_timer <= 0.0:
			invulnerable = false
	else:
		invulnerable = false
	if current_gear == 3 and Skills.is_unlocked("sonic_barrier"):
		_sonic_timer -= delta
		if _sonic_timer <= 0.0:
			_sonic_timer = 1.05
			_sonic_pulse()
	if one_hit and current_gear == 0:
		one_hit = false
		_overclock_active = false
		one_hit_changed.emit(false)


func _shield_charge_damage() -> void:
	var forward := -camera_rig.global_basis.z
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(enemy):
			continue
		var to: Vector3 = enemy.global_position - global_position
		if to.length() > 5.2 or to.normalized().dot(forward) < 0.35:
			continue
		if int(enemy.get("tier")) == 1 and enemy.has_method("take_damage"):
			enemy.take_damage(999.0, forward, self)
	for p in get_tree().get_nodes_in_group("projectile"):
		if not is_instance_valid(p):
			continue
		var to: Vector3 = p.global_position - global_position
		if to.length() < 6.0 and to.normalized().dot(forward) > 0.1 and p.has_method("deflect"):
			p.deflect(forward)


func _phase_damage() -> void:
	_phase_damage_id += 1
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(enemy) or not enemy.has_method("take_damage"):
			continue
		if global_position.distance_to(enemy.global_position) > 4.0:
			continue
		if int(enemy.get_meta("phase_id", -1)) == _phase_damage_id:
			continue
		enemy.set_meta("phase_id", _phase_damage_id)
		enemy.take_damage(50.0, -camera_rig.global_basis.z, self)
		VFX.spark_burst(get_parent(), enemy.global_position, SMDTheme.MAGENTA, 16, 8.0)
	for p in get_tree().get_nodes_in_group("projectile"):
		if is_instance_valid(p) and global_position.distance_to(p.global_position) < 4.0 and p.has_method("deflect"):
			p.deflect()


func _sonic_pulse() -> void:
	var forward := -camera_rig.global_basis.z
	var destroyed := 0
	for p in get_tree().get_nodes_in_group("projectile"):
		if not is_instance_valid(p):
			continue
		if global_position.distance_to(p.global_position) < 11.0 and p.has_method("deflect"):
			p.deflect(forward)
			destroyed += 1
	VFX.ring_pulse(get_parent(), global_position + Vector3(0, 1.0, 0), SMDTheme.MAGENTA, 9.0, 0.55)
	if destroyed > 0:
		ability_feedback.emit("SONIC BARRIER // %d PROJECTILES DELETED" % destroyed)


func _activate_shield() -> void:
	if _cooldowns["shield"] > 0.0 or not Skills.is_unlocked("shield_charge"):
		return
	_cooldowns["shield"] = COOLDOWN_MAX["shield"]
	_shield_timer = 0.78
	_shield_mesh.visible = true
	AudioDirector.play_sfx("shield", 0.0, 1.0)
	camera_rig.add_trauma(0.15)
	VFX.ring_pulse(get_parent(), global_position + Vector3(0, 1.0, 0), SMDTheme.CYAN, 3.5, 0.35)
	ability_feedback.emit("SHIELD CHARGE")


func _activate_overclock() -> void:
	if _cooldowns["overclock"] > 0.0 or not Skills.is_unlocked("overclock_sacrifice"):
		return
	var result := gear_controller.overclock()
	if not bool(result.get("ok", false)):
		ability_feedback.emit("OVERCLOCK OFFLINE // AT MAX GEAR")
		return
	_cooldowns["overclock"] = COOLDOWN_MAX["overclock"]
	one_hit = true
	_overclock_active = true
	if bool(result.get("forced", false)):
		health = maxf(1.0, health * 0.15)
		health_changed.emit(health, max_health)
		damage_taken.emit(85.0)
		ability_feedback.emit("FORCED UNLOCK // 85% INTEGRITY SACRIFICED")
	else:
		ability_feedback.emit("OVERCLOCK // ONE-HIT OVERRIDE ACTIVE")
	one_hit_changed.emit(true)
	camera_rig.add_trauma(0.7)
	camera_rig.kick_fov(9.0)
	AudioDirector.play_sfx("overclock", 1.0, 0.9)
	VFX.ring_pulse(get_parent(), global_position + Vector3(0, 1.0, 0), SMDTheme.RED, 5.0, 0.55)
	_add_velocity_forward(8.0)


func _activate_phase_dash() -> void:
	if _cooldowns["phase"] > 0.0 or current_gear < 3 or not Skills.is_unlocked("phase_dash"):
		if current_gear < 3:
			ability_feedback.emit("PHASE DASH REQUIRES GEAR 3")
		return
	_cooldowns["phase"] = COOLDOWN_MAX["phase"]
	_phase_timer = 0.38
	invulnerable = true
	camera_rig.kick_fov(13.0)
	camera_rig.add_trauma(0.35)
	AudioDirector.play_sfx("phase_dash", 2.0, 1.0)
	_add_velocity_forward(14.0)
	VFX.afterimage(get_parent(), global_transform, SMDTheme.MAGENTA, 0.30)
	ability_feedback.emit("PHASE DASH")


func _activate_grapple() -> void:
	if _grapple_cooldown > 0.0 or not Skills.is_unlocked("grapple_pivot"):
		return
	var enemy := _raycast_grapple_enemy()
	if enemy != null:
		_grapple_enemy(enemy)
		return
	var space := get_world_3d().direct_space_state
	var from := camera_rig.global_position
	var to := from - camera_rig.global_basis.z * 34.0
	var query := PhysicsRayQueryParameters3D.create(from, to, 1)
	query.exclude = [get_rid()]
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		ability_feedback.emit("GRAPPLE // NO ANCHOR")
		return
	var normal: Vector3 = hit.get("normal", Vector3.UP)
	if absf(normal.y) > 0.4:
		ability_feedback.emit("GRAPPLE // INVALID SURFACE")
		return
	var side := 1.0
	if Input.is_action_pressed("move_left"):
		side = -1.0
	elif Input.is_action_pressed("move_right"):
		side = 1.0
	else:
		side = -1.0 if _strafe < 0.0 else 1.0
	var dir := Vector3(velocity.x, 0, velocity.z)
	if dir.length_squared() < 1.0:
		dir = -camera_rig.global_basis.z
	dir = dir.rotated(Vector3.UP, side * PI * 0.5).normalized()
	var speed := maxf(Vector2(velocity.x, velocity.z).length(), 18.0)
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	velocity.y = maxf(velocity.y, 3.0)
	_grapple_cooldown = COOLDOWN_MAX["grapple"]
	_cooldowns["grapple"] = COOLDOWN_MAX["grapple"]
	camera_rig.add_trauma(0.3)
	camera_rig.kick_fov(4.0)
	VFX.beam(get_parent(), camera_rig.global_position, hit.get("position"), SMDTheme.CYAN, 0.035, 0.35)
	AudioDirector.play_sfx("grapple", 0.0, 1.0)
	ability_feedback.emit("GRAPPLE PIVOT // SPEED PRESERVED")


func _raycast_grapple_enemy() -> Node3D:
	var space := get_world_3d().direct_space_state
	var from := camera_rig.global_position
	var to := from - camera_rig.global_basis.z * 34.0
	var query := PhysicsRayQueryParameters3D.create(from, to, 1 | 4)
	query.exclude = [get_rid()]
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return null
	var collider = hit.get("collider")
	if collider is Node3D and collider.is_in_group("enemies"):
		return collider
	return null


func _grapple_enemy(enemy: Node3D) -> void:
	if enemy == null or not is_instance_valid(enemy) or not enemy.is_in_group("enemies") or enemy.get("dead") == true:
		return
	_grapple_cooldown = COOLDOWN_MAX["grapple"]
	_cooldowns["grapple"] = COOLDOWN_MAX["grapple"]
	_grapple_target = enemy
	_grapple_auto_timer = 0.46
	enemy.set("grappled", true)
	enemy.set("stun_timer", 0.0)
	var anchor := enemy.global_position + Vector3(0, 0.8, 0)
	VFX.beam(get_parent(), camera_rig.global_position, anchor, SMDTheme.CYAN, 0.055, 0.42)
	VFX.ring_pulse(get_parent(), anchor, SMDTheme.CYAN, 2.4, 0.3)
	camera_rig.add_trauma(0.14)
	camera_rig.kick_fov(2.0)
	AudioDirector.play_sfx("grapple", 0.0, 1.18)
	ability_feedback.emit("GRAPPLE // REEL + AUTO-SLASH")


func _activate_shockwave() -> void:
	if _shockwave_cooldown > 0.0 or not Skills.is_unlocked("kinetic_shockwave"):
		return
	var speed := Vector2(velocity.x, velocity.z).length()
	if speed < 8.0 and current_gear == 0:
		_jump_buffer = JUMP_BUFFER_TIME
		return
	_shockwave_cooldown = 4.0
	var radius := 8.0 + speed * 0.08
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(enemy) or not enemy.has_method("take_damage"):
			continue
		var distance := global_position.distance_to(enemy.global_position)
		if distance > radius:
			continue
		var dir: Vector3 = (enemy.global_position - global_position).normalized()
		enemy.take_damage(32.0 + speed * 1.4, dir, self)
		if enemy.has_method("knockback"):
			enemy.knockback(dir * (10.0 + speed * 0.25))
	for p in get_tree().get_nodes_in_group("projectile"):
		if is_instance_valid(p) and global_position.distance_to(p.global_position) < radius and p.has_method("deflect"):
			p.deflect()
	gear_controller.force_gear(0, "shockwave")
	velocity.x *= 0.18
	velocity.z *= 0.18
	velocity.y = maxf(velocity.y, 2.0)
	camera_rig.add_trauma(0.8)
	camera_rig.kick_fov(7.0)
	AudioDirector.play_sfx("shockwave", 1.0, 1.0)
	VFX.ring_pulse(get_parent(), global_position + Vector3(0, 0.8, 0), SMDTheme.CYAN, radius, 0.55)
	ability_feedback.emit("KINETIC SHOCKWAVE")


func _try_kinetic_discharge() -> void:
	if not Skills.is_unlocked("kinetic_discharge"):
		return
	if not _had_gear3:
		return
	_had_gear3 = false
	var forward := -camera_rig.global_basis.z
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(camera_rig.global_position, camera_rig.global_position + forward * 42.0, 1)
	query.exclude = [get_rid()]
	var hit := space.intersect_ray(query)
	var end_point: Vector3 = hit.get("position", camera_rig.global_position + forward * 42.0) if not hit.is_empty() else camera_rig.global_position + forward * 42.0
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(enemy) or not enemy.has_method("take_damage"):
			continue
		var to: Vector3 = enemy.global_position - camera_rig.global_position
		var along: float = to.dot(forward)
		if along < 0.0 or along > 42.0:
			continue
		var perpendicular: float = (to - forward * along).length()
		if perpendicular < 3.2:
			enemy.take_damage(95.0, forward, self)
			VFX.spark_burst(get_parent(), enemy.global_position, SMDTheme.MAGENTA, 20, 12.0)
	VFX.beam(get_parent(), camera_rig.global_position + forward * 0.7, end_point, SMDTheme.MAGENTA, 0.16, 0.28)
	camera_rig.add_trauma(0.6)
	camera_rig.kick_fov(8.0)
	AudioDirector.play_sfx("discharge", 2.0, 1.0)
	ability_feedback.emit("KINETIC DISCHARGE")


func _add_velocity_forward(amount: float) -> void:
	var forward := -camera_rig.global_basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var horizontal := Vector3(velocity.x, 0.0, velocity.z) + forward * amount
	var cap := 60.0
	if horizontal.length() > cap:
		horizontal = horizontal.normalized() * cap
	velocity.x = horizontal.x
	velocity.z = horizontal.z


# ---------------------------------------------------------------------------
# Damage, health, gear events
# ---------------------------------------------------------------------------

func apply_overheat(seconds: float) -> void:
	if not alive:
		return
	_overheat_timer = maxf(_overheat_timer, seconds)
	if overheated:
		return
	overheated = true
	gear_controller.cancel_shift_state()
	gear_controller.enabled = false
	camera_rig.add_trauma(0.22)
	AudioDirector.play_sfx("overclock", -6.0, 0.55)
	VFX.ring_pulse(get_parent(), global_position + Vector3(0, 1.0, 0), Color("#ff3b2f"), 3.0, 0.45)
	ability_feedback.emit("OVERHEAT // GEAR LOCK")


func take_damage(amount: float, source: Node = null, parryable: bool = false) -> void:
	if not alive or _invuln > 0.0:
		return
	if parryable and parry_active and _source_in_front(source):
		_parry_success(source)
		return
	if _shield_timer > 0.0 and _source_in_front(source):
		var shield_blocks := false
		if source is EnemyProjectile:
			shield_blocks = true
		elif source is EnemyBase and (source as EnemyBase).tier == 1:
			shield_blocks = true
		if shield_blocks:
			VFX.impact(get_parent(), global_position + (-camera_rig.global_basis.z) * 1.3 + Vector3(0, 1.0, 0), camera_rig.global_basis.z, SMDTheme.CYAN)
			AudioDirector.play_sfx("shield", -6.0, 1.2)
			return
	if _phase_timer > 0.0:
		return
	if one_hit:
		amount = 9999.0
	health = maxf(0.0, health - amount)
	_invuln = 0.65
	camera_rig.add_trauma(0.4 + clampf(amount / 80.0, 0.0, 0.45))
	damage_taken.emit(amount)
	health_changed.emit(health, max_health)
	AudioDirector.play_sfx("player_hurt", -1.0, _rng.randf_range(0.93, 1.08))
	if amount >= 18.0 and current_gear > 0:
		gear_controller.force_downshift("damage")
	if health <= 0.0:
		_die("INTEGRITY LOST")


func _source_in_front(source: Node) -> bool:
	if source == null or not (source is Node3D):
		return true
	var to := (source as Node3D).global_position - camera_rig.global_position
	if to.length_squared() < 0.01:
		return true
	return to.normalized().dot(-camera_rig.global_basis.z) > -0.15


func heal(amount: float) -> void:
	if not alive:
		return
	health = minf(max_health, health + amount)
	if one_hit:
		one_hit = false
		_overclock_active = false
		one_hit_changed.emit(false)
	health_changed.emit(health, max_health)
	AudioDirector.play_sfx("heal", -2.0, 1.0)


func apply_stun(seconds: float) -> void:
	if not alive:
		return
	_stun_timer = maxf(_stun_timer, seconds)
	sliding = false
	wall_running = false
	gear_controller.force_downshift("stun")
	camera_rig.add_trauma(0.55)
	ability_feedback.emit("CONNECTION CORRUPTED // STUNNED")


func _die(reason: String) -> void:
	if not alive:
		return
	alive = false
	movement_enabled = false
	gear_controller.enabled = false
	gear_controller.reset_to_base("death")
	velocity = Vector3.ZERO
	sliding = false
	wall_running = false
	_shield_mesh.visible = false
	if sword != null:
		sword.visible = false
	AudioDirector.play_sfx("enemy_die", 1.0, 0.7)
	died.emit(reason)


func respawn(at_position: Vector3) -> void:
	alive = true
	active = true
	movement_enabled = true
	health = max_health
	one_hit = false
	_overclock_active = false
	_fall_reported = false
	_invuln = 1.5
	velocity = Vector3.ZERO
	global_position = at_position
	gear_controller.enabled = true
	gear_controller.reset_to_base("respawn")
	_stun_timer = 0.0
	_parry_timer = 0.0
	_parry_cooldown = 0.0
	_shield_timer = 0.0
	_phase_timer = 0.0
	_sonic_timer = 0.0
	_grapple_cooldown = 0.0
	_shockwave_cooldown = 0.0
	_slide_cooldown = 0.0
	_wall_cooldown = 0.0
	_wall_jump_lock = 0.0
	_wall_impact_cooldown = 0.0
	_brake_timer = 0.0
	braking = false
	reversing = false
	_brake_feedback_shown = false
	_throw_cooldown = 0.0
	_launch_cooldown = 0.0
	_wave_cooldown = 0.0
	_freeze_cooldown = 0.0
	time_freeze_active = false
	_frozen_marks.clear()
	_grapple_target = null
	_grapple_auto_timer = 0.0
	_stomp_armed = false
	overheated = false
	_overheat_timer = 0.0
	gear_controller.enabled = true
	_jump_buffer = 0.0
	for key in _cooldowns.keys():
		_cooldowns[key] = 0.0
	collider.shape = _normal_shape
	collider.position.y = 0.9
	sliding = false
	wall_running = false
	attack_kind = AttackKind.NONE
	_shield_mesh.visible = false
	health_changed.emit(health, max_health)
	one_hit_changed.emit(false)
	rotation.y = 0.0
	reset_look()
	if sword != null:
		sword.visible = true
		sword.stop()


func set_control_enabled(value: bool) -> void:
	movement_enabled = value
	gear_controller.enabled = value
	if sword != null:
		sword.visible = value
		if not value:
			sword.stop()
	if not value:
		gear_controller.reset_to_base("cutscene")
		_shield_mesh.visible = false


func get_speed_kmh() -> float:
	return Vector2(velocity.x, velocity.z).length() * 3.6


func get_speed_ratio() -> float:
	return clampf(Vector2(velocity.x, velocity.z).length() / 84.0, 0.0, 1.0)


func get_aim_target() -> Node3D:
	return _target_enemy


func get_stun_remaining() -> float:
	return _stun_timer


func cinematic_look_at(point: Vector3) -> void:
	var dir := point - head.global_position
	if dir.length_squared() < 0.01:
		return
	rotation.y = atan2(-dir.x, -dir.z)
	var horizontal := Vector2(dir.x, dir.z).length()
	_pitch = clampf(atan2(dir.y, maxf(horizontal, 0.01)), -1.42, 1.30)
	head.rotation.x = _pitch


func reset_look() -> void:
	_pitch = 0.0
	head.rotation.x = 0.0


func get_ability_cooldowns() -> Dictionary:
	return _cooldowns.duplicate()


func get_cooldown_max(key: String) -> float:
	return float(COOLDOWN_MAX.get(key, 1.0))


func is_shifting() -> bool:
	return gear_controller.shift_held


func get_gear_controller() -> GearController:
	return gear_controller


func _on_gear_changed(new_gear: int, _old_gear: int) -> void:
	current_gear = new_gear
	gear_changed.emit(new_gear)
	if new_gear == 0:
		if one_hit:
			one_hit = false
			_overclock_active = false
			one_hit_changed.emit(false)


func _on_shift_activated(new_gear: int, source: String) -> void:
	if source == "spam" or source == "overclock":
		var target_speed: float = GEAR_SPEEDS[new_gear - 1]
		var horizontal := Vector3(velocity.x, 0.0, velocity.z)
		var speed := horizontal.length()
		# A small clutch bite, not a teleport to the new top speed. The drive
		# then pulls through the gear at its own acceleration rate.
		var impulse_speed := minf(maxf(speed, target_speed * 0.35) + 0.8, target_speed)
		var forward := -camera_rig.global_basis.z
		forward.y = 0.0
		forward = forward.normalized()
		if horizontal.length_squared() > 0.5:
			forward = horizontal.normalized().lerp(forward, 0.72).normalized()
		velocity.x = forward.x * impulse_speed
		velocity.z = forward.z * impulse_speed
		velocity.y = maxf(velocity.y, 1.4)
		camera_rig.kick_fov(3.0 + float(new_gear) * 0.8)
		camera_rig.add_trauma(0.12 + float(new_gear) * 0.025)
		AudioDirector.play_shift(new_gear)
		VFX.ring_pulse(get_parent(), global_position + Vector3(0, 1.0, 0), SMDTheme.gear_color(new_gear), 3.0 + float(new_gear), 0.4)
		var names := ["CRUISE", "SUPERSONIC", "HYPER-DRIVE", "OVERDRIVE", "REDLINE", "SINGULARITY"]
		ability_feedback.emit("GEAR %d // %s" % [new_gear, names[clampi(new_gear - 1, 0, 5)]])
		shift_activated.emit(new_gear, source)
		if Skills.is_unlocked("digital_decoys"):
			_spawn_decoys()
	if new_gear >= 3:
		_had_gear3 = true


func _on_shift_failed(reason: String) -> void:
	shift_failed.emit(reason)
	camera_rig.add_trauma(0.08)


func _on_downshifted(new_gear: int, source: String) -> void:
	downshifted.emit(new_gear, source)
	if source != "w_released" and source != "death" and source != "cutscene":
		AudioDirector.play_downshift()
		camera_rig.kick_fov(-4.0)
		camera_rig.add_trauma(0.12)
	if source == "wall":
		camera_rig.add_trauma(0.4)
	if new_gear == 0 and source == "tap":
		_try_kinetic_discharge()
	if new_gear == 0:
		_had_gear3 = false


func _on_sequence_changed(_progress: int, _required: int) -> void:
	pass


func _spawn_decoys() -> void:
	var parent := get_parent()
	if parent == null:
		return
	for i in 2:
		var d := DigitalDecoy.new()
		d.color = SMDTheme.gear_color(maxi(current_gear, 1))
		parent.add_child(d)
		d.global_position = global_position + Vector3(_rng.randf_range(-1.2, 1.2), 0.9, -float(i) * 2.2)
		d.scale = Vector3.ONE * (1.0 - float(i) * 0.12)
