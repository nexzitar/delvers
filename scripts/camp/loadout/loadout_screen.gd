extends CanvasLayer
class_name LoadoutScreen

## Modal hero outfitting screen. Opens over the camp: a character
## panel on the left (name, live paper-doll, equipment + skill slots),
## available skills and gear on the right, and a tooltip pinned to the
## bottom-right corner.

signal hero_changed(hero_index: int)
signal closed

const ICON = preload("res://scripts/camp/loadout/loadout_icon.gd")
const DROP = preload("res://scripts/camp/loadout/drop_target.gd")

const Gilt = preload("res://scripts/ui/guild_theme.gd")
const PortraitStage = preload("res://scripts/camp/loadout/portrait_stage.gd")
const FONT = preload("res://art/fonts/Herculanum.ttf")

const EMPTY_ICONS := {
	GearDefinition.Slot.HEAD: preload("res://art/ui/slots/empty_head.png"),
	GearDefinition.Slot.NECK: preload("res://art/ui/slots/empty_neck.png"),
	GearDefinition.Slot.SHOULDER: preload("res://art/ui/slots/empty_shoulder.png"),
	GearDefinition.Slot.BACK: preload("res://art/ui/slots/empty_back.png"),
	GearDefinition.Slot.CHEST: preload("res://art/ui/slots/empty_chest.png"),
	GearDefinition.Slot.WRIST: preload("res://art/ui/slots/empty_wrist.png"),
	GearDefinition.Slot.HANDS: preload("res://art/ui/slots/empty_hands.png"),
	GearDefinition.Slot.WAIST: preload("res://art/ui/slots/empty_waist.png"),
	GearDefinition.Slot.LEGS: preload("res://art/ui/slots/empty_legs.png"),
	GearDefinition.Slot.FEET: preload("res://art/ui/slots/empty_feet.png"),
	GearDefinition.Slot.RING: preload("res://art/ui/slots/empty_ring.png"),
	GearDefinition.Slot.TRINKET: preload("res://art/ui/slots/empty_trinket.png"),
	GearDefinition.Slot.MAIN_HAND: preload("res://art/ui/slots/empty_main_hand.png"),
	GearDefinition.Slot.OFF_HAND: preload("res://art/ui/slots/empty_off_hand.png"),
}
const EMPTY_SKILL := preload("res://art/ui/slots/empty_skill.png")
const SLOT_SIZE := 50
const STASH_ICON_SIZE := 54
const STASH_COLUMNS := 10
const PREVIEW_VIEWPORT_W := 386
const PREVIEW_VIEWPORT_H := 390
const GOLD = Gilt.GOLD
const PARCHMENT = Gilt.PAPER
const DIM = Gilt.PALE

var _stock: Label
var hero_index := -1

# Rebuilt containers kept around for refresh().
var _name_edit: LineEdit
var _role_label: Label
var _totals_box: VBoxContainer
var _mastery_box: VBoxContainer
var _equip_slots := {}        # Equip.Position -> DropTarget panel
var _skill_slots := []        # skill DropTarget panels (attack + unlocked bonus)
var _gear_grid: GridContainer
var _forge_box: VBoxContainer
var _salvage_label: Label
var _library_box: VBoxContainer
var _tactics_box: VBoxContainer

## Doctrine editor vocabulary: UI label -> engine data. Conditions
## carry an optional numeric parameter; actions are target selectors
## (one per recovered tactic) or casts (what the hero can field).
## The Engineer's Slate: block colors for the snap-together skin.
const BLOCK_WHEN := Color(0.72, 0.6, 0.2)
const BLOCK_TARGET := Color(0.3, 0.5, 0.75)
const BLOCK_CAST := Color(0.55, 0.38, 0.7)
const BLOCK_MOVE := Color(0.35, 0.62, 0.4)

const DOCTRINE_CONDITIONS := [
	["always", "Always", "", 0],
	["enemy_count_gte", "Enemy count at least", "n", 4],
	["health_below", "Health below %", "pct", 50],
	["mana_gte", "Mana at least", "n", 4],
	["enemies_within", "Foes in reach at least", "n", 2],
	["healer_threatened", "Healer threatened", "", 0],
	["melee_closing", "A melee foe closes in", "", 0],
]
const TACTIC_SELECTOR := {
	"nearest": ["nearest", "Nearest Foe"],
	"lowest": ["lowest", "Finish the Wounded"],
	"priority": ["priority", "Focus Order"],
	"spread": ["spread", "Spread the Venom"],
	"guard": ["least_threat", "Guard the Line"],
	"protect": ["healer_attacker", "Healer's Attacker"],
}

const TACTICS := [
	["nearest", "Nearest Foe", "Classic brawl: sticks to its target until it falls."],
	["lowest", "Finish the Wounded", "Always strikes whoever has the least health left."],
	["priority", "Focus Order", "Follows the party's focus order below."],
	["spread", "Spread the Venom", "Poisons uncovered foes first, then follows the focus order."],
	["guard", "Guard the Line", "Strikes whoever heeds this delver least - the tank keeps every eye on them."],
	["protect", "Protect the Healer", "Hunts whatever hunts the mender; otherwise the nearest foe."],
	["skirmish", "Skirmisher's Step", "Falls back while melee closes, and shoots from the new ground."],
]
var _right_tabs: TabContainer
## Clicked recipe: its crafted-item preview stays pinned in the
## tooltip panels (no hovering needed).
var _forge_selected: String = ""
## recipe_id -> chosen affix_id ("" = plain craft), kept across refreshes.
var _forge_affix_choice := {}
var _preview_holder: Control
var _preview_rig: Node3D
var _preview_time := 0.0
var _tooltip_panel: Panel
var _tooltip_left: VBoxContainer
var _tooltip_right: VBoxContainer
var _tooltip_compare_panel: Panel
var _tooltip_compare_box: VBoxContainer

# Click-to-carry: an alternative to dragging. Click an icon to pick it
# up onto the cursor, then click a slot or the hero panel to place it.
var _carried = null           # drag-style data dict, or null
var _carry_visual: Control    # icon following the cursor while carrying
var _carry_source             # LoadoutIcon picked up (dimmed while carried)

func _ready():
	layer = 12
	visible = false
	_build()

func open(index: int):
	hero_index = index
	visible = true
	refresh()

func close():
	cancel_carry()
	visible = false
	hero_index = -1
	closed.emit()

# --- Construction ----------------------------------------------------

func _build():

	var dim = ColorRect.new()
	dim.color = Color("030813b3")
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(_on_dim_input)
	add_child(dim)

	_build_left_panel()
	_build_right_tabs()
	_build_tooltip()
	_build_close_button()

func _place(ctrl, l, t, r, b, ax, ay, az, aw):
	ctrl.anchor_left = ax
	ctrl.anchor_top = ay
	ctrl.anchor_right = az
	ctrl.anchor_bottom = aw
	ctrl.offset_left = l
	ctrl.offset_top = t
	ctrl.offset_right = r
	ctrl.offset_bottom = b
	add_child(ctrl)
	return ctrl

func _panel(l, t, r, b, ax, ay, az, aw) -> Panel:
	var p = Panel.new()
	p.add_theme_stylebox_override("panel", _panel_style())
	return _place(p, l, t, r, b, ax, ay, az, aw)

func _panel_style() -> StyleBoxFlat:
	return Gilt.box(Color("0e1927"), Gilt.BRASS, 8, 2)

func _slot_style() -> StyleBoxFlat:
	return Gilt.box(Color("1a2737"), Color("71604b"), 3, 1)

