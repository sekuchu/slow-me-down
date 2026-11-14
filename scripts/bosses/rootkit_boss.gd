class_name RootkitBoss
extends EnemyBase
## ROOTKIT//WARDEN — a mirror-match boss. It predicts your trajectory, dashes
## through it, fans projectiles across the arena, and turns the floor into a
## lethal expanding ring when you try to circle-strafe.

signal phase_changed(phase: int)

var arena_center := Vector3.ZERO
var state := "intro"
var state_timer := 2.2
var phase := 1
var _attack_cooldown := 3.0
var _summon_cooldown := 14.0
var _dash_dir := Vector3.ZERO
var _dash_hit := false
var _trail_timer := 0.0
var _orbit_angle := 0.0
var _core: MeshInstance3D
var _core_mat: StandardMaterial3D
var _rings: Array[MeshInstance3D] = []
var _arms: Array[Node3D] = []


func _init() -> void:
	tier = 4
	max_health = 1100.0
	move_speed = 45.0
	body_radius = 3.0
	hover_height = 3.6
	visual_scale = 3.4
	color = Color("#ff2f87")
	_eye_color = Color("#ff3355")
	attack_cooldown = 2.0
	aggression = 1.15
	state_timer = 2.2


func _ready() -> void:
	super()
	if arena_center == Vector3.ZERO:
		arena_center = global_position
	_attack_cooldown = 2.4
	AudioDirector.play_sfx("boss_roar", 0.0, 0.8)
	VFX.ring_pulse(get_parent(), global_position, color, 8.0, 0.8)
	phase_changed.emit(1)


