class_name SpamMeter
extends Control
## Horizontal yellow-to-red drive meter used by the six-gear spam shift.

var value := 0.0
var required_rate := 0.0
var rate := 0.0
var maxed := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(460, 24)


func set_reading(new_value: float, current_rate: float, required: float) -> void:
	value = clampf(new_value, 0.0, 1.0)
	rate = maxf(current_rate, 0.0)
	required_rate = maxf(required, 0.0)
	maxed = value >= 0.995
	queue_redraw()


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	# Black pixel frame.
	draw_rect(rect, Color("#050810"))
	draw_rect(Rect2(2, 2, maxf(size.x - 4.0, 1.0), maxf(size.y - 4.0, 1.0)), Color("#101a2c"))
	var inner := Rect2(5, 5, maxf(size.x - 10.0, 1.0), maxf(size.y - 10.0, 1.0))
	draw_rect(inner, Color("#0a1220"))
	# Chunked gradient fill: yellow -> orange -> red.
	var cells := 46
	var lit := int(round(float(cells) * value))
	for i in lit:
		var t := float(i) / float(maxi(cells - 1, 1))
		var col := Color("#ffd23f").lerp(Color("#ff5a2a"), clampf(t * 1.8, 0.0, 1.0))
		col = col.lerp(Color("#ff2f5b"), clampf((t - 0.35) / 0.65, 0.0, 1.0))
		if maxed:
			col = Color("#fff3c4") if (i + int(Time.get_ticks_msec() / 60)) % 4 == 0 else col
		var cell_w := inner.size.x / float(cells)
		draw_rect(Rect2(inner.position.x + float(i) * cell_w, inner.position.y, maxf(cell_w - 1.0, 1.0), inner.size.y), col)
	# Yellow leading edge and red-hot cap.
	if lit > 0:
		var edge_x := inner.position.x + inner.size.x * value
		draw_rect(Rect2(maxf(edge_x - 4.0, inner.position.x), inner.position.y, 3, inner.size.y), Color("#fff4c2"))
	# Tick marks at quarters.
	for q in [0.25, 0.5, 0.75]:
		var x: float = inner.position.x + inner.size.x * float(q)
		draw_rect(Rect2(x, inner.position.y, 1, inner.size.y), Color(0, 0, 0, 0.55))
	# Threshold notch at full.
	draw_rect(Rect2(inner.position.x + inner.size.x - 2, inner.position.y, 2, inner.size.y), Color("#ff2f5b"))
	draw_rect(Rect2(inner.position.x, inner.position.y, inner.size.x, 1), Color("#3b5a7a"))