func _title(text) -> Label:
	var l = Label.new()
	l.text = text
	l.add_theme_font_override("font", FONT)
	l.add_theme_font_size_override("font_size", 30)
	l.add_theme_color_override("font_color", GOLD)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _build_left_panel():
	var panel = DROP.new()
	panel.screen = self
	panel.target_kind = "auto"
	Gilt.frame(panel, 0)
	_place(panel, 68, 44, 764, -36, 0, 0, 0, 1)

	var margin = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 17)
	margin.add_theme_constant_override("margin_bottom", 20)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(margin)

	var vbox = VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 5)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(vbox)

	vbox.add_child(Gilt.heading("Hero", 26))

	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 6)
	vbox.add_child(name_row)
	var prev_btn := Button.new()
	prev_btn.text = "<"
	prev_btn.custom_minimum_size = Vector2(40, 40)
	prev_btn.focus_mode = Control.FOCUS_NONE
	prev_btn.pressed.connect(func(): _step_hero(-1))
	name_row.add_child(prev_btn)

	_name_edit = LineEdit.new()
	_name_edit.add_theme_font_override("font", FONT)
	_name_edit.add_theme_font_size_override("font_size", 24)
	_name_edit.add_theme_color_override("font_color", PARCHMENT)
	_name_edit.add_theme_stylebox_override("normal", _slot_style())
	_name_edit.add_theme_stylebox_override("focus", _panel_style())
	_name_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_edit.custom_minimum_size = Vector2(0, 40)
	_name_edit.text_submitted.connect(_on_name_submitted)
	_name_edit.focus_exited.connect(func(): _on_name_submitted(_name_edit.text))
	_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_row.add_child(_name_edit)
	var next_btn := Button.new()
	next_btn.text = ">"
	next_btn.custom_minimum_size = Vector2(40, 40)
	next_btn.focus_mode = Control.FOCUS_NONE
	next_btn.pressed.connect(func(): _step_hero(1))
	name_row.add_child(next_btn)

	# Columns flanking the preview.
	var mid = HBoxContainer.new()
	mid.add_theme_constant_override("separation", 10)
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(mid)

	mid.add_child(_build_slot_column(Equip.COLUMN_LEFT))

	_preview_holder = Control.new()
	_preview_holder.custom_minimum_size = Vector2(PREVIEW_VIEWPORT_W, PREVIEW_VIEWPORT_H)
	_preview_holder.clip_contents = false
	_preview_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_preview_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_preview_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.add_child(_preview_holder)
	_preview_holder.draw.connect(PortraitStage.seal.bind(_preview_holder))

	mid.add_child(_build_slot_column(Equip.COLUMN_RIGHT))

	_role_label = Label.new()
	_role_label.add_theme_font_override("font", FONT)
	_role_label.add_theme_font_size_override("font_size", 20)
	_role_label.add_theme_color_override("font_color", PARCHMENT)
	_role_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_role_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_role_label)

	# Under the role line: mastery stars on the left, the loadout's
	# stat table on the right. Every row explains itself on hover.
	var under := HBoxContainer.new()
	under.add_theme_constant_override("separation", 18)
	under.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(under)

	var left_col := VBoxContainer.new()
	left_col.add_theme_constant_override("separation", 8)
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	under.add_child(left_col)

	_mastery_box = VBoxContainer.new()
	_mastery_box.add_theme_constant_override("separation", 2)
	_mastery_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_col.add_child(_mastery_box)

	_totals_box = VBoxContainer.new()
	_totals_box.add_theme_constant_override("separation", 1)
	_totals_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_totals_box.custom_minimum_size = Vector2(210, 0)
	_totals_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	under.add_child(_totals_box)

	# Weapon row, beneath the stars in the left column.
	var weapons = HBoxContainer.new()
	weapons.alignment = BoxContainer.ALIGNMENT_CENTER
	weapons.add_theme_constant_override("separation", 14)
	weapons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_col.add_child(weapons)
	for pos in Equip.WEAPON_ROW:
		weapons.add_child(_build_equip_slot(pos))

	# Skill row: the weapon attack plus however many bonus slots the
	# player has unlocked through meta progression.
	vbox.add_child(Gilt.heading("Skills", 21))
	var skills = HBoxContainer.new()
	skills.alignment = BoxContainer.ALIGNMENT_CENTER
	skills.add_theme_constant_override("separation", 8)
	skills.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(skills)
	_skill_slots.clear()
	for i in range(1 + PlayerRoster.bonus_skill_slots):
		var slot = _make_slot("skill_view")  # read-only: rejects drops
		slot.custom_minimum_size = Vector2(SLOT_SIZE, SLOT_SIZE)
		_skill_slots.append(slot)
		skills.add_child(slot)

func _build_slot_column(positions: Array) -> VBoxContainer:
	var col = VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for pos in positions:
		col.add_child(_build_equip_slot(pos))
	return col

func _make_slot(target_kind) -> DropTarget:
	var slot = DROP.new()
	slot.screen = self
	slot.target_kind = target_kind
	slot.add_theme_stylebox_override("panel", _slot_style())
	slot.custom_minimum_size = Vector2(SLOT_SIZE, SLOT_SIZE)
	return slot

func _build_equip_slot(position: int) -> Control:
	var slot = _make_slot("equip:%d" % position)
	_equip_slots[position] = slot
	return slot

func _build_right_tabs():
	var tabs = TabContainer.new()
	_right_tabs = tabs
	tabs.tab_changed.connect(func(_i): _refresh_forge_tooltip())
	tabs.add_theme_font_override("font", FONT)
	tabs.theme = Gilt.controls()
	_place(tabs, -794, 44, -68, -36, 1, 0, 1, 1)

	# Gear tab: the stash grid in a scroll.
	var gear_tab = ScrollContainer.new()
	gear_tab.name = "Gear"
	gear_tab.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tabs.add_child(gear_tab)
	var bin = DROP.new()
	bin.screen = self
	bin.target_kind = "gear_stash"
	bin.add_theme_stylebox_override("panel", _slot_style())
	bin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gear_tab.add_child(bin)
	var stock_box := VBoxContainer.new()
	stock_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stock_box.offset_left = 20
	stock_box.offset_right = -20
	stock_box.offset_top = 17
	stock_box.offset_bottom = -72
	stock_box.add_theme_constant_override("separation", 12)
	stock_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bin.add_child(stock_box)
	_stock = Gilt.heading("", 23)
	stock_box.add_child(_stock)
	var hint := Gilt.body("Drag equipment onto the hero or right-click to equip.", 16)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stock_box.add_child(hint)
	var inventory := ScrollContainer.new()
	inventory.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	inventory.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stock_box.add_child(inventory)
	_gear_grid = GridContainer.new()
	_gear_grid.columns = STASH_COLUMNS
	_gear_grid.add_theme_constant_override("h_separation", 6)
	_gear_grid.add_theme_constant_override("v_separation", 6)
	_gear_grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_gear_grid.custom_minimum_size = Vector2(STASH_COLUMNS*(STASH_ICON_SIZE+6)-6, 300)
	_gear_grid.draw.connect(PortraitStage.slots.bind(_gear_grid, STASH_COLUMNS, STASH_ICON_SIZE))
	inventory.add_child(_gear_grid)

	# The salvage bin: drag gear in, get materials back — and study
	# any enchantment the guild doesn't know yet.
	var salvage_bin = DROP.new()
	salvage_bin.screen = self
	salvage_bin.target_kind = "salvage"
	var salvage_style = _slot_style()
	salvage_style.border_color = Color("be704d")
	salvage_style.bg_color = Color("35201c")
	salvage_bin.add_theme_stylebox_override("panel", salvage_style)
	salvage_bin.anchor_top = 1.0
	salvage_bin.anchor_bottom = 1.0
	salvage_bin.anchor_right = 1.0
	salvage_bin.offset_left = 12
	salvage_bin.offset_top = -52
	salvage_bin.offset_right = -12
	salvage_bin.offset_bottom = -8
	bin.add_child(salvage_bin)
	_salvage_label = Label.new()
	_salvage_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_salvage_label.text = "Drag gear here to salvage it"
	_salvage_label.add_theme_font_override("font", FONT)
	_salvage_label.add_theme_font_size_override("font_size", 15)
	_salvage_label.add_theme_color_override("font_color", DIM)
	_salvage_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_salvage_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	salvage_bin.add_child(_salvage_label)

	# Skills tab: the known catalog (sparse for now).
	var skills_tab = ScrollContainer.new()
	skills_tab.name = "Skills"
	tabs.add_child(skills_tab)
	var skill_box = VBoxContainer.new()
	skill_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	skill_box.add_theme_constant_override("separation", 14)
	skill_box.add_child(_title("Techniques"))
	skills_tab.add_child(skill_box)
	var note = Label.new()
	note.text = "Your attack follows your weapon. Right-click a skill to slot it."
	note.add_theme_color_override("font_color", DIM)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	skill_box.add_child(note)
	var grid = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 9)
	skill_box.add_child(grid)
	for skill in PlayerRoster.skill_catalog:
		var icon = _make_icon("skill", skill, "catalog")
		if Mastery.is_core(skill.skill_id):
			icon.modulate = Color(0.55, 0.55, 0.55)
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", Gilt.box(Gilt.SLATE, Color("554d43"), 7))
		grid.add_child(card)
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 10)
		card.add_child(line)
		line.add_child(icon)
		var label := Gilt.body(skill.skill_name, 16, PARCHMENT)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(label)

	# Forge tab: known recipes and the material stash. Materials are
	# consumed; recipes are the camp's permanent knowledge.
	var forge_tab = ScrollContainer.new()
	forge_tab.name = "Forge"
	forge_tab.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tabs.add_child(forge_tab)
	_forge_box = VBoxContainer.new()
	_forge_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Hard width cap so recipe rows never push the craft buttons out of
	# the panel (the tab strip is ~520px inside its margins).
	_forge_box.custom_minimum_size = Vector2(500, 0)
	_forge_box.add_theme_constant_override("separation", 10)
	forge_tab.add_child(_forge_box)

	# Library tab: the guild's memory. Every recovered tome and every
	# expedition log, shelved. No gameplay — archaeology.
	var library_tab = ScrollContainer.new()
	library_tab.name = "Library"
	library_tab.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tabs.add_child(library_tab)
	_library_box = VBoxContainer.new()
	_library_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_library_box.custom_minimum_size = Vector2(500, 0)
	_library_box.add_theme_constant_override("separation", 10)
	library_tab.add_child(_library_box)

	# Tactics tab: how this hero picks targets, and the party's focus
	# order. First rung of the programmable-party ladder.
	var tactics_tab = ScrollContainer.new()
	tactics_tab.name = "Tactics"
	tactics_tab.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tabs.add_child(tactics_tab)
	_tactics_box = VBoxContainer.new()
	_tactics_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tactics_box.custom_minimum_size = Vector2(500, 0)
	_tactics_box.add_theme_constant_override("separation", 10)
	tactics_tab.add_child(_tactics_box)

func _fill_tactics():
	_clear(_tactics_box)
	var hero = PlayerRoster.heroes[hero_index]

	_tactics_box.add_child(_title("Targeting"))
	var picker = OptionButton.new()
	picker.add_theme_font_override("font", FONT)
	picker.add_theme_font_size_override("font_size", 18)
	var description = Label.new()
	var idx := 0
	for i in TACTICS.size():
		if not PlayerRoster.known_tactics.has(TACTICS[i][0]):
			continue
		picker.add_item(TACTICS[i][1])
		picker.set_item_metadata(idx, TACTICS[i][0])
		if TACTICS[i][0] == hero.tactic:
			picker.select(idx)
			description.text = TACTICS[i][2]
		idx += 1
	picker.item_selected.connect(func(index):
		PlayerRoster.set_tactic(hero_index, picker.get_item_metadata(index))
		UiSounds.click()
		_fill_tactics())
	_tactics_box.add_child(picker)
	description.add_theme_font_size_override("font_size", 14)
	description.add_theme_color_override("font_color", DIM)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tactics_box.add_child(description)

	_fill_doctrine_editor(hero)


	_tactics_box.add_child(_title("Focus Order"))
	var hint = Label.new()
	hint.text = "The party kills from the top down (Focus Order and Spread tactics)."
	hint.add_theme_font_size_override("font_size", 13)
	hint.add_theme_color_override("font_color", DIM)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tactics_box.add_child(hint)
	var order = _known_enemy_order()
	if order.is_empty():
		var none = Label.new()
		none.text = "Nothing faced yet. The order fills in as the guild meets its enemies."
		none.add_theme_color_override("font_color", DIM)
		none.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_tactics_box.add_child(none)
	for i in order.size():
		_tactics_box.add_child(_priority_row(order, i))

