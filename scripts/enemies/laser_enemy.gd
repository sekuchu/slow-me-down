class_name BeamerEnemy
extends EnemyBase
## Tall support enemy. Keeps its distance, plants a telegraph on a random point
## near the player, then drags a wobbly laser across that point for a few seconds.

var _laser_cd := 3.5
var _strafe_phase := 0.0


func _init() -> void:
	tier = 4
	max_health = 260.0
	move_speed = 24.0
	body_radius = 1.05
	hover_height = 3.0
	visual_scale = 3.2
	color = Color("#d94635")
	_eye_color = Color("#ffd35a")
	attack_cooldown = 1.0

func _ready() -> void:
	_strafe_phase = randf() * TAU
	super()
	_marker_height = 14.0
	if _marker != null:
		_marker.position.y = _marker_height
	if _far_billboard != null:
		_far_billboard.position.y = _marker_height * 0.52


func _build_visual() -> void:
	var shell := Color("#3a1718")
	var plate := Color("#a83b2c")
	var gold := Color("#f2c15e")
	var eye := Color("#ffd35a")
	# Two heavy legs and a tall segmented body.
	for side in [-1, 1]:
		for i in 2:
			_add_block(Vector3(0.28, 1.5, 0.30), Vector3(float(side) * 0.42, -0.65 + float(i) * 0.28, -0.15 + float(i) * 0.42), Vector3(0, 0, float(side) * 9.0), shell, 1.5)
	_add_block(Vector3(1.25, 2.4, 1.05), Vector3(0, 1.15, 0), Vector3.ZERO, plate, 2.8)
	_add_block(Vector3(1.55, 0.35, 1.20), Vector3(0, 2.25, 0), Vector3.ZERO, gold, 4.0)
	_add_block(Vector3(0.95, 0.95, 0.82), Vector3(0, 2.85, -0.10), Vector3.ZERO, shell, 2.8)
	_add_eye(Vector3(0, 2.88, -0.54), 0.44, eye, 8.0)
	# Antenna / emitter crown and shoulder vanes.
	for side in [-1, 1]:
		var vane := _add_block(Vector3(0.16, 1.4, 0.16), Vector3(float(side) * 0.78, 2.15, 0.05), Vector3(0, 0, float(side) * -26.0), gold, 4.0)
		_add_animated(vane, Vector3(0, 1, 0), 0.12, 2.2, float(side))
		_add_block(Vector3(0.45, 0.30, 0.34), Vector3(float(side) * 0.55, 1.65, -0.42), Vector3.ZERO, Color("#ff7b42"), 5.0)
	var crown := _add_block(Vector3(0.34, 1.0, 0.34), Vector3(0, 3.75, 0), Vector3.ZERO, gold, 5.0)
	_add_animated(crown, Vector3(0, 1, 0), 0.10, 1.8, 0.0)
	_add_block(Vector3(0.65, 0.18, 0.65), Vector3(0, 4.28, 0), Vector3.ZERO, Color("#ff3b2f"), 9.0)


func _tick_ai(delta: float) -> void:
	_laser_cd -= delta
	_strafe_phase += delta * 0.5
	var forward := -player.camera_rig.global_basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var right := player.camera_rig.global_basis.x
	right.y = 0.0
	right = right.normalized()
	var desired := player.global_position + forward * 24.0 + right * sin(_strafe_phase) * 10.0
	desired.y = player.global_position.y + 1.0
	fly_toward(desired, move_speed * aggression, 22.0, delta)
	if _laser_cd <= 0.0:
		_laser_cd = randf_range(3.4, 5.1)
		var aim := Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0)).normalized()
		var offset := aim * randf_range(3.0, 6.0)
		var target := player.global_position + offset
		var beam := LaserBeam.new()
		get_parent().add_child(beam)
		beam.setup(player, global_position + Vector3(0, 12.5, 0), target)
		VFX.ring_pulse(get_parent(), global_position + Vector3(0, 12.5, 0), color, 2.2, 0.35)
		AudioDirector.play_sfx("overclock", -7.0, 0.55)
		attack_cooldown = 1.2