func _build_visual() -> void:
	var shell := MeshInstance3D.new()
	var shell_mesh := BoxMesh.new()
	shell_mesh.size = Vector3(1.55, 2.45, 1.15)
	shell.mesh = shell_mesh
	var shell_mat := StandardMaterial3D.new()
	shell_mat.albedo_color = Color("#181326")
	shell_mat.metallic = 0.65
	shell_mat.roughness = 0.28
	shell_mat.emission_enabled = true
	shell_mat.emission = Color("#4d0d2c")
	shell_mat.emission_energy_multiplier = 1.2
	shell.material_override = shell_mat
	_visual_root.add_child(shell)
	_flash_materials.append({"mat": shell_mat, "energy": 1.2})

	# Head and crown give the Warden a humanoid silhouette at range.
	var head := MeshInstance3D.new()
	var head_mesh := BoxMesh.new()
	head_mesh.size = Vector3(0.82, 0.72, 0.68)
	head.mesh = head_mesh
	head.position = Vector3(0, 1.55, -0.08)
	head.material_override = shell_mat
	_visual_root.add_child(head)
	var visor := MeshInstance3D.new()
	var visor_mesh := BoxMesh.new()
	visor_mesh.size = Vector3(0.66, 0.13, 0.04)
	visor.mesh = visor_mesh
	visor.position = Vector3(0, 1.60, -0.45)
	visor.material_override = VFX.emissive(Color.WHITE, 10.0)
	_visual_root.add_child(visor)
	for side in [-1, 1]:
		var horn := MeshInstance3D.new()
		var horn_mesh := PrismMesh.new()
		horn_mesh.size = Vector3(0.12, 0.65, 0.12)
		horn.mesh = horn_mesh
		horn.position = Vector3(float(side) * 0.42, 2.05, 0.0)
		horn.rotation_degrees.z = float(side) * -24.0
		horn.material_override = VFX.emissive(color, 3.0)
		_visual_root.add_child(horn)
		var shoulder := MeshInstance3D.new()
		var shoulder_mesh := BoxMesh.new()
		shoulder_mesh.size = Vector3(0.75, 0.42, 0.85)
		shoulder.mesh = shoulder_mesh
		shoulder.position = Vector3(float(side) * 1.05, 0.98, 0.0)
		shoulder.rotation_degrees.z = float(side) * 12.0
		shoulder.material_override = shell_mat
		_visual_root.add_child(shoulder)
		var shoulder_edge := MeshInstance3D.new()
		var edge_mesh := BoxMesh.new()
		edge_mesh.size = Vector3(0.78, 0.05, 0.88)
		shoulder_edge.mesh = edge_mesh
		shoulder_edge.position = Vector3(float(side) * 1.05, 1.19, 0.0)
		shoulder_edge.material_override = VFX.emissive(color, 4.0)
		_visual_root.add_child(shoulder_edge)
	# Back halo.
	var halo := MeshInstance3D.new()
	var halo_torus := TorusMesh.new()
	halo_torus.inner_radius = 1.9
	halo_torus.outer_radius = 2.02
	halo_torus.rings = 48
	halo_torus.ring_segments = 4
	halo.mesh = halo_torus
	halo.position = Vector3(0, 0.65, 0.7)
	halo.rotation_degrees.x = 90.0
	halo.material_override = VFX.emissive(color, 3.0, true)
	_visual_root.add_child(halo)

	_core = MeshInstance3D.new()
	var core_mesh := SphereMesh.new()
	core_mesh.radius = 0.46
	core_mesh.height = 0.92
	core_mesh.radial_segments = 16
	core_mesh.rings = 8
	_core.mesh = core_mesh
	_core_mat = VFX.emissive(color, 8.0)
	_core.material_override = _core_mat
	_core.position = Vector3(0, 0.25, -0.6)
	_visual_root.add_child(_core)

	var crown := MeshInstance3D.new()
	var crown_mesh := CylinderMesh.new()
	crown_mesh.top_radius = 0.05
	crown_mesh.bottom_radius = 0.85
	crown_mesh.height = 1.4
	crown_mesh.radial_segments = 4
	crown.mesh = crown_mesh
	crown.position = Vector3(0, 1.65, 0)
	crown.rotation_degrees = Vector3(180, 45, 0)
	crown.material_override = VFX.emissive(color, 2.0, true)
	_visual_root.add_child(crown)

	for i in 3:
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 1.65 + float(i) * 0.32
		torus.outer_radius = 1.72 + float(i) * 0.32
		torus.rings = 40
		torus.ring_segments = 6
		ring.mesh = torus
		ring.material_override = VFX.emissive(color if i != 1 else Color("#49f7ff"), 3.0, true)
		ring.rotation_degrees = Vector3(65 + i * 18, i * 30, 20 - i * 12)
		_visual_root.add_child(ring)
		_rings.append(ring)

	for side in [-1, 1]:
		var arm := Node3D.new()
		arm.position = Vector3(float(side) * 1.0, 0.2, 0)
		_visual_root.add_child(arm)
		var forearm := MeshInstance3D.new()
		var forearm_mesh := BoxMesh.new()
		forearm_mesh.size = Vector3(0.22, 0.22, 2.4)
		forearm.mesh = forearm_mesh
		forearm.position = Vector3(0, 0, -1.1)
		forearm.material_override = VFX.emissive(color, 2.5)
		arm.add_child(forearm)
		var blade := MeshInstance3D.new()
		var blade_mesh := PrismMesh.new()
		blade_mesh.size = Vector3(0.5, 0.10, 1.2)
		blade.mesh = blade_mesh
		blade.position = Vector3(0, 0, -2.8)
		blade.rotation_degrees = Vector3(90, 0, 0)
		blade.material_override = VFX.emissive(Color.WHITE, 5.0)
		arm.add_child(blade)
		_arms.append(arm)

	var eye := MeshInstance3D.new()
	var eye_mesh := SphereMesh.new()
	eye_mesh.radius = 0.13
	eye_mesh.height = 0.26
	eye.mesh = eye_mesh
	eye.position = Vector3(0, 0.72, -1.03)
	eye.material_override = VFX.emissive(Color.WHITE, 12.0)
	_visual_root.add_child(eye)
	var chest := MeshInstance3D.new()
	var chest_mesh := BoxMesh.new()
	chest_mesh.size = Vector3(1.0, 0.38, 0.08)
	chest.mesh = chest_mesh
	chest.position = Vector3(0, -0.45, -0.61)
	chest.material_override = VFX.emissive(color, 4.0, true)
	_visual_root.add_child(chest)
	var aura := OmniLight3D.new()
	aura.light_color = Color("#ff3b78")
	aura.light_energy = 4.6
	aura.omni_range = 18.0
	aura.position = Vector3(0, 0, -0.5)
	_visual_root.add_child(aura)