## The Doctrine Editor (Phase 3): invisible until the guild recovers
## its first Battlefield Doctrine tome, then rule rows over the same
## trees the built-in tactics use. Combat enforces the node budget.
func _fill_doctrine_editor(hero):
	if not PlayerRoster.has_tool("engineers_slate"):
		return
	var capacity = PlayerRoster.doctrine_capacity()
	var used = BehaviorTree.node_count(hero.custom_tree)

	_tactics_box.add_child(_title("Custom Doctrine"))
	var counter = Label.new()
	counter.text = "%d/%d nodes%s" % [used, capacity,
		"" if not hero.custom_tree.is_empty() else "  -  the tactic above leads until doctrine is written"]
	counter.add_theme_font_size_override("font_size", 13)
	counter.add_theme_color_override("font_color",
		DIM if used <= capacity else Color(0.75, 0.4, 0.35))
	_tactics_box.add_child(counter)

	for i in hero.custom_tree.size():
		_tactics_box.add_child(_doctrine_rule_row(hero, i))

	var buttons = HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 8)
	_tactics_box.add_child(buttons)
	if PlayerRoster.has_tool("engineers_annotations"):
		var view_code = Button.new()
		view_code.text = "View Code"
		view_code.add_theme_font_override("font", FONT)
		view_code.add_theme_font_size_override("font_size", 15)
		view_code.pressed.connect(func(): _show_doctrine_code(hero))
		buttons.add_child(view_code)
	var add = Button.new()
	add.text = "+ Rule"
	add.add_theme_font_override("font", FONT)
	add.add_theme_font_size_override("font_size", 15)
	add.disabled = used + 1 > capacity
	add.pressed.connect(func():
		hero.custom_tree.append({"when": [], "target": "nearest"})
		_save_doctrine()
		_fill_tactics())
	buttons.add_child(add)
	if not hero.custom_tree.is_empty():
		var clear = Button.new()
		clear.text = "Clear"
		clear.add_theme_font_override("font", FONT)
		clear.add_theme_font_size_override("font_size", 15)
		clear.pressed.connect(func():
			hero.custom_tree = []
			_save_doctrine()
			_fill_tactics())
		buttons.add_child(clear)

func _save_doctrine():
	if PlayerRoster.autosave:
		RosterSave.save(PlayerRoster)

func _block_style(tint: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(tint.r, tint.g, tint.b, 0.28)
	style.border_color = tint
	style.set_border_width_all(2)
	style.corner_radius_top_left = 10
	style.corner_radius_top_right = 4
	style.corner_radius_bottom_left = 4
	style.corner_radius_bottom_right = 10
	style.set_content_margin_all(6)
	return style

func _doctrine_rule_row(hero, index: int) -> Control:
	var rule = hero.custom_tree[index]
	var capacity = PlayerRoster.doctrine_capacity()
	var panel = PanelContainer.new()
	var action_tint = BLOCK_TARGET
	if rule.has("cast"):
		action_tint = BLOCK_CAST
	elif rule.has("move"):
		action_tint = BLOCK_MOVE
	panel.add_theme_stylebox_override("panel",
		_block_style(BLOCK_WHEN if not rule.get("when", []).is_empty() else action_tint))
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	panel.add_child(row)

	# WHEN: one condition per rule in the editor (the engine takes more).
	var when_pick = OptionButton.new()
	when_pick.fit_to_longest_item = false
	when_pick.add_theme_font_size_override("font_size", 13)
	var current_cond = "always"
	if not rule.get("when", []).is_empty():
		current_cond = rule.when[0].get("cond", "always")
	for c in DOCTRINE_CONDITIONS.size():
		when_pick.add_item(DOCTRINE_CONDITIONS[c][1])
		when_pick.set_item_metadata(c, DOCTRINE_CONDITIONS[c][0])
		if DOCTRINE_CONDITIONS[c][0] == current_cond:
			when_pick.select(c)
	when_pick.item_selected.connect(func(sel):
		var cond_id = when_pick.get_item_metadata(sel)
		var def = DOCTRINE_CONDITIONS[sel]
		if cond_id == "always":
			rule["when"] = []
		else:
			var adding = rule.get("when", []).is_empty()
			if adding and BehaviorTree.node_count(hero.custom_tree) + 1 > capacity:
				_fill_tactics()
				return
			var condition = {"cond": cond_id}
			if def[2] != "":
				condition[def[2]] = (def[3] / 100.0) if def[2] == "pct" else def[3]
			rule["when"] = [condition]
		_save_doctrine()
		_fill_tactics())
	row.add_child(when_pick)

	# Numeric parameter, where the condition takes one.
	if not rule.get("when", []).is_empty():
		var condition = rule.when[0]
		for def in DOCTRINE_CONDITIONS:
			if def[0] == condition.get("cond", "") and def[2] != "":
				var spin = SpinBox.new()
				spin.min_value = 1
				spin.max_value = 100 if def[2] == "pct" else 12
				spin.value = condition.get(def[2], def[3]) * (100.0 if def[2] == "pct" else 1.0)
				spin.value_changed.connect(func(v):
					condition[def[2]] = (v / 100.0) if def[2] == "pct" else int(v)
					_save_doctrine())
				row.add_child(spin)

	# THEN: a target selector (recovered tactics only) or a cast.
	var then_pick = OptionButton.new()
	then_pick.fit_to_longest_item = false
	then_pick.add_theme_font_size_override("font_size", 13)
	var options := []
	for tactic_id in PlayerRoster.known_tactics:
		if TACTIC_SELECTOR.has(tactic_id):
			options.append(["target", TACTIC_SELECTOR[tactic_id][0],
				"Target: " + TACTIC_SELECTOR[tactic_id][1]])
	var kit = Mastery.kit(hero)
	var castable = kit.skills.duplicate()
	for skill in hero.bonus_skills:
		if skill is SkillDefinition and not castable.has(skill.skill_id):
			castable.append(skill.skill_id)
	for skill_id in castable:
		var skill = load(RosterSave.SKILL_PATHS[skill_id])
		options.append(["cast", skill_id, "Cast: " + skill.skill_name])
	if PlayerRoster.known_tactics.has("skirmish"):
		options.append(["move", "kite", "Move: Keep Distance"])
	for o in options.size():
		then_pick.add_item(options[o][2])
		then_pick.set_item_metadata(o, options[o])
		if rule.get(options[o][0], "") == options[o][1]:
			then_pick.select(o)
	then_pick.item_selected.connect(func(sel):
		var chosen = then_pick.get_item_metadata(sel)
		rule.erase("target")
		rule.erase("cast")
		rule.erase("move")
		rule[chosen[0]] = chosen[1]
		_save_doctrine()
		_fill_tactics())
	then_pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(then_pick)

	for move in [[-1, "^"], [1, "v"]]:
		var btn = Button.new()
		btn.text = move[1]
		btn.custom_minimum_size = Vector2(32, 30)
		btn.disabled = index + move[0] < 0 or index + move[0] >= hero.custom_tree.size()
		var delta: int = move[0]
		btn.pressed.connect(func():
			var moved = hero.custom_tree.pop_at(index)
			hero.custom_tree.insert(index + delta, moved)
			_save_doctrine()
			_fill_tactics())
		row.add_child(btn)
	var remove = Button.new()
	remove.text = "x"
	remove.custom_minimum_size = Vector2(32, 30)
	remove.pressed.connect(func():
		hero.custom_tree.remove_at(index)
		_save_doctrine()
		_fill_tactics())
	row.add_child(remove)
	return panel

## The Annotations' reveal: the blocks have been writing this all
## along.
func _show_doctrine_code(hero):
	var layer := CanvasLayer.new()
	layer.layer = 30
	add_child(layer)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.07, 0.09, 0.98)
	style.border_color = Color(0.35, 0.45, 0.3)
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(20)
	panel.add_theme_stylebox_override("panel", style)
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -320
	panel.offset_right = 320
	panel.offset_top = -200
	panel.offset_bottom = 200
	layer.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	var title := Label.new()
	title.text = "The Engineer's Annotations"
	title.add_theme_font_override("font", FONT)
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", GOLD)
	box.add_child(title)
	var code := Label.new()
	code.text = BehaviorTree.to_code(hero.custom_tree)
	code.add_theme_font_size_override("font_size", 16)
	code.add_theme_color_override("font_color", Color(0.75, 0.9, 0.7))
	var mono := SystemFont.new()
	mono.font_names = ["Menlo", "Consolas", "monospace"]
	code.add_theme_font_override("font", mono)
	box.add_child(code)
	var note := Label.new()
	note.text = "The blocks were always words."
	note.add_theme_font_size_override("font_size", 13)
	note.add_theme_color_override("font_color", DIM)
	box.add_child(note)
	var close := Button.new()
	close.text = "Close"
	close.add_theme_font_override("font", FONT)
	close.pressed.connect(layer.queue_free)
	box.add_child(close)

