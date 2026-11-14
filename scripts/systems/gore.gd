class_name Gore
extends RefCounted
## Lightweight, chunky pixel gore: blood burst, persistent floor stains and
## physics-driven ragdoll debris. No external assets.

static func burst(parent: Node, pos: Vector3, tint: Color, scale: float = 1.0) -> void:
	if parent == null:
		return
	var blood := Color("#b5122f").lerp(tint, 0.18)
	var p := CPUParticles3D.new()
	p.amount = int(48 * scale)
	p.lifetime = 1.25
	p.one_shot = true
	p.explosiveness = 1.0
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = 5.0
	p.initial_velocity_max = 16.0 * scale
	p.gravity = Vector3(0, -22.0, 0)
	p.scale_amount_min = 0.55
	p.scale_amount_max = 1.5 * scale
	p.color = blood
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.16, 0.16, 0.16)
	var mat := VFX.emissive(blood, 1.6)
	p.mesh = mesh
	p.material_override = mat
	p.position = pos
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)


static func stain(parent: Node, pos: Vector3, tint: Color, scale: float = 1.0) -> void:
	if parent == null:
		return
	var blood := Color("#7e0b22").lerp(tint, 0.10)
	var holder := Node3D.new()
	holder.position = Vector3(pos.x, 0.025, pos.z)
	parent.add_child(holder)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(blood.r, blood.g, blood.b, 0.72)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = blood
	mat.emission_energy_multiplier = 0.7
	for i in 7:
		var patch := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		var s := randf_range(0.20, 0.65) * scale
		mesh.size = Vector3(s, 0.015, s * randf_range(0.5, 1.4))
		patch.mesh = mesh
		patch.material_override = mat
		patch.position = Vector3(randf_range(-1.1, 1.1) * scale, 0, randf_range(-1.1, 1.1) * scale)
		patch.rotation_degrees.y = randf_range(0, 180)
		holder.add_child(patch)
	var tw := holder.create_tween()
	tw.tween_interval(5.0)
	tw.tween_callback(holder.queue_free)


static func ragdoll(parent: Node, pos: Vector3, tint: Color, direction: Vector3, big: bool = false) -> void:
	if parent == null:
		return
	var chunks := 15 if big else 9
	for i in chunks:
		var rb := RigidBody3D.new()
		rb.add_to_group("gore")
		rb.collision_layer = 0
		rb.collision_mask = 1
		rb.mass = 0.32 if not big else 0.8
		rb.position = pos + Vector3(randf_range(-0.35, 0.35), randf_range(0.0, 0.8), randf_range(-0.35, 0.35))
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		var s := randf_range(0.16, 0.34) * (1.7 if big else 1.0)
		box.size = Vector3(s, s, s)
		shape.shape = box
		rb.add_child(shape)
		var mi := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = box.size
		mi.mesh = mesh
		var chunk_color := Color("#b5122f").lerp(tint, randf_range(0.0, 0.35))
		if i % 4 == 0:
			chunk_color = Color("#eafcff")
		mi.material_override = VFX.emissive(chunk_color, 2.2)
		rb.add_child(mi)
		parent.add_child(rb)
		var kick := direction.normalized() * randf_range(3.0, 8.5) if direction.length_squared() > 0.01 else Vector3.ZERO
		rb.linear_velocity = kick + Vector3(randf_range(-4.0, 4.0), randf_range(3.0, 8.0), randf_range(-4.0, 4.0))
		rb.angular_velocity = Vector3(randf_range(-9.0, 9.0), randf_range(-9.0, 9.0), randf_range(-9.0, 9.0))
		var timer := rb.get_tree().create_timer(3.4)
		timer.timeout.connect(rb.queue_free)


static func split_halves(parent: Node, pos: Vector3, tint: Color, direction: Vector3, big: bool = false) -> void:
	if parent == null:
		return
	var cut_axis := direction.cross(Vector3.UP)
	if cut_axis.length_squared() < 0.01:
		cut_axis = Vector3.RIGHT
	cut_axis = cut_axis.normalized()
	var dark := Color("#170b10").lerp(tint, 0.28)
	for side in [-1.0, 1.0]:
		var rb := RigidBody3D.new()
		rb.add_to_group("gore")
		rb.collision_layer = 0
		rb.collision_mask = 1
		rb.mass = 0.7 if not big else 2.2
		rb.position = pos + cut_axis * float(side) * (0.38 if not big else 1.5) + Vector3(0, 0.5, 0)
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.62, 0.58, 0.9) if not big else Vector3(2.4, 2.2, 3.2)
		shape.shape = box
		rb.add_child(shape)
		var mi := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = box.size
		mi.mesh = mesh
		mi.material_override = VFX.emissive(dark, 2.0)
		rb.add_child(mi)
		# Exposed pixel meat at the cut face.
		var meat := MeshInstance3D.new()
		var mm := BoxMesh.new()
		mm.size = Vector3(0.64, 0.32, 0.38) if not big else Vector3(2.5, 1.0, 1.2)
		meat.mesh = mm
		meat.position = -cut_axis * float(side) * (0.18 if not big else 0.9)
		meat.material_override = VFX.emissive(Color("#d01b33"), 3.2)
		rb.add_child(meat)
		parent.add_child(rb)
		var kick := direction.normalized() * 5.0 if direction.length_squared() > 0.01 else Vector3.ZERO
		rb.linear_velocity = kick + cut_axis * float(side) * (4.5 if not big else 10.0) + Vector3(0, 5.0, 0)
		rb.angular_velocity = Vector3(randf_range(-8, 8), randf_range(-8, 8), randf_range(-8, 8))
		var timer := rb.get_tree().create_timer(3.8)
		timer.timeout.connect(rb.queue_free)