func _tick_ai(delta: float) -> void:
	_attack_cooldown = maxf(0.0, _attack_cooldown - delta)
	_summon_cooldown -= delta
	for i in _rings.size():
		_rings[i].rotation.y += delta * (0.5 + float(i) * 0.35)
		_rings[i].rotation.x += delta * 0.18
	for i in _arms.size():
		_arms[i].rotation.x = sin(_t * 2.2 + float(i) * PI) * 0.18
	if _core_mat:
		_core_mat.emission_energy_multiplier = 7.0 + sin(_t * 5.0) * 2.0

	if phase == 1 and health <= max_health * 0.5 and not dead:
		phase = 2
		phase_changed.emit(2)
		AudioDirector.play_sfx("boss_roar", 2.0, 1.1)
		VFX.ring_pulse(get_parent(), global_position, color, 12.0, 0.8)
		aggression = 1.35
		_summon_cooldown = 3.0

	if phase == 2 and _summon_cooldown <= 0.0:
		_summon_cooldown = 14.0
		var world := get_tree().get_first_node_in_group("game_world")
		if world != null and world.has_method("spawn_boss_adds"):
			world.spawn_boss_adds(self)

	if stun_timer > 0.0:
		return

	_visual_root.look_at(player.global_position + Vector3(0, 0.6, 0), Vector3.UP, true)

	match state:
		"intro":
			state_timer -= delta
			velocity = velocity.move_toward(Vector3.ZERO, 20.0 * delta)
			if state_timer <= 0.0:
				state = "stalk"
		"stalk":
			_orbit_angle += delta * 0.42 * aggression
			var target := player.global_position + Vector3(cos(_orbit_angle), 0, sin(_orbit_angle)) * 10.0
			target.y = player.global_position.y + hover_height
			fly_toward(target, move_speed * aggression, 24.0, delta)
			if _attack_cooldown <= 0.0:
				_choose_attack()
		"telegraph_dash":
			state_timer -= delta
			velocity = velocity.move_toward(Vector3.ZERO, 40.0 * delta)
			if state_timer <= 0.0:
				_start_dash()
		"dash":
			state_timer -= delta
			velocity = _dash_dir * (110.0 if phase == 2 else 95.0)
			_trail_timer -= delta
			if _trail_timer <= 0.0:
				_trail_timer = 0.045
				VFX.afterimage(get_parent(), global_transform, color, 0.24)
			if not _dash_hit and global_position.distance_to(player.global_position + Vector3(0, 1.0, 0)) < 2.9:
				_dash_hit = true
				player.take_damage(31.0 if phase == 1 else 39.0, self, true)
				VFX.impact(get_parent(), player.global_position + Vector3(0, 1.0, 0), -_dash_dir, color)
				AudioDirector.play_sfx("hit_heavy", 0.0, 0.8)
			if state_timer <= 0.0:
				_enter_recover(0.85)
		"fan_charge":
			state_timer -= delta
			velocity = velocity.move_toward(Vector3.ZERO, 30.0 * delta)
			if _core_mat:
				_core_mat.emission_energy_multiplier = 6.0 + sin(_t * 30.0) * 4.0
			if state_timer <= 0.0:
				_fire_fan()
				_enter_recover(0.95)
		"ring_charge":
			state_timer -= delta
			velocity = velocity.move_toward(Vector3.ZERO, 38.0 * delta)
			if state_timer <= 0.0:
				_slam_ring()
				_enter_recover(1.0)
		"recover":
			state_timer -= delta
			velocity = velocity.move_toward(Vector3.ZERO, 22.0 * delta)
			if state_timer <= 0.0:
				state = "stalk"
				_attack_cooldown = 1.6 if phase == 1 else 1.05
			if phase == 2 and _attack_cooldown <= 0.0:
				state = "stalk"