## The saved focus order first, then any newly-seen enemies. Only
## what the guild has actually faced — no spoilers.
func _known_enemy_order() -> Array:
	var order: Array = PlayerRoster.enemy_priority.duplicate()
	for enemy_id in PlayerRoster.seen_enemies:
		if not order.has(enemy_id):
			order.append(enemy_id)
	return order

func _priority_row(order: Array, index: int) -> Control:
	var enemy_id: String = order[index]
	var enemy_name := enemy_id.capitalize()
	for path in LootTable.ENEMY_PATHS:
		var template = load(path)
		if template.enemy_id == enemy_id:
			enemy_name = template.enemy_name

	var panel = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Gilt.box(Gilt.SLATE, Gilt.EDGE, 10))
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	panel.add_child(row)

	var rank = Label.new()
	rank.text = "%d." % (index + 1)
	rank.add_theme_font_override("font", FONT)
	rank.add_theme_font_size_override("font_size", 18)
	rank.add_theme_color_override("font_color", GOLD if index == 0 else DIM)
	rank.custom_minimum_size = Vector2(30, 0)
	row.add_child(rank)

	var name_label = Label.new()
	name_label.text = enemy_name
	name_label.add_theme_font_override("font", FONT)
	name_label.add_theme_font_size_override("font_size", 18)
	name_label.add_theme_color_override("font_color", PARCHMENT)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_label)

	for move in [[-1, "^"], [1, "v"]]:
		var btn = Button.new()
		btn.text = move[1]
		btn.custom_minimum_size = Vector2(38, 34)
		btn.disabled = (index + move[0] < 0 or index + move[0] >= order.size())
		var delta: int = move[0]
		btn.pressed.connect(func():
			var new_order = _known_enemy_order()
			var j = new_order.find(enemy_id)
			new_order.remove_at(j)
			new_order.insert(j + delta, enemy_id)
			PlayerRoster.enemy_priority = new_order
			if PlayerRoster.autosave:
				RosterSave.save(PlayerRoster)
			UiSounds.click()
			_fill_tactics())
		row.add_child(btn)
	return panel

func _fill_library():
	_clear(_library_box)

	_library_box.add_child(_title("Recovered Tomes"))
	var tomes := []
	for recipe_id in PlayerRoster.known_recipes:
		if RosterSave.RECIPE_PATHS.has(recipe_id):
			var recipe = load(RosterSave.RECIPE_PATHS[recipe_id])
			tomes.append({
				"icon": preload("res://art/tomes/tome_recipe.png"),
				"name": recipe.tome_name, "teaches": recipe.recipe_name,
				"lore": recipe.tome_lore,
				"color": ItemQuality.color(ItemQuality.Tier.RARE),
			})
	for affix_id in PlayerRoster.known_affixes:
		if RosterSave.AFFIX_PATHS.has(affix_id):
			var affix = load(RosterSave.AFFIX_PATHS[affix_id])
			tomes.append({
				"icon": preload("res://art/tomes/tome_affix.png"),
				"name": affix.tome_name, "teaches": affix.affix_name,
				"lore": affix.tome_lore,
				"color": ItemQuality.color(ItemQuality.Tier.EPIC),
			})
	if tomes.is_empty():
		var bare = Label.new()
		bare.text = "The shelves stand empty. What the guild recovers will be remembered here."
		bare.add_theme_color_override("font_color", DIM)
		bare.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_library_box.add_child(bare)
	for tome in tomes:
		_library_box.add_child(_make_tome_row(tome))

	var recovered_doctrines := []
	for doctrine_id in PlayerRoster.known_tactics:
		if Doctrines.ALL.has(doctrine_id):
			recovered_doctrines.append(doctrine_id)
	for entry_id in PlayerRoster.known_engineering:
		if Doctrines.CAPACITY.has(entry_id):
			var capacity = Doctrines.CAPACITY[entry_id]
			_library_box.add_child(_make_tome_row({
				"icon": preload("res://art/tomes/tome_journal.png"),
				"name": capacity.tome,
				"teaches": "Doctrine capacity: %d nodes" % capacity.nodes,
				"lore": capacity.lore,
				"color": Color(0.55, 0.75, 1.0),
			}))
	if not recovered_doctrines.is_empty():
		_library_box.add_child(_title("Doctrines"))
		for doctrine_id in recovered_doctrines:
			var doctrine = Doctrines.ALL[doctrine_id]
			_library_box.add_child(_make_tome_row({
				"icon": preload("res://art/tomes/tome_journal.png"),
				"name": doctrine.tome, "teaches": doctrine.name,
				"lore": doctrine.lore,
				"color": Color(0.55, 0.75, 1.0),
			}))

	var logs := []
	for lore_id in RosterSave.LORE_PATHS:
		if PlayerRoster.known_lore.has(lore_id):
			logs.append(load(RosterSave.LORE_PATHS[lore_id]))
	if not logs.is_empty():
		_library_box.add_child(_title("Expedition Logs"))
		logs.sort_custom(func(a, b): return a.order < b.order)
		for log in logs:
			var entry = VBoxContainer.new()
			entry.add_theme_constant_override("separation", 2)
			var title_label = Label.new()
			title_label.text = log.title
			title_label.add_theme_font_override("font", FONT)
			title_label.add_theme_font_size_override("font_size", 19)
			title_label.add_theme_color_override("font_color", Color("d8c684"))
			entry.add_child(title_label)
			var body_label = Label.new()
			body_label.text = "\"%s\"" % log.body
			body_label.add_theme_font_size_override("font_size", 14)
			body_label.add_theme_color_override("font_color", PARCHMENT)
			body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			entry.add_child(body_label)
			_library_box.add_child(entry)

func _make_tome_row(tome: Dictionary) -> Control:
	var panel = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Gilt.box(Gilt.SLATE, Gilt.EDGE, 10))
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	panel.add_child(row)
	var icon = TextureRect.new()
	icon.texture = tome.icon
	icon.custom_minimum_size = Vector2(40, 40)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(icon)
	var info = VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 1)
	row.add_child(info)
	var name_label = Label.new()
	name_label.text = tome.name
	name_label.add_theme_font_override("font", FONT)
	name_label.add_theme_font_size_override("font_size", 18)
	name_label.add_theme_color_override("font_color", tome.color)
	info.add_child(name_label)
	var teaches = Label.new()
	teaches.text = "Teaches: %s" % tome.teaches
	teaches.add_theme_font_size_override("font_size", 13)
	teaches.add_theme_color_override("font_color", DIM)
	info.add_child(teaches)
	if tome.lore != "":
		var lore_label = Label.new()
		lore_label.text = "\"%s\"" % tome.lore
		lore_label.add_theme_font_size_override("font_size", 13)
		lore_label.add_theme_color_override("font_color", PARCHMENT)
		lore_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info.add_child(lore_label)
	return panel

func _fill_forge():
	_clear(_forge_box)

	if _forge_selected == "" and not PlayerRoster.known_recipes.is_empty():
		_forge_selected = PlayerRoster.known_recipes[0]

	_forge_box.add_child(_title("Recipes"))
	if PlayerRoster.known_recipes.is_empty():
		var none = Label.new()
		none.text = "No recipes known yet. Monsters guard that knowledge."
		none.add_theme_color_override("font_color", DIM)
		_forge_box.add_child(none)
	for recipe_id in PlayerRoster.known_recipes:
		if RosterSave.RECIPE_PATHS.has(recipe_id):
			_forge_box.add_child(_make_recipe_row(load(RosterSave.RECIPE_PATHS[recipe_id])))

	if not PlayerRoster.known_affixes.is_empty():
		_forge_box.add_child(_title("Affixes"))
		var affix_row = HBoxContainer.new()
		affix_row.add_theme_constant_override("separation", 14)
		_forge_box.add_child(affix_row)
		for affix_id in PlayerRoster.known_affixes:
			if not RosterSave.AFFIX_PATHS.has(affix_id):
				continue
			var affix = load(RosterSave.AFFIX_PATHS[affix_id])
			var chip = HBoxContainer.new()
			chip.add_theme_constant_override("separation", 6)
			chip.mouse_filter = Control.MOUSE_FILTER_STOP
			chip.mouse_entered.connect(func(): show_tooltip("affix", affix))
			chip.mouse_exited.connect(_refresh_forge_tooltip)
			var affix_icon = TextureRect.new()
			affix_icon.texture = affix.icon
			affix_icon.custom_minimum_size = Vector2(30, 30)
			affix_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			affix_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			chip.add_child(affix_icon)
			var affix_label = Label.new()
			affix_label.text = affix.affix_name
			affix_label.add_theme_font_override("font", FONT)
			affix_label.add_theme_font_size_override("font_size", 16)
			affix_label.add_theme_color_override(
				"font_color", ItemQuality.color(ItemQuality.Tier.EPIC)
			)
			chip.add_child(affix_label)
			affix_row.add_child(chip)

	_forge_box.add_child(_title("Materials"))
	var grid = GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 8)
	_forge_box.add_child(grid)
	var any := false
	for material_id in RosterSave.MATERIAL_PATHS:
		var count = PlayerRoster.material_stash.get(material_id, 0)
		if count <= 0:
			continue
		any = true
		grid.add_child(_material_chip(material_id, count))
	if not any:
		var empty = Label.new()
		empty.text = "The material shelves are bare."
		empty.add_theme_color_override("font_color", DIM)
		_forge_box.add_child(empty)

	# Bottom padding: the pinned tooltip panels overlay the panel's
	# lower third — let the scroll lift every shelf above them.
	var spacer = Control.new()
	spacer.custom_minimum_size = Vector2(0, 310)
	_forge_box.add_child(spacer)

	_refresh_forge_tooltip()

