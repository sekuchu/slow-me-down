class_name ShutdownWave
extends Node3D
## The machine's shutdown front. A 30-metre wall of collapsing execution that
## accelerates, shakes the camera, and deletes anything it touches.

signal caught

var player: PlayerController
var active := false
var speed := 28.0
var max_speed := 38.0
var _distance := 0.0
var _alarm_timer := 0.0
var _t := 0.0
var _front_strips: Array[MeshInstance3D] = []
var _layers: Array[MeshInstance3D] = []
var _particles: CPUParticles3D


func _ready() -> void:
	add_to_group("shutdown_wave")
	_build()
	set_physics_process(true)


func _build() -> void:
	var back_mat := VFX.emissive(Color("#ff143c"), 2.0, true)
	back_mat.albedo_color = Color(0.6, 0.02, 0.08, 0.58)
	back_mat.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
	for i in 3:
		var layer := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(60.0 - i * 1.2, 30.0, 1.6)
		layer.mesh = box
		var mat := VFX.emissive(Color("#ff2f5b") if i != 1 else Color.WHITE, 3.0 - i * 0.5, true)
		mat.albedo_color = Color(1.0, 0.10 + i * 0.05, 0.18, 0.18 - i * 0.035)
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		layer.material_override = mat
		layer.position.z = 0.7 - i * 0.7
		layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(layer)
		_layers.append(layer)
	# A solid dark backing so the wave reads as an object, not just a glow.
	var backing := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(60.0, 30.0, 0.8)
	backing.mesh = box
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color("#090006")
	bm.emission_enabled = true
	bm.emission = Color("#5d0010")
	bm.emission_energy_multiplier = 2.0
	backing.material_override = bm
	backing.position.z = 1.6
	backing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(backing)
	# Vertical execution lines on the leading edge.
	for i in 28:
		var strip := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.22, 29.2, 0.12)
		strip.mesh = mesh
		var mat := VFX.emissive(Color.WHITE if i % 4 == 0 else Color("#ff4b5f"), 7.0)
		strip.material_override = mat
		strip.position = Vector3(-29.0 + float(i) * (58.0 / 27.0), 0.0, -0.95)
		add_child(strip)
		_front_strips.append(strip)
	var bars := MeshInstance3D.new()
	var bars_mesh := BoxMesh.new()
	bars_mesh.size = Vector3(60, 0.45, 0.2)
	bars.mesh = bars_mesh
	bars.material_override = VFX.emissive(Color.WHITE, 8.0)
	bars.position = Vector3(0, 14.1, -0.95)
	add_child(bars)
	var bars2 := MeshInstance3D.new()
	bars2.mesh = bars_mesh
	bars2.material_override = VFX.emissive(Color("#ff2f87"), 6.0)
	bars2.position = Vector3(0, -14.1, -0.95)
	add_child(bars2)

	_particles = CPUParticles3D.new()
	_particles.amount = 90
	_particles.lifetime = 1.2
	_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_particles.emission_box_extents = Vector3(29.0, 14.0, 0.2)
	_particles.direction = Vector3(0, 0, 1)
	_particles.spread = 35.0
	_particles.initial_velocity_min = 3.0
	_particles.initial_velocity_max = 16.0
	_particles.gravity = Vector3(0, 1.0, 0)
	_particles.scale_amount_min = 0.4
	_particles.scale_amount_max = 2.2
	_particles.color = Color(1.0, 0.18, 0.28, 0.6)
	var quad := QuadMesh.new()
	quad.size = Vector2(0.5, 0.5)
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(1.0, 0.16, 0.25, 0.5)
	pmat.emission_enabled = true
	pmat.emission = Color("#ff2e5b")
	pmat.emission_energy_multiplier = 3.0
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	quad.material = pmat
	_particles.mesh = quad
	_particles.position.z = -1.0
	add_child(_particles)

	var light := OmniLight3D.new()
	light.light_color = Color("#ff2f5b")
	light.light_energy = 16.0
	light.omni_range = 90.0
	light.position.y = 4.0
	add_child(light)


func setup(target: PlayerController, start_position: Vector3) -> void:
	player = target
	global_position = start_position


func activate() -> void:
	active = true
	visible = true


func _physics_process(delta: float) -> void:
	_t += delta
	if not active:
		return
	speed = minf(max_speed, speed + delta * 0.10)
	global_position.z -= speed * delta
	_alarm_timer -= delta
	if _alarm_timer <= 0.0:
		_alarm_timer = 2.6
		AudioDirector.play_sfx("shutdown", -9.0, 0.8)
	# Digital interference across the wall.
	for i in _front_strips.size():
		if _front_strips[i].material_override is StandardMaterial3D:
			var mat: StandardMaterial3D = _front_strips[i].material_override
			mat.emission_energy_multiplier = 5.0 + 3.0 * absf(sin(_t * (4.0 + float(i) * 0.37)))
	if player != null and is_instance_valid(player):
		var distance := global_position.z - player.global_position.z
		if distance < 70.0 and player.alive:
			var amount := clampf((70.0 - distance) / 70.0, 0.0, 1.0)
			player.camera_rig.add_trauma(amount * 0.07)
		if distance <= 1.0 and player.alive:
			active = false
			caught.emit()
			player.take_damage(9999.0, self, false)


func distance_to_player() -> float:
	if player == null or not is_instance_valid(player):
		return 0.0
	return global_position.z - player.global_position.z
