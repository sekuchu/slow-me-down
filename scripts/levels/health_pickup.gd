class_name HealthPickup
extends Area3D
## Recovered cache of system integrity. Also clears the Overclock one-hit state.

var amount := 35.0
var collected := false
var _spin: Node3D
var _t := 0.0


func _ready() -> void:
	collision_layer = 16
	collision_mask = 2
	add_to_group("pickup")
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 1.3
	shape.shape = sphere
	add_child(shape)
	_spin = Node3D.new()
	add_child(_spin)
	var core := MeshInstance3D.new()
	var core_mesh := SphereMesh.new()
	core_mesh.radius = 0.30
	core_mesh.height = 0.60
	core_mesh.radial_segments = 6
	core_mesh.rings = 3
	core.mesh = core_mesh
	core.material_override = VFX.emissive(Color("#74ffb2"), 5.0)
	_spin.add_child(core)
	for i in 2:
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.50 + i * 0.14
		torus.outer_radius = 0.54 + i * 0.14
		torus.rings = 24
		torus.ring_segments = 4
		ring.mesh = torus
		ring.material_override = VFX.emissive(Color("#74ffb2"), 3.0, true)
		ring.rotation_degrees = Vector3(70 + i * 40, i * 35, 0)
		_spin.add_child(ring)
	var light := OmniLight3D.new()
	light.light_color = Color("#74ffb2")
	light.light_energy = 1.2
	light.omni_range = 5.0
	add_child(light)
	body_entered.connect(_on_body_entered)
	set_process(true)


func _process(delta: float) -> void:
	_t += delta
	_spin.rotation.y += delta * 1.3
	_spin.position.y = sin(_t * 2.4) * 0.12


func _on_body_entered(body: Node3D) -> void:
	if collected:
		return
	if body is PlayerController:
		collected = true
		body.heal(amount)
		AudioDirector.play_sfx("heal", 1.0, 1.0)
		VFX.ring_pulse(get_parent(), global_position, Color("#74ffb2"), 4.0, 0.5)
		VFX.spark_burst(get_parent(), global_position, Color("#74ffb2"), 22, 8.0)
		queue_free()
