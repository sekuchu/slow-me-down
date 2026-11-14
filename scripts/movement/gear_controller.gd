class_name GearController
extends Node
## Six-gear spam drive.
##
## Hold SHIFT and W, then mash either mouse button. A horizontal meter fills
## according to your click rate. When it reaches the rate demanded by the next
## gear, that gear engages automatically. There is no left/right alternation
## requirement. A quick SHIFT tap still downshifts one gear.

signal gear_changed(new_gear: int, old_gear: int)
signal shift_activated(gear: int, source: String)
signal shift_failed(reason: String)
signal shift_sequence_changed(progress: int, required: int)
signal downshifted(new_gear: int, source: String)

const MAX_GEAR := 6
const TAP_THRESHOLD := 0.19
const CLICK_WINDOW := 0.80
const CALIBRATION_MULT := 0.85

## Required sustained click rate, in clicks per second, to engage each gear.
const SPAM_RATES := [0.0, 4.5, 5.5, 6.5, 7.5, 8.5, 9.5]

var current_gear := 0
var shift_held := false
var hold_time := 0.0
var used_shift := false
var last_button := 0
var enabled := true
var locked_feedback := ""

## Public meter state for HUD and tests.
var spam_meter := 0.0
var spam_rate := 0.0
var required_rate := 0.0

var _click_times: Array[float] = []
var _now := 0.0
var _hold_warn_cooldown := 0.0


func _ready() -> void:
	set_process(true)
	required_rate = get_required_spam_rate()


func _process(delta: float) -> void:
	_now += delta
	_hold_warn_cooldown = maxf(0.0, _hold_warn_cooldown - delta)
	if shift_held:
		hold_time += delta
	else:
		hold_time = 0.0
		spam_meter = 0.0
		spam_rate = 0.0
		_click_times.clear()
		last_button = 0
		required_rate = get_required_spam_rate()
		return

	# Keep only clicks inside the rolling rate window.
	while not _click_times.is_empty() and _now - _click_times[0] > CLICK_WINDOW:
		_click_times.pop_front()
	var instant_rate := float(_click_times.size()) / CLICK_WINDOW
	spam_rate = lerpf(spam_rate, instant_rate, 1.0 - exp(-delta * 16.0))
	required_rate = get_required_spam_rate()
	if required_rate <= 0.01:
		spam_meter = 0.0
		return
	spam_meter = clampf(spam_rate / required_rate, 0.0, 1.0)

	if current_gear >= MAX_GEAR:
		spam_meter = 1.0 if spam_rate > 0.2 else 0.0
		return
	if spam_meter < 0.999:
		return
	if not Input.is_action_pressed("move_forward"):
		if _hold_warn_cooldown <= 0.0:
			_hold_warn_cooldown = 1.2
			_fail("HOLD W TO SHIFT")
		return
	var target := current_gear + 1
	if not Skills.is_unlocked("gear%d" % target):
		if _hold_warn_cooldown <= 0.0:
			_hold_warn_cooldown = 1.2
			_fail("GEAR %d LOCKED" % target)
		return
	_activate(target, "spam")


func press_shift() -> void:
	if not enabled or shift_held:
		return
	shift_held = true
	hold_time = 0.0
	used_shift = false
	last_button = 0
	spam_meter = 0.0
	spam_rate = 0.0
	_click_times.clear()
	locked_feedback = ""
	required_rate = get_required_spam_rate()
	shift_sequence_changed.emit(0, int(required_rate * 10.0))


func release_shift() -> void:
	if not shift_held:
		return
	shift_held = false
	spam_meter = 0.0
	spam_rate = 0.0
	_click_times.clear()
	last_button = 0
	if hold_time <= TAP_THRESHOLD and not used_shift:
		downshift("tap")
	shift_sequence_changed.emit(0, int(get_required_spam_rate() * 10.0))


func cancel_shift_state() -> void:
	shift_held = false
	hold_time = 0.0
	used_shift = false
	spam_meter = 0.0
	spam_rate = 0.0
	_click_times.clear()
	last_button = 0
	shift_sequence_changed.emit(0, int(get_required_spam_rate() * 10.0))


