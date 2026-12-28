extends Node

## Exercise the same scene switch as Enter. Run with a disposable user directory.
func _ready():
	PlayerRoster.autosave = false
	PlayerRoster._build_heroes()
	PlayerRoster._build_stash()
	await get_tree().process_frame
	var menu = load("res://scenes/menus/menu.tscn").instantiate()
	get_tree().root.add_child(menu)
	get_tree().current_scene = menu
	var stage = menu.stage
	var actor = stage._seated[0].rig
	var camera = stage.camera
	var phase = stage._time
	menu._on_enter_pressed()
	menu._on_enter_pressed()
	await get_tree().create_timer(1.2).timeout
	var camp = get_tree().current_scene
	assert(camp.name == "Camp")
	assert(is_instance_valid(stage) and camp.stage == stage)
	assert(stage._seated[0].rig == actor and stage.camera == camera)
	assert(stage._time > phase and stage.framing == "camp")
	assert(stage.interactive and stage.camera.enabled)
	assert(is_instance_valid(stage._seated[0].plate))
	stage.hero_selected.emit(0)
	assert(camp.loadout.visible and not stage._picking_enabled)
	camp.loadout.close()
	assert(stage._picking_enabled)
	SceneFlow.change_scene("res://scenes/camp/camp.tscn")
	await get_tree().process_frame
	assert(not is_instance_valid(stage))
	assert(get_tree().current_scene.stage.interactive)
	print("PASS camp transition")
	get_tree().quit()
