extends Node3D
class_name CampfireStage3D

## 3D night clearing shared by the main menu and the camp: a crackling
## low-poly campfire, log seats in a ring, and the party seated around
## it. Same contract as the old 2D stage: `hero_selected` when a seated
## hero is clicked (camp only), `refresh_hero` after loadout changes,
## `set_picking` while modals are open.

signal hero_selected(hero_index: int)

const Hearth = preload("res://scripts/camp/hearth.gd")
const NAMEPLATE_FONT = preload("res://art/fonts/Herculanum.ttf")

const GuildSite = preload("res://scripts/camp/guild_site.gd")
const Clearing = preload("res://scripts/camp/clearing.gd")
# Degrees from the distant trail. Leave the approach open until the last
# two seats are needed. Alternate the two sides to keep faces in view.
const SEAT_ANGLES := [-53, 55, -88, 89, -18, 19, -121, 123, -159, 159]
const SEAT_RING_RADIUS := 2.35
const LOG_TOP := 0.3

## Camp scene turns this on to let the player pick heroes.
@export var interactive := false
## "menu" frames the clearing wide; "camp" sits closer to the fire.
@export var framing := "menu"

const MENU_CAMERA := {"position": Vector3(-1.31, 2.17, 7.0), "look": Vector3(-1.53, 0.96, 0)}
const CAMP_CAMERA := {"position": Vector3(0, 2.4, 5.5), "look": Vector3(0, 0.78, 0)}

## When orbiting behind a seated hero, open up a little extra room below
## their feet. Release the correction as the player zooms in for a close-up.
class CampCamera extends OrbitCamera:
	var _scenery: Array[StandardMaterial3D] = []

	func fade_foreground(node: MeshInstance3D):
		var mat: StandardMaterial3D = node.get_active_material(0)
		mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
		_scenery.append(mat)

	func _refresh():
		super._refresh()
		var k := smoothstep(0.15, 1.35, absf(wrapf(yaw, -PI, PI)))
		k *= smoothstep(3.4, 5.6, distance) * smoothstep(0.3, 0.78, target.y)
		if k > 0.0:
			position += (position - target).normalized() * k * 0.89
			look_at(target - Vector3.UP * k * 0.64)
		update_foreground(target)

	func update_foreground(focus: Vector3):
		# Dissolve only foreground scenery. Keep the seats, party and flame
		# independent of the orbit angle and the user's zoom.
		var cutoff := maxf(0.25, position.distance_to(focus) - 2.1)
		for mat in _scenery:
			mat.distance_fade_min_distance = cutoff
			mat.distance_fade_max_distance = cutoff + 0.9

var camera: CampCamera
var _hearth: Hearth
var _time := randf() * 100.0

# hero_index -> {"seat_name": String, "rig": Node3D, "anchor": Vector3,
#   "plate": Label, "ring": MeshInstance3D, "phase": float}
var _seated := {}
var _plates_layer: CanvasLayer
var _picking_enabled := true
var _hovered := -1
var _was_pressed := false

func _ready():
	_setup_world()
	_build_history()
	_hearth = Hearth.new()
	add_child(_hearth)
	_hearth.build(PlayerRoster.fire_intensity())
	var seats := _seat_positions()
	var assignment := _resolve_seating()
	var occupied := {}
	for seat_name in assignment:
		occupied[seat_name] = seats[seat_name]
	Clearing.new().build(self, occupied)
	_seat_heroes(assignment, seats)
	apply_framing(framing)

func _camera_preset(which: String) -> Dictionary:
	var preset := CAMP_CAMERA if which == "camp" else MENU_CAMERA
	if _seated.size() < 7:
		return preset
	# Room for the nearest feet and the result line when the ring closes.
	var k := 0.50 if _seated.size() < 9 else 1.0
	var target := Vector3(0, 0.26, 0) if which == "camp" else Vector3(-1.5, 0.36, 0)
	var pos := Vector3(0, 3.78, 7.05) if which == "camp" else Vector3(-1.55, 3.22, 7.85)
	return {"position": preset.position.lerp(pos, k), "look": preset.look.lerp(target, k)}

## Points the camera at this scene's framing preset.
func apply_framing(which: String):
	framing = which
	var preset = _camera_preset(which)
	camera.position = preset.position
	camera.look_at(preset.look)
	# At camp the player may circle the fire: right-drag orbits, the
	# wheel zooms. The menu stays scripted.
	camera.enabled = which == "camp"
	if camera.enabled:
		camera.target = preset.look
		camera.orbit_button = MOUSE_BUTTON_RIGHT
		camera.adopt_current()
	else:
		camera.update_foreground(preset.look)