func handle_click(button: int) -> bool:
	## Either mouse button counts; only the rate matters.
	if not shift_held or not enabled:
		return false
	used_shift = true
	last_button = button
	if current_gear >= MAX_GEAR:
		return true
	_click_times.append(_now)
	# Keep the local window bounded even before _process trims it.
	while _click_times.size() > 24:
		_click_times.pop_front()
	# Nudge the displayed rate immediately so the bar responds to the click.
	var instant_rate := float(_click_times.size()) / CLICK_WINDOW
	spam_rate = maxf(spam_rate, instant_rate * 0.65)
	required_rate = get_required_spam_rate()
	spam_meter = clampf(spam_rate / maxf(required_rate, 0.01), 0.0, 1.0)
	return true


func _activate(target: int, source: String) -> void:
	var old := current_gear
	current_gear = clampi(target, 0, MAX_GEAR)
	_click_times.clear()
	spam_rate = 0.0
	spam_meter = 0.0
	used_shift = true
	required_rate = get_required_spam_rate()
	gear_changed.emit(current_gear, old)
	shift_activated.emit(current_gear, source)
	shift_sequence_changed.emit(0, int(required_rate * 10.0))


func downshift(source: String = "tap") -> void:
	if current_gear <= 0:
		return
	var old := current_gear
	current_gear -= 1
	_click_times.clear()
	spam_rate = 0.0
	spam_meter = 0.0
	last_button = 0
	required_rate = get_required_spam_rate()
	gear_changed.emit(current_gear, old)
	downshifted.emit(current_gear, source)
	shift_sequence_changed.emit(0, int(required_rate * 10.0))


func force_gear(target: int, source: String = "forced") -> void:
	var old := current_gear
	current_gear = clampi(target, 0, MAX_GEAR)
	_click_times.clear()
	spam_rate = 0.0
	spam_meter = 0.0
	last_button = 0
	required_rate = get_required_spam_rate()
	if current_gear != old:
		gear_changed.emit(current_gear, old)
		downshifted.emit(current_gear, source)
		shift_sequence_changed.emit(0, int(required_rate * 10.0))


func reset_to_base(source: String = "w_released") -> void:
	if current_gear <= 0:
		return
	var old := current_gear
	current_gear = 0
	_click_times.clear()
	spam_rate = 0.0
	spam_meter = 0.0
	last_button = 0
	required_rate = get_required_spam_rate()
	gear_changed.emit(0, old)
	downshifted.emit(0, source)
	shift_sequence_changed.emit(0, int(required_rate * 10.0))


func force_downshift(reason: String = "wall") -> void:
	downshift(reason)


func overclock() -> Dictionary:
	if not enabled:
		return {"ok": false, "reason": "DISABLED"}
	if current_gear >= MAX_GEAR:
		_fail("DRIVE SATURATED // G6 MAX")
		return {"ok": false, "reason": "MAX"}
	var target := current_gear + 1
	var highest := get_highest_unlocked_gear()
	var forced := target > highest
	var old := current_gear
	current_gear = target
	_click_times.clear()
	spam_rate = 0.0
	spam_meter = 0.0
	last_button = 0
	required_rate = get_required_spam_rate()
	gear_changed.emit(current_gear, old)
	shift_activated.emit(current_gear, "overclock")
	shift_sequence_changed.emit(0, int(required_rate * 10.0))
	return {"ok": true, "gear": target, "forced": forced, "highest": highest}


func get_highest_unlocked_gear() -> int:
	for g in range(MAX_GEAR, 0, -1):
		if Skills.is_unlocked("gear%d" % g):
			return g
	return 0


func get_required_spam_rate(for_gear: int = -1) -> float:
	var target := for_gear
	if target < 0:
		target = clampi(current_gear + 1, 1, MAX_GEAR)
	var rate: float = SPAM_RATES[clampi(target, 1, MAX_GEAR)]
	if Skills.is_unlocked("rhythm_calibration"):
		rate *= CALIBRATION_MULT
	return rate


func get_spam_progress() -> float:
	return clampf(spam_meter, 0.0, 1.0)


func get_target_gear() -> int:
	return mini(current_gear + 1, MAX_GEAR)


func is_tap_candidate() -> bool:
	return shift_held and hold_time <= TAP_THRESHOLD and not used_shift


func _fail(reason: String) -> void:
	locked_feedback = reason
	shift_failed.emit(reason)
	AudioDirector.play_shift_fail()
