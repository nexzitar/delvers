extends PanelContainer
class_name BattleSidebar

## Side panel listing one team's units (portrait, name, health and
## mana) with a WoW-style damage meter at the bottom.

const Gilt = preload("res://scripts/ui/guild_theme.gd")

const HP_FILL = Color("247c65")
const MANA_FILL = Color("3864ad")
const BAR_BG = Color("040a14")
const DEAD_TINT = Color(0.45, 0.38, 0.38, 0.8)
const METER_TEXT = Color(0.96, 0.94, 0.88)
const METER_OUTLINE = Color(0.05, 0.05, 0.06)

## Classic damage-meter row colors, assigned by join order.
const METER_COLORS = [
	Color(0.78, 0.61, 0.43),
	Color(0.25, 0.78, 0.92),
	Color(1.0, 0.96, 0.41),
	Color(0.53, 0.53, 0.93),
	Color(0.67, 0.83, 0.45),
	Color(1.0, 0.49, 0.04)
]

@export var title := "Delvers"

var unit_rows := {}
var meter_rows := {}
var damage_totals := {}
var encounter_time := 0.0
## Enemy meters consolidate by kind: one row per enemy type, the
## value showing total plus the per-individual average.
var group_meters := false
var _meter_group_of := {}
var _group_counts := {}
## The unit list consolidates too: one row per enemy kind, the bar
## showing the pack's POOLED health ("Nest Spiderling ×15").
var group_units := false
var _unit_group_of := {}
var _group_members := {}
## Death freezes a combatant's DPS clock; their number stays honest.
var _frozen_at := {}

var unit_list: VBoxContainer
var meter_list: VBoxContainer

func _ready():
	var accent := Color("c07959") if group_units else Color("5fae9e")
	Gilt.frame(self, 18, Color("09121eec"), accent)
	minimum_size_changed.connect(reset_size)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	add_child(root)
	root.add_child(Gilt.heading(title, 22, Gilt.RED if group_units else Gilt.TEAL))

	unit_list = VBoxContainer.new()
	unit_list.add_theme_constant_override("separation", 7)
	root.add_child(unit_list)
	var rule := ColorRect.new()
	rule.color = Color(accent, 0.52)
	rule.custom_minimum_size.y = 1
	root.add_child(rule)
	var sub := HBoxContainer.new()
	root.add_child(sub)
	var legend := Gilt.body("Damage", 14, Gilt.GOLD)
	legend.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sub.add_child(legend)
	sub.add_child(Gilt.body("Total  (avg)" if group_units else "Total  (DPS)", 13))
	meter_list = VBoxContainer.new()
	meter_list.add_theme_constant_override("separation", 4)
	root.add_child(meter_list)

func _unit_key(entity_id):
	return _unit_group_of.get(entity_id, entity_id)

func _refresh_group_row(group: String):
	if not unit_rows.has(group):
		return
	var members: Dictionary = _group_members[group]
	var total := 0
	var total_max := 0
	var alive := 0
	for m in members.values():
		total += m.hp
		total_max += m.max
		if m.hp > 0:
			alive += 1
	var row = unit_rows[group]
	row.name.text = "%s ×%d" % [group, alive] if alive > 1 else String(group)
	row.hp_bar.max_value = max(total_max, 1)
	row.hp_bar.value = total
	row.hp_text.text = "%d/%d" % [total, total_max]
	row.row.modulate = DEAD_TINT if alive == 0 else Color.WHITE

func has_unit(entity_id) -> bool:
	return unit_rows.has(entity_id) or _unit_group_of.has(entity_id)

func add_unit(event):
	if group_units and event.team == CombatEntity.Team.ENEMY \
			and event.template != null and "enemy_name" in event.template:
		var group: String = event.template.enemy_name
		if _unit_group_of.get(event.entity_id, "") == group \
				and _group_members.get(group, {}).has(event.entity_id):
			return
		_unit_group_of[event.entity_id] = group
		if not _group_members.has(group):
			_group_members[group] = {}
		_group_members[group][event.entity_id] = {
			"hp": event.current_health, "max": event.max_health}
		if not unit_rows.has(group):
			_build_unit_row(event, group, true)
		_refresh_group_row(group)
		_meter_setup(event)
		return
	_build_unit_row(event, event.entity_id, false)
	set_health(event.entity_id, event.current_health, event.max_health)
	set_mana(event.entity_id, event.current_mana, event.max_mana)
	_meter_setup(event)

