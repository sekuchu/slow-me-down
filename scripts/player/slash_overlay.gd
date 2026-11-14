class_name SlashOverlay
extends Control
## Screen-space pixel slash arcs. No first-person arm, hand or hilt is drawn.
##
## Attacks drag a hand-built pixel crescent across the screen. There is no
## persistent 3D sword model: the blade only exists for the instant it is cut.

const VIRTUAL_HEIGHT := 180.0
const HAND_SIDE := -1.0
const ATTACK_DURATION := [0.0, 0.22, 0.24, 0.30]
const HEAVY_DURATION := 0.72

var _attack_active := false
var _attack_time := 0.0
var _attack_duration := 0.4
var _attack_kind := 0          # 1 light, 2 heavy
var _combo := 1
var _gear := 0
var _idle_time := 0.0
var _parry_timer := 0.0
var _hit_flash := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rng.randomize()
	set_process(true)


func play_light(combo: int, gear: int) -> void:
	_combo = clampi(combo, 1, 3)
	_gear = clampi(gear, 0, 6)
	_attack_kind = 1
	_attack_duration = ATTACK_DURATION[_combo]
	_attack_time = 0.0
	_attack_active = true


func play_heavy(gear: int) -> void:
	_gear = clampi(gear, 0, 6)
	_combo = 3
	_attack_kind = 2
	_attack_duration = HEAVY_DURATION
	_attack_time = 0.0
	_attack_active = true


func play_parry() -> void:
	_parry_timer = 0.42
	_hit_flash = maxf(_hit_flash, 0.55)


func play_hitstop() -> void:
	_hit_flash = 1.0


func stop() -> void:
	_attack_active = false
	_attack_time = 0.0
	_parry_timer = 0.0
	_hit_flash = 0.0
	queue_redraw()


func is_attacking() -> bool:
	return _attack_active or _parry_timer > 0.0


func _process(delta: float) -> void:
	_idle_time += delta
	if _attack_active:
		_attack_time += delta
		if _attack_time >= _attack_duration:
			_attack_active = false
			_attack_time = 0.0
	_parry_timer = maxf(0.0, _parry_timer - delta)
	_hit_flash = maxf(0.0, _hit_flash - delta * 5.5)
	queue_redraw()


func _draw() -> void:
	if size.y <= 4.0:
		return
	var s := size.y / VIRTUAL_HEIGHT
	var vw := size.x / s
	if _attack_active:
		_draw_slash(s, vw)
	if _hit_flash > 0.0:
		_draw_impact_flash(s, vw)


func _px(x: float, y: float, w: float, h: float, col: Color) -> void:
	var s := size.y / VIRTUAL_HEIGHT
	draw_rect(Rect2(round(x * s), round(y * s), maxf(1.0, round(w * s)), maxf(1.0, round(h * s))), col)


func _hand_pose(vw: float) -> Dictionary:
	var lift := 0.0
	var reach := 0.0
	var open := 0.0
	if _attack_active:
		var p := clampf(_attack_time / maxf(_attack_duration, 0.01), 0.0, 1.0)
		var heavy := _attack_kind == 2
		if p < 0.14:
			var q := p / 0.14
			lift = -7.0 * q
			reach = 4.0 * q
		elif p < 0.48:
			var q := (p - 0.14) / 0.34
			lift = lerpf(-7.0, 46.0 if not heavy else 58.0, _ease_out(q))
			reach = lerpf(4.0, 38.0 if not heavy else 28.0, _ease_out(q))
			open = _ease_out(q)
		else:
			var q := (p - 0.48) / 0.52
			lift = lerpf(46.0 if not heavy else 58.0, 0.0, _ease_in(q))
			reach = lerpf(38.0 if not heavy else 28.0, 0.0, _ease_in(q))
			open = 1.0 - _ease_in(q)
	if _parry_timer > 0.0:
		lift = maxf(lift, 22.0 * clampf(_parry_timer / 0.42, 0.0, 1.0))
		open = maxf(open, 0.35)
	var breathe := 0.0
	if not _attack_active and _parry_timer <= 0.0:
		breathe = sin(_idle_time * 1.4) * 0.8
	return {
		"x": vw * 0.34 - reach * HAND_SIDE,
		"y": VIRTUAL_HEIGHT * 0.94 - lift + breathe,
		"open": open,
	}


