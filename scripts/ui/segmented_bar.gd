class_name SegmentedBar
extends Control
## Angular, segmented readout used for integrity and ability charge.

var value := 1.0
var max_value := 1.0
var segments := 12
var fill_color := Color("#49f7ff")
var empty_color := Color(0.04, 0.08, 0.11, 0.9)
var border_color := Color(0.15, 0.3, 0.38, 0.9)
var show_ticks := true
var danger_color := Color("#ff3b4e")
var low_threshold := 0.3
var gap := 2.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(true)


func set_values(current: float, maximum: float, color: Color = Color(-1, -1, -1, -1)) -> void:
	value = current
	max_value = maxf(maximum, 0.001)
	if color.a >= 0.0:
		fill_color = color
	queue_redraw()


func _process(_delta: float) -> void:
	if is_visible_in_tree():
		queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	if w <= 0.0 or h <= 0.0:
		return
	var ratio := clampf(value / max_value, 0.0, 1.0)
	var active_color := fill_color
	if ratio <= low_threshold:
		active_color = danger_color.lerp(fill_color, 0.25 + 0.25 * sin(Time.get_ticks_msec() * 0.012))

	# Frame.
	draw_rect(Rect2(Vector2.ZERO, size), empty_color, true)
	draw_rect(Rect2(Vector2.ZERO, size), border_color, false, 1.0)

	var seg_w := (w - gap * float(segments - 1)) / float(segments)
	var filled := ratio * float(segments)
	for i in segments:
		var x := float(i) * (seg_w + gap)
		var seg_ratio := clampf(filled - float(i), 0.0, 1.0)
		if seg_ratio > 0.0:
			var color := active_color
			color.a = 0.95
			draw_rect(Rect2(Vector2(x, 2.0), Vector2(seg_w, h - 4.0)), color, true)
			if seg_ratio < 1.0:
				var partial := seg_w * seg_ratio
				draw_rect(Rect2(Vector2(x + partial, 2.0), Vector2(seg_w - partial, h - 4.0)), empty_color, true)
		if show_ticks and i > 0:
			draw_line(Vector2(x - gap * 0.5, 0.0), Vector2(x - gap * 0.5, h), border_color, 1.0)