func _meter_setup(event):
	if group_meters and event.template != null and "enemy_name" in event.template:
		var group: String = event.template.enemy_name
		_meter_group_of[event.entity_id] = group
		_group_counts[group] = _group_counts.get(group, 0) + 1
		if not meter_rows.has(group):
			_add_meter_row(group, group)
		meter_rows[group].name.text = "%s ×%d" % [group, _group_counts[group]] \
			if _group_counts[group] > 1 else group
	else:
		_add_meter_row(event.entity_id, event.entity_name)

func _build_unit_row(event, key, hide_mana: bool):

	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)

	var portrait = TextureRect.new()
	portrait.custom_minimum_size = Vector2(44, 44)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var mount := PanelContainer.new()
	mount.add_theme_stylebox_override("panel", Gilt.box(Gilt.SLATE, Gilt.EDGE, 2))
	mount.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_child(mount)
	mount.add_child(portrait)
	_apply_portrait(portrait, event)

	var info = VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 2)
	row.add_child(info)

	var unit_name = _make_label(
		event.entity_name if not group_units or event.team != CombatEntity.Team.ENEMY
		else String(event.template.enemy_name), 16, Gilt.PAPER)
	info.add_child(unit_name)

	var hp = _make_stat_bar(Color("a54332") if group_units else HP_FILL, 18, 13)
	info.add_child(hp.bar)

	var mana = _make_stat_bar(MANA_FILL, 15, 11)
	mana.bar.visible = event.max_mana > 0
	info.add_child(mana.bar)

	if hide_mana:
		mana.bar.visible = false

	unit_list.add_child(row)

	unit_rows[key] = {
		"row": row, "name": unit_name,
		"hp_bar": hp.bar, "hp_text": hp.text,
		"mana_bar": mana.bar, "mana_text": mana.text
	}

## Portraits render from the unit's actual 3D rig (one frame late).
func _apply_portrait(rect: TextureRect, event):
	if DisplayServer.get_name() == "headless":
		return
	var texture = await Portrait3D.from_spawn(event, self)
	if is_instance_valid(rect) and texture:
		rect.texture = texture

func set_health(entity_id, current, max_value):

	if _unit_group_of.has(entity_id):
		var group: String = _unit_group_of[entity_id]
		if _group_members[group].has(entity_id):
			_group_members[group][entity_id].hp = current
			_group_members[group][entity_id].max = max_value
		_refresh_group_row(group)
		return
	if not unit_rows.has(entity_id):
		return
	var row = unit_rows[entity_id]
	row.hp_bar.max_value = max_value
	row.hp_bar.value = current
	row.hp_text.text = "%d/%d" % [current, max_value]

func set_mana(entity_id, current, max_value):

	if _unit_group_of.has(entity_id) or not unit_rows.has(entity_id):
		return
	var row = unit_rows[entity_id]
	row.mana_bar.max_value = max(max_value, 1)
	row.mana_bar.value = current
	row.mana_text.text = "%d/%d" % [current, max_value]

func mark_dead(entity_id):

	_frozen_at[entity_id] = encounter_time
	if _unit_group_of.has(entity_id):
		var group: String = _unit_group_of[entity_id]
		if _group_members[group].has(entity_id):
			_group_members[group][entity_id].hp = 0
		_refresh_group_row(group)
		return
	if not unit_rows.has(entity_id):
		return
	set_health(entity_id, 0, unit_rows[entity_id].hp_bar.max_value)
	unit_rows[entity_id].row.modulate = DEAD_TINT