func _draw_hand(s: float, vw: float) -> void:
	var pose := _hand_pose(vw)
	var ax: float = pose["x"]
	var ay: float = pose["y"]
	var open: float = pose["open"]
	var side := HAND_SIDE
	var sleeve_dark := Color("#0a0e1a")
	var sleeve_mid := Color("#17233b")
	var sleeve_hi := Color("#263a5a")
	var red := Color("#a92f3d")
	var red_dark := Color("#5e1822")
	var glove := Color("#231b27")
	var glove_hi := Color("#3a2a38")
	var skin := Color("#cf8c6e")
	var skin_hi := Color("#ecb08a")

	# Sleeve / forearm rises out of the bottom-left corner. The geometry is
	# mirrored from the old right-hand rig, so the hand now rests on the left hip.
	_hand_rect(ax, ay, side, 12, 2, 38, 46, sleeve_dark)
	_hand_rect(ax, ay, side, 16, 8, 28, 32, sleeve_mid)
	_hand_rect(ax, ay, side, 19, 10, 7, 26, sleeve_hi)
	_hand_rect(ax, ay, side, 12, 13, 38, 4, red_dark)
	_hand_rect(ax, ay, side, 12, 22, 38, 3, red)
	_hand_rect(ax, ay, side, 13, 31, 34, 3, red_dark)

	# Palm and back of the hand.
	_hand_rect(ax, ay, side, 0, -6, 27, 22, glove)
	_hand_rect(ax, ay, side, 2, -8, 20, 8, glove_hi)
	_hand_rect(ax, ay, side, 2, -3, 19, 3, skin)
	# Knuckle row.
	for i in 4:
		_hand_rect(ax, ay, side, -1 + float(i) * 5.0, -11 - open * 2.0, 4, 7, skin)
	# Fingers curl under the grip; they pull down when reaching.
	var finger_drop := 2.0 if open < 0.35 else -2.0
	for i in 4:
		_hand_rect(ax, ay, side, 1 + float(i) * 5.0, 1 + finger_drop, 4, 9 - int(open * 4.0), skin)
	# Thumb.
	_hand_rect(ax, ay, side, 22, -4, 7, 5, skin_hi)
	_hand_rect(ax, ay, side, 25, 1, 5, 7, skin)
	# Red wrist wrap.
	_hand_rect(ax, ay, side, 8, 13, 22, 4, red)
	_hand_rect(ax, ay, side, 8, 17, 22, 2, red_dark)

	# The hilt is only a sliver at the bottom edge. The blade itself stays hidden
	# until the unsheath motion, which is the whole point of the pose.
	if not _attack_active and _parry_timer <= 0.0:
		_hand_rect(ax, ay, side, 7, 2, 10, 24, Color("#090b12"))
		_hand_rect(ax, ay, side, 8, 5, 8, 3, red)
		_hand_rect(ax, ay, side, 8, 11, 8, 3, red_dark)
		_hand_rect(ax, ay, side, 8, 17, 8, 3, red)
	else:
		# A short hilt glint in the hand, not a full weapon.
		_hand_rect(ax, ay, side, 5, 12, 12, 4, Color("#e9fbff") if _gear < 3 and _attack_kind != 2 else Color("#ffe79a"))


func _hand_rect(ax: float, ay: float, side: float, ox: float, oy: float, w: float, h: float, col: Color) -> void:
	var draw_x := ax + ox if side > 0.0 else ax - ox - w
	_px(draw_x, ay + oy, w, h, col)


func _draw_slash(s: float, vw: float) -> void:
	var p := clampf(_attack_time / maxf(_attack_duration, 0.01), 0.0, 1.0)
	var heavy := _attack_kind == 2
	var delay := 0.10 if heavy else 0.025
	var sweep_end := 0.66 if heavy else 0.55
	var sweep := clampf((p - delay) / sweep_end, 0.0, 1.0)
	if sweep <= 0.0:
		return
	var head := _ease_out(sweep)
	var fade := 1.0
	if p > 0.62:
		fade = 1.0 - clampf((p - 0.62) / 0.38, 0.0, 1.0)
	var palette := _palette(heavy)
	var edge: Color = palette[0]
	var mid: Color = palette[1]
	var core: Color = palette[2]

	var pts := _slash_points(vw, heavy)
	var p0: Vector2 = pts[0]
	var p1: Vector2 = pts[1]
	var p2: Vector2 = pts[2]

	# Soft afterimage, slightly larger and offset. Still hard pixel blocks.
	_draw_arc_band(p0, p1, p2, 1.0, head, fade * 0.28, edge, edge, edge, 1.35, s)
	_draw_arc_band(p0, p1, p2, 1.0, head, fade, edge, mid, core, 1.0, s)

	# Sparks / embers for the high gears and heavy attack.
	if heavy or _gear >= 3:
		var spark_col := Color("#ffb03a") if heavy else Color("#ffd23f")
		for i in 14:
			var seed := float(i) * 1.37
			var u := fmod(float(i) * 0.173 + _attack_time * 2.4, 1.0)
			var q := _bezier(p0, p1, p2, minf(u, head))
			var dir := Vector2(cos(seed * 3.1), sin(seed * 2.3))
			var offset := dir * (6.0 + u * 18.0)
			var alpha := (1.0 - u) * fade * 0.9
			_px(q.x + offset.x, q.y + offset.y, 2.2, 2.2, Color(spark_col, alpha))

	# Bright pixel head + a short blade glint at the hand.
	var head_point := _bezier(p0, p1, p2, head)
	_px(head_point.x - 5, head_point.y - 1, 10, 2, Color(core, fade))
	_px(head_point.x - 1, head_point.y - 5, 2, 10, Color(core, fade))
	if _hit_flash > 0.0:
		_px(head_point.x - 7, head_point.y - 7, 14, 2, Color(1, 1, 1, _hit_flash))
		_px(head_point.x - 7, head_point.y + 5, 14, 2, Color(1, 1, 1, _hit_flash))


