extends Node

## Two views of the same clearing. Use -- --local to leave the tracked
## reference images alone and write to the disposable user directory.
var out_dir := ProjectSettings.globalize_path("res://capture/proto3d/renders")

func _ready():
	if OS.get_cmdline_user_args().has("--local"):
		out_dir = ProjectSettings.globalize_path("user://camp_history")
	if DirAccess.make_dir_recursive_absolute(out_dir) != OK:
		push_error("Could not create capture directory " + out_dir)
		get_tree().quit(1)
		return

	PlayerRoster.autosave = false
	PlayerRoster.adventures_completed = 0
	PlayerRoster.battles_fought = 0
	PlayerRoster.known_recipes = ["iron_sword"]
	PlayerRoster.purchased_unlocks = []
	PlayerRoster.keep_seating = false
	PlayerRoster._build_heroes()
	PlayerRoster._build_stash()
	await _snap("camp_ruined")

	PlayerRoster.adventures_completed = 1
	PlayerRoster.known_recipes = ["iron_sword", "hunter_bow", "reinforced_shield"]
	PlayerRoster.battles_fought = 20
	# Trigger the actual restoration reward so Wren shares the fire.
	PlayerRoster.check_milestones()
	await _snap("camp_restored")
	get_tree().quit()

func _snap(file_name: String):
	seed(12551)
	var stage := CampfireStage3D.new()
	stage.framing = "camp"
	add_child(stage)
	stage._time = 4.32
	# Let the outgoing stage leave the tree and settle the sitting pose.
	for i in 12:
		await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := "%s/%s.png" % [out_dir, file_name]
	var result := img.save_png(path)
	if result != OK:
		push_error("Could not save " + path)
	else:
		print("Saved %s with %d seated" % [path, stage._seated.size()])
	stage.queue_free()
