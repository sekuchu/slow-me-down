class_name SteamVent
extends Node3D
## Overheating heat pipe. Warns, then vents burning steam for a short window.
## Sliding under the plume or steering around it preserves momentum.

var player: PlayerController
var active := true
var cycle := 0.0
var state := "idle"
var cooldown := 0.0
var _damage_done := false
var _ring: MeshInstance3D
var _ring_mat: StandardMaterial3D
var _steam: CPUParticles3D
var _light: OmniLight3D


func _ready() -> void:
	add_to_group("hazard")
	_build()
	cycle = randf_range(0.0, 2.0)


func _build() -> void:
	var base := MeshInstance3D.new()
	var base_mesh := CylinderMesh.new()
	base_mesh.top_radius = 0.72
	base_mesh.bottom_radius = 0.82
	base_mesh.height = 0.14
	base_mesh.radial_segments = 16
	base.mesh = base_mesh
	base.position.y = 0.07
	base.material_override = VFX.emissive(Color("#ff3b4e"), 1.2)
	add_child(base)
	var grate := MeshInstance3D.new()
	var grate_mesh := CylinderMesh.new()
	grate_mesh.top_radius = 0.52
	grate_mesh.bottom_radius = 0.52
	grate_mesh.height = 0.2
	grate_mesh.radial_segments = 12
	grate.mesh = grate_mesh
	grate.position.y = 0.16
	grate.material_override = VFX.emissive(Color("#ffb347"), 0.7)
	add_child(grate)

	_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.88
	torus.outer_radius = 0.94
	torus.rings = 28
	torus.ring_segments = 4
	_ring.mesh = torus
	_ring_mat = VFX.emissive(Color("#ffb347"), 2.0, true)
	_ring.material_override = _ring_mat
	_ring.position.y = 0.18
	add_child(_ring)

	_steam = CPUParticles3D.new()
	_steam.amount = 28
	_steam.lifetime = 1.25
	_steam.explosiveness = 0.7
	_steam.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_steam.emission_sphere_radius = 0.45
	_steam.direction = Vector3(0, 1, 0)
	_steam.spread = 12.0
	_steam.initial_velocity_min = 5.0
	_steam.initial_velocity_max = 9.0
	_steam.gravity = Vector3(0, 2.0, 0)
	_steam.damping_min = 2.0
	_steam.damping_max = 3.0
	_steam.scale_amount_min = 0.6
	_steam.scale_amount_max = 1.8
	_steam.color = Color(1.0, 0.78, 0.62, 0.30)
	var quad := QuadMesh.new()
	quad.size = Vector2(0.45, 0.45)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.75, 0.55, 0.20)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	quad.material = mat
	_steam.mesh = quad
	_steam.position.y = 0.25
	_steam.emitting = false
	add_child(_steam)

	_light = OmniLight3D.new()
	_light.light_color = Color("#ff7a3c")
	_light.light_energy = 0.0
	_light.omni_range = 5.0
	_light.position.y = 0.8
	add_child(_light)


func setup(target: PlayerController) -> void:
	player = target


func _physics_process(delta: float) -> void:
	if not active:
		return
	cycle += delta
	match state:
		"idle":
			if cycle > 2.4:
				state = "warning"
				cycle = 0.0
				AudioDirector.play_sfx("alarm", -19.0, 1.6)
		"warning":
			var pulse := 0.5 + 0.5 * sin(cycle * 34.0)
			_ring_mat.emission_energy_multiplier = 2.0 + pulse * 5.0
			if cycle > 0.85:
				state = "vent"
				cycle = 0.0
				_damage_done = false
				_steam.emitting = true
				_light.light_energy = 2.4
				AudioDirector.play_sfx("shockwave", -12.0, 1.45)
		"vent":
			_ring_mat.emission_energy_multiplier = 8.0
			if not _damage_done and player != null and is_instance_valid(player):
				var d := Vector2(player.global_position.x - global_position.x, player.global_position.z - global_position.z).length()
				var above := player.global_position.y - global_position.y
				if d < 1.65 and above < 2.2:
					_damage_done = true
					player.take_damage(14.0, self, false)
					player.velocity.y = maxf(player.velocity.y, 5.0)
					VFX.spark_burst(get_parent(), player.global_position + Vector3(0, 0.8, 0), Color("#ff7a3c"), 22, 8.0)
			if cycle > 1.15:
				state = "idle"
				cycle = 0.0
				_steam.emitting = false
				_light.light_energy = 0.0
				_ring_mat.emission_energy_multiplier = 2.0