func _choose_attack() -> void:
	var distance := distance_to_player()
	if distance > 18.0:
		state = "fan_charge"
		state_timer = 0.9
		AudioDirector.play_sfx("alarm", -8.0, 0.75)
	elif distance < 8.5:
		state = "ring_charge"
		state_timer = 0.95
		AudioDirector.play_sfx("alarm", -6.0, 0.7)
	else:
		state = "telegraph_dash"
		state_timer = 0.62 if phase == 1 else 0.45
		AudioDirector.play_sfx("alarm", -5.0, 0.95)
		VFX.ring_pulse(get_parent(), global_position, color, 4.5, 0.5)


func _start_dash() -> void:
	state = "dash"
	state_timer = 0.38
	_dash_hit = false
	_trail_timer = 0.0
	var aim := predict_player(0.22)
	aim.y = player.global_position.y + 1.0
	_dash_dir = (aim - global_position).normalized()
	var safe_dash := safe_dash_direction(_dash_dir, 12.0)
	safe_dash.y = _dash_dir.y
	_dash_dir = safe_dash.normalized()
	AudioDirector.play_sfx("phase_dash", -1.0, 0.65)
	VFX.ring_pulse(get_parent(), global_position, color, 5.0, 0.3)


func _enter_recover(duration: float) -> void:
	state = "recover"
	state_timer = duration
	_attack_cooldown = maxf(_attack_cooldown, 0.4)


func _fire_fan() -> void:
	var origin := global_position + Vector3(0, 0.2, 0)
	var aim := predict_player(0.55) + Vector3(0, 1.0, 0)
	var base_dir := (aim - origin).normalized()
	var count := 7 if phase == 1 else 9
	for i in count:
		var spread := (float(i) - float(count - 1) * 0.5) * 0.085
		var dir := base_dir.rotated(Vector3.UP, spread)
		dir = dir.rotated(Vector3.RIGHT, _rng.randf_range(-0.03, 0.03))
		var p := EnemyProjectile.new()
		get_parent().add_child(p)
		p.global_position = origin + base_dir * 1.7
		p.setup(player, dir.normalized(), 31.0, 8.0, color, "boss")
	VFX.ring_pulse(get_parent(), origin, color, 4.0, 0.35)
	AudioDirector.play_sfx("projectile_fire", 0.0, 0.7)
	AudioDirector.play_sfx("boss_roar", -10.0, 0.9)


func _slam_ring() -> void:
	var wave := BossShockwave.new()
	get_parent().add_child(wave)
	wave.setup(player, Vector3(global_position.x, player.global_position.y + 0.15, global_position.z))
	VFX.ring_pulse(get_parent(), global_position + Vector3(0, -2.1, 0), color, 7.0, 0.5)
	camera_shake_for_player(0.5)
	AudioDirector.play_sfx("shockwave", 1.0, 0.65)


func camera_shake_for_player(amount: float) -> void:
	if player != null and is_instance_valid(player) and player.camera_rig:
		player.camera_rig.add_trauma(amount)


func on_parried() -> void:
	super()
	state = "recover"
	state_timer = 1.8
	velocity = Vector3.ZERO
	_dash_hit = true
	VFX.ring_pulse(get_parent(), global_position, Color("#74ffb2"), 6.0, 0.4)


func _die(_big: bool = false) -> void:
	state = "dead"
	velocity = Vector3.ZERO
	super._die(true)
