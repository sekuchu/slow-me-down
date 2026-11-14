class_name AttractBomb
extends CharacterBody3D
## RMB bomb: arcs forward, magnetises 4–10 nearby enemies toward its core, then
## detonates in a large multi-ring explosion. The shell itself is a chunky pixel
## bomb rather than a sword projectile.

var player: PlayerController
var fuse := 1.45
var explode_radius := 12.0
var explode_damage := 135.0
var _t := 0.0
var _attracted: Array = []
var _attracted_once := false
var _exploded := false
var _visual: Node3D
var _sprite_light: OmniLight3D
var _shell: MeshInstance3D


func _ready() -> void:
	add_to_group("player_bomb")
	collision_layer = 8
	collision_mask = 1
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.38
	shape.shape = sphere
	add_child(shape)
	_build_visual()
	set_physics_process(true)


func setup(owner: PlayerController, dir: Vector3) -> void:
	player = owner
	velocity = dir.normalized() * 20.0 + Vector3(0, 5.2, 0)
	fuse = 1.5


func _build_visual() -> void:
	_visual = Node3D.new()
	add_child(_visual)
	var black := VFX.emissive(Color("#080b10"), 1.5)
	var gold := VFX.emissive(Color("#ffd27a"), 6.0)
	var red := VFX.emissive(Color("#ff3b2f"), 8.0)
	_shell = MeshInstance3D.new()
	var shell_mesh := BoxMesh.new()
	shell_mesh.size = Vector3(0.62, 0.62, 0.62)
	_shell.mesh = shell_mesh
	_shell.material_override = black
	_visual.add_child(_shell)
	for axis in [Vector3(0.34, 0, 0), Vector3(-0.34, 0, 0), Vector3(0, 0, 0.34), Vector3(0, 0, -0.34)]:
		var band := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.08, 0.48, 0.48) if absf(axis.x) > 0.1 else Vector3(0.48, 0.48, 0.08)
		band.mesh = bm
		band.position = axis
		band.material_override = gold
		_visual.add_child(band)
	var core := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(0.24, 0.24, 0.24)
	core.mesh = cm
	core.material_override = red
	_visual.add_child(core)
	# Sparking fuse.
	for i in 5:
		var spark := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(0.04, 0.18, 0.04)
		spark.mesh = sm
		spark.position = Vector3(0.16, 0.42 + float(i) * 0.12, 0.16)
		spark.rotation_degrees = Vector3(0, float(i) * 17.0, 16.0)
		spark.material_override = VFX.emissive(Color("#ff8b2e"), 7.0)
		_visual.add_child(spark)
	_sprite_light = OmniLight3D.new()
	_sprite_light.light_color = Color("#ff6a2a")
	_sprite_light.light_energy = 2.4
	_sprite_light.omni_range = 7.0
	add_child(_sprite_light)


func _physics_process(delta: float) -> void:
	if _exploded:
		return
	_t += delta
	fuse -= delta
	velocity.y -= 24.0 * delta
	var collision := move_and_collide(velocity * delta)
	if collision != null:
		velocity = velocity.bounce(collision.get_normal()) * 0.36
		if absf(velocity.y) < 1.2:
			velocity.y = 0.0
	_visual.rotation.y += delta * 7.0
	_visual.rotation.z += delta * 5.0
	_shell.scale = Vector3.ONE * (1.0 + sin(_t * 16.0) * 0.10)
	_sprite_light.light_energy = 2.0 + sin(_t * 22.0) * 1.2
	if _t > 0.28 and not _attracted_once:
		_attracted_once = true
		_attract_nearby()
	# Constant tether pulses during the pull.
	if _t > 0.35 and int(_t * 10.0) % 3 == 0:
		VFX.ring_pulse(get_parent(), global_position, Color("#ffd27a"), 3.4, 0.22)
	if fuse <= 0.0:
		_explode()


func _attract_nearby() -> void:
	var candidates: Array = []
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or e.get("dead") == true:
			continue
		var d := global_position.distance_to(e.global_position)
		if d <= 30.0:
			candidates.append({"enemy": e, "distance": d})
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["distance"]) < float(b["distance"]))
	var want := randi_range(4, 10)
	var count := mini(want, candidates.size())
	for i in count:
		var e = candidates[i]["enemy"]
		if is_instance_valid(e) and e.has_method("attract_to"):
			e.attract_to(global_position, fuse + 0.1)
			_attracted.append(e)
			VFX.beam(get_parent(), global_position, e.global_position + Vector3(0, 0.7, 0), Color("#ffd27a"), 0.045, fuse)
	if player != null and is_instance_valid(player):
		player.ability_feedback.emit("BOMB // %d PULLED" % count)
	AudioDirector.play_sfx("grapple", -4.0, 0.72)


func _explode() -> void:
	if _exploded:
		return
	_exploded = true
	set_physics_process(false)
	var center := global_position
	# Great, chunky explosion: layered rings, fire core, debris and a flash.
	for i in 4:
		VFX.ring_pulse(get_parent(), center, Color("#ffd27a") if i % 2 == 0 else Color("#ff3b2f"), 5.0 + float(i) * 2.8, 0.55 + float(i) * 0.10)
	VFX.explosion(get_parent(), center, Color("#ff6a2a"), explode_radius)
	VFX.explosion(get_parent(), center + Vector3(0, 2.0, 0), Color("#ffd27a"), explode_radius * 0.7)
	VFX.spark_burst(get_parent(), center, Color("#ff8b2e"), 70, 18.0)
	VFX.spark_burst(get_parent(), center + Vector3(0, 2.0, 0), Color("#ffd27a"), 45, 12.0)
	Gore.burst(get_parent(), center, Color("#ff3b2f"), 2.0)
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or e.get("dead") == true:
			continue
		var d := center.distance_to(e.global_position)
		if d > explode_radius:
			continue
		var dir: Vector3 = (e.global_position - center).normalized()
		if e.has_method("take_damage"):
			e.take_damage(explode_damage * (1.25 - d / explode_radius * 0.55), dir, player)
	if player != null and is_instance_valid(player):
		player.camera_rig.add_trauma(0.7)
		player.camera_rig.kick_fov(7.0)
	AudioDirector.play_sfx("shockwave", 2.0, 0.62)
	AudioDirector.play_sfx("hit_heavy", 1.0, 0.7)
	queue_free()
