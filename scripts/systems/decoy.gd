class_name DigitalDecoy
extends Node3D
## Ghost signature left behind by a gear shift. Predictive enemies bias their aim
## toward the nearest live decoy, wasting their lead on a phantom.

const LIFETIME := 4.2

var lifetime := LIFETIME
var color := Color("#49f7ff")
var _mesh: MeshInstance3D
var _material: StandardMaterial3D
var _t := 0.0
var _base_pos := Vector3.ZERO


func _ready() -> void:
	add_to_group("decoy")
	_base_pos = global_position
	_mesh = MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.34
	cap.height = 1.55
	_mesh.mesh = cap
	_material = VFX.emissive(color, 1.5, true)
	_material.albedo_color.a = 0.32
	_mesh.material_override = _material
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh)

	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.50
	torus.outer_radius = 0.56
	torus.rings = 24
	ring.mesh = torus
	ring.material_override = VFX.emissive(color, 4.0, true)
	ring.position.y = 0.85
	add_child(ring)
	ring.rotation_degrees.x = 90.0

	var tw := create_tween()
	tw.tween_property(self, "scale", Vector3(1.15, 1.1, 1.15), 0.28).set_trans(Tween.TRANS_BACK)
	tw.tween_property(self, "scale", Vector3.ONE, 0.3)
	VFX.decoy_burst(get_parent(), global_position + Vector3(0, 0.9, 0), color)


func _process(delta: float) -> void:
	_t += delta
	lifetime -= delta
	global_position = _base_pos + Vector3(0, sin(_t * 3.2) * 0.06, 0)
	if _material:
		_material.albedo_color.a = clampf(lifetime / 1.0, 0.0, 0.36)
		_material.emission_energy_multiplier = 1.2 + sin(_t * 9.0) * 0.4
	if lifetime <= 0.0:
		queue_free()
