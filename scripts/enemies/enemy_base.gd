class_name EnemyBase
extends CharacterBody3D
## Shared infection body: hover physics, damage reactions, parry stuns, and
## death. Subclasses provide a distinct silhouette and a movement/attack brain.

signal enemy_died(enemy: EnemyBase)
signal health_changed(current: float, maximum: float)

var player: PlayerController
var tier := 1
var max_health := 30.0
var health := 30.0
var move_speed := 9.0
var body_radius := 0.45
var hover_height := 1.2
var visual_scale := 1.0
var color := Color("#ff2e88")
var active := true
var dead := false
var stun_timer := 0.0
var aggression := 1.0
var attack_cooldown := 0.0
var _t := 0.0
var _flash_timer := 0.0
var _visual_root: Node3D
var _collision: CollisionShape3D
var _flash_materials: Array = []
var _animated_parts: Array[Dictionary] = []
var _last_hit_dir := Vector3.ZERO
var _rng := RandomNumberGenerator.new()
var _avoid_timer := 0.0
var _avoid_cooldown := 0.0
var _avoid_dir := Vector3.ZERO
var _stuck_timer := 0.0
var _unstuck_timer := 0.0
var _unstuck_dir := Vector3.ZERO
var _last_pos := Vector3.ZERO
var _marker: Sprite3D
var _far_billboard: Sprite3D
var _marker_height := 2.7
var _eye_color := Color.WHITE
var _far_lod := false
var grappled := false
var _attract_point := Vector3.ZERO
var _attract_timer := 0.0


