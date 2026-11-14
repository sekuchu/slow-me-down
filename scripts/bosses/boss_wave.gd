class_name BossShockwave
extends Node3D
## Expanding ground ring from the Rootkit Warden. It can be jumped or wall-run
## over; standing still is the only guaranteed mistake.

var player: PlayerController
var radius := 1.0
var max_radius := 26.0
var growth := 18.0
var damage := 22.0
var _hit := false
var _mesh: MeshInstance3D
var _material: StandardMaterial3D
var _age := 0.0


func _ready() -> void:
	_mesh = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.88
	torus.outer_radius = 1.0
	torus.rings = 48
	torus.ring_segments = 8
	_mesh.mesh = torus
	_material = VFX.emissive(Color("#ff2e88"), 6.0, true)
	_mesh.material_override = _material
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh)
	scale = Vector3.ONE * radius
	set_physics_process(true)


func setup(target: PlayerController, origin: Vector3) -> void:
	player = target
	global_position = origin


func _physics_process(delta: float) -> void:
	_age += delta
	radius += growth * delta
	if radius > max_radius:
		queue_free()
		return
	scale = Vector3(radius, 1.0, radius)
	if _material:
		_material.albedo_color.a = clampf(1.0 - radius / max_radius, 0.0, 0.9)
	if not _hit and player != null and is_instance_valid(player):
		var d := Vector2(player.global_position.x - global_position.x, player.global_position.z - global_position.z).length()
		if absf(d - radius) < 1.15:
			var above := player.global_position.y - global_position.y
			if above < 1.6 and not player.wall_running:
				_hit = true
				player.take_damage(damage, self, false)
				VFX.impact(get_parent(), player.global_position + Vector3(0, 0.3, 0), Vector3.UP, Color("#ff2e88"))
