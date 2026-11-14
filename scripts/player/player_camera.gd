class_name PlayerCamera
extends Camera3D
## Speed-reactive camera. Owns FOV, roll, bob, impact shake, and tunnel-vision
## presentation while the player controller owns look direction.

const GEAR_FOV := [0.0, 4.0, 7.0, 11.0, 16.0, 22.0, 30.0]
const BASE_NEAR := 0.045

var gear := 0
var speed_ratio := 0.0
var wall_side := 0.0
var sliding := false
var wall_running := false
var grounded := true
var strafe := 0.0
var trauma := 0.0
var fov_kick := 0.0
var shake_scale := 1.0
var motion_scale := 1.0
var base_fov := 90.0
var _bob_time := 0.0
var _height_offset := 0.0
var _roll := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	near = BASE_NEAR
	fov = base_fov
	shake_scale = float(GameState.settings.get("shake", 1.0))
	motion_scale = float(GameState.settings.get("motion", 1.0))
	GameState.settings_changed.connect(_on_settings_changed)
	_on_settings_changed()


func _on_settings_changed() -> void:
	base_fov = float(GameState.settings.get("fov", 90.0))
	shake_scale = float(GameState.settings.get("shake", 1.0))
	motion_scale = float(GameState.settings.get("motion", 1.0))


func add_trauma(amount: float) -> void:
	trauma = clampf(trauma + amount * maxf(shake_scale, 0.05), 0.0, 1.4)


func kick_fov(amount: float) -> void:
	fov_kick = clampf(fov_kick + amount, -8.0, 22.0)


func update_effects(delta: float, p_speed: float, p_gear: int, p_grounded: bool, p_sliding: bool, p_wall_running: bool, p_wall_side: float, p_strafe: float) -> void:
	gear = p_gear
	grounded = p_grounded
	sliding = p_sliding
	wall_running = p_wall_running
	wall_side = p_wall_side
	strafe = p_strafe
	speed_ratio = clampf(p_speed / 84.0, 0.0, 1.35)
	trauma = maxf(0.0, trauma - delta * 1.85)
	fov_kick = move_toward(fov_kick, 0.0, delta * 28.0)

	var target_fov: float = base_fov + GEAR_FOV[clampi(p_gear, 0, 6)] + speed_ratio * 20.0 + fov_kick
	if p_wall_running:
		target_fov += 3.0
	if p_sliding:
		target_fov += 2.0
	target_fov = clampf(target_fov, 60.0, 145.0)
	fov = lerpf(fov, target_fov, 1.0 - exp(-delta * 7.5))

	var target_height := -0.52 if p_sliding else 0.0
	_height_offset = lerpf(_height_offset, target_height, 1.0 - exp(-delta * 13.0))
	var bob_amount := 0.0
	var bob_roll := 0.0
	if p_grounded and not p_sliding:
		_bob_time += delta * (4.5 + p_speed * 0.16)
		var bob_amp := clampf(p_speed * 0.0028, 0.0, 0.14)
		bob_amp *= clampf(0.45 + motion_scale * 0.55, 0.2, 1.0)
		bob_amount = sin(_bob_time) * bob_amp
		bob_roll = sin(_bob_time * 0.5) * bob_amp * 0.16
	var target_roll := -p_strafe * 0.035 + bob_roll
	if p_wall_running:
		target_roll = p_wall_side * 0.16
	elif p_sliding:
		target_roll = -p_strafe * 0.08
	_roll = lerpf(_roll, target_roll, 1.0 - exp(-delta * 6.0))

	var shake := trauma * trauma
	var sx := _rng.randf_range(-1.0, 1.0) * shake * 0.035
	var sy := _rng.randf_range(-1.0, 1.0) * shake * 0.028
	var sr := _rng.randf_range(-1.0, 1.0) * shake * 0.05
	rotation = Vector3(sx, sy, _roll + sr)
	h_offset = sin(_bob_time * 0.5) * bob_amount * 0.22
	v_offset = abs(cos(_bob_time)) * bob_amount
	v_offset += _height_offset