## The selected recipe's crafted item stays pinned in the tooltip
## while the Forge tab is open.
func _refresh_forge_tooltip():
	if _right_tabs == null or _tooltip_panel == null:
		return
	var current = _right_tabs.get_current_tab_control()
	if current == null or current.name != "Forge":
		hide_tooltip()
		return
	if _forge_selected == "" or not RosterSave.RECIPE_PATHS.has(_forge_selected):
		hide_tooltip()
		return
	var recipe = load(RosterSave.RECIPE_PATHS[_forge_selected])
	var chosen: String = _forge_affix_choice.get(_forge_selected, "")
	if chosen != "" and not PlayerRoster.compatible_affixes(recipe).has(chosen):
		chosen = ""
	var preview = LootTable.materialize(
		recipe.result_gear_id, recipe.result_item_level,
		recipe.result_quality, chosen
	)
	var prefix := ""
	if chosen != "":
		prefix = load(RosterSave.AFFIX_PATHS[chosen]).affix_name + " "
	preview.gear_name = prefix + recipe.recipe_name
	show_tooltip("gear", preview)
	# The selection's full bill, with hunting grounds.
	_divider(1)
	_tip_line("Costs", GOLD, 16, 1)
	var bill = PlayerRoster.craft_costs(recipe, chosen)
	for material_id in bill:
		var material = load(RosterSave.MATERIAL_PATHS[material_id])
		var have = PlayerRoster.material_stash.get(material_id, 0)
		var owner = LootTable.material_owner(material_id)
		var line = "%s %d/%d" % [material.material_name, have, bill[material_id]]
		if owner != "":
			line += "  -  %s" % owner
		_tip_line(line,
			PARCHMENT if have >= bill[material_id] else Color(0.75, 0.4, 0.35),
			14, 1)

func _material_chip(material_id: String, count: int) -> Control:
	var material = load(RosterSave.MATERIAL_PATHS[material_id])
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var icon = TextureRect.new()
	icon.texture = material.icon
	icon.custom_minimum_size = Vector2(34, 34)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(icon)
	var label = Label.new()
	label.text = "%s x%d" % [material.material_name, count]
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.custom_minimum_size = Vector2(0, 0)
	label.add_theme_font_override("font", FONT)
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", ItemQuality.color(material.tier))
	row.add_child(label)
	return row

func _make_recipe_row(recipe: RecipeDefinition) -> Control:
	var affixes = PlayerRoster.compatible_affixes(recipe)
	var chosen: String = _forge_affix_choice.get(recipe.recipe_id, "")
	if chosen != "" and not affixes.has(chosen):
		chosen = ""

	var panel = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Gilt.box(Gilt.SLATE, Gilt.EDGE, 10))

	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	panel.add_child(row)

	var result = load(RosterSave.GEAR_PATHS[recipe.result_gear_id])
	var icon = TextureRect.new()
	icon.texture = result.icon if result.icon else result.texture
	icon.custom_minimum_size = Vector2(44, 44)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(icon)

	var info = VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(info)
	var display_name = recipe.recipe_name
	if chosen != "":
		display_name = "%s %s" % [
			load(RosterSave.AFFIX_PATHS[chosen]).affix_name, recipe.recipe_name
		]
	var name_label = Label.new()
	name_label.text = display_name
	name_label.add_theme_font_override("font", FONT)
	name_label.add_theme_font_size_override("font_size", 20)
	name_label.add_theme_color_override(
		"font_color", ItemQuality.color(recipe.result_quality).lightened(0.20)
	)
	info.add_child(name_label)
	# One compact line: every cost colored by sufficiency. The pinned
	# tooltip carries the full breakdown with hunting grounds.
	var bill = PlayerRoster.craft_costs(recipe, chosen)
	var cost_bits := []
	for material_id in bill:
		var material = load(RosterSave.MATERIAL_PATHS[material_id])
		var have = PlayerRoster.material_stash.get(material_id, 0)
		var color = "#d9ccb2" if have >= bill[material_id] else "#c06055"
		cost_bits.append("[color=%s]%s %d/%d[/color]" % [
			color, material.material_name, have, bill[material_id]
		])
	var cost_line = RichTextLabel.new()
	cost_line.bbcode_enabled = true
	cost_line.fit_content = true
	cost_line.scroll_active = false
	cost_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cost_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cost_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cost_line.add_theme_font_size_override("normal_font_size", 13)
	cost_line.text = "  -  ".join(cost_bits)
	info.add_child(cost_line)

	# Clicking the row selects it: the exact item this craft would
	# forge stays pinned in the tooltip, compared against equipped gear.
	if recipe.recipe_id == _forge_selected:
		var highlight = Gilt.box(Color("283848"), Gilt.GOLD, 10)
		highlight.border_color = Color(0.85, 0.72, 0.42)
		panel.add_theme_stylebox_override("panel", highlight)
	panel.gui_input.connect(func(input_event):
		if input_event is InputEventMouseButton and input_event.pressed \
				and input_event.button_index == MOUSE_BUTTON_LEFT:
			_forge_selected = recipe.recipe_id
			_fill_forge())

	# Known compatible affixes: pick one to enchant the craft.
	if not affixes.is_empty():
		var picker = OptionButton.new()
		picker.fit_to_longest_item = false
		picker.add_theme_font_override("font", FONT)
		picker.add_theme_font_size_override("font_size", 14)
		picker.add_item("No affix")
		picker.set_item_metadata(0, "")
		for i in affixes.size():
			var affix = load(RosterSave.AFFIX_PATHS[affixes[i]])
			picker.add_item(affix.affix_name)
			picker.set_item_metadata(i + 1, affixes[i])
			if affixes[i] == chosen:
				picker.select(i + 1)
		picker.item_selected.connect(func(index):
			_forge_affix_choice[recipe.recipe_id] = picker.get_item_metadata(index)
			_fill_forge())
		row.add_child(picker)

	var craft = Button.new()
	Gilt.primary(craft)
	craft.text = "Craft"
	craft.add_theme_font_override("font", FONT)
	craft.add_theme_font_size_override("font_size", 16)
	craft.disabled = not PlayerRoster.can_craft(recipe, chosen)
	craft.custom_minimum_size = Vector2(90, 40)
	craft.pressed.connect(func():
		if PlayerRoster.craft(recipe, chosen) != null:
			UiSounds.click()
			refresh())
	row.add_child(craft)
	return panel

func _build_tooltip():
	_tooltip_compare_panel = _panel(-794, -328, -548, -36, 1, 1, 1, 1)
	_tooltip_compare_panel.visible = false
	_tooltip_compare_box = VBoxContainer.new()
	_tooltip_compare_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_tooltip_compare_box.offset_left = 14
	_tooltip_compare_box.offset_top = 12
	_tooltip_compare_box.offset_right = -14
	_tooltip_compare_box.offset_bottom = -12
	_tooltip_compare_box.add_theme_constant_override("separation", 6)
	_tooltip_compare_panel.add_child(_tooltip_compare_box)

	_tooltip_panel = _panel(-794, -328, -68, -36, 1, 1, 1, 1)
	_tooltip_panel.visible = false

	var margin = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	_tooltip_panel.add_child(margin)

	var cols = HBoxContainer.new()
	cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 18)
	margin.add_child(cols)

	_tooltip_left = VBoxContainer.new()
	_tooltip_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tooltip_left.custom_minimum_size = Vector2(200, 0)
	_tooltip_left.add_theme_constant_override("separation", 6)
	cols.add_child(_tooltip_left)

	_tooltip_right = VBoxContainer.new()
	_tooltip_right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tooltip_right.custom_minimum_size = Vector2(180, 0)
	_tooltip_right.add_theme_constant_override("separation", 6)
	cols.add_child(_tooltip_right)

func _build_close_button():
	var btn = Button.new()
	btn.text = "×"
	btn.theme = Gilt.controls()
	btn.tooltip_text = "Close"
	btn.add_theme_font_override("font", FONT)
	btn.add_theme_font_size_override("font_size", 26)
	btn.add_theme_color_override("font_color", PARCHMENT)
	btn.anchor_left = 1
	btn.anchor_right = 1
	btn.offset_left = -52
	btn.offset_top = 44
	btn.offset_right = -12
	btn.offset_bottom = 84
	btn.pressed.connect(close)
	add_child(btn)

func _make_icon(kind, res, origin) -> LoadoutIcon:
	var icon = ICON.new()
	icon.screen = self
	icon.kind = kind
	icon.res = res
	icon.origin = origin
	var side := STASH_ICON_SIZE if origin in ["stash", "catalog"] else SLOT_SIZE - 6
	icon.custom_minimum_size = Vector2(side, side)
	return icon

# --- Refresh ---------------------------------------------------------

## The arrows beside the name walk the roster.
func _step_hero(direction: int):
	if PlayerRoster.heroes.size() < 2:
		return
	var next = wrapi(hero_index + direction, 0, PlayerRoster.heroes.size())
	open(next)

func refresh():
	if hero_index < 0:
		return
	var hero = PlayerRoster.heroes[hero_index]
	_name_edit.text = hero.hero_name
	_role_label.text = _role_text()
	for pos in _equip_slots.keys():
		_fill_equip_slot(pos)
	_fill_skill_slots()
	_fill_totals()
	_fill_mastery()
	_fill_gear_grid()
	_fill_forge()
	_fill_library()
	_fill_tactics()
	_update_preview()

