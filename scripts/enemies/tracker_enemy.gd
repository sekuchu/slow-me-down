class_name TrackerEnemy
extends EnemyBase
## Tier 2: keeps range, solves the player's velocity vector, and fires a
## predictive volley at where the player *will* be. Decoys poison its solution.

var _orbit_angle := 0.0
var _charge := 0.0
var _burst_left := 0
var _burst_gap := 0.0
var _laser: MeshInstance3D
var _laser_material: StandardMaterial3D
var _rings: Array[MeshInstance3D] = []
var _wings: Array[MeshInstance3D] = []
var _teleport_cd := 5.0
var _firing := false
var _teleporting := false


func _init() -> void:
	tier = 2
	max_health = 78.0
	move_speed = 32.0
	body_radius = 0.95
	hover_height = 5.0
	visual_scale = 2.0
	color = Color("#c76bff")
	_eye_color = Color("#4de8ff")
	attack_cooldown = randf_range(1.0, 2.4)


func _ready() -> void:
	_orbit_angle = randf() * TAU
	super()


func _build_visual() -> void:
	# Pixel "signal moth": a purple winged eye that spits predictive bolts.
	var purple := Color("#b94dff")
	var purple_dark := Color("#5a1a8a")
	var pink := Color("#ff70c8")
	var blue := Color("#4de8ff")
	_add_block(Vector3(0.56, 0.64, 0.54), Vector3(0, 0, 0), Vector3.ZERO, purple_dark, 2.8)
	_add_block(Vector3(0.46, 0.42, 0.52), Vector3(0, 0.12, -0.02), Vector3.ZERO, purple, 3.6)
	_add_eye(Vector3(0, 0.12, -0.29), 0.34, blue, 8.0)
	for i in 3:
		_add_block(Vector3(0.06, 0.06, 0.06), Vector3(-0.08 + float(i) * 0.08, -0.16, -0.29), Vector3.ZERO, Color.WHITE, 2.0)
	# Big flapping pixel wings.
	for side in [-1, 1]:
		var wing := _add_block(Vector3(1.08, 0.05, 0.58), Vector3(float(side) * 0.78, 0.18, 0.06), Vector3(0, float(side) * -12.0, float(side) * 16.0), pink, 3.0)
		_add_block(Vector3(0.72, 0.04, 0.08), Vector3(float(side) * 0.80, 0.20, 0.22), Vector3(0, float(side) * -12.0, float(side) * 16.0), purple, 4.0)
		_add_animated(wing, Vector3(0, 0, 1), 0.40, 10.0, 0.0 if side > 0 else PI)
		_wings.append(wing)
	# Curling signal tentacles.
	for i in 4:
		var tent := _add_block(Vector3(0.09, 0.30 + float(i % 2) * 0.10, 0.09), Vector3(-0.18 + float(i) * 0.12, -0.38, 0.08), Vector3(0, 0, 8.0 - float(i) * 5.0), purple, 2.4)
		_add_animated(tent, Vector3(1, 0, 0), 0.22, 7.0, float(i) * 1.4)
	# Antennae.
	for side in [-1, 1]:
		var antenna := _add_block(Vector3(0.045, 0.26, 0.045), Vector3(float(side) * 0.18, 0.44, -0.08), Vector3(0, 0, float(side) * -20.0), pink, 2.5)
		_add_block(Vector3(0.08, 0.08, 0.08), Vector3(float(side) * 0.23, 0.58, -0.08), Vector3.ZERO, blue, 5.0)
		_add_animated(antenna, Vector3(0, 1, 0), 0.15, 4.5, float(side))

	_laser = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.018
	cyl.bottom_radius = 0.018
	cyl.height = 1.0
	cyl.radial_segments = 6
	_laser.mesh = cyl
	_laser_material = VFX.emissive(color, 5.0, true)
	_laser.material_override = _laser_material
	_laser.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_laser.visible = false
	add_child(_laser)


