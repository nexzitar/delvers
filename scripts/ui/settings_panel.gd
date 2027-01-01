extends PanelContainer

const Gilt = preload("res://scripts/ui/guild_theme.gd")
var _shade: ColorRect

@onready var fullscreen_check = %FullscreenCheck
@onready var sliders = {
	"master": %MasterSlider,
	"music": %MusicSlider,
	"sfx": %SfxSlider,
	"ambience": %AmbienceSlider,
}

func _ready():

	visible = false
	Gilt.frame(self, 36)
	offset_left = -438
	offset_right = 438
	offset_top = -258
	offset_bottom = 258
	$VBox/Title.add_theme_font_size_override("font_size", 36)
	$VBox/Title.add_theme_color_override("font_color", Gilt.GOLD)
	$VBox/Spacer.visible = false
	Gilt.primary($VBox/CloseButton)
	$VBox/CloseButton.custom_minimum_size = Vector2(206,46)
	$VBox/CloseButton.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 18)
	$VBox.add_child(columns)
	$VBox.move_child(columns, 1)
	var options := _section(columns)
	var saves := _section(columns)
	fullscreen_check.reparent(options, false)
	fullscreen_check.add_theme_font_size_override("font_size", 18)
	fullscreen_check.custom_minimum_size.y = 36
	fullscreen_check.button_pressed = GameSettings.fullscreen
	fullscreen_check.toggled.connect(GameSettings.set_fullscreen)

	for key in sliders:
		var slider: HSlider = sliders[key]
		var title: Label = $VBox.get_node(slider.name.replace("Slider","Label"))
		var header := HBoxContainer.new()
		options.add_child(header)
		title.reparent(header, false)
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title.add_theme_font_size_override("font_size", 18)
		title.add_theme_color_override("font_color", Gilt.PAPER)
		var value_text := Gilt.body("", 15, Gilt.GOLD)
		header.add_child(value_text)
		slider.reparent(options, false)
		slider.custom_minimum_size.y = 22
		slider.value = GameSettings.volumes[key]
		value_text.text = "%d%%" % roundi(slider.value * 100)
		slider.value_changed.connect(func(v): value_text.text = "%d%%" % roundi(v * 100))
		sliders[key].value_changed.connect(
			func(value): GameSettings.set_volume(key, value)
		)

	# Reset save: two clicks, the second one honest about the cost.
	var reset := Button.new()
	reset.name = "ResetSave"
	reset.text = "Reset Save"
	reset.add_theme_color_override("font_color", Color(0.85, 0.5, 0.4))
	reset.pressed.connect(_on_reset_pressed.bind(reset))


	# Save slots: stash the current ledger away or bring one back -
	# testing different stages of the guild without burning anything.
	saves.add_child(Gilt.heading("Save Slots", 23))
	var hint := Gilt.body("Store a copy of the guild or return to an earlier expedition.", 15)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	saves.add_child(hint)
	for i in [1, 2, 3]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var label := Label.new()
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
		var store := Button.new()
		store.text = "Store"
		var restore := Button.new()
		restore.text = "Load"
		store.custom_minimum_size = Vector2(84, 38)
		restore.custom_minimum_size = Vector2(84, 38)
		row.add_child(store)
		row.add_child(restore)
		saves.add_child(row)
		var refresh = func():
			var exists = FileAccess.file_exists(_slot_path(i))
			label.text = "Slot %d%s" % [i, "" if exists else " (empty)"]
			restore.disabled = not exists
		store.pressed.connect(func():
			RosterSave.save(PlayerRoster, _slot_path(i))
			refresh.call())
		restore.pressed.connect(func():
			if RosterSave.load_into(PlayerRoster, _slot_path(i)):
				RosterSave.save(PlayerRoster)
				visible = false
				SceneFlow.change_scene("res://scenes/camp/camp.tscn"))
		refresh.call()

	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	saves.add_child(gap)
	reset.custom_minimum_size.y = 38
	saves.add_child(reset)

func _section(parent: Control) -> VBoxContainer:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", Gilt.box(Gilt.SLATE, Gilt.EDGE, 18))
	parent.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	p.add_child(v)
	return v

func _slot_path(i: int) -> String:
	return "user://delvers_slot_%d.json" % i

func _on_reset_pressed(button: Button):
	if button.text == "Reset Save":
		button.text = "Really? Everything is lost!"
		button.add_theme_color_override("font_color", Color(0.9, 0.25, 0.2))
		# Disarm if they walk away.
		get_tree().create_timer(4.0).timeout.connect(func():
			if is_instance_valid(button):
				button.text = "Reset Save"
				button.add_theme_color_override("font_color", Color(0.85, 0.5, 0.4)))
		return
	PlayerRoster.reset_save()
	visible = false
	SceneFlow.change_scene("res://scenes/menus/menu.tscn")

func open():
	if not is_instance_valid(_shade):
		# Keep the hanging sign behind this dialog from receiving a stray click.
		_shade = ColorRect.new()
		_shade.color = Color("030916ac")
		_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_shade.visible = false
		add_sibling(_shade)
		get_parent().move_child(_shade, get_index())
		visibility_changed.connect(func(): _shade.visible = visible)
	visible = true
	$VBox/CloseButton.grab_focus()

func _on_close_pressed():
	visible = false