func _fill_mastery():
	_clear(_mastery_box)
	var hero = PlayerRoster.heroes[hero_index]
	var active = Mastery.active_disciplines(hero)
	for discipline in Mastery.DISCIPLINES:
		var current = Mastery.stars(hero, discipline)
		var best = Mastery.best_stars(hero, discipline)
		if best == 0 and not active.has(discipline):
			continue
		var row = HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 2)
		row.mouse_filter = Control.MOUSE_FILTER_STOP
		var hover_discipline: String = discipline
		var hover_stars: int = current
		row.mouse_entered.connect(func(): show_tooltip("mastery",
			{"discipline": hover_discipline, "stars": hover_stars}))
		row.mouse_exited.connect(_refresh_forge_tooltip)
		var name_label = Label.new()
		name_label.text = Mastery.DISCIPLINES[discipline].name
		name_label.add_theme_font_override("font", FONT)
		name_label.add_theme_font_size_override("font_size", 15)
		name_label.add_theme_color_override("font_color",
			GOLD if active.has(discipline) else DIM)
		name_label.custom_minimum_size = Vector2(105, 0)
		row.add_child(name_label)
		for star in range(1, Mastery.MAX_STARS + 1):
			var icon = TextureRect.new()
			if star <= current:
				icon.texture = preload("res://art/status/star_full.png")
			elif star <= best:
				icon.texture = preload("res://art/status/star_dormant.png")
			else:
				icon.texture = preload("res://art/status/star_empty.png")
			icon.custom_minimum_size = Vector2(18, 18)
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			row.add_child(icon)
		_mastery_box.add_child(row)

func _role_text() -> String:
	var ranged = PlayerRoster.is_ranged(hero_index)
	var style = "Ranged" if ranged else "Melee"
	var row = "Back row" if ranged else "Front row"
	return "%s  -  %s" % [style, row]

func _clear(node):
	for child in node.get_children():
		child.queue_free()

func _inset_icon(slot, icon):
	icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	icon.offset_left = 3
	icon.offset_top = 3
	icon.offset_right = -3
	icon.offset_bottom = -3
	slot.add_child(icon)

func _fill_equip_slot(position: int):
	var slot = _equip_slots[position]
	_clear(slot)
	var item = PlayerRoster.equipped_item(hero_index, position)
	if item:
		_inset_icon(slot, _make_icon("gear", item, "equipped:%d" % position))
		return
	# Two-handed ghost in the off hand.
	if position == Equip.Position.OFF_HAND and _offhand_blocked():
		var main = PlayerRoster.equipped_item(hero_index, Equip.Position.MAIN_HAND)
		var ghost = _make_icon("twohand", main, "twohand")
		ghost.draggable = false
		ghost.modulate.a = 0.32
		_inset_icon(slot, ghost)
		return
	# Empty-slot silhouette.
	var hint = TextureRect.new()
	hint.texture = EMPTY_ICONS[Equip.category_of(position)]
	hint.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hint.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hint.modulate.a = 0.35
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_inset_icon(slot, hint)

func _fill_skill_slots():
	var hero = PlayerRoster.heroes[hero_index]
	var skill = PlayerRoster.attack_skill(hero_index)
	for i in range(_skill_slots.size()):
		var slot = _skill_slots[i]
		_clear(slot)
		if i == 0 and skill:
			var icon = _make_icon("skill", skill, "skill_view")
			icon.draggable = false
			_inset_icon(slot, icon)
		elif i > 0 and i - 1 < hero.bonus_skills.size() \
				and hero.bonus_skills[i - 1] != null:
			var bonus = hero.bonus_skills[i - 1]
			var icon = _make_icon("skill", bonus, "skill:%d" % i)
			_inset_icon(slot, icon)
		else:
			var hint = TextureRect.new()
			hint.texture = EMPTY_SKILL
			hint.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			hint.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			hint.modulate.a = 0.3
			hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_inset_icon(slot, hint)

func _fill_gear_grid():
	_clear(_gear_grid)
	_stock.text = "Guild Stash    ·    %d" % PlayerRoster.gear_stash.size()
	for gear in PlayerRoster.gear_stash:
		_gear_grid.add_child(_make_icon("gear", gear, "stash"))

func _update_preview():
	_clear(_preview_holder)
	_preview_rig = null

	var hero = PlayerRoster.heroes[hero_index]

	var vp_w := PREVIEW_VIEWPORT_W
	var vp_h := PREVIEW_VIEWPORT_H

	# Live 3D preview: the hero's actual battle rig with its gear,
	# idling under studio lighting.
	var vp = SubViewport.new()
	vp.size = Vector2i(vp_w, vp_h)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE

	PortraitStage.dress(vp)

	var camera = Camera3D.new()
	camera.fov = 32
	var env = Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.78, 0.9)
	env.ambient_light_energy = 0.55
	camera.environment = env
	vp.add_child(camera)
	camera.position = Vector3(0, 1.06, 3.17)
	camera.look_at_from_position(camera.position, Vector3(0, 0.59, 0))

	_preview_rig = ActorFactory3D.build_hero(hero.equipped,
		hero.model_scene.resource_path if hero.model_scene else "")
	vp.add_child(_preview_rig)

	var container = SubViewportContainer.new()
	container.stretch = false
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	container.clip_contents = false
	container.set_anchors_preset(Control.PRESET_CENTER)
	container.offset_left = -vp_w / 2.0
	container.offset_right = vp_w / 2.0
	container.offset_top = -vp_h / 2.0
	container.offset_bottom = vp_h / 2.0
	container.add_child(vp)
	_preview_holder.add_child(container)

# --- Drag-and-drop policy --------------------------------------------

func can_accept(target_kind, data) -> bool:
	if target_kind == "skill_view":
		return false  # skill slots are read-only for now
	if target_kind == "gear_stash":
		return data.kind == "gear" and String(data.origin).begins_with("equipped")
	if target_kind == "salvage":
		return data.kind == "gear" and data.origin == "stash"
	if target_kind == "auto":
		if data.kind != "gear" or data.origin != "stash":
			return false
		return PlayerRoster.default_position(hero_index, data.res) != -1
	if target_kind.begins_with("equip:"):
		if data.kind != "gear" or data.origin != "stash":
			return false
		var pos = int(target_kind.split(":")[1])
		return PlayerRoster.acceptable_positions(hero_index, data.res).has(pos)
	return false

func _offhand_blocked() -> bool:
	var main = PlayerRoster.equipped_item(hero_index, Equip.Position.MAIN_HAND)
	return main != null and main.weapon_type in [
		GearDefinition.WeaponType.TWO_HANDED, GearDefinition.WeaponType.BOW,
	]

func accept_drop(target_kind, data):
	if target_kind == "gear_stash":
		var pos = int(String(data.origin).split(":")[1])
		PlayerRoster.unequip_gear(hero_index, pos)
	elif target_kind == "salvage":
		var yields = PlayerRoster.salvage(data.res)
		var learned = yields.get("__learned", "")
		yields.erase("__learned")
		var bits := []
		for material_id in yields:
			bits.append("%s x%d" % [
				load(RosterSave.MATERIAL_PATHS[material_id]).material_name,
				yields[material_id],
			])
		var report = "Recovered: " + ", ".join(bits)
		if learned != "":
			var affix = load(RosterSave.AFFIX_PATHS[learned])
			report += "  -  studied %s!" % affix.affix_name
			_salvage_label.add_theme_color_override(
				"font_color", ItemQuality.color(ItemQuality.Tier.EPIC))
		else:
			_salvage_label.add_theme_color_override(
				"font_color", Color(0.85, 0.8, 0.7))
		_salvage_label.text = report
		UiSounds.click()
		hide_tooltip()
		refresh()
		hero_changed.emit(hero_index)
		return
	elif target_kind == "auto":
		PlayerRoster.equip_gear(hero_index, data.res)
	elif target_kind.begins_with("equip:"):
		var pos = int(target_kind.split(":")[1])
		PlayerRoster.equip_gear(hero_index, data.res, pos)
	hide_tooltip()
	refresh()
	hero_changed.emit(hero_index)

# --- Tooltip ---------------------------------------------------------

func show_tooltip(kind, res):
	if res == null:
		return

	_clear_tooltips()

	if kind == "gear":
		_tooltip_gear(res)
	elif kind == "stat":
		_tooltip_stat(res)
	elif kind == "mastery":
		_tooltip_mastery(res)
	elif kind == "affix":
		_tooltip_affix(res)
	elif kind == "skill":
		_tooltip_skill(res)
	elif kind == "twohand":
		_tooltip_twohand(res)

	_tooltip_panel.visible = true
	_tooltip_compare_panel.visible = _tooltip_compare_box.get_child_count() > 0
	_tooltip_panel.offset_left = -542 if _tooltip_compare_panel.visible else -794

func hide_tooltip():
	if _tooltip_panel:
		_tooltip_panel.visible = false
	if _tooltip_compare_panel:
		_tooltip_compare_panel.visible = false

func _clear_tooltips():
	# A queued label is still counted this frame. Detach labels first so
	# a skill tooltip never inherits the preceding item's comparison column.
	for column in [_tooltip_left, _tooltip_right, _tooltip_compare_box]:
		for line in column.get_children():
			column.remove_child(line)
			line.queue_free()

func _tip_line(text, color := PARCHMENT, size := 20, column := 0):
	var box = _tooltip_left if column == 0 else _tooltip_right
	var l = Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color.lightened(0.22) if color.get_luminance() < 0.25 else color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(l)

func _tip_cmp(text, color := PARCHMENT, size := 20):
	var l = Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color.lightened(0.22) if color.get_luminance() < 0.25 else color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tooltip_compare_box.add_child(l)

func _divider(column := 0):
	var box = _tooltip_left if column == 0 else _tooltip_right
	box.add_child(HSeparator.new())

func _cmp_divider():
	_tooltip_compare_box.add_child(HSeparator.new())