func _begin_blink() -> void:
	_teleporting = true
	_teleport_cd = 6.5
	VFX.ring_pulse(get_parent(), global_position, color, 2.6, 0.32)
	AudioDirector.play_sfx("phase_dash", -8.0, 0.75)
	var tw := create_tween()
	tw.tween_property(_visual_root, "scale", Vector3.ONE * 0.08, 0.18)
	tw.tween_callback(func() -> void:
		if player == null or not is_instance_valid(player):
			_teleporting = false
			_visual_root.scale = Vector3.ONE * visual_scale
			return
		var fwd := -player.camera_rig.global_basis.z
		fwd.y = 0.0
		fwd = fwd.normalized()
		var right := player.camera_rig.global_basis.x
		right.y = 0.0
		right = right.normalized()
		global_position = player.global_position + fwd * 12.0 + right * randf_range(-5.0, 5.0) + Vector3(0, 1.0, 0)
		velocity = Vector3.ZERO
		_last_pos = global_position
		VFX.ring_pulse(get_parent(), global_position, color, 3.0, 0.4)
		VFX.spark_burst(get_parent(), global_position, color, 22, 8.0)
		var tw2 := create_tween()
		tw2.tween_property(_visual_root, "scale", Vector3.ONE * visual_scale, 0.24)
		_teleporting = false
	)


func _tick_ai(delta: float) -> void:
	if _teleporting:
		return
	attack_cooldown = maxf(0.0, attack_cooldown - delta)
	_teleport_cd -= delta
	if _teleport_cd <= 0.0 and distance_to_player() > 28.0 and not _firing:
		# Signal Moth winds down, blinks into the player's forward cone, then
		# unfolds back to full scale on the PCB.
		_begin_blink()
		return
	_orbit_angle += delta * 0.40 * aggression
	var target_distance := 13.0
	if player.current_gear >= 2:
		target_distance = 17.0
	var desired_position := predict_player(0.40) + Vector3(cos(_orbit_angle), 0, sin(_orbit_angle)) * target_distance
	desired_position.y = player.global_position.y + hover_height + sin(_t * 1.7) * 0.5
	fly_toward(desired_position, move_speed * aggression, 14.0, delta)
	_visual_root.look_at(player.global_position + Vector3(0, 0.8, 0), Vector3.UP, true)

	if _firing:
		_laser.visible = false
		_burst_gap -= delta
		if _burst_gap <= 0.0 and _burst_left > 0:
			_burst_left -= 1
			_burst_gap = 0.12
			_fire_one()
		if _burst_left <= 0:
			_firing = false
			attack_cooldown = 2.7 / aggression
		return

	if _charge > 0.0:
		_charge -= delta
		_update_laser()
		if _charge <= 0.0:
			_laser.visible = false
			_firing = true
			_burst_left = 3
			_burst_gap = 0.0
		return

	if attack_cooldown <= 0.0 and horizontal_distance_to_player() < 32.0:
		_charge = 0.72 / aggression
		_laser.visible = true
		AudioDirector.play_sfx("alarm", -20.0, 1.5)


func _aim_point() -> Vector3:
	var decoy := decoy_target()
	if decoy != Vector3.INF:
		return decoy + Vector3(0, 1.0, 0)
	var distance := maxf(global_position.distance_to(player.global_position), 4.0)
	var travel := distance / 34.0
	var predicted := player.global_position + Vector3(player.velocity.x, 0, player.velocity.z) * travel * 0.92 + Vector3(0, 1.0, 0)
	return predicted


func _update_laser() -> void:
	var aim := _aim_point()
	var origin := global_position
	var diff := aim - origin
	var length := diff.length()
	if length < 0.05:
		return
	var q := Quaternion(Vector3.UP, diff.normalized())
	_laser.global_transform = Transform3D(Basis(q).scaled(Vector3(1, length, 1)), (origin + aim) * 0.5)
	_laser.visible = true
	_laser_material.albedo_color.a = 0.5 + 0.4 * sin(_t * 22.0)


func _fire_one() -> void:
	if player == null or not is_instance_valid(player):
		return
	var aim := _aim_point()
	var dir := (aim - global_position).normalized()
	var spread := Vector3(_rng.randf_range(-0.035, 0.035), _rng.randf_range(-0.025, 0.025), _rng.randf_range(-0.035, 0.035))
	var p := EnemyProjectile.new()
	get_parent().add_child(p)
	p.global_position = global_position + dir * 0.8
	p.setup(player, (dir + spread).normalized(), 34.0, 9.0, color, "tracker")
	AudioDirector.play_sfx("projectile_fire", -8.0, _rng.randf_range(1.15, 1.3))
	VFX.spark_burst(get_parent(), global_position + dir * 0.8, color, 8, 4.0)


func on_parried() -> void:
	super()
	_charge = 0.0
	_firing = false
	_laser.visible = false
