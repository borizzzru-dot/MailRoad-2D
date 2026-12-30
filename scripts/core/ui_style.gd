extends RefCounted
## Consistent Russian UI with large touch targets at a 480×270 design resolution.
const TEXT := Color("#fff4df")
const MUTED := Color("#b9d5d3")
const GOLD := Color("#f5ce80")
const DARK := Color("#132738")
const CARD := Color("#234658")
const ACCENT := Color("#b66b7e")

static func box(bg: Color, border: Color, radius: int = 6, width: int = 1) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = bg
	b.border_color = border
	b.set_border_width_all(width)
	b.set_corner_radius_all(radius)
	b.content_margin_left = 5
	b.content_margin_right = 5
	b.content_margin_top = 2
	b.content_margin_bottom = 2
	return b

static func panel(parent: Node, rect: Rect2, color: Color = Color(0.07, 0.14, 0.20, 0.95)) -> Panel:
	var p := Panel.new()
	parent.add_child(p)
	p.position = rect.position
	p.size = rect.size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", box(color, Color("#527383"), 8, 1))
	return p

static func label(parent: Node, rect: Rect2, words: String, size_px: int = 12, color: Color = TEXT, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = words
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(l)
	l.position = rect.position
	l.size = rect.size
	# Word wrapping computes its minimum height from its previous width (which
	# initially is zero). Re-apply bounds after the first minimum-size pass.
	l.set_deferred("size", rect.size)
	return l

static func button(parent: Node, rect: Rect2, words: String, callback: Callable, primary: bool = false, size_px: int = 12) -> Button:
	var b := Button.new()
	b.text = words
	b.add_theme_font_size_override("font_size", size_px)
	b.focus_mode = Control.FOCUS_NONE
	var base := GOLD if primary else CARD
	var fg := DARK if primary else TEXT
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		var color := base
		if state == "hover": color = base.lightened(0.12)
		if state == "pressed": color = base.darkened(0.2)
		if state == "disabled": color = DARK.lightened(0.08)
		b.add_theme_stylebox_override(state, box(color, Color("#a5beba"), 5, 1))
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, fg)
	b.add_theme_color_override("font_disabled_color", Color("#849599"))
	parent.add_child(b)
	b.position = rect.position
	b.size = rect.size
	b.pressed.connect(callback)
	return b
