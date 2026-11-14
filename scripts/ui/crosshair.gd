class_name SMDCrosshair
extends Control
## Movement-aware reticle. Opens with speed, splits while shifting, flashes on hit.

var gear := 0
var shift_active := false
var speed_ratio := 0.0
var hit_flash := 0.0
var parry_ready := false
var target_locked := false
var color := Color("#eafcff")


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(true)


func _process(delta: float) -> void:
	hit_flash = maxf(0.0, hit_flash - delta * 6.5)
	queue_redraw()


func _draw() -> void:
	var c := size * 0.5
	var base_gap := 6.0 + speed_ratio * 9.0
	var len := 7.0
	var col := color
	if gear > 0:
		col = [Color("#eafcff"), Color("#2ce8ff"), Color("#7dffb2"), Color("#ffd23f"), Color("#ff9d2e"), Color("#ff2f87"), Color("#ff2f5b")][clampi(gear, 0, 6)]
	if parry_ready:
		col = Color("#7dffb2")
	if hit_flash > 0.0:
		col = Color.WHITE.lerp(Color("#ff2f87"), 1.0 - hit_flash)
		len = 10.0 + hit_flash * 8.0
	var alpha := 0.95
	if shift_active:
		base_gap += 3.0 + 2.0 * sin(Time.get_ticks_msec() * 0.01)
		alpha = 0.8
		# Two opposing brackets echo the L/R click rhythm.
		var left := c + Vector2(-base_gap - 16.0, 0)
		var right := c + Vector2(base_gap + 16.0, 0)
		draw_line(left + Vector2(-4, -6), left + Vector2(4, 0), Color(col, alpha), 1.5)
		draw_line(left + Vector2(4, 0), left + Vector2(-4, 6), Color(col, alpha), 1.5)
		draw_line(right + Vector2(4, -6), right + Vector2(-4, 0), Color(col, alpha), 1.5)
		draw_line(right + Vector2(-4, 0), right + Vector2(4, 6), Color(col, alpha), 1.5)
	# Four ticks.
	draw_line(c + Vector2(-base_gap - len, 0), c + Vector2(-base_gap, 0), Color(col, alpha), 2.0)
	draw_line(c + Vector2(base_gap, 0), c + Vector2(base_gap + len, 0), Color(col, alpha), 2.0)
	draw_line(c + Vector2(0, -base_gap - len), c + Vector2(0, -base_gap), Color(col, alpha), 2.0)
	draw_line(c + Vector2(0, base_gap), c + Vector2(0, base_gap + len), Color(col, alpha), 2.0)
	draw_circle(c, 1.6, Color(col, alpha))
	if target_locked:
		draw_arc(c, base_gap + 13.0, 0.0, TAU, 32, Color("#ff2e88"), 1.2)
	if hit_flash > 0.0:
		var d := base_gap + 8.0
		draw_line(c + Vector2(-d, -d), c + Vector2(-d * 0.55, -d * 0.55), Color.WHITE, 2.0)
		draw_line(c + Vector2(d, -d), c + Vector2(d * 0.55, -d * 0.55), Color.WHITE, 2.0)
		draw_line(c + Vector2(-d, d), c + Vector2(-d * 0.55, d * 0.55), Color.WHITE, 2.0)
		draw_line(c + Vector2(d, d), c + Vector2(d * 0.55, d * 0.55), Color.WHITE, 2.0)
