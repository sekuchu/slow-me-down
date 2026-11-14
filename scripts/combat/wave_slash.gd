class_name WaveSlash
extends Area3D
## CTRL+LMB air-cut: a wide, fast crescent that travels forward and cleaves
## through every enemy it touches.

var player: PlayerController
var direction := Vector3.FORWARD
var speed := 34.0
var damage := 58.0
var lifetime := 0.72
var color := Color("#ffe27a")
var _hit := {}
var _visual: Node3D
var _t := 0.0


func _ready() -> void:
	add_to_group("player_projectile")
	collision_layer = 8
	collision_mask = 4
	monitoring = true
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(12.0, 3.4, 1.4)
	shape.shape = box
	add_child(shape)
	body_entered.connect(_on_body_entered)
	_build_visual()
	set_physics_process(true)


func setup(owner: PlayerController, dir: Vector3) -> void:
	player = owner
	direction = dir.normalized()
	color = SMDTheme.gear_color(maxi(owner.current_gear, 1))
	rotation.y = atan2(-direction.x, -direction.z)


func _build_visual() -> void:
	_visual = Node3D.new()
	add_child(_visual)
	var core := VFX.emissive(Color.WHITE, 10.0)
	var edge := VFX.emissive(color, 7.0)
	for i in 9:
		var t := float(i) / 8.0
		var x := lerpf(-5.4, 5.4, t)
		var h := 3.0 - absf(t - 0.5) * 2.6
		var blade := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(1.05, maxf(h, 0.55), 0.26)
		blade.mesh = mesh
		blade.position = Vector3(x, absf(t - 0.5) * 0.8, -absf(t - 0.5) * 0.7)
		blade.rotation_degrees.z = -x * 5.0
		blade.material_override = edge if i % 2 == 0 else core
		_visual.add_child(blade)


func _physics_process(delta: float) -> void:
	_t += delta
	lifetime -= delta
	if lifetime <= 0.0:
		queue_free()
		return
	global_position += direction * speed * delta
	_visual.rotation.z = sin(_t * 24.0) * 0.04
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or e.get("dead") == true or _hit.has(e.get_instance_id()):
			continue
		if global_position.distance_to(e.global_position) > 7.5:
			continue
		_hit[e.get_instance_id()] = true
		if e.has_method("take_damage"):
			e.take_damage(damage, direction, player)
		VFX.impact(get_parent(), e.global_position, -direction, color)
		VFX.spark_burst(get_parent(), e.global_position, color, 20, 9.0)
		if player != null and is_instance_valid(player):
			player.camera_rig.add_trauma(0.08)
		AudioDirector.play_sfx("hit_heavy", -4.0, 1.08)


func _on_body_entered(body: Node) -> void:
	if _hit.has(body.get_instance_id()):
		return
	if body.has_method("take_damage"):
		_hit[body.get_instance_id()] = true
		body.take_damage(damage, direction, player)
		VFX.spark_burst(get_parent(), body.global_position, color, 20, 9.0)
		AudioDirector.play_sfx("hit_heavy", -4.0, 1.08)