func _ready() -> void:
	_rng.randomize()
	add_to_group("enemies")
	collision_layer = 4
	collision_mask = 1
	motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED
	up_direction = Vector3.UP
	floor_snap_length = 0.45
	floor_stop_on_slope = true
	_collision = CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = body_radius
	_collision.shape = sphere
	add_child(_collision)
	_visual_root = Node3D.new()
	_visual_root.name = "Visual"
	add_child(_visual_root)
	health = max_health
	if player == null:
		player = get_tree().get_first_node_in_group("player") as PlayerController
	_build_visual()
	_visual_root.scale = Vector3.ONE * 0.05
	var tw := create_tween()
	tw.tween_property(_visual_root, "scale", Vector3.ONE * visual_scale, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	health_changed.emit(health, max_health)
	_last_pos = global_position
	_build_visibility_marker()
	set_process(true)


func _build_visibility_marker() -> void:
	var img := Image.create(9, 9, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in 9:
		for x in 9:
			var d := absf(float(x) - 4.0) + absf(float(y) - 4.0)
			if d < 3.2 and (x + y) % 2 == 0:
				img.set_pixel(x, y, color)
			elif d < 4.2:
				img.set_pixel(x, y, Color(1, 1, 1, 0.85))
	var tex := ImageTexture.create_from_image(img)
	_marker = Sprite3D.new()
	_marker.texture = tex
	_marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_marker.no_depth_test = true
	_marker.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_marker.pixel_size = 0.12 * clampf(visual_scale, 1.0, 3.4)
	_marker_height = clampf(visual_scale * 1.65, 2.7, 8.0)
	_marker.position = Vector3(0, _marker_height, 0)
	add_child(_marker)
	_build_far_billboard()


func _build_far_billboard() -> void:
	# One cheap, readable sprite replaces the whole box rig at distance. The
	# generated icon keeps a big eye and legs visible even at Gear 6 speed.
	var icon := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	icon.fill(Color(0, 0, 0, 0))
	var body := color
	var body_dark := color.darkened(0.45)
	var eye := _eye_color if _eye_color != Color.WHITE else color.lightened(0.35)
	for y in range(4, 12):
		for x in range(3, 13):
			icon.set_pixel(x, y, body if y < 9 else body_dark)
	# Legs.
	for i in 3:
		icon.set_pixel(4 + i * 3, 12, body_dark)
		icon.set_pixel(4 + i * 3, 13, body_dark)
		icon.set_pixel(4 + i * 3, 14, body_dark)
	# Giant eye.
	for y in range(6, 10):
		for x in range(6, 10):
			icon.set_pixel(x, y, Color("#effcff"))
	for y in range(7, 9):
		for x in range(7, 9):
			icon.set_pixel(x, y, eye)
	icon.set_pixel(7, 7, Color("#070a10"))
	icon.set_pixel(8, 8, Color("#070a10"))
	var tex := ImageTexture.create_from_image(icon)
	_far_billboard = Sprite3D.new()
	_far_billboard.texture = tex
	_far_billboard.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_far_billboard.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_far_billboard.pixel_size = 0.085 * clampf(visual_scale, 1.0, 3.4)
	_far_billboard.position = Vector3(0, _marker_height * 0.52, 0)
	_far_billboard.visible = false
	add_child(_far_billboard)


func _process(delta: float) -> void:
	_t += delta
	var far := false
	if player != null and is_instance_valid(player):
		far = global_position.distance_to(player.global_position) > 38.0
	if far != _far_lod:
		_far_lod = far
		if _visual_root != null:
			_visual_root.visible = not far
		if _far_billboard != null:
			_far_billboard.visible = far
		if _marker != null:
			# At range the far billboard already contains the eye/body; the
			# separate diamond would just add another draw call per enemy.
			_marker.visible = not far
	if _visual_root != null and not far:
		_visual_root.position.y = sin(_t * 3.2 + float(get_instance_id() % 17)) * 0.018
	if _marker != null:
		_marker.position.y = _marker_height + sin(_t * 5.0) * 0.12
		var pulse := 1.0 + sin(_t * 6.0) * 0.14
		_marker.scale = Vector3.ONE * pulse
	if _visual_root != null and not far:
		for part in _animated_parts:
			var node: Node3D = part["node"]
			if not is_instance_valid(node):
				continue
			var axis: Vector3 = part["axis"]
			var offset := sin(_t * float(part["speed"]) + float(part["phase"])) * float(part["amount"])
			node.rotation = (part["base"] as Vector3) + axis * offset
	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta)
		var ratio := _flash_timer / 0.12
		for entry in _flash_materials:
			var mat: StandardMaterial3D = entry["mat"]
			mat.emission_energy_multiplier = entry["energy"] + ratio * 11.0
	elif not _flash_materials.is_empty():
		for entry in _flash_materials:
			var mat: StandardMaterial3D = entry["mat"]
			mat.emission_energy_multiplier = entry["energy"]


func _physics_process(delta: float) -> void:
	if dead or not active:
		return
	if player != null and is_instance_valid(player) and player.time_freeze_active:
		velocity = Vector3.ZERO
		return
	if grappled:
		if player == null or not is_instance_valid(player):
			grappled = false
		else:
			var to_player := player.global_position + Vector3(0, 1.0, 0) - global_position
			if to_player.length() < 2.0:
				grappled = false
				velocity = Vector3.ZERO
			else:
				var reel_speed := clampf(to_player.length() * 7.0, 18.0, 48.0)
				velocity = to_player.normalized() * reel_speed
			move_and_slide()
			return
	if _attract_timer > 0.0:
		_attract_timer -= delta
		var to_bomb := _attract_point - global_position
		if to_bomb.length() < 1.2:
			velocity = Vector3.ZERO
		else:
			velocity = to_bomb.normalized() * clampf(to_bomb.length() * 8.0, 12.0, 58.0)
		move_and_slide()
		return
	if global_position.y < -30.0:
		queue_free()
		return
	if stun_timer > 0.0:
		stun_timer -= delta
		velocity = velocity.move_toward(Vector3.ZERO, 18.0 * delta)
		move_and_slide()
		return
	if player == null or not is_instance_valid(player) or not player.alive:
		velocity = velocity.move_toward(Vector3.ZERO, 8.0 * delta)
		move_and_slide()
		return
	_tick_ai(delta)
	_face_player()
	_avoid_geometry(delta)
	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= 30.0 * delta
	move_and_slide()
	_recover_if_stuck(delta)
	if get_slide_collision_count() > 0:
		# Push out of the surface and slide along its tangent. The old single
		# tangent nudge was not enough once enemies had to navigate the large
		# monolith faces in the arena.
		for i in get_slide_collision_count():
			var n := get_slide_collision(i).get_normal()
			if absf(n.y) < 0.6:
				var tangent := Vector3.UP.cross(n).normalized()
				var along := signf(velocity.dot(tangent))
				velocity += tangent * along * 8.0 * delta
				velocity += n * 5.0 * delta
				_avoid_cooldown = 0.0


func _ray_blocked(origin: Vector3, direction: Vector3, distance: float) -> Dictionary:
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * distance, 1)
	query.exclude = [get_rid()]
	query.collide_with_areas = false
	return space.intersect_ray(query)


