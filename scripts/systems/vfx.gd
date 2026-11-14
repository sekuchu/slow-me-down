class_name VFX
extends RefCounted
## Lightweight procedural effects. Everything is built from primitives so the
## game has no external art dependency and effects can scale with speed.

static func emissive(color: Color, energy: float = 4.0, transparent: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if transparent:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.disable_receive_shadows = true
	return m


static func spark_burst(parent: Node, pos: Vector3, color: Color, count: int = 18, speed: float = 8.0) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var p := CPUParticles3D.new()
	p.amount = maxi(count, 1)
	p.lifetime = 0.55
	p.one_shot = true
	p.explosiveness = 0.95
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.22
	p.direction = Vector3(0, 1, 0)
	p.spread = 180.0
	p.initial_velocity_min = speed * 0.35
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, -9.0, 0)
	p.damping_min = 2.0
	p.damping_max = 6.0
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.4
	p.color = color
	var quad := QuadMesh.new()
	quad.size = Vector2(0.075, 0.075)
	var mat := emissive(color, 5.0)
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	quad.material = mat
	p.mesh = quad
	parent.add_child(p)
	p.global_position = pos
	p.emitting = true
	p.finished.connect(p.queue_free)


static func impact(parent: Node, pos: Vector3, normal: Vector3, color: Color) -> void:
	spark_burst(parent, pos, color, 20, 10.0)
	ring_pulse(parent, pos, color, 1.4, 0.22, normal)


static func ring_pulse(parent: Node, pos: Vector3, color: Color, radius: float = 3.0, duration: float = 0.45, normal: Vector3 = Vector3.UP) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var mi := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.86
	torus.outer_radius = 1.0
	torus.rings = 32
	torus.ring_segments = 8
	mi.mesh = torus
	var mat := emissive(color, 5.0, true)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.global_position = pos
	if absf(normal.dot(Vector3.UP)) < 0.95:
		var q := Quaternion(Vector3.UP, normal.normalized())
		mi.global_basis = Basis(q)
	mi.scale = Vector3.ONE * maxf(radius * 0.2, 0.05)
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3.ONE * radius, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, duration * 1.1)
	tw.chain().tween_callback(mi.queue_free)


static func beam(parent: Node, from: Vector3, to: Vector3, color: Color, width: float = 0.09, duration: float = 0.20) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var dir := to - from
	var length := dir.length()
	if length < 0.01:
		return
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = width
	cyl.bottom_radius = width * 0.62
	cyl.height = length
	cyl.radial_segments = 8
	mi.mesh = cyl
	var mat := emissive(color, 8.0, true)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	var q := Quaternion(Vector3.UP, dir.normalized())
	mi.global_transform = Transform3D(Basis(q), (from + to) * 0.5)
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3(2.4, 1.0, 2.4), duration)
	tw.tween_property(mat, "albedo_color:a", 0.0, duration)
	tw.chain().tween_callback(mi.queue_free)


static func decoy_burst(parent: Node, pos: Vector3, color: Color) -> void:
	ring_pulse(parent, pos, color, 2.2, 0.35)
	spark_burst(parent, pos, color, 10, 5.0)


static func afterimage(parent: Node, transform: Transform3D, color: Color, duration: float = 0.35) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var mi := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.36
	cap.height = 1.6
	mi.mesh = cap
	var mat := emissive(color, 2.0, true)
	mat.albedo_color.a = 0.32
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.global_transform = transform
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(mat, "albedo_color:a", 0.0, duration)
	tw.tween_property(mi, "scale", Vector3(0.8, 1.1, 0.8), duration)
	tw.chain().tween_callback(mi.queue_free)


static func explosion(parent: Node, pos: Vector3, color: Color, radius: float = 5.0) -> void:
	spark_burst(parent, pos, color, 50, 18.0)
	ring_pulse(parent, pos, color, radius, 0.7)
	ring_pulse(parent, pos + Vector3(0, 0.5, 0), Color.WHITE, radius * 0.65, 0.45)
