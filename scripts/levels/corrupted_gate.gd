class_name CorruptedGate
extends Node3D
## Corrupted bus signal: an electrostatic barrier that alternates between solid
## and passable. The transition is telegraphed by a rising whine and a color shift.

var player: PlayerController
var width := 7.2
var height := 4.6
var active := true
var state := "on"
var timer := 0.0
var _barrier: MeshInstance3D
var _barrier_mat: StandardMaterial3D
var _collision: CollisionShape3D
var _damage_cooldown := 0.0
var _strips: Array[MeshInstance3D] = []


func _ready() -> void:
	add_to_group("hazard")
	_build()
	timer = randf_range(0.0, 1.0)


func _build() -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(width, height, 0.12)
	shape.shape = box
	shape.position.y = height * 0.5
	body.add_child(shape)
	_collision = shape

	_barrier = MeshInstance3D.new()
	var plane := QuadMesh.new()
	plane.size = Vector2(width, height)
	_barrier.mesh = plane
	_barrier.position.y = height * 0.5
	_barrier_mat = VFX.emissive(Color("#ff2f87"), 1.4, true)
	_barrier_mat.albedo_color = Color(1.0, 0.18, 0.5, 0.12)
	_barrier.material_override = _barrier_mat
	_barrier.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_barrier)

	for i in 8:
		var strip := MeshInstance3D.new()
		var strip_mesh := BoxMesh.new()
		strip_mesh.size = Vector3(width, 0.035, 0.04)
		strip.mesh = strip_mesh
		strip.position = Vector3(0, 0.25 + float(i) * (height - 0.5) / 7.0, 0)
		strip.material_override = VFX.emissive(Color("#ff2f87"), 5.0)
		add_child(strip)
		_strips.append(strip)

	var frame_mat := VFX.emissive(Color("#2ce8ff"), 2.5)
	for side in [-1, 1]:
		var post := MeshInstance3D.new()
		var post_mesh := BoxMesh.new()
		post_mesh.size = Vector3(0.12, height, 0.30)
		post.mesh = post_mesh
		post.position = Vector3(float(side) * width * 0.5, height * 0.5, 0)
		post.material_override = frame_mat
		add_child(post)
	var top := MeshInstance3D.new()
	var top_mesh := BoxMesh.new()
	top_mesh.size = Vector3(width + 0.2, 0.12, 0.3)
	top.mesh = top_mesh
	top.position.y = height
	top.material_override = frame_mat
	add_child(top)


func setup(target: PlayerController) -> void:
	player = target


func _physics_process(delta: float) -> void:
	timer += delta
	_damage_cooldown = maxf(0.0, _damage_cooldown - delta)
	match state:
		"on":
			if timer > 2.0:
				state = "warning"
				timer = 0.0
				AudioDirector.play_sfx("alarm", -15.0, 1.0)
		"warning":
			var flicker := 0.4 + 0.6 * absf(sin(timer * 38.0))
			_barrier_mat.emission_energy_multiplier = 1.4 + flicker * 3.0
			if timer > 0.55:
				state = "off"
				timer = 0.0
				_collision.disabled = true
				_barrier_mat.emission_energy_multiplier = 0.1
				_barrier_mat.albedo_color.a = 0.03
				for strip in _strips:
					strip.visible = false
				AudioDirector.play_sfx("downshift", -18.0, 1.4)
		"off":
			if timer > 1.2:
				state = "on"
				timer = 0.0
				_collision.disabled = false
				_barrier_mat.albedo_color = Color(1.0, 0.18, 0.5, 0.12)
				_barrier_mat.emission_energy_multiplier = 1.4
				for strip in _strips:
					strip.visible = true
				AudioDirector.play_sfx("alarm", -14.0, 1.3)
	# Contact damage while solid, independent of the physical wall impact.
	if state == "on" or state == "warning":
		if player != null and is_instance_valid(player) and _damage_cooldown <= 0.0:
			var local := to_local(player.global_position)
			if absf(local.z) < 0.65 and absf(local.x) < width * 0.5 and local.y < height:
				_damage_cooldown = 0.7
				player.take_damage(11.0, self, false)
				VFX.spark_burst(get_parent(), player.global_position + Vector3(0, 1.1, 0), Color("#ff2e88"), 18, 8.0)