func safe_dash_direction(direction: Vector3, probe: float = 9.0) -> Vector3:
	# Dashes hard-set velocity, so steering during the dash cannot accumulate.
	# Pick a clear launch direction once, before the dash starts.
	var dir := direction
	dir.y = 0.0
	if dir.length_squared() < 0.01:
		return -global_basis.z
	dir = dir.normalized()
	var origin := global_position + Vector3(0, 0.35, 0)
	if _ray_blocked(origin, dir, probe).is_empty():
		return dir
	for angle in [24.0, -24.0, 48.0, -48.0, 72.0, -72.0, 104.0, -104.0]:
		var candidate := dir.rotated(Vector3.UP, deg_to_rad(angle))
		if _ray_blocked(origin, candidate, probe * 0.9).is_empty():
			return candidate
	return -dir


func _avoid_geometry(delta: float) -> void:
	if not active or dead or player == null or not is_instance_valid(player):
		return
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	var speed := horizontal.length()
	if _unstuck_timer > 0.0:
		_unstuck_timer -= delta
		if _unstuck_dir.length_squared() > 0.01:
			var unstick_speed := maxf(move_speed * 0.85, minf(speed, move_speed * 1.4))
			velocity.x = move_toward(velocity.x, _unstuck_dir.x * unstick_speed, 45.0 * delta)
			velocity.z = move_toward(velocity.z, _unstuck_dir.z * unstick_speed, 45.0 * delta)
		return
	if speed < 2.0:
		_avoid_dir = Vector3.ZERO
		_avoid_timer = 0.0
		return
	var dir := horizontal / speed
	_avoid_timer -= delta
	if _avoid_timer > 0.0 and _avoid_dir.length_squared() > 0.01:
		_steer_toward(_avoid_dir, speed, delta)
		return
	_avoid_cooldown -= delta
	if _avoid_cooldown > 0.0:
		return
	_avoid_cooldown = 0.075
	var probe := clampf(4.2 + speed * 0.12, 4.2, 9.0)
	var origin := global_position + Vector3(0, 0.25, 0)
	var hit := _ray_blocked(origin, dir, probe)
	if hit.is_empty():
		_avoid_dir = Vector3.ZERO
		_avoid_timer = 0.0
		return
	var left_dir := dir.rotated(Vector3.UP, deg_to_rad(58.0))
	var right_dir := dir.rotated(Vector3.UP, deg_to_rad(-58.0))
	var left_hit := _ray_blocked(origin, left_dir, probe * 0.9)
	var right_hit := _ray_blocked(origin, right_dir, probe * 0.9)
	var chosen := Vector3.ZERO
	if left_hit.is_empty() and right_hit.is_empty():
		var wall_normal: Vector3 = hit.get("normal", Vector3.UP)
		var tangent := dir.cross(wall_normal)
		chosen = left_dir if tangent.y >= 0.0 else right_dir
	elif left_hit.is_empty():
		chosen = left_dir
	elif right_hit.is_empty():
		chosen = right_dir
	else:
		# Both sides are sealed: back up and try to find a seam instead of
		# grinding the same point forever.
		chosen = -dir
	_avoid_dir = chosen
	_avoid_timer = 0.22
	_steer_toward(chosen, speed, delta)


func _steer_toward(direction: Vector3, speed: float, delta: float) -> void:
	var desired := direction.normalized() * speed
	var accel := 34.0 + speed * 0.45
	velocity.x = move_toward(velocity.x, desired.x, accel * delta)
	velocity.z = move_toward(velocity.z, desired.z, accel * delta)


