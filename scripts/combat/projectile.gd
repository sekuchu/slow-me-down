class_name EnemyProjectile
extends Area3D
## Physics-step swept projectile. A ray query between frames prevents tunneling
## through the player even while both are moving at extreme speed.

var velocity := Vector3.ZERO
var damage := 9.0
var lifetime := 5.0
var color := Color("#ffb347")
var player: Node3D
var source_label := "tracker"
var _mesh: MeshInstance3D
var _t := 0.0


func _ready() -> void:
	collision_layer = 8
	collision_mask = 0
	monitoring = false
	monitorable = true
	add_to_group("projectile")
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.18
	shape.shape = sphere
	add_child(shape)
	_mesh = MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.16
	mesh.height = 0.32
	mesh.radial_segments = 8
	mesh.rings = 4
	_mesh.mesh = mesh
	_mesh.material_override = VFX.emissive(color, 7.0)
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh)
	var halo := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.22
	torus.outer_radius = 0.30
	torus.rings = 12
	torus.ring_segments = 4
	halo.mesh = torus
	halo.material_override = VFX.emissive(color, 4.0, true)
	add_child(halo)
	halo.rotation_degrees.x = 90.0
	set_physics_process(true)


func setup(target: Node3D, direction: Vector3, speed: float, dmg: float, tint: Color = Color("#ffb347"), label: String = "tracker") -> void:
	player = target
	velocity = direction.normalized() * speed
	damage = dmg
	color = tint
	source_label = label
	if _mesh:
		_mesh.material_override = VFX.emissive(color, 7.0)


func _physics_process(delta: float) -> void:
	if player != null and is_instance_valid(player) and bool(player.get("time_freeze_active")):
		return
	lifetime -= delta
	_t += delta
	if lifetime <= 0.0 or not is_inside_tree():
		queue_free()
		return
	if _mesh:
		_mesh.rotate_y(delta * 12.0)
		_mesh.rotate_x(delta * 7.0)
	var from := global_position
	var to := from + velocity * delta
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(from, to, 1 | 2)
	query.exclude = [get_rid()]
	query.collide_with_areas = false
	query.collide_with_bodies = true
	var hit := space.intersect_ray(query)
	if not hit.is_empty():
		var collider = hit.get("collider")
		if collider != null and collider.has_method("take_damage"):
			collider.take_damage(damage, self, true)
		VFX.impact(get_parent(), hit.get("position", to), hit.get("normal", Vector3.UP), color)
		AudioDirector.play_sfx("projectile_impact", -14.0, 1.1)
		queue_free()
		return
	global_position = to
	if player != null and is_instance_valid(player):
		if global_position.distance_to(player.global_position + Vector3(0, 1.0, 0)) < 0.95:
			if player.has_method("take_damage"):
				player.take_damage(damage, self, true)
			VFX.impact(get_parent(), global_position, -velocity.normalized(), color)
			queue_free()


func take_damage(_amount: float, _dir: Vector3 = Vector3.ZERO, _source: Node = null) -> void:
	VFX.impact(get_parent(), global_position, Vector3.UP, color)
	AudioDirector.play_sfx("projectile_impact", -10.0, 1.4)
	queue_free()


func deflect(_direction: Vector3 = Vector3.ZERO) -> void:
	take_damage(0.0)
