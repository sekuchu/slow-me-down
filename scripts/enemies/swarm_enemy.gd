class_name SwarmEnemy
extends EnemyBase
## Tier 1: cheap, numerous, and only dangerous when the player stops moving.
## A high-speed body-check deletes them instantly.

var _orbit_angle := 0.0
var _orbit_radius := 5.0
var _bob_phase := 0.0


func _init() -> void:
	tier = 1
	max_health = 26.0
	move_speed = 26.0
	body_radius = 0.68
	hover_height = 1.55
	visual_scale = 2.0
	color = Color("#ff2f87")
	_eye_color = Color("#ff4fa3")
	attack_cooldown = randf_range(0.2, 1.1)


func _ready() -> void:
	_orbit_angle = randf() * TAU
	_orbit_radius = randf_range(4.2, 7.5)
	_bob_phase = randf() * TAU
	super()


func _build_visual() -> void:
	# Pixel "gloom mite": a chunky one-eyed garden pest, not a floating orb.
	var body_green := Color("#3dbb56")
	var body_dark := Color("#175c31")
	var body_light := Color("#79e36d")
	var pink := Color("#ff4fa3")
	_add_block(Vector3(0.90, 0.66, 0.82), Vector3(0, 0.02, 0), Vector3.ZERO, body_dark, 2.2)
	_add_block(Vector3(0.78, 0.48, 0.82), Vector3(0, 0.10, -0.04), Vector3.ZERO, body_green, 3.2)
	_add_block(Vector3(0.62, 0.18, 0.72), Vector3(0, 0.40, 0), Vector3.ZERO, body_light, 3.8)
	_add_eye(Vector3(0, 0.14, -0.44), 0.46, pink, 7.0)
	# Pixel teeth under the eye.
	for i in 4:
		_add_block(Vector3(0.07, 0.09, 0.05), Vector3(-0.16 + float(i) * 0.105, -0.23, -0.44), Vector3.ZERO, Color.WHITE, 1.8)
	# Crown / back spikes.
	for i in 6:
		var a := TAU * float(i) / 6.0
		var spike := _add_block(Vector3(0.11, 0.34, 0.11), Vector3(cos(a) * 0.34, 0.44 + sin(a) * 0.04, sin(a) * 0.30), Vector3(0, -rad_to_deg(a), 14), pink, 4.2)
		_add_animated(spike, Vector3(0, 0, 1), 0.10, 5.0, float(i))
	# Eight scuttling legs.
	for side in [-1, 1]:
		for i in 4:
			var leg := _add_block(Vector3(0.11, 0.30, 0.12), Vector3(float(side) * 0.50, -0.28, -0.22 + float(i) * 0.15), Vector3(0, 0, float(side) * 34.0), body_dark, 1.5)
			_add_animated(leg, Vector3(0, 0, 1), 0.22, 9.0, float(i) * 1.7 + (0.0 if side > 0 else 1.2))
	# Antennae.
	for side in [-1, 1]:
		var antenna := _add_block(Vector3(0.055, 0.28, 0.055), Vector3(float(side) * 0.20, 0.52, -0.26), Vector3(0, 0, float(side) * -18.0), pink, 2.6)
		_add_block(Vector3(0.09, 0.09, 0.09), Vector3(float(side) * 0.25, 0.66, -0.26), Vector3.ZERO, Color.WHITE, 4.0)
		_add_animated(antenna, Vector3(0, 1, 0), 0.12, 4.0, float(side))


func _tick_ai(delta: float) -> void:
	attack_cooldown = maxf(0.0, attack_cooldown - delta)
	_orbit_angle += delta * (0.55 + float(tier) * 0.1) * aggression
	var prediction := predict_player(0.15)
	_orbit_radius = lerpf(_orbit_radius, 5.4 if player.current_gear > 0 else 3.4, delta * 0.6)
	var target := prediction + Vector3(cos(_orbit_angle), 0, sin(_orbit_angle)) * _orbit_radius
	target.y = player.global_position.y + hover_height + sin(_t * 3.1 + _bob_phase) * 0.35
	fly_toward(target, move_speed * aggression, 24.0, delta)

	var distance := distance_to_player()
	if distance < 1.55 and attack_cooldown <= 0.0:
		attack_cooldown = 1.25
		player.take_damage(7.0, self, false)
		VFX.impact(get_parent(), player.global_position + Vector3(0, 1.0, 0), Vector3.UP, color)
		velocity += (global_position - player.global_position).normalized() * 4.0
	elif distance < 2.6 and attack_cooldown <= 0.2 and player.get_speed_ratio() < 0.25:
		attack_cooldown = 0.9
		player.take_damage(5.0, self, false)