## Fade the sign in parallel with the entire move. The destination scene
## resumes input after the tween finishes and the camera is back in a tree.
func transition_to_camp(duration: float) -> Tween:
	camera.enabled = false
	var tween = create_tween().set_parallel(true)
	var end := _camera_preset("camp")
	tween.tween_property(camera, "position", end.position, duration) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var start_look = _camera_preset("menu").look
	tween.tween_method(
		func(k):
			var focus: Vector3 = start_look.lerp(end.look, k)
			camera.look_at(focus)
			camera.update_foreground(focus),
		0.0, 1.0, duration
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	return tween

func enter_camp():
	if interactive:
		return
	interactive = true
	apply_framing("camp")
	for index in _seated:
		_add_picker(index)

# --- Party ---------------------------------------------------------------

func _seat_positions() -> Dictionary:
	var out := {}
	for i in SEAT_ANGLES.size():
		var a := deg_to_rad(SEAT_ANGLES[i])
		var radius := SEAT_RING_RADIUS + 0.09 * sin(2.1 * i)
		out["Seat%d" % (i + 1)] = Vector3(sin(a), 0, -cos(a)) * radius
	return out

func _seat_heroes(assignment: Dictionary, positions: Dictionary):
	_plates_layer = CanvasLayer.new()
	add_child(_plates_layer)
	for seat_name in assignment:
		_spawn_seated(seat_name, positions[seat_name], assignment[seat_name])

## Rebuilds a hero's seated rig in place (e.g. after a loadout change).
func refresh_hero(hero_index: int):
	if not _seated.has(hero_index):
		return
	var record = _seated[hero_index]
	if is_instance_valid(record.rig):
		record.rig.queue_free()
	if is_instance_valid(record.plate):
		record.plate.queue_free()
	if is_instance_valid(record.ring):
		record.ring.queue_free()
	var seat_name: String = record.seat_name
	_spawn_seated(seat_name, _seat_positions()[seat_name], hero_index)

func _spawn_seated(seat_name: String, seat_pos: Vector3, hero_index: int):
	var template = PlayerRoster.heroes[hero_index]
	var rig = ActorFactory3D.build_hero(template.equipped,
		template.model_scene.resource_path if template.model_scene else "")
	add_child(rig)
	_hearth.reflect_on_helmet(rig)
	# Perched on the log, facing the fire.
	rig.position = seat_pos + Vector3(0, LOG_TOP - 0.06, 0)
	rig.rotation.y = atan2(-seat_pos.x, -seat_pos.z)

	_seated[hero_index] = {
		"seat_name": seat_name, "rig": rig,
		"anchor": rig.position + Vector3(0, 0.75, 0),
		"plate": null, "ring": null,
		"phase": randf() * 100.0,
	}
	if interactive:
		_add_picker(hero_index)

func _add_picker(index: int):
	var record = _seated[index]
	record.plate = _make_nameplate(PlayerRoster.heroes[index].hero_name)
	_plates_layer.add_child(record.plate)
	record.ring = _make_hover_ring()
	add_child(record.ring)
	var pos: Vector3 = record.rig.position
	record.ring.position = Vector3(pos.x, 0.02, pos.z)

func _make_nameplate(text: String) -> Label:
	var plate := Label.new()
	plate.text = text
	plate.add_theme_font_override("font", NAMEPLATE_FONT)
	plate.add_theme_font_size_override("font_size", 30)
	plate.add_theme_color_override("font_color", Color(0.95, 0.88, 0.6))
	plate.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	plate.add_theme_constant_override("outline_size", 8)
	plate.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	plate.size = Vector2(260, 40)
	plate.visible = false
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return plate

func _make_hover_ring() -> MeshInstance3D:
	var ring := TorusMesh.new()
	ring.inner_radius = 0.42
	ring.outer_radius = 0.5
	ring.rings = 24
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.8, 0.35)
	mat.emission_enabled = true
	mat.emission = Color(0.95, 0.75, 0.3)
	mat.emission_energy_multiplier = 1.4
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var mesh := MeshInstance3D.new()
	mesh.mesh = ring
	mesh.material_override = mat
	mesh.visible = false
	return mesh

# --- Hover & pick --------------------------------------------------------

func _process(delta):
	_time += delta
	_hearth.animate(_time)
	for record in _seated.values():
		if is_instance_valid(record.rig):
			record.rig.pose_sit(_time + record.phase)

	if not interactive or not _picking_enabled:
		return

	var mouse = get_viewport().get_mouse_position()
	var hovered := -1 if get_viewport().gui_get_hovered_control() is BaseButton else _hit_test(mouse)
	if hovered != _hovered:
		_set_hover(_hovered, false)
		_set_hover(hovered, true)
		_hovered = hovered
	if _hovered != -1:
		_position_plate(_hovered)

	var pressed = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	if pressed and not _was_pressed and hovered != -1:
		hero_selected.emit(hovered)
	_was_pressed = pressed

## Screen-space picking: nearest seated hero whose projected anchor is
## within reach of the cursor.
func _hit_test(mouse: Vector2) -> int:
	var best := -1
	var best_dist := INF
	for hero_index in _seated:
		var record = _seated[hero_index]
		if camera.is_position_behind(record.anchor):
			continue
		var screen = camera.unproject_position(record.anchor)
		var d = (screen - mouse).length()
		if d < 85.0 and d < best_dist:
			best_dist = d
			best = hero_index
	return best

func _set_hover(hero_index: int, on: bool):
	if hero_index == -1 or not _seated.has(hero_index):
		return
	var record = _seated[hero_index]
	if is_instance_valid(record.plate):
		record.plate.visible = on
	if is_instance_valid(record.ring):
		record.ring.visible = on

