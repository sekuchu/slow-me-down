class_name EscapePortal
extends Area3D
## The last exit out of the machine. Reached only by outrunning the shutdown.

signal reached

var triggered := false
var _ring_root: Node3D
var _t := 0.0


func _ready() -> void:
	collision_layer = 16
	collision_mask = 2
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 5.0
	shape.shape = sphere
	shape.position.y = 4.0
	add_child(shape)
	_ring_root = Node3D.new()
	_ring_root.position.y = 4.0
	add_child(_ring_root)
	for i in 4:
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 3.2 + i * 0.35
		torus.outer_radius = 3.36 + i * 0.35
		torus.rings = 64
		torus.ring_segments = 8
		ring.mesh = torus
		ring.material_override = VFX.emissive(Color("#49f7ff") if i % 2 == 0 else Color.WHITE, 6.0, true)
		ring.rotation_degrees = Vector3(90 if i % 2 == 0 else 0, i * 23, 0)
		_ring_root.add_child(ring)
	var disc := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(6.2, 6.2)
	disc.mesh = quad
	var mat := VFX.emissive(Color("#9ffcff"), 1.4, true)
	mat.albedo_color = Color(0.2, 0.9, 1.0, 0.10)
	disc.material_override = mat
	disc.position.z = 0.02
	_ring_root.add_child(disc)
	var light := OmniLight3D.new()
	light.light_color = Color("#49f7ff")
	light.light_energy = 3.0
	light.omni_range = 24.0
	light.position.y = 3.0
	add_child(light)
	body_entered.connect(_on_body_entered)
	set_process(true)


func _process(delta: float) -> void:
	_t += delta
	_ring_root.rotation.z += delta * 0.5
	_ring_root.rotation.y = sin(_t * 0.5) * 0.2


func _on_body_entered(body: Node3D) -> void:
	if triggered:
		return
	if body is PlayerController:
		triggered = true
		AudioDirector.play_sfx("portal", 2.0, 1.0)
		VFX.explosion(get_parent(), global_position + Vector3(0, 4.0, 0), Color("#49f7ff"), 14.0)
		reached.emit()