## The fallen linger a moment, then fade off the roster (the damage
## meter keeps their line - credit outlives the corpse).
func remove_unit(entity_id):
	if _unit_group_of.has(entity_id):
		var group: String = _unit_group_of[entity_id]
		_group_members[group].erase(entity_id)
		_unit_group_of.erase(entity_id)
		if _group_members[group].is_empty():
			_fade_row(group)
		else:
			_refresh_group_row(group)
		return
	_fade_row(entity_id)

func _fade_row(key):
	if not unit_rows.has(key):
		return
	var row = unit_rows[key].row
	unit_rows.erase(key)
	var fade := create_tween()
	fade.tween_property(row, "modulate:a", 0.0, 0.7)
	fade.tween_callback(row.queue_free)

func add_damage(entity_id, amount, sim_time):

	var key = _meter_group_of.get(entity_id, entity_id)
	damage_totals[key] = damage_totals.get(key, 0) + amount
	encounter_time = max(encounter_time, sim_time)
	_refresh_meter()

func _add_meter_row(entity_id, entity_name):

	var color = METER_COLORS[meter_rows.size() % METER_COLORS.size()]

	var bar = ProgressBar.new()
	bar.custom_minimum_size = Vector2(0, 21)
	bar.show_percentage = false
	bar.max_value = 1.0
	bar.value = 0.0

	var bg = StyleBoxFlat.new()
	bg.bg_color = BAR_BG
	bg.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("background", bg)

	var fill = StyleBoxFlat.new()
	fill.bg_color = color.darkened(0.39)
	fill.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("fill", fill)

	var name_label = _make_label(
		entity_name, 14, METER_TEXT,
		HORIZONTAL_ALIGNMENT_LEFT, METER_OUTLINE, 3
	)
	name_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	name_label.offset_left = 5
	name_label.offset_right = -60
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bar.add_child(name_label)

	var value_label = _make_label(
		"", 14, METER_TEXT,
		HORIZONTAL_ALIGNMENT_RIGHT, METER_OUTLINE, 3
	)
	value_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	value_label.offset_right = -5
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bar.add_child(value_label)

	meter_list.add_child(bar)
	meter_rows[entity_id] = {"bar": bar, "value": value_label,
		"name": name_label}

func _refresh_meter():

	var top = 1
	for total in damage_totals.values():
		top = max(top, total)

	# Sort rows by damage done, biggest on top, like the classics.
	var order = damage_totals.keys()
	order.sort_custom(
		func(a, b): return damage_totals[a] > damage_totals[b]
	)

	for i in order.size():
		var key = order[i]
		var row = meter_rows[key]
		var total = damage_totals[key]
		row.bar.value = float(total) / top
		if key is String and _group_counts.get(key, 1) > 1:
			# A kind, not an individual: total and per-head average.
			row.value.text = "%d (%d avg)" % [total, total / _group_counts[key]]
		else:
			var dps = total / max(_frozen_at.get(key, encounter_time), 0.1)
			row.value.text = "%d (%.1f)" % [total, dps]
		row.name.offset_right = -row.value.get_theme_font("font").get_string_size(row.value.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x - 12
		meter_list.move_child(row.bar, i)

func _make_label(
		text, size, color,
		align := HORIZONTAL_ALIGNMENT_LEFT,
		outline_color := Color.BLACK,
		outline_size := 2
) -> Label:

	var label = Label.new()
	label.text = text
	label.clip_text = true
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", outline_color)
	label.add_theme_constant_override("outline_size", outline_size)
	label.horizontal_alignment = align
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return label

## Builds a stat bar with a centered value label; returns both.
func _make_stat_bar(fill_color, height, font_size := 11):

	var bar = ProgressBar.new()
	bar.custom_minimum_size = Vector2(0, height)
	bar.show_percentage = false

	var bg = StyleBoxFlat.new()
	bg.bg_color = BAR_BG
	bg.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("background", bg)

	var fill = StyleBoxFlat.new()
	fill.bg_color = fill_color
	fill.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("fill", fill)

	var text = _make_label("", font_size, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	text.set_anchors_preset(Control.PRESET_FULL_RECT)
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bar.add_child(text)

	return {"bar": bar, "text": text}
