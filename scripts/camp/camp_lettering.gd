extends RefCounted

## Keep the carved sign and the game's own type. A warm edge, dark keyline
## and larger separation between states keep the lettering legible at dusk.
const PARCHMENT := Color("ffe2aa")
const LIGHT := Color("fff5cd")
const INK := Color("1a0f0b")

static func menu(ui: CanvasLayer):
	ui.get_node("Logo").texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	ui.get_node("ColorRect").color.a = 0.055
	var panel: PanelContainer = ui.get_node("HangingSign/PanelContainer")
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	panel.draw.connect(_carve.bind(panel))
	for button in panel.find_children("*", "Button", true, false):
		button_style(button, button.name == "EnterButton")

static func camp(ui: CanvasLayer):
	var title: Label = ui.get_node("TitleLabel")
	title.add_theme_color_override("font_color", PARCHMENT)
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	title.add_theme_constant_override("shadow_offset_y", 4)
	title.add_theme_constant_override("outline_size", 6)
	button_style(ui.get_node("EmbarkButton"), true)
	button_style(ui.get_node("ExitButton"), false)

static func button_style(button: Button, primary: bool):
	button.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	button.add_theme_color_override("font_color", PARCHMENT if primary else Color("e5c799"))
	button.add_theme_color_override("font_hover_color", LIGHT)
	button.add_theme_color_override("font_focus_color", LIGHT)
	button.add_theme_color_override("font_pressed_color", Color("f8b96c"))
	button.add_theme_color_override("font_hover_pressed_color", Color("f8b96c"))
	button.add_theme_color_override("font_outline_color", INK)
	button.add_theme_constant_override("outline_size", 4)
	# Draw after the wood texture, leaving keyboard focus and text intact.
	button.draw.connect(_rim.bind(button, primary))

static func _rim(button: Button, primary: bool):
	var border := Color("b58145") if primary else Color("775637")
	if button.is_hovered() or button.has_focus():
		border = Color("f2c277")
	var box := Rect2(Vector2.ZERO, button.size)
	button.draw_rect(box.grow(-1), INK, false, 2.0)
	button.draw_rect(box.grow(-4), border, false, 1.8, true)
	if primary:
		for x in [22.0, button.size.x - 22.0]:
			var p := Vector2(x, button.size.y * 0.5)
			var u := Vector2.UP * 6.0
			var r := Vector2.RIGHT * 4.0
			button.draw_colored_polygon(PackedVector2Array([p + u, p + r, p - u, p - r]), border)

static func _carve(panel: PanelContainer):
	var box := Rect2(Vector2.ZERO, panel.size)
	panel.draw_rect(box.grow(-2), Color("1c110b"), false, 4.0)
	panel.draw_rect(box.grow(-8), Color("86603d"), false, 2.0, true)
	for x in [19.0, panel.size.x - 19.0]:
		for y in [19.0, panel.size.y - 19.0]:
			var p := Vector2(x, y)
			panel.draw_circle(p, 7.0, Color("140d08"))
			panel.draw_circle(p, 5.0, Color("a87842"))
			panel.draw_circle(p - Vector2.ONE, 2.4, Color("e1bc78"))
