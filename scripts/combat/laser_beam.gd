class_name LaserBeam
extends Node3D
## Tall beamer's ground laser. Telegraphs a random point near the player, then
## holds a wobbly beam for a few seconds. A clean hit applies OVERHEAT: damage
## plus a temporary block on entering higher gears.

var player: PlayerController
var beam_origin := Vector3.ZERO
var base_target := Vector3.ZERO
var duration := 3.2
var warning_time := 0.72
var age := 0.0
var width := 1.15
var _beam: MeshInstance3D
var _warning: MeshInstance3D
var _core: MeshInstance3D
var _hit_cooldown := 0.0
var _t := 0.0


func _ready() -> void:
	add_to_group("laser_beam")
	var beam_mat := VFX.emissive(Color("#ff2b45"), 9.0, true)
	_beam = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.55, 0.55, 1.0)
	_beam.mesh = bm
	_beam.material_override = beam_mat
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_beam)
	var core_mat := VFX.emissive(Color("#fff4c2"), 13.0, true)
	_core = MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(0.16, 0.16, 1.0)
	_core.mesh = cm
	_core.material_override = core_mat
	_core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_core)
	var warn_mat := VFX.emissive(Color("#ff2b45"), 4.5, true)
	_warning = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 2.1
	torus.outer_radius = 2.5
	torus.rings = 32
	torus.ring_segments = 4
	_warning.mesh = torus
	_warning.material_override = warn_mat
	_warning.rotation_degrees.x = 90.0
	_warning.position = Vector3(base_target.x, 0.12, base_target.z)
	add_child(_warning)
	AudioDirector.play_sfx("alarm", -4.0, 0.72)


func setup(target_player: PlayerController, from: Vector3, target: Vector3) -> void:
	player = target_player
	beam_origin = from
	base_target = target


func _physics_process(delta: float) -> void:
	age += delta
	_t += delta
	_hit_cooldown = maxf(0.0, _hit_cooldown - delta)
	if player == null or not is_instance_valid(player):
		queue_free()
		return
	# The beam wanders slightly, like an unsteady hand holding the emitter.
	var wobble := Vector3(sin(_t * 2.6) * 0.65, 0.0, cos(_t * 2.1) * 0.65)
	var target := base_target + wobble
	target.y = 0.18
	var from := beam_origin + Vector3(0, sin(_t * 1.7) * 0.25, 0)
	var length := from.distance_to(target)
	var active := age >= warning_time
	var end_target := target if active else base_target
	var end_from := from if active else from + Vector3(0, 0.1, 0)
	var dir := (end_target - end_from).normalized()
	_beam.global_position = (end_from + end_target) * 0.5
	_core.global_position = _beam.global_position
	if dir.length_squared() > 0.001:
		_beam.look_at(end_target, Vector3.UP)
		_core.look_at(end_target, Vector3.UP)
	_beam.scale = Vector3(1.0 if active else 0.25, 1.0 if active else 0.25, length)
	_core.scale = Vector3(1.0 if active else 0.2, 1.0 if active else 0.2, length)
	_warning.position = Vector3(target.x, 0.14, target.z)
	var warn_scale := 0.7 + sin(_t * 12.0) * 0.12 if not active else 1.0
	_warning.scale = Vector3(warn_scale, warn_scale, warn_scale)
	if active and _hit_cooldown <= 0.0:
		var player_point := player.global_position + Vector3(0, 1.0, 0)
		var closest := Geometry3D.get_closest_point_to_segment(player_point, end_from, end_target)
		if closest.distance_to(player_point) < width:
			_hit_cooldown = 0.65
			player.take_damage(17.0, self, false)
			player.apply_overheat(4.0)
			VFX.impact(get_parent(), player_point, Vector3.UP, Color("#ff2b45"))
			AudioDirector.play_sfx("hit_flesh", -1.0, 0.75)
	if age >= duration:
		queue_free()
