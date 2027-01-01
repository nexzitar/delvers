class_name GuildPanel
extends CanvasLayer

signal closed
signal roster_grew

const Art = preload("res://scripts/ui/landscape.gd")
const Gilt = preload("res://scripts/ui/guild_theme.gd")
var _box: VBoxContainer

func _ready():
	layer = 15
	var active := GuildUnlocks.unlocked(PlayerRoster)
	var extent := Vector2(906, 666) if active else Vector2(730, 442)
	var panel := Gilt.modal(self, extent)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 14)
	panel.add_child(page)
	page.add_child(Gilt.heading("The Guild", 36))
	page.add_child(Art.new("guild" if active else "ruin", 150 if active else 204))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(scroll)
	_box = VBoxContainer.new()
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_box.add_theme_constant_override("separation", 10)
	scroll.add_child(_box)
	_fill()
	Gilt.close_button(self, extent, func():
		closed.emit()
		queue_free())

func _fill():
	for child in _box.get_children():
		_box.remove_child(child)
		child.queue_free()
	var active := GuildUnlocks.unlocked(PlayerRoster)
	var title := "The Restoration of the Guild" if active else "The banner still lies where it fell."
	_box.add_child(Gilt.heading(title, 24))
	var story := Gilt.body("The banner flies again. A stranger saw it and stayed. You're not alone anymore."
		if active else "The guild must first prove itself — conquer the Darkwood.", 16)
	story.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	story.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_box.add_child(story)
	if active:
		for unlock in GuildUnlocks.UNLOCKS:
			_box.add_child(_unlock_row(unlock))

func _unlock_row(unlock: Dictionary) -> Control:
	var purchased := GuildUnlocks.is_purchased(PlayerRoster, unlock.id)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Gilt.box(Gilt.SLATE, Gilt.BRASS if purchased else Gilt.EDGE, 14))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	panel.add_child(row)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 6)
	row.add_child(info)
	var title := Gilt.heading(unlock.title, 22, Gilt.GOLD if purchased else Gilt.PAPER)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	info.add_child(title)
	info.add_child(Gilt.body(unlock.flavor, 15))
	if purchased:
		row.add_child(Gilt.heading("Restored", 20, Gilt.TEAL))
		return panel
	var costs := HBoxContainer.new()
	costs.add_theme_constant_override("separation", 7)
	info.add_child(costs)
	for id in unlock.costs:
		var material = load(RosterSave.MATERIAL_PATHS[id])
		var have: int = PlayerRoster.material_stash.get(id, 0)
		var need: int = unlock.costs[id]
		var source = LootTable.material_owner(id)
		var chip := PanelContainer.new()
		chip.tooltip_text = "%s  ·  %s" % [material.material_name, source]
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chip.add_theme_stylebox_override("panel", Gilt.box(Gilt.INK, Color("36414b"), 5))
		costs.add_child(chip)
		var cost := HBoxContainer.new()
		chip.add_child(cost)
		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(32,32)
		icon.texture = material.icon
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		cost.add_child(icon)
		var caption := VBoxContainer.new()
		caption.add_theme_constant_override("separation", 0)
		caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cost.add_child(caption)
		caption.add_child(Gilt.body("%s  %d/%d" % [material.material_name, have, need],
			14, Gilt.TEAL if have >= need else Gilt.RED))
		var owner_label := Gilt.body(source, 13, Gilt.PALE)
		owner_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		caption.add_child(owner_label)
	var buy := Button.new()
	buy.text = "Restore"
	Gilt.primary(buy)
	buy.custom_minimum_size = Vector2(130, 46)
	buy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	buy.disabled = not GuildUnlocks.can_afford(PlayerRoster, unlock)
	buy.pressed.connect(func():
		var before = PlayerRoster.heroes.size()
		if GuildUnlocks.purchase(PlayerRoster, unlock.id):
			UiSounds.click()
			_fill()
			if PlayerRoster.heroes.size() > before:
				roster_grew.emit())
	row.add_child(buy)
	return panel
