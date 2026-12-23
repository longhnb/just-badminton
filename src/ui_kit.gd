extends RefCounted
## Shared UI styling: one rounded font, outlined labels, pill styleboxes, key caps, buttons.
## Colours follow the Just Volleyball HUD: green "home" pill, magenta "away" pill, near-black panels.

const GREEN := Color("37e271")
const MAGENTA := Color("ef2bb5")
const INK := Color("14151c")
const PANEL := Color("1c1e29")
const PANEL_HOVER := Color("2d3144")

static var _font: FontVariation
static var _font_bold: FontVariation

static func font(weight := 700) -> Font:
	if _font == null:
		var base: FontFile = load("res://assets/fonts/Nunito.ttf")
		var wght := TextServerManager.get_primary_interface().name_to_tag("weight")
		_font = FontVariation.new()
		_font.base_font = base
		_font.variation_opentype = {wght: 700}
		_font_bold = FontVariation.new()
		_font_bold.base_font = base
		_font_bold.variation_opentype = {wght: 900}
	return _font_bold if weight >= 850 else _font

static func rbox(col: Color, radius := 16, border := Color(0, 0, 0, 0), border_w := 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(radius)
	if border_w > 0:
		sb.border_color = border
		sb.set_border_width_all(border_w)
	return sb

## Bold rounded text with a hard outline, the JV call-out look.
static func style(l: Label, size: int, col := Color.WHITE, outline := INK, outline_size := 6, weight := 800) -> Label:
	l.add_theme_font_override("font", font(weight))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", outline)
	l.add_theme_constant_override("outline_size", outline_size)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

static func label(parent: Node, text: String, rect: Rect2, size: int, col := Color.WHITE, outline := INK, outline_size := 6, weight := 800) -> Label:
	var l := Label.new()
	l.text = text
	l.position = rect.position
	l.size = rect.size
	style(l, size, col, outline, outline_size, weight)
	parent.add_child(l)
	return l

static func pill(parent: Node, text: String, rect: Rect2, size: int, bg: Color, border := Color(0, 0, 0, 0), border_w := 0, text_col := Color.WHITE) -> Label:
	var l := label(parent, text, rect, size, text_col, INK, 5)
	l.add_theme_stylebox_override("normal", rbox(bg, int(rect.size.y * 0.5), border, border_w))
	return l

static func keycap(parent: Node, text: String, pos: Vector2, w: float) -> Label:
	var l := label(parent, text, Rect2(pos, Vector2(w, 26)), 12, Color("2a2d3a"), Color.WHITE, 0, 800)
	l.add_theme_stylebox_override("normal", rbox(Color("fffffff0"), 7, Color("dfe3ee"), 2))
	return l

static func button(text: String, rect: Rect2, cb: Callable, size := 20) -> Button:
	var b := Button.new()
	b.text = text
	b.position = rect.position
	b.size = rect.size
	b.add_theme_font_override("font", font(800))
	b.add_theme_font_size_override("font_size", size)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_stylebox_override("normal", rbox(PANEL, 14))
	b.add_theme_stylebox_override("hover", rbox(PANEL_HOVER, 14))
	b.add_theme_stylebox_override("pressed", rbox(GREEN, 14))
	b.add_theme_color_override("font_color", Color.WHITE)
	b.pressed.connect(cb)
	return b

static func mark_selected(buttons: Dictionary, key) -> void:
	for k in buttons:
		var b: Button = buttons[k]
		b.add_theme_stylebox_override("normal", rbox(GREEN if k == key else PANEL, 14))
		b.add_theme_color_override("font_color", INK if k == key else Color.WHITE)
		b.add_theme_color_override("font_hover_color", INK if k == key else Color.WHITE)
