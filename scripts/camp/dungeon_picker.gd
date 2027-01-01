class_name DungeonPicker
extends CanvasLayer

signal chosen(dungeon_id: String, tier: int)
signal closed

const Art = preload("res://scripts/ui/landscape.gd")
const Gilt = preload("res://scripts/ui/guild_theme.gd")
const SIZE := Vector2(1110, 552)
const NUMERALS := ["", "I", "II", "III", "IV", "V"]

func _ready():
	layer = 15
	var panel := Gilt.modal(self, SIZE)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 19)
	panel.add_child(box)
	box.add_child(Gilt.heading("Choose the Delve", 36))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(row)
	for dungeon_id in RosterSave.DUNGEON_PATHS:
		row.add_child(_map(dungeon_id))
	Gilt.close_button(self, SIZE, func():
		closed.emit()
		queue_free())

func _map(dungeon_id: String) -> Control:
	var unlocked := PlayerRoster.unlocked_dungeons.has(dungeon_id)
	var dungeon: DungeonDefinition = load(RosterSave.DUNGEON_PATHS[dungeon_id])
	var sheet := PanelContainer.new()
	sheet.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sheet.add_theme_stylebox_override("panel", Gilt.box(Gilt.SLATE if unlocked else Gilt.INK, Gilt.EDGE, 14))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	sheet.add_child(column)
	var art := Art.new(dungeon.theme, 200)
	column.add_child(art)
	if not unlocked:
		art.modulate = Color(0.39, 0.46, 0.56)
		# Hide the location's identity until the player has its map.
		column.add_child(Gilt.heading("Uncharted", 24, Gilt.FADED))
	else:
		column.add_child(Gilt.heading(dungeon.dungeon_name, 24))
	var flavor := Gilt.body(dungeon.flavor if unlocked else "Marked on no map you carry.", 16)
	flavor.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	flavor.size_flags_vertical = Control.SIZE_EXPAND_FILL
	flavor.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(flavor)
	if not unlocked:
		column.add_child(Gilt.heading("Map required", 16, Gilt.FADED))
		return sheet

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 12)
	column.add_child(actions)
	var tiers := OptionButton.new()
	tiers.add_theme_font_override("font", Gilt.DISPLAY)
	tiers.add_theme_font_size_override("font_size", 17)
	tiers.custom_minimum_size = Vector2(136, 46)
	var top := PlayerRoster.available_tier(dungeon_id)
	for t in range(1, top + 1):
		tiers.add_item("Tier " + NUMERALS[t])
		tiers.set_item_metadata(t - 1, t)
	tiers.select(top - 1)
	actions.add_child(tiers)
	var go := Button.new()
	go.text = "Delve"
	Gilt.primary(go)
	go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	go.pressed.connect(func():
		UiSounds.click()
		chosen.emit(dungeon_id, tiers.get_item_metadata(tiers.selected))
		queue_free())
	actions.add_child(go)
	return sheet