func _draw_arc_band(p0: Vector2, p1: Vector2, p2: Vector2, total: float, head: float, alpha: float, edge: Color, mid: Color, core: Color, width_scale: float, _s: float) -> void:
	var count := maxi(10, int(150.0 * head))
	var max_u := maxf(0.001, head)
	var gear_width := 1.0 + maxf(0.0, float(_gear) - 1.0) * 0.18
	for i in count:
		var u := max_u * (float(i) + 1.0) / float(count)
		var q := _bezier(p0, p1, p2, u)
		var tangent := _bezier_tangent(p0, p1, p2, u).normalized()
		var normal := Vector2(-tangent.y, tangent.x)
		# Thin at the tail, fat through the middle, sharp at the head.
		var taper := 0.30 + 0.70 * sin(PI * clampf(u / max_u, 0.0, 1.0))
		var thickness := (14.0 if _attack_kind == 2 else 10.0) * width_scale * taper * gear_width
		var tail_fade := smoothstep(0.0, 0.16, u) * alpha
		# Five overlapping layers fill a real crescent instead of a dotted line.
		for layer in [-1.0, -0.52, 0.0, 0.52, 1.0]:
			var offset := normal * thickness * float(layer) * 0.5
			var col := core
			if absf(float(layer)) > 0.8:
				col = edge
			elif absf(float(layer)) > 0.4:
				col = mid
			var block := 3.6
			_px(q.x + offset.x - block * 0.5, q.y + offset.y - block * 0.5, block, block, Color(col, tail_fade))


func _draw_impact_flash(_s: float, vw: float) -> void:
	var a := clampf(_hit_flash, 0.0, 1.0)
	var cx := vw * 0.54
	var cy := 72.0
	_px(cx - 16, cy - 1, 32, 2, Color(1, 1, 1, a * 0.8))
	_px(cx - 1, cy - 16, 2, 32, Color(1, 1, 1, a * 0.8))
	for i in 8:
		var ang := float(i) * TAU / 8.0
		_px(cx + cos(ang) * 18.0, cy + sin(ang) * 18.0, 3, 3, Color(1, 1, 1, a))


func _slash_points(vw: float, heavy: bool) -> Array[Vector2]:
	if heavy:
		return [
			Vector2(vw * -0.03, 82.0),
			Vector2(vw * 0.46, 2.0),
			Vector2(vw * 1.03, 146.0),
		]
	match _combo:
		1:
			return [
				Vector2(vw * -0.03, 92.0),
				Vector2(vw * 0.48, 18.0),
				Vector2(vw * 1.03, 128.0),
			]
		2:
			return [
				Vector2(vw * 1.03, 88.0),
				Vector2(vw * 0.52, 18.0),
				Vector2(vw * -0.03, 128.0),
			]
		_:
			return [
				Vector2(vw * -0.03, 126.0),
				Vector2(vw * 0.5, 154.0),
				Vector2(vw * 1.03, 92.0),
			]


func _palette(heavy: bool) -> Array[Color]:
	if heavy:
		return [Color("#ff3b2f"), Color("#ff9d2e"), Color("#fff4c2")]
	match _gear:
		0:
			return [Color("#2ce8ff"), Color("#bdf8ff"), Color.WHITE]
		1:
			return [Color("#2ce8ff"), Color("#eafcff"), Color.WHITE]
		2:
			return [Color("#ff2f87"), Color("#ff9ad2"), Color.WHITE]
		_:
			return [Color("#ff6b2f"), Color("#ffd23f"), Color("#fff4c2")]


func _bezier(p0: Vector2, p1: Vector2, p2: Vector2, t: float) -> Vector2:
	var inv := 1.0 - t
	return p0 * inv * inv + p1 * 2.0 * inv * t + p2 * t * t


func _bezier_tangent(p0: Vector2, p1: Vector2, p2: Vector2, t: float) -> Vector2:
	return (p1 - p0) * (2.0 * (1.0 - t)) + (p2 - p1) * (2.0 * t)


func _ease_out(t: float) -> float:
	return 1.0 - pow(1.0 - clampf(t, 0.0, 1.0), 2.4)


func _ease_in(t: float) -> float:
	return pow(clampf(t, 0.0, 1.0), 2.2)