func _recover_if_stuck(delta: float) -> void:
	var travelled := global_position.distance_to(_last_pos)
	_last_pos = global_position
	var intent := Vector3(velocity.x, 0.0, velocity.z).length()
	if intent > 2.0 and travelled < 0.015:
		_stuck_timer += delta
	else:
		_stuck_timer = maxf(0.0, _stuck_timer - delta * 2.0)
	if _stuck_timer > 0.35:
		_stuck_timer = 0.0
		var dir := Vector3(velocity.x, 0.0, velocity.z)
		if dir.length_squared() < 0.01:
			dir = global_position - player.global_position
			dir.y = 0.0
		dir = dir.normalized()
		var side := Vector3(-dir.z, 0.0, dir.x)
		var to_player := player.global_position - global_position
		to_player.y = 0.0
		if side.dot(to_player) < 0.0:
			side = -side
		_unstuck_dir = side.normalized()
		_unstuck_timer = 0.55
		# A small upward hop clears lips and low geometry without teleporting.
		velocity.y = maxf(velocity.y, 1.2)


func _tick_ai(_delta: float) -> void:
	pass


func _build_visual() -> void:
	pass


func _face_player() -> void:
	if _visual_root == null or player == null or not is_instance_valid(player):
		return
	var target := Vector3(player.global_position.x, _visual_root.global_position.y, player.global_position.z)
	if target.distance_squared_to(_visual_root.global_position) > 0.01:
		_visual_root.look_at(target, Vector3.UP, true)


func _add_block(size: Vector3, pos: Vector3, rot: Vector3, tint: Color, energy: float = 3.5) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _add_mesh(mesh, pos, rot, tint, energy)


func _add_eye(pos: Vector3, eye_size: float, iris_color: Color, energy: float = 6.0) -> void:
	# Four pixel layers: dark socket, pale sclera, saturated iris, black pupil.
	# Energies stay below the tonemap clip so the iris reads as a colour, not white.
	_add_block(Vector3(eye_size * 1.32, eye_size * 1.32, 0.055), pos + Vector3(0, 0, 0.012), Vector3.ZERO, Color("#070a12"), 0.35)
	_add_block(Vector3(eye_size, eye_size, 0.05), pos + Vector3(0, 0, -0.02), Vector3.ZERO, Color("#eafcff"), energy * 0.34)
	_add_block(Vector3(eye_size * 0.66, eye_size * 0.66, 0.045), pos + Vector3(0, 0, -0.045), Vector3.ZERO, iris_color, energy * 0.48)
	_add_block(Vector3(eye_size * 0.28, eye_size * 0.28, 0.04), pos + Vector3(0, 0, -0.07), Vector3.ZERO, Color("#05060a"), 0.15)
	_add_block(Vector3(eye_size * 0.10, eye_size * 0.10, 0.035), pos + Vector3(-eye_size * 0.13, eye_size * 0.13, -0.075), Vector3.ZERO, Color.WHITE, 1.4)


func _add_animated(node: Node3D, axis: Vector3, amount: float, speed: float, phase: float = 0.0) -> void:
	_animated_parts.append({
		"node": node,
		"axis": axis.normalized(),
		"amount": amount,
		"speed": speed,
		"phase": phase,
		"base": node.rotation,
	})