func _tooltip_gear(gear: GearDefinition):
	_tip_line(gear.gear_name, ItemQuality.color(gear.quality), 26, 0)
	if gear.armor_type != "":
		_tip_line(gear.armor_type.capitalize(), Color(0.65, 0.7, 0.78), 14, 0)
	_tip_line(ItemQuality.tier_name(gear.quality), ItemQuality.color(gear.quality), 16, 0)
	_tip_line(_gear_subtitle(gear), DIM, 17, 0)

	var is_weapon := gear.attack_speed > 0.0 \
		or gear.weapon_type != GearDefinition.WeaponType.NONE
	if is_weapon:
		_tip_line("%d - %d Damage" % [
			gear.effective_damage_min(), gear.effective_damage_max()], PARCHMENT, 18, 0)
		if gear.attack_speed > 0.0:
			_tip_line("Speed: %.1fs" % gear.attack_speed, PARCHMENT, 18, 0)
			_tip_line("~%.1f DPS (avg)" % gear.weapon_dps(), DIM, 15, 0)
	elif gear.attack_bonus != 0:
		_tip_line("+%d Attack" % gear.attack_bonus, PARCHMENT, 18, 0)

	if gear.health_bonus != 0:
		_tip_line("+%d Health" % gear.health_bonus, PARCHMENT, 18, 1)
	if gear.armor != 0:
		_tip_line("+%d Armor" % gear.armor, PARCHMENT, 18, 1)
	if gear.block_rating > 0.0:
		_tip_line("%d%% Block" % roundi(gear.block_rating * 100), PARCHMENT, 18, 1)
	if gear.dodge_rating > 0.0:
		_tip_line("%d%% Dodge" % roundi(gear.dodge_rating * 100), PARCHMENT, 18, 1)
	if gear.crit_rating > 0.0:
		_tip_line("%d%% Crit" % roundi(gear.crit_rating * 100), PARCHMENT, 18, 1)
	if gear.spell_power != 0:
		_tip_line("+%d Spell Power" % gear.spell_power, PARCHMENT, 18, 1)
	if gear.poison_resist > 0.0:
		_tip_line("%d%% Poison Resist" % roundi(gear.poison_resist * 100),
			Color(0.7, 0.5, 0.85), 18, 1)

	if gear.affix_id != "" and RosterSave.AFFIX_PATHS.has(gear.affix_id):
		var affix = load(RosterSave.AFFIX_PATHS[gear.affix_id])
		_tip_line(affix.affix_name, ItemQuality.color(ItemQuality.Tier.EPIC), 18, 1)
		for line in affix.effect_lines():
			_tip_line(line, Color(0.55, 0.85, 0.5), 16, 1)

	if gear.flavor != "":
		_tip_line('"%s"' % gear.flavor, Color(0.72, 0.65, 0.45), 15, 0)
	_tip_line("Item level %d" % gear.item_level, DIM, 16, 1)

	_fill_gear_compare(gear)

func _tooltip_stat(res: Dictionary):
	_tip_line(res.name, GOLD, 26, 0)
	_tip_line(res.desc, PARCHMENT, 18, 0)

const MASTERY_TRAINING := {
	"sword": "Trains every room fought with a sword in the main hand.",
	"shield": "Trains every room fought with a shield in the off hand.",
	"bow": "Trains every room fought with a bow.",
	"dagger": "Trains every room fought with a dagger in the main hand.",
	"dualwield": "Trains every room fought with a weapon in each hand.",
	"restoration": "Trains every room fought with a healing skill slotted.",
}

func _tooltip_mastery(res: Dictionary):
	var discipline: String = res.discipline
	var stars: int = res.stars
	var info = Mastery.DISCIPLINES[discipline]
	_tip_line("%s Mastery" % info.name, GOLD, 24, 0)
	_tip_line(MASTERY_TRAINING.get(discipline, ""), DIM, 15, 0)
	_tip_line("Stars unlock free techniques. Rust fades, never erases: relearning runs 3x.", DIM, 14, 0)
	for star in info.track:
		var entry = info.track[star]
		var what: String = ""
		if entry.has("skill"):
			what = String(entry.skill).capitalize()
		else:
			what = entry.get("label", "Passive")
		var owned: bool = star <= stars
		_tip_line("%d* %s" % [star, what],
			Color(0.55, 0.85, 0.5) if owned else PARCHMENT, 18, 1)

func _tooltip_affix(affix):
	_tip_line(affix.affix_name, ItemQuality.color(ItemQuality.Tier.EPIC), 26, 0)
	_tip_line("Affix — craft it onto compatible %s" % (
		"weapons" if affix.applies_to_weapons else "armor"
	), DIM, 15, 0)
	for line in affix.effect_lines():
		_tip_line(line, Color(0.55, 0.85, 0.5), 18, 0)
	if affix.tome_name != "":
		_tip_line(affix.tome_name, DIM, 15, 1)
	if affix.tome_lore != "":
		_tip_line("\"%s\"" % affix.tome_lore, PARCHMENT, 15, 1)

func _fill_gear_compare(gear: GearDefinition):
	if gear.slot == GearDefinition.Slot.MAIN_HAND \
			or gear.weapon_type == GearDefinition.WeaponType.ONE_HANDED \
			or gear.weapon_type == GearDefinition.WeaponType.TWO_HANDED \
			or gear.weapon_type == GearDefinition.WeaponType.BOW:
		_tip_cmp("Equipped weapons", GOLD, 22)
		var main = PlayerRoster.equipped_item(hero_index, Equip.Position.MAIN_HAND)
		_tip_cmp_line("Main hand", main)
		if _offhand_blocked():
			_tip_cmp("Off hand occupied (two-handed)", DIM, 16)
		else:
			var off = PlayerRoster.equipped_item(hero_index, Equip.Position.OFF_HAND)
			_tip_cmp_line("Off hand", off, off and off.attack_speed > 0.0)
	else:
		var equipped = _first_equipped_of_category(gear.slot)
		_tip_cmp("Equipped (%s)" % _category_label(gear.slot), GOLD, 22)
		if equipped:
			_tip_cmp_line("Currently", equipped)
		else:
			_tip_cmp("Slot is empty", DIM, 16)
		if equipped != gear:
			_tip_cmp_deltas(gear, equipped)

## The honest arithmetic: every stat that would change if this piece
## replaced what's worn, green for gains, red for losses.
func _tip_cmp_deltas(candidate: GearDefinition, equipped: GearDefinition):
	var stats := [
		["Health", "health_bonus", 1.0, ""],
		["Attack", "attack_bonus", 1.0, ""],
		["Armor", "armor", 1.0, ""],
		["Block", "block_rating", 100.0, "%"],
		["Dodge", "dodge_rating", 100.0, "%"],
		["Crit", "crit_rating", 100.0, "%"],
		["Spell Power", "spell_power", 1.0, ""],
		["Poison Res", "poison_resist", 100.0, "%"],
	]
	var lines := []
	for spec in stats:
		var was = equipped.get(spec[1]) if equipped else 0
		var delta = (candidate.get(spec[1]) - was) * spec[2]
		if absf(delta) < 0.5:
			continue
		lines.append(["%s%d%s %s" % [
			"+" if delta > 0 else "", roundi(delta), spec[3], spec[0]],
			delta > 0])
	var was_type = equipped.armor_type if equipped else ""
	if candidate.armor_type != was_type and (candidate.armor_type != "" or was_type != ""):
		lines.append(["Type: %s -> %s" % [
			was_type if was_type != "" else "none",
			candidate.armor_type if candidate.armor_type != "" else "none"],
			null])
	if lines.is_empty():
		return
	_tip_cmp("If equipped:", GOLD, 18)
	for entry in lines:
		var color = PARCHMENT if entry[1] == null 			else Color(0.55, 0.85, 0.5) if entry[1] else Color(0.9, 0.45, 0.4)
		_tip_cmp("  " + entry[0], color, 17)

func _tip_cmp_line(label: String, item: GearDefinition, is_weapon := false):
	if item == null:
		_tip_cmp("%s: empty" % label, DIM, 17)
		return
	var extra := ""
	if is_weapon:
		extra = "  (50% dmg)"
	_tip_cmp("%s: %s" % [label, item.gear_name], PARCHMENT, 18)
	_tip_cmp("  %s%s" % [_stat_summary(item), extra], DIM, 15)

func _first_equipped_of_category(category: int) -> GearDefinition:
	for pos in Equip.positions_for(category):
		var item = PlayerRoster.equipped_item(hero_index, pos)
		if item:
			return item
	return null

func _category_label(category: int) -> String:
	for pos in Equip.positions_for(category):
		return Equip.label(pos)
	return "?"

func _gear_subtitle(gear: GearDefinition) -> String:
	var slot_name = _category_label(gear.slot)
	match gear.weapon_type:
		GearDefinition.WeaponType.ONE_HANDED:
			return "%s - One-handed" % slot_name
		GearDefinition.WeaponType.TWO_HANDED:
			return "%s - Two-handed" % slot_name
		GearDefinition.WeaponType.BOW:
			return "%s - Bow (ranged)" % slot_name
	return slot_name

## Aggregate combat stats for a loadout - the same sums the sim
## performs at setup, armor-type passives included.
static func loadout_totals(hero) -> Dictionary:
	var t := {"health": hero.base_health, "armor": 0, "block": 0.0,
		"dodge": 0.0, "crit": 0.0, "spell_power": 0,
		"poison_resist": 0.0, "mana": hero.base_mana,
		"plate": 0, "leather": 0, "cloth": 0}
	for item in hero.equipped.values():
		t.health += item.health_bonus
		t.armor += item.armor
		t.block += item.block_rating
		t.dodge += item.dodge_rating
		t.crit += item.crit_rating
		t.spell_power += item.spell_power
		t.poison_resist += item.poison_resist
		match item.armor_type:
			"plate":
				t.plate += 1
				t.dodge -= 0.015
			"leather":
				t.leather += 1
				t.crit += 0.01
			"cloth":
				t.cloth += 1
				t.mana += 2
				t.spell_power += 1
	return t

