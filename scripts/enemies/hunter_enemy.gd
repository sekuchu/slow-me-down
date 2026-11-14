class_name HunterEnemy
extends EnemyBase
## Tier 3: speed-matching pacer. It leads your trajectory, dashes through it,
## and punishes any moment spent below gear speed. Its strike is parryable.

var state := "stalk"
var state_timer := 0.0
var _dash_dir := Vector3.ZERO
var _dash_hit := false
var _trail_timer := 0.0
var _blade_root: Node3D


func _init() -> void:
	tier = 3
	max_health = 160.0
	move_speed = 27.0
	body_radius = 0.95
	hover_height = 1.9
	visual_scale = 2.2
	color = Color("#ffb52e")
	_eye_color = Color("#b6ff5a")
	attack_cooldown = randf_range(1.4, 2.5)


func _ready() -> void:
	super()


func _build_visual() -> void:
	# Pixel "rust warden": a gold beetle with a teal head, horns and blade arms.
	_blade_root = Node3D.new()
	_visual_root.add_child(_blade_root)
	var gold := Color("#d8a12a")
	var gold_dark := Color("#704b10")
	var teal := Color("#23b9a7")
	var teal_dark := Color("#0b5e57")
	_add_block(Vector3(0.78, 0.48, 1.18), Vector3(0, 0.02, 0.10), Vector3.ZERO, gold_dark, 2.2)
	_add_block(Vector3(0.62, 0.34, 0.92), Vector3(0, 0.18, 0.10), Vector3.ZERO, gold, 3.4)
	_add_block(Vector3(0.56, 0.38, 0.46), Vector3(0, 0.20, -0.54), Vector3.ZERO, teal_dark, 3.0)
	_add_block(Vector3(0.44, 0.28, 0.30), Vector3(0, 0.26, -0.72), Vector3.ZERO, teal, 4.0)
	_add_eye(Vector3(0, 0.28, -0.88), 0.26, Color("#b6ff5a"), 6.0)
	# Horns and mandibles.
	for side in [-1, 1]:
		_add_block(Vector3(0.08, 0.44, 0.08), Vector3(float(side) * 0.20, 0.52, -0.58), Vector3(0, 0, float(side) * -18.0), Color("#ffe27a"), 4.0)
		_add_block(Vector3(0.07, 0.24, 0.18), Vector3(float(side) * 0.24, 0.04, -0.83), Vector3(0, 0, float(side) * 24.0), teal, 3.0)
	# Blade arms. These are the animated parts that sell the dash.
	for side in [-1, 1]:
		var arm := _add_block(Vector3(0.16, 0.14, 0.62), Vector3(float(side) * 0.48, 0.04, -0.22), Vector3(0, float(side) * -22.0, float(side) * -10.0), gold, 4.2)
		_add_block(Vector3(0.08, 0.04, 0.50), Vector3(float(side) * 0.60, 0.04, -0.56), Vector3(0, float(side) * -22.0, float(side) * -10.0), Color("#fff0a8"), 7.0)
		_add_animated(arm, Vector3(0, 0, 1), 0.13, 4.0, 0.0 if side > 0 else PI)
	# Six legs.
	for side in [-1, 1]:
		for i in 3:
			var leg := _add_block(Vector3(0.10, 0.30, 0.10), Vector3(float(side) * 0.42, -0.30, -0.20 + float(i) * 0.28), Vector3(0, 0, float(side) * 28.0), gold_dark, 1.5)
			_add_animated(leg, Vector3(0, 0, 1), 0.18, 8.0, float(i) * 1.6 + (0.0 if side > 0 else 1.1))
	# Small pixel spines.
	for i in 3:
		_add_block(Vector3(0.09, 0.22, 0.09), Vector3(0, 0.40, -0.05 + float(i) * 0.30), Vector3(0, 0, 0), Color("#ffe27a"), 3.0)


func _tick_ai(delta: float) -> void:
	attack_cooldown = maxf(0.0, attack_cooldown - delta)
	_visual_root.look_at(player.global_position + Vector3(0, 0.9, 0), Vector3.UP, true)
	_blade_root.rotation.z = sin(_t * 4.0) * 0.14

	match state:
		"stalk":
			var player_speed := Vector2(player.velocity.x, player.velocity.z).length()
			var match_speed := clampf(player_speed * 0.92 + 12.0, 22.0, 88.0) * aggression
			var lead := 0.35
			var target := predict_player(lead)
			var away := (global_position - player.global_position)
			away.y = 0.0
			if away.length() < 4.0:
				target += away.normalized() * 5.0
			else:
				target += away.normalized() * 6.0
			target.y = player.global_position.y + hover_height
			fly_toward(target, match_speed, 34.0, delta)
			if attack_cooldown <= 0.0:
				var distance := distance_to_player()
				var telegraph := 0.62
				if player_speed < 9.0 and distance < 9.0:
					telegraph = 0.28
				if distance < 26.0:
					_begin_telegraph(telegraph)
		"telegraph":
			state_timer -= delta
			velocity = velocity.move_toward(Vector3.ZERO, 42.0 * delta)
			_flash_timer = 0.12
			if state_timer <= 0.0:
				_begin_dash()
		"dash":
			state_timer -= delta
			velocity = _dash_dir * 58.0
			_trail_timer -= delta
			if _trail_timer <= 0.0:
				_trail_timer = 0.055
				VFX.afterimage(get_parent(), global_transform, color, 0.22)
			if not _dash_hit and global_position.distance_to(player.global_position + Vector3(0, 0.9, 0)) < 2.0:
				_dash_hit = true
				player.take_damage(27.0, self, true)
				if player.has_method("apply_stun") and player.current_gear == 0:
					player.apply_stun(0.55)
				VFX.impact(get_parent(), player.global_position + Vector3(0, 1.0, 0), -_dash_dir, color)
				AudioDirector.play_sfx("hit_heavy", -2.0, 1.05)
			if state_timer <= 0.0:
				state = "recover"
				state_timer = 0.85
				velocity *= 0.25
		"recover":
			state_timer -= delta
			velocity = velocity.move_toward(Vector3.ZERO, 28.0 * delta)
			if state_timer <= 0.0:
				state = "stalk"
				attack_cooldown = randf_range(1.6, 2.6) / aggression


func _begin_telegraph(duration: float) -> void:
	state = "telegraph"
	state_timer = duration
	velocity = Vector3.ZERO
	AudioDirector.play_sfx("alarm", -9.0, 1.1)
	VFX.ring_pulse(get_parent(), global_position, color, 3.2, 0.4)
	VFX.ring_pulse(get_parent(), player.global_position + Vector3(0, 0.12, 0), color, 2.6, duration, Vector3.UP)


func _begin_dash() -> void:
	state = "dash"
	state_timer = 0.36
	_dash_hit = false
	_trail_timer = 0.0
	var aim := predict_player(0.20)
	aim.y = player.global_position.y + 1.0
	_dash_dir = (aim - global_position)
	if _dash_dir.length_squared() < 0.01:
		_dash_dir = -global_basis.z
	_dash_dir = _dash_dir.normalized()
	_dash_dir = safe_dash_direction(_dash_dir, 10.0)
	AudioDirector.play_sfx("phase_dash", -7.0, 0.85)
	VFX.ring_pulse(get_parent(), global_position, color, 2.4, 0.28)


func on_parried() -> void:
	super()
	state = "recover"
	state_timer = 1.4
	velocity = Vector3.ZERO
	_dash_hit = true