func _position_plate(hero_index: int):
	var record = _seated[hero_index]
	if not is_instance_valid(record.plate):
		return
	var screen = camera.unproject_position(record.anchor + Vector3(0, 0.55, 0))
	record.plate.position = screen - Vector2(130, 20)

func set_picking(enabled):
	_picking_enabled = enabled
	if not enabled:
		clear_hover()

func clear_hover():
	_set_hover(_hovered, false)
	_hovered = -1

func _resolve_seating() -> Dictionary:
	var seat_names := _seat_positions().keys()

	if PlayerRoster.keep_seating:
		PlayerRoster.keep_seating = false
		if _seating_valid(PlayerRoster.saved_seating, seat_names):
			return PlayerRoster.saved_seating

	# Fill from the back first. Larger groups can swap places within
	# the occupied arc, but a lone recruit always faces the player.
	seat_names.resize(mini(PlayerRoster.heroes.size(), seat_names.size()))
	if seat_names.size() > 2:
		seat_names.shuffle()
	var assignment := {}
	for i in mini(PlayerRoster.heroes.size(), seat_names.size()):
		assignment[seat_names[i]] = i
	PlayerRoster.saved_seating = assignment
	return assignment

func _seating_valid(assignment, seat_names) -> bool:
	if assignment.size() != mini(PlayerRoster.heroes.size(), seat_names.size()):
		return false
	for seat_name in assignment:
		if not seat_names.has(seat_name):
			return false
	return true

## Environmental storytelling: the clearing carries the previous
## guild's ruin, and rebuilds itself as this one earns it. Nothing is
## narrated — the player just sees it.
func _build_history():
	GuildSite.new().build(self, PlayerRoster.adventures_completed >= 1)

	# The forge's anvil returns once the guild has knowledge worth
	# hammering into shape.
	if PlayerRoster.known_recipes.size() >= 3:
		var forge := Node3D.new()
		forge.position = Vector3(3.89, 0, -1.47)
		forge.rotation.y = -0.5
		add_child(forge)
		var stump := CylinderMesh.new()
		stump.top_radius = 0.24
		stump.bottom_radius = 0.28
		stump.height = 0.42
		stump.radial_segments = 8
		_prop(forge, stump, Color("4a3524"), Vector3(0, 0.21, 0))
		var anvil := _prop(forge, BoxMesh.new(), Color("3a3d44"), Vector3(0, 0.5, 0))
		anvil.mesh.size = Vector3(0.5, 0.16, 0.2)
		var horn := _prop(forge, BoxMesh.new(), Color("32353b"), Vector3(0.3, 0.5, 0))
		horn.mesh.size = Vector3(0.16, 0.1, 0.12)

	# A training dummy, once the guild has seen real fighting.
	if PlayerRoster.battles_fought >= 15:
		var dummy := Node3D.new()
		dummy.position = Vector3(-3.65, 0, 2.84)
		dummy.rotation.y = 0.9
		add_child(dummy)
		var post := CylinderMesh.new()
		post.top_radius = 0.05
		post.bottom_radius = 0.06
		post.height = 1.3
		_prop(dummy, post, Color("4a3524"), Vector3(0, 0.65, 0))
		var arms := _prop(dummy, BoxMesh.new(), Color("4a3524"), Vector3(0, 1.0, 0))
		arms.mesh.size = Vector3(0.9, 0.07, 0.07)
		var head := SphereMesh.new()
		head.radius = 0.13
		head.height = 0.26
		head.radial_segments = 8
		head.rings = 4
		_prop(dummy, head, Color("b9a05e"), Vector3(0, 1.4, 0))

func _prop(parent: Node3D, mesh: Mesh, color: Color, pos: Vector3) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 1.0
	instance.material_override = mat
	camera.fade_foreground(instance)
	instance.position = pos
	parent.add_child(instance)
	return instance

func _setup_world():
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("384e6d")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("8298c4")
	env.ambient_light_energy = 0.34
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	# Cold moonlight against the warm fire.
	var moon := DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-37, 146, 0)
	moon.light_color = Color(0.55, 0.65, 0.9)
	moon.light_energy = 0.53
	add_child(moon)

	camera = CampCamera.new()
	camera.fov = 38
	add_child(camera)
	_falloff()

# Hold the outer tree line in shadow. The layer travels with the stage,
# below both sets of controls and the nameplates.
func _falloff():
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.45, 0.72, 1.0])
	ramp.colors = PackedColorArray([Color("04091a00"), Color("04091a00"),
		Color("04091a24"), Color("04091a80")])
	var mask := GradientTexture2D.new()
	mask.width = 128
	mask.height = 128
	mask.gradient = ramp
	mask.fill = GradientTexture2D.FILL_RADIAL
	mask.fill_from = Vector2(0.5, 0.5)
	mask.fill_to = Vector2.ONE
	var layer := CanvasLayer.new()
	layer.layer = 0
	add_child(layer)
	var rect := TextureRect.new()
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	rect.texture = mask
	layer.add_child(rect)
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