## What each number MEANS - shown when the player hovers a stat.
const STAT_HELP := {
	"HP": "Health. At zero the delver falls and sits out the rest of the delve. Health carries between fights - what you lose in one room you bring to the next.",
	"Mana": "Fuel for casts like Heal. Regenerates slowly during combat.",
	"Armor": "Flat damage removed from every physical hit taken - at least 1 always gets through.",
	"Dodge": "Chance to avoid a physical hit entirely.",
	"Block": "Chance to take only half damage from a hit. Carried by shields.",
	"Crit": "Chance to strike for 150% damage.",
	"Spell Power": "Added to every heal (and future spells).",
	"Poison Res": "Fraction shaved off poison damage-over-time. Armor stops steel; this stops venom.",
	"Plate": "Each plate piece worn: +6% threat, +8% stagger resistance, -1.5% dodge, -3% move speed. Plate holds the line and draws every eye.",
	"Leather": "Each leather piece worn: +1% crit, +2% swing speed, +1.5% move speed. Leather moves and strikes.",
	"Cloth": "Each cloth piece worn: +2 mana, 5% faster casts, +1 spell power. Cloth casts.",
}

func _stat_row(stat_name: String, value: String):
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_STOP
	var name_l := Label.new()
	name_l.text = stat_name
	name_l.add_theme_font_override("font", FONT)
	name_l.add_theme_font_size_override("font_size", 17)
	name_l.add_theme_color_override("font_color", DIM)
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(name_l)
	var value_l := Label.new()
	value_l.text = value
	value_l.add_theme_font_override("font", FONT)
	value_l.add_theme_font_size_override("font_size", 17)
	value_l.add_theme_color_override("font_color", PARCHMENT)
	value_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(value_l)
	if STAT_HELP.has(stat_name):
		row.mouse_entered.connect(func(): show_tooltip("stat",
			{"name": stat_name, "desc": STAT_HELP[stat_name]}))
		row.mouse_exited.connect(_refresh_forge_tooltip)
	_totals_box.add_child(row)

func _fill_totals():
	_clear(_totals_box)
	var hero = PlayerRoster.heroes[hero_index]
	var t = loadout_totals(hero)
	_stat_row("HP", str(t.health))
	_stat_row("Mana", str(t.mana))
	_stat_row("Armor", str(t.armor))
	if t.dodge != 0.0:
		_stat_row("Dodge", "%d%%" % roundi(t.dodge * 100))
	if t.block > 0.0:
		_stat_row("Block", "%d%%" % roundi(t.block * 100))
	if t.crit > 0.0:
		_stat_row("Crit", "%d%%" % roundi(t.crit * 100))
	if t.spell_power > 0:
		_stat_row("Spell Power", "+%d" % t.spell_power)
	if t.poison_resist > 0.0:
		_stat_row("Poison Res", "%d%%" % roundi(t.poison_resist * 100))
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 6)
	_totals_box.add_child(spacer)
	if t.plate > 0:
		_stat_row("Plate", str(t.plate))
	if t.leather > 0:
		_stat_row("Leather", str(t.leather))
	if t.cloth > 0:
		_stat_row("Cloth", str(t.cloth))

func _stat_summary(gear: GearDefinition) -> String:
	var parts = []
	if gear.attack_speed > 0.0 \
			or gear.weapon_type != GearDefinition.WeaponType.NONE:
		parts.append("%d-%d DMG" % [
			gear.effective_damage_min(), gear.effective_damage_max()])
	elif gear.attack_bonus != 0:
		parts.append("+%d ATK" % gear.attack_bonus)
	if gear.health_bonus != 0:
		parts.append("+%d HP" % gear.health_bonus)
	return ", ".join(parts) if not parts.is_empty() else "no bonuses"

func _tooltip_twohand(main: GearDefinition):
	_tip_line("Off Hand occupied", GOLD, 26, 0)
	_tip_line("Both hands are busy wielding:", DIM, 17, 0)
	if main:
		_tip_line(main.gear_name, PARCHMENT, 20, 0)
	_tip_line(
		"Swap the two-handed weapon for a one-handed one to free the off hand.",
		DIM, 16, 1)
	if main:
		_tip_cmp("Equipped weapons", GOLD, 22)
		_tip_cmp_line("Main hand", main, true)

func _tooltip_skill_core_line(skill):
	var req = Mastery.core_requirement(skill.skill_id)
	if req == null:
		return
	_tip_line("Core technique: %s %s" % [
		Mastery.DISCIPLINES[req.discipline].name, "*".repeat(req.star)
	], Color(0.95, 0.8, 0.35), 15, 0)
	_tip_line("Earned by practice, never slotted.", DIM, 13, 0)

func _tooltip_skill(skill: SkillDefinition):
	_tooltip_skill_core_line(skill)
	_tip_line(skill.skill_name, ItemQuality.color(skill.quality), 26, 0)
	_tip_line(ItemQuality.tier_name(skill.quality), ItemQuality.color(skill.quality), 16, 0)
	var ranged = skill.delivery_type == SkillDefinition.DeliveryType.PROJECTILE
	_tip_line("Ranged attack" if ranged else "Melee attack", DIM, 17, 0)
	_tip_line("Damage: +%d to +%d" % [
		skill.base_min_damage, skill.base_max_damage], PARCHMENT, 18, 0)
	_tip_line("Sets the hero to the %s row" % (
		"back" if ranged else "front"), DIM, 16, 1)

	var current = PlayerRoster.attack_skill(hero_index)
	if current:
		_tip_line("Current attack:", DIM, 16, 1)
		_tip_line(current.skill_name, PARCHMENT, 18, 1)

# --- Click-to-carry --------------------------------------------------

func is_carrying() -> bool:
	return _carried != null

func _process(delta):
	if _carry_visual and is_instance_valid(_carry_visual):
		var m = _carry_visual.get_global_mouse_position()
		_carry_visual.global_position = m - _carry_visual.size * 0.5

	# Gentle idle + sway so the 3D preview reads as alive.
	if visible and is_instance_valid(_preview_rig):
		_preview_time += delta
		_preview_rig.pose_idle(_preview_time)
		_preview_rig.rotation.y = 0.4 * sin(_preview_time * 0.4)

func _input(event):
	if _carried == null:
		return
	# Right-click or Escape puts the carried item back down.
	if event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_RIGHT:
		cancel_carry()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		cancel_carry()
		get_viewport().set_input_as_handled()

## Called by an icon when it's clicked (not dragged).
func on_icon_clicked(icon):
	if _carried != null:
		if icon == _carry_source:
			cancel_carry()
			return
		var target = _ancestor_target_kind(icon)
		if target != "":
			place_on(target)
		return
	if icon.draggable and icon.res != null:
		begin_carry(icon)

## Right-click: equip from stash/catalog, unequip from worn slots.
func on_icon_right_clicked(icon):
	if icon.kind == "gear":
		if icon.origin == "stash":
			var data = {"kind": "gear", "res": icon.res, "origin": "stash"}
			if can_accept("auto", data):
				accept_drop("auto", data)
		elif String(icon.origin).begins_with("equipped:"):
			var pos = int(String(icon.origin).split(":")[1])
			PlayerRoster.unequip_gear(hero_index, pos)
			hide_tooltip()
			refresh()
			hero_changed.emit(hero_index)
	elif icon.kind == "skill":
		if icon.origin == "catalog":
			var slot = PlayerRoster.first_empty_bonus_skill_slot(hero_index)
			if slot != -1:
				PlayerRoster.equip_bonus_skill(hero_index, icon.res, slot)
				hide_tooltip()
				refresh()
				hero_changed.emit(hero_index)
		elif String(icon.origin).begins_with("skill:"):
			var slot = int(String(icon.origin).split(":")[1])
			if slot > 0:
				PlayerRoster.unequip_bonus_skill(hero_index, slot)
				hide_tooltip()
				refresh()
				hero_changed.emit(hero_index)

func begin_carry(icon):
	_carried = {"kind": icon.kind, "res": icon.res, "origin": icon.origin}
	_carry_source = icon
	icon.modulate.a = 0.35
	hide_tooltip()

	var v = TextureRect.new()
	var tex: Texture2D = icon.display_texture() if icon.has_method("display_texture") else icon.texture
	v.texture = tex
	v.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	v.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	v.size = Vector2(48, 48)
	v.modulate.a = 0.9
	# Must not eat the click that places it.
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(v)
	_carry_visual = v
	_process(0.0)

## Try to place the carried item onto a target. Keeps carrying on a
## rejected target so the player can aim at another one.
func place_on(target_kind) -> bool:
	if _carried == null:
		return false
	if not can_accept(target_kind, _carried):
		return false
	var data = _carried
	_clear_carry()
	accept_drop(target_kind, data)
	return true

func cancel_carry():
	if _carry_source and is_instance_valid(_carry_source):
		_carry_source.modulate.a = 1.0
	_clear_carry()

func _clear_carry():
	if _carry_visual and is_instance_valid(_carry_visual):
		_carry_visual.queue_free()
	_carry_visual = null
	_carried = null
	_carry_source = null

func _ancestor_target_kind(node) -> String:
	var n = node.get_parent()
	while n:
		if n is DropTarget:
			return n.target_kind
		n = n.get_parent()
	return ""

# --- Input -----------------------------------------------------------

func _on_dim_input(event):
	if event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_LEFT:
		# A click on the backdrop drops a carried item; otherwise closes.
		if _carried != null:
			cancel_carry()
		else:
			close()

func _on_name_submitted(text):
	PlayerRoster.rename_hero(hero_index, text)
	_name_edit.text = PlayerRoster.heroes[hero_index].hero_name
	_name_edit.release_focus()
	hero_changed.emit(hero_index)
