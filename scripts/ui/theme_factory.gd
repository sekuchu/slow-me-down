class_name SMDTheme
extends RefCounted
## Central visual language: chunky pixel typography, flat 16-colour palette,
## hard borders, no rounded corners.

const BG := Color("#040a06")
const PANEL := Color("#0a1a10")
const PANEL_HI := Color("#163020")
const TEXT := Color("#eef6dc")
const MUTED := Color("#91a880")
const DIM := Color("#2d4530")
const CYAN := Color("#e3ad4f")
const MAGENTA := Color("#d2573f")
const AMBER := Color("#f6d27a")
const RED := Color("#d53b3b")
const GREEN := Color("#7ed957")
const WHITE := Color("#ffffff")

const BODY_SCALE := 1.40
const DISPLAY_SCALE := 0.82

static var _theme: Theme
static var _mono: Font
static var _display: Font


static func _load_font(path: String) -> FontFile:
	var f := load(path) as FontFile
	if f == null:
		return null
	# Keep the glyph grid hard instead of smoothing it into modern text.
	f.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	f.generate_mipmaps = false
	f.multichannel_signed_distance_field = false
	f.oversampling = 1.0
	return f


static func mono_font() -> Font:
	if _mono == null:
		_mono = _load_font("res://assets/fonts/VT323-Regular.ttf")
		if _mono == null:
			var fallback := SystemFont.new()
			fallback.font_names = PackedStringArray(["Consolas", "Courier New", "monospace"])
			fallback.antialiasing = TextServer.FONT_ANTIALIASING_NONE
			_mono = fallback
	return _mono


static func display_font() -> Font:
	if _display == null:
		_display = _load_font("res://assets/fonts/PressStart2P-Regular.ttf")
		if _display == null:
			_display = mono_font()
	return _display


static func _display_size(size: int) -> int:
	return maxi(8, int(round(float(size) * DISPLAY_SCALE)))


static func _body_size(size: int) -> int:
	return maxi(9, int(round(float(size) * BODY_SCALE)))


static func get_theme() -> Theme:
	if _theme != null:
		return _theme
	var t := Theme.new()
	t.default_font = mono_font()
	t.default_font_size = _body_size(16)
	t.set_font("font", "Button", display_font())
	t.set_font_size("font_size", "Button", 12)
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", BG)
	t.set_color("font_pressed_color", "Button", BG)
	t.set_color("font_focus_color", "Button", TEXT)
	t.set_color("font_disabled_color", "Button", DIM)
	t.set_stylebox("normal", "Button", style(PANEL, CYAN, 2, 0, 18, 10))
	t.set_stylebox("hover", "Button", style(CYAN, CYAN, 2, 0, 18, 10))
	t.set_stylebox("pressed", "Button", style(MAGENTA, WHITE, 2, 0, 18, 10))
	t.set_stylebox("focus", "Button", style(Color(0, 0, 0, 0), AMBER, 2, 0, 18, 10))
	t.set_stylebox("disabled", "Button", style(Color(0.02, 0.03, 0.07, 0.8), DIM, 2, 0, 18, 10))

	t.set_font("font", "Label", mono_font())
	t.set_font_size("font_size", "Label", _body_size(16))
	t.set_color("font_color", "Label", TEXT)
	t.set_color("font_outline_color", "Label", Color(0, 0, 0, 0.92))
	t.set_constant("outline_size", "Label", 2)

	t.set_font("font", "RichTextLabel", mono_font())
	t.set_font_size("normal_font_size", "RichTextLabel", _body_size(16))
	t.set_font_size("bold_font_size", "RichTextLabel", _body_size(16))
	t.set_color("default_color", "RichTextLabel", TEXT)

	t.set_stylebox("panel", "Panel", style(PANEL, DIM, 2, 0, 10, 10))
	t.set_stylebox("panel", "PanelContainer", style(Color(0.025, 0.045, 0.10, 0.96), DIM, 2, 0, 16, 14))

	t.set_stylebox("background", "ProgressBar", style(Color(0.02, 0.035, 0.08, 0.96), DIM, 1, 0, 0, 0))
	t.set_stylebox("fill", "ProgressBar", style(CYAN, CYAN, 0, 0, 0, 0))
	t.set_font_size("font_size", "ProgressBar", _body_size(13))
	t.set_color("font_color", "ProgressBar", TEXT)

	t.set_stylebox("slider", "HSlider", style(Color(0.02, 0.035, 0.08, 0.96), DIM, 2, 0, 4, 4))
	t.set_stylebox("grabber_area", "HSlider", style(CYAN, CYAN, 0, 0, 4, 4))
	t.set_stylebox("grabber_area_highlight", "HSlider", style(MAGENTA, MAGENTA, 0, 0, 4, 4))

	t.set_stylebox("panel", "PopupMenu", style(PANEL, DIM, 2, 0, 8, 8))
	t.set_stylebox("normal", "LineEdit", style(PANEL, DIM, 2, 0, 12, 8))
	t.set_stylebox("focus", "LineEdit", style(PANEL, CYAN, 2, 0, 12, 8))

	var scroll_bg := style(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 0, 0, 0)
	t.set_stylebox("panel", "ScrollContainer", scroll_bg)
	t.set_stylebox("scroll", "VScrollBar", style(Color(0.02, 0.04, 0.08, 0.8), DIM, 1, 0, 2, 2))
	t.set_stylebox("grabber", "VScrollBar", style(CYAN, CYAN, 0, 0, 2, 2))
	t.set_stylebox("grabber_highlight", "VScrollBar", style(MAGENTA, MAGENTA, 0, 0, 2, 2))

	_theme = t
	return t


static func style(bg: Color, border: Color, border_width: int = 1, radius: int = 0, pad_x: int = 14, pad_y: int = 10) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(border_width)
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad_x
	s.content_margin_right = pad_x
	s.content_margin_top = pad_y
	s.content_margin_bottom = pad_y
	return s


static func label(text: String, size: int = 15, color: Color = TEXT, font: Font = null) -> Label:
	var l := Label.new()
	l.text = text
	var actual_size := _body_size(size)
	if font != null and font == display_font():
		actual_size = _display_size(size)
	l.add_theme_font_size_override("font_size", actual_size)
	l.add_theme_color_override("font_color", color)
	if font != null:
		l.add_theme_font_override("font", font)
	return l


static func title(text: String, size: int = 64, color: Color = TEXT) -> Label:
	var l := label(text, size, color, display_font())
	l.add_theme_constant_override("outline_size", 0)
	return l


static func button(text: String, min_width: float = 300.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(min_width, 48)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_constant_override("outline_size", 0)
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return b


static func separator(color: Color = DIM, height: int = 1) -> ColorRect:
	var r := ColorRect.new()
	r.color = color
	r.custom_minimum_size = Vector2(0, height)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func gear_color(gear: int) -> Color:
	match gear:
		1:
			return CYAN
		2:
			return GREEN
		3:
			return AMBER
		4:
			return Color("#ff9d2e")
		5:
			return MAGENTA
		6:
			return RED
		_:
			return TEXT
