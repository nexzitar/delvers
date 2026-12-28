extends Node

## Exercise both ways into camp with a disposable roster. Run the scene
## headless in a debug build, with a separate XDG_DATA_HOME on Linux.
const MENU = preload("res://scenes/menus/menu.tscn")
const CAMP := "res://scenes/camp/camp.tscn"

func _ready():
	PlayerRoster.autosave = false
	PlayerRoster.adventures_completed = 0
	PlayerRoster.battles_fought = 0
	PlayerRoster.purchased_unlocks = []
	PlayerRoster.arrival_message = ""
	PlayerRoster._build_heroes()
	PlayerRoster._build_stash()
	await get_tree().process_frame
	await _enter_from_menu(1, 4.32)
	var old_stage = get_tree().current_scene.stage
	PlayerRoster.adventures_completed = 1
	PlayerRoster.check_milestones()
	var message = PlayerRoster.arrival_message
	assert(message != "" and PlayerRoster.heroes.size() == 2)
	SceneFlow.change_scene(CAMP)
	await get_tree().process_frame
	var camp = get_tree().current_scene
	assert(not is_instance_valid(old_stage))
	assert(camp.stage.interactive and camp.stage._seated.size() == 2)
	assert(camp.result_label.visible and camp.result_label.text == message)
	assert(PlayerRoster.arrival_message.is_empty())
	assert(camp.stage.has_node("LanternGlass"))
	_check_picking(camp.stage)
	print("PASS direct return and first companion")

	for i in range(2, 10):
		PlayerRoster.recruit_hero(["starter_bow", "starter_headband", "starter_armor"])
	await _enter_from_menu(10, 23.5)
	# Allow the audio thread to release menu, click and camp playbacks.
	var tree := get_tree()
	tree.current_scene.queue_free()
	for player in UiSounds.get_children():
		if player is AudioStreamPlayer:
			player.stop()
	await tree.create_timer(0.3, true, false, true).timeout
	tree.quit()

func _enter_from_menu(count: int, start: float):
	var tree := get_tree()
	var menu = MENU.instantiate()
	if tree.current_scene == self:
		tree.root.add_child(menu)
		tree.current_scene = menu
	else:
		SceneFlow.change_to(menu)
	var stage = menu.stage
	assert(not stage.interactive and not stage.camera.enabled)
	assert(stage._seated.size() == count)
	assert(stage.has_node("LanternGlass") == (count > 1))
	var rig = stage._seated[0].rig
	var camera = stage.camera
	var fire = stage._hearth
	var spark = fire._sparks[0]
	stage._time = start
	var before := Time.get_ticks_msec()
	menu._on_enter_pressed()
	menu._on_enter_pressed()
	while tree.current_scene == menu:
		assert(Time.get_ticks_msec() - before < 15000, "Enter never settled")
		await tree.process_frame
	var camp = tree.current_scene
	assert(camp.name == "Camp")
	assert(is_instance_valid(stage) and camp.stage == stage)
	assert(stage._seated[0].rig == rig and stage.camera == camera)
	assert(stage._hearth == fire and fire._sparks[0] == spark)
	assert(stage._time > start and stage._time < start + 2.0)
	assert(is_equal_approx(fire._flame.get_shader_parameter("clock"), stage._time))
	assert(stage.framing == "camp" and stage.interactive and camera.enabled)
	_check_picking(stage)
	var button := InputEventMouseButton.new()
	button.pressed = true
	var distance = camera.distance
	button.button_index = MOUSE_BUTTON_WHEEL_UP
	camera._unhandled_input(button)
	assert(camera.distance < distance)
	stage.hero_selected.emit(0)
	assert(camp.loadout.visible and not stage._picking_enabled)
	camp.loadout.close()
	assert(stage._picking_enabled)
	stage.refresh_hero(0)
	await tree.process_frame
	assert(not is_instance_valid(rig) and is_instance_valid(stage._seated[0].rig))
	assert(stage._hearth == fire)
	print("PASS camp transition, zoom and loadout with %d seated" % count)

func _check_picking(stage):
	for index in stage._seated:
		var slot = stage._seated[index]
		assert(is_instance_valid(slot.plate))
		var point = stage.camera.unproject_position(slot.anchor)
		assert(stage.get_viewport().get_visible_rect().has_point(point))
		assert(stage._hit_test(point) == index)
