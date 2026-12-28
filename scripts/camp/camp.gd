extends Control

## The camp between adventures, including guild upgrades and hero loadouts.

const Lettering = preload("res://scripts/camp/camp_lettering.gd")

@onready var result_label = $UI/ResultLabel
@onready var stage = $Stage
@onready var loadout = $HeroLoadout

## Replace the uninitialised placeholder before it can build a second world.
## Direct arrivals (e.g. from a delve) still create a fresh interactive Stage.
func take_stage(live_stage: CampfireStage3D):
	$Stage.free()
	live_stage.reparent(self, false)
	move_child(live_stage, 0)

func _ready():
	var from_menu := not bool(stage.interactive)
	stage.enter_camp()
	Lettering.camp($UI)
	# The campfire theme, from the real music pipeline - the old wav
	# stays as the fallback and the menu keeps its own.
	var camp_theme_path := "res://audio/music/camp_theme.mp3"
	if ResourceLoader.exists(camp_theme_path) and has_node("Music"):
		var theme_stream = load(camp_theme_path)
		if theme_stream is AudioStreamMP3:
			theme_stream.loop = true
		$Music.stream = theme_stream
		$Music.play()

	UiSounds.wire_buttons(self)

	# This full-screen root Control would otherwise swallow the cursor;
	# let it pass through so the stage can poll the mouse over heroes.
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	stage.hero_selected.connect(_on_hero_selected)
	loadout.hero_changed.connect(stage.refresh_hero)
	loadout.closed.connect(func(): stage.set_picking(true))

	_add_guild_button()
	if from_menu:
		# Let the last part of the glide settle before the lettering fills in.
		var reveal := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE)
		for item in $UI.get_children():
			if item is Control:
				item.modulate.a = 0.0
				reveal.tween_property(item, "modulate:a", 1.0, 0.22)

	# Arrivals outrank battle results: someone new sits by the fire.
	if PlayerRoster.arrival_message != "":
		result_label.visible = true
		result_label.text = PlayerRoster.arrival_message
		result_label.add_theme_color_override(
			"font_color", Color("ffdb86")
		)
		PlayerRoster.arrival_message = ""
		return

	if PlayerRoster.battles_fought == 0:
		result_label.visible = false
		return

	result_label.visible = true

	if PlayerRoster.last_battle_won:
		result_label.text = "The party returns victorious!"
		result_label.add_theme_color_override(
			"font_color", Color("ffdb86")
		)
	else:
		result_label.text = "The party limps back to camp..."
		result_label.add_theme_color_override(
			"font_color", Color("ffa38a")
		)

func _on_hero_selected(hero_index):
	UiSounds.click()
	stage.set_picking(false)
	loadout.open(hero_index)

func _on_embark_pressed():
	# One dungeon at base tier: just go. Anything more: choose.
	if PlayerRoster.unlocked_dungeons.size() <= 1 \
			and PlayerRoster.available_tier(PlayerRoster.unlocked_dungeons[0]) <= 1:
		_embark(PlayerRoster.unlocked_dungeons[0], 1)
		return
	stage.set_picking(false)
	var panel := DungeonPicker.new()
	add_child(panel)
	panel.closed.connect(func(): stage.set_picking(true))
	panel.chosen.connect(_embark)

func _embark(dungeon_id: String, tier := 1):
	PlayerRoster.start_delve(dungeon_id, tier)
	SceneFlow.change_scene("res://scenes/theater/battle_theater_3d.tscn")

func _add_guild_button():
	var btn := Button.new()
	btn.text = "Guild"
	btn.add_theme_font_override("font", preload("res://art/fonts/Herculanum.ttf"))
	btn.add_theme_font_size_override("font_size", 30)
	btn.add_theme_color_override("font_color", Color(0.85, 0.8, 0.7))
	btn.flat = true
	btn.anchor_left = 1
	btn.anchor_right = 1
	btn.offset_left = -180
	btn.offset_top = 24
	btn.offset_right = -32
	btn.offset_bottom = 76
	btn.pressed.connect(_on_guild_pressed)
	btn.mouse_entered.connect(UiSounds.hover)
	btn.add_theme_constant_override("outline_size", 4)
	btn.add_theme_color_override("font_outline_color", Color("11111a"))
	$UI.add_child(btn)

func _on_guild_pressed():
	UiSounds.click()
	stage.set_picking(false)
	var panel := GuildPanel.new()
	add_child(panel)
	panel.closed.connect(func(): stage.set_picking(true))
	# A new delver needs a seat: rebuild the camp around them.
	panel.roster_grew.connect(func():
		SceneFlow.change_scene("res://scenes/camp/camp.tscn"))

func _on_exit_pressed():
	get_tree().quit()