func _add_mesh(mesh: Mesh, pos: Vector3, rot: Vector3, tint: Color, energy: float = 3.5, add_flash: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var mat := VFX.emissive(tint, energy)
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual_root.add_child(mi)
	if add_flash:
		_flash_materials.append({"mat": mat, "energy": energy})
	return mi


func fly_toward(target: Vector3, desired_speed: float, accel: float, delta: float) -> void:
	target = _favor_camera_view(target)
	var diff := target - global_position
	diff.y = 0.0
	if player != null and is_instance_valid(player):
		var pursuit := player.get_speed_ratio()
		desired_speed *= 1.0 + pursuit * 1.7
		if diff.length() > 12.0:
			var player_speed := Vector2(player.velocity.x, player.velocity.z).length()
			desired_speed = maxf(desired_speed, player_speed + 6.0)
			desired_speed = minf(desired_speed, 96.0)
	var desired := Vector3.ZERO
	if diff.length_squared() > 0.01:
		desired = diff.normalized() * minf(desired_speed, diff.length() * 3.6)
	velocity.x = move_toward(velocity.x, desired.x, accel * delta)
	velocity.z = move_toward(velocity.z, desired.z, accel * delta)


func _favor_camera_view(target: Vector3) -> Vector3:
	if player == null or not is_instance_valid(player):
		return target
	var cam := player.camera_rig
	var forward := -cam.global_basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var right := cam.global_basis.x
	right.y = 0.0
	right = right.normalized()
	var to_target := target - player.global_position
	to_target.y = 0.0
	if to_target.length_squared() < 0.01:
		return target
	var distance := clampf(to_target.length(), 5.0, 20.0)
	var dot := forward.dot(to_target.normalized())
	if dot >= 0.55:
		return target
	# The infection wants to be seen. Swing the desired point into the player's
	# forward cone instead of forcing the player to keep turning around.
	var side := signf(to_target.dot(right))
	if absf(side) < 0.01:
		side = 1.0 if (get_instance_id() % 2 == 0) else -1.0
	var front := player.global_position + forward * distance + right * side * distance * 0.42
	front.y = target.y
	return target.lerp(front, 0.90)


func predict_player(lead_seconds: float) -> Vector3:
	if player == null or not is_instance_valid(player):
		return global_position
	return player.global_position + Vector3(player.velocity.x, 0.0, player.velocity.z) * lead_seconds


func decoy_target() -> Vector3:
	if not Skills.is_unlocked("digital_decoys"):
		return Vector3.INF
	var best := Vector3.INF
	var best_distance := INF
	for d in get_tree().get_nodes_in_group("decoy"):
		if not is_instance_valid(d):
			continue
		var distance := global_position.distance_squared_to(d.global_position)
		if distance < best_distance:
			best_distance = distance
			best = d.global_position
	return best


func take_damage(amount: float, direction: Vector3 = Vector3.ZERO, source: Node = null) -> void:
	if dead:
		return
	if stun_timer > 0.0:
		amount *= 1.35
	health -= amount
	health_changed.emit(maxf(0.0, health), max_health)
	_flash_timer = 0.12
	if direction.length_squared() > 0.01:
		_last_hit_dir = direction.normalized()
		velocity += direction.normalized() * minf(amount * 0.12, 11.0)
	if source is PlayerController and tier == 1:
		# Basic infections are fragile; sword swipes and rams both pop them.
		pass
	if health <= 0.0:
		_die()
	else:
		AudioDirector.play_sfx("hit_flesh", -8.0, _rng.randf_range(0.85, 1.15))


func knockback(force: Vector3) -> void:
	velocity += force


func attract_to(point: Vector3, duration: float) -> void:
	if dead:
		return
	_attract_point = point
	_attract_timer = maxf(_attract_timer, duration)
	stun_timer = 0.0


func on_parried() -> void:
	if dead:
		return
	stun_timer = maxf(stun_timer, 1.55)
	velocity = Vector3.ZERO
	_flash_timer = 0.2
	AudioDirector.play_sfx("parry", -6.0, 0.9)
	VFX.ring_pulse(get_parent(), global_position, Color("#74ffb2"), 2.4, 0.35)


func _die(big: bool = false) -> void:
	if dead:
		return
	dead = true
	active = false
	enemy_died.emit(self)
	var gore_scale := 2.2 if big else 1.0
	var gore_count := get_tree().get_nodes_in_group("gore").size()
	if big or gore_count < 150:
		Gore.burst(get_parent(), global_position, color, gore_scale)
		Gore.stain(get_parent(), global_position, color, 1.8 if big else 1.0)
		Gore.split_halves(get_parent(), global_position, color, _last_hit_dir, big)
		Gore.ragdoll(get_parent(), global_position, color, _last_hit_dir, big)
	if big:
		VFX.explosion(get_parent(), global_position, color, 12.0)
		AudioDirector.play_sfx("enemy_die", 2.0, 0.7)
	else:
		VFX.spark_burst(get_parent(), global_position, color, 30, 12.0)
		VFX.ring_pulse(get_parent(), global_position, color, 2.8, 0.35)
		AudioDirector.play_sfx("enemy_die", -5.0, _rng.randf_range(0.9, 1.2))
	queue_free()


func set_aggression(value: float) -> void:
	aggression = clampf(value, 1.0, 1.6)


func distance_to_player() -> float:
	if player == null or not is_instance_valid(player):
		return 999.0
	return global_position.distance_to(player.global_position)


func horizontal_distance_to_player() -> float:
	if player == null or not is_instance_valid(player):
		return 999.0
	return Vector2(global_position.x - player.global_position.x, global_position.z - player.global_position.z).length()
