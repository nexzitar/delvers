extends RefCounted

## Reusable inlaid frames. Draw ornament on the owner itself so a hit test
## still reaches the original control, including drag targets.
const DISPLAY := preload("res://art/fonts/Herculanum.ttf")
const PAPER := Color("f2e3c6")
const GOLD := Color("f6c47b")
const BRASS := Color("ae7944")
const EDGE := Color("745435")
const INK := Color("0a111bf9")
const SLATE := Color("182332")
const PALE := Color("bfc6cb")
const FADED := Color("8995a2")
const TEAL := Color("88ddc4")
const RED := Color("ff9c80")

static func box(fill: Color, edge: Color, pad := 0, width := 1) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = edge
	s.set_border_width_all(width)
	s.set_content_margin_all(pad)
	s.set_corner_radius_all(3)
	return s

static func frame(p: Control, pad := 20, color := INK, trim := BRASS):
	var style := box(color, trim, pad, 2)
	style.shadow_color = Color(0.005, 0.009, 0.02, 0.48)
	style.shadow_size = 12
	p.add_theme_stylebox_override("panel", style)
	p.draw.connect(_engrave.bind(p, trim))
	p.theme = controls()

static func _engrave(p: Control, trim: Color):
	var rect := Rect2(Vector2.ZERO, p.size)
	p.draw_rect(rect.grow(-6), Color(trim, 0.46), false, 1)
	for x in [0, 1]:
		for y in [0, 1]:
			var v := Vector2(1 - 2 * x, 1 - 2 * y)
			var c := Vector2(x, y) * p.size + 6 * v
			p.draw_polyline(PackedVector2Array([c + Vector2(0, 26) * v,
				c + Vector2(26, 0) * v]), trim, 1.5, true)
			diamond(p, c + v * 4, 4.0, GOLD)
			diamond(p, c + v * 4, 1.8, EDGE)
	for y in [6.0, p.size.y - 6.0]:
		var mid := Vector2(p.size.x * 0.5, y)
		p.draw_line(mid - Vector2(49, 0), mid + Vector2(49, 0), trim, 2)
		diamond(p, mid, 5, GOLD)
		for side in [-1, 1]:
			diamond(p, mid + Vector2(side * 18, 0), 3, trim)

static func diamond(p: CanvasItem, at: Vector2, r: float, color: Color):
	var up := Vector2.UP * r
	var right := Vector2.RIGHT * r
	p.draw_colored_polygon(PackedVector2Array([at + up, at + right, at - up, at - right]), color)

static func heading(text: String, points := 30, color := GOLD) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", DISPLAY)
	l.add_theme_font_size_override("font_size", points)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color("080b11"))
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

static func body(text: String, points := 16, color := PALE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", points)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

static func controls() -> Theme:
	var theme := Theme.new()
	var normal := box(Color("202d3a"), Color("756045"), 5)
	var over := box(Color("394352"), GOLD, 5)
	var pressed := box(Color("593321"), GOLD, 5)
	var focus := box(Color.TRANSPARENT, GOLD, 0, 2)
	var muted := box(Color("141b25"), Color("40444a"), 5)
	for kind in ["Button", "OptionButton", "CheckButton", "CheckBox"]:
		theme.set_stylebox("normal", kind, normal)
		theme.set_stylebox("hover", kind, over)
		theme.set_stylebox("pressed", kind, pressed)
		theme.set_stylebox("hover_pressed", kind, pressed)
		theme.set_stylebox("disabled", kind, muted)
		theme.set_stylebox("focus", kind, focus)
		theme.set_color("font_color", kind, PAPER)
		theme.set_color("font_hover_color", kind, Color("fff4d4"))
		theme.set_color("font_pressed_color", kind, GOLD)
		theme.set_color("font_disabled_color", kind, FADED)
		theme.set_color("font_focus_color", kind, GOLD)
	for kind in ["Label", "LineEdit"]:
		theme.set_color("font_color", kind, PAPER)
	theme.set_stylebox("normal", "LineEdit", normal)
	theme.set_stylebox("focus", "LineEdit", focus)
	theme.set_stylebox("panel", "PopupMenu", box(INK, BRASS, 6))
	theme.set_stylebox("hover", "PopupMenu", over)
	theme.set_color("font_color", "PopupMenu", PAPER)
	theme.set_stylebox("panel", "TabContainer", box(INK, BRASS, 13, 2))
	theme.set_stylebox("tab_unselected", "TabContainer", box(Color("101824f8"), EDGE, 12))
	theme.set_stylebox("tab_hovered", "TabContainer", box(SLATE, BRASS, 12))
	theme.set_stylebox("tab_selected", "TabContainer", box(Color("513627"), GOLD, 12))
	theme.set_color("font_selected_color", "TabContainer", Color("fff0c2"))
	theme.set_color("font_unselected_color", "TabContainer", PALE)
	theme.set_color("font_hovered_color", "TabContainer", GOLD)
	theme.set_font("font", "TabContainer", DISPLAY)
	theme.set_font_size("font_size", "TabContainer", 19)
	theme.set_stylebox("scroll", "VScrollBar", box(Color("0b121a"), SLATE, 5))
	theme.set_stylebox("grabber", "VScrollBar", box(EDGE, BRASS, 4))
	theme.set_stylebox("grabber_highlight", "VScrollBar", box(BRASS, GOLD, 4))
	theme.set_stylebox("grabber_pressed", "VScrollBar", box(BRASS, GOLD, 4))
	theme.set_stylebox("slider", "HSlider", box(SLATE, EDGE, 4))
	theme.set_stylebox("grabber_area", "HSlider", box(BRASS, GOLD, 4))
	theme.set_stylebox("grabber_area_highlight", "HSlider", box(GOLD, PAPER, 4))
	return theme

static func primary(btn: Button):
	btn.add_theme_font_override("font", DISPLAY)
	btn.add_theme_font_size_override("font_size", 19)
	btn.add_theme_stylebox_override("normal", box(Color("693920"), Color("d69d50"), 7, 2))
	btn.add_theme_stylebox_override("hover", box(Color("92522b"), GOLD, 7, 2))
	btn.add_theme_color_override("font_color", Color("fff0c7"))

static func modal(owner: CanvasLayer, extent: Vector2) -> PanelContainer:
	var dim := ColorRect.new()
	dim.color = Color("030817ab")
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	owner.add_child(dim)
	var p := PanelContainer.new()
	frame(p, 26)
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.offset_left = -extent.x / 2
	p.offset_right = extent.x / 2
	p.offset_top = -extent.y / 2
	p.offset_bottom = extent.y / 2
	owner.add_child(p)
	return p

static func close_button(owner: CanvasLayer, extent: Vector2, action: Callable):
	var btn := Button.new()
	btn.theme = controls()
	btn.text = "×"
	btn.tooltip_text = "Close"
	btn.add_theme_font_size_override("font_size", 24)
	btn.set_anchors_preset(Control.PRESET_CENTER)
	btn.offset_left = extent.x / 2 - 70
	btn.offset_right = extent.x / 2 - 28
	btn.offset_top = -extent.y / 2 + 22
	btn.offset_bottom = -extent.y / 2 + 62
	btn.pressed.connect(action)
	owner.add_child(btn)
