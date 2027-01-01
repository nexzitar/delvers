extends RefCounted

## All positions derive from the finished arena. This owns a visual random
## stream, never the encounter or reward generator.
const Batch = preload("res://scripts/camp/camp_mesh.gd")
const Hearth = preload("res://scripts/camp/hearth.gd")
const Cutaway = preload("res://scripts/theater3d/cutaway.gdshader")
const UP := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK

class WallDetail extends "res://scripts/camp/camp_mesh.gd":
	# World-space anchor for folding each ornament with its own wall.
	func anchor(p: Vector3, emission := 0.0):
		_surface.set_uv(Vector2(p.x, p.z))
		_surface.set_uv2(Vector2(p.y, emission))

var _random := RandomNumberGenerator.new()
var _floor := Batch.new()
var _shade := Batch.new()
var _edge := WallDetail.new()
var _palette: String
var _lamps: Array[Vector3] = []
var _lights: Array[OmniLight3D] = []
var _halos: Array[MeshInstance3D] = []
var _last := Vector3.INF
var _color: Color
var _stone: Color
var _detail: ShaderMaterial
var _rim: OmniLight3D
var _key: OmniLight3D

func build(stage: Node3D, arena, blocked: Dictionary, theme: String):
	_random.seed = 20973 + arena.width * 311 + arena.height
	_palette = theme
	_stone = {"forest": Color("53594e"), "nest": Color("534758"),
		"workshop": Color("434653")}.get(theme, Color("53594e"))
	_color = {"forest": Color("ffad4c"), "nest": Color("7de8ff"),
		"workshop": Color("ff772f")}.get(theme, Color("ffad4c"))
	var edges := 0
	for x in arena.width:
		for y in arena.height:
			var tile := Vector2i(x, y)
			if blocked.has(tile):
				continue
			var p: Vector3 = stage.world_at((Vector2(tile) + Vector2.ONE * 0.5) * arena.tile_size)
			# The small risers at the foot of a ramp have a minimum thickness.
			if p.y > 0.011:
				p.y = maxf(0.05, p.y)
			_pave(p + UP * 0.007, tile)
			for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				if not blocked.has(tile + d):
					continue
				var out := -Vector3(d.x, 0, d.y)
				var tangent := UP.cross(out)
				var root := p - out * 0.5
				var anchor: Vector3 = stage.world_at((Vector2(tile + d) + Vector2.ONE * 0.5) * arena.tile_size)
				_edge.anchor(anchor)
				_shade.shade(root + UP * 0.012, tangent * 1.13, out * 0.92, 0.85)
				var phase: int = tile.x if d.x == 0 else tile.y
				_border(root, out, tangent, anchor, posmod(phase, 6))
				edges += 1
	_floor.build(stage, "Causeway", false, true)
	if edges > 0:
		_shade.build_shadows(stage)
		_detail = ShaderMaterial.new()
		_detail.shader = Cutaway
		_detail.set_shader_parameter("ornament", true)
		var detail := _edge.build(stage, "Border")
		detail.material_override = _detail
	# Only the nearest sconces need a live light. Pool them for the walk.
	for i in mini(3, _lamps.size()):
		var light := _light(stage, _color, 4.2, 1.45)
		_lights.append(light)
		_halos.append(Hearth.halo(stage, Vector3.ZERO, 1.55, Color(_color, 0.48)))
	_key = _light(stage, Color("fed6a3") if theme == "forest" else Color("e2e6ff"), 9.5, 1.45)
	_rim = _light(stage, Color("7ecbff") if theme != "nest" else Color("c294ff"), 8.0, 1.36)

func _light(stage: Node3D, tint: Color, reach: float, energy: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.light_color = tint
	light.light_energy = energy
	light.omni_range = reach
	light.omni_attenuation = 1.1
	light.light_specular = 0.3
	stage.add_child(light)
	return light

func follow(center: Vector3, eye: Vector3, seconds: float):
	var view := Vector3(eye.x - center.x, 0.0, eye.z - center.z).normalized()
	if _detail:
		_detail.set_shader_parameter("focus", center)
		_detail.set_shader_parameter("view_axis", view)
		_detail.set_shader_parameter("drive", fmod(seconds * 0.61, TAU))
	_key.position = center + view * 1.2 + UP * 2.8 - X * 0.9
	_rim.position = center - view * 3.0 + UP * 2.45 + X * 0.85
	if _last.distance_squared_to(center) > 1.0:
		_last = center
		_lamps.sort_custom(func(a, b): return a.distance_squared_to(center) < b.distance_squared_to(center))
	for i in _lights.size():
		var p := _lamps[i]
		var front := view.dot(p - center)
		var fade := 1.0 - smoothstep(-0.55, 0.95, front)
		var shimmer := 1.0 + 0.073 * sin(seconds * 7.4 + p.x) + 0.049 * sin(seconds * 17.3 + p.z)
		var attenuation := 1.0 - smoothstep(5.0, 9.5, p.distance_to(center))
		_lights[i].position = p + UP * 0.06
		_lights[i].light_energy = 2.25 * fade * shimmer * attenuation
		_halos[i].position = p
		_halos[i].visible = fade > 0.5
		_halos[i].scale = Vector3.ONE * maxf(0.001, fade * attenuation * shimmer)

func _r(a: float, b: float) -> float:
	return _random.randf_range(a, b)

func _pave(p: Vector3, tile: Vector2i):
	var tone := _stone * (_r(0.90, 1.09) + 0.06 * sin(tile.x * 0.83 + tile.y * 0.91))
	if _palette == "forest" and _random.randf() < 0.23:
		tone = tone.lerp(Color("546031"), 0.54)
	if _palette == "workshop":
		var metal := Color("967049")
		for side in [-1.0, 1.0]:
			var bolt: Vector3 = p + (X * 0.36 + Z * 0.36) * side + UP * 0.008
			_floor.pole(bolt, bolt + UP * 0.011, 0.038, 0.032, metal, 6)
		if tile.y % 4 == 1:
			tone *= 0.75
			for i in range(-2, 3):
				var slot := p + X * (0.154 * i) + UP * 0.011
				var a := slot - Z * 0.295
				var b := slot + Z * 0.295
				_floor.quad(a, b, b + X * 0.058, a + X * 0.058, Color("1c1e28"), UP)
	var outline := PackedVector3Array()
	for i in 4:
		var radial := [X, Z, -X, -Z][i] as Vector3
		var across := radial.cross(UP)
		var half := 0.492 if _palette == "workshop" else _r(0.481, 0.5)
		var chip := _r(0.07, 0.28) if _palette != "workshop" else 0.061
		outline.append(radial * half - across * (half - chip))
		outline.append(radial * half + across * (half - (chip if _palette == "workshop" else _r(0.045, 0.145))))
	var top := p + UP * _r(0.001, 0.007)
	for i in 8:
		var a := outline[i]
		var b := outline[(i + 1) % 8]
		_floor.tri(top, p + a * 0.943, p + b * 0.943, tone * _r(0.97, 1.03), UP)
		_floor.quad(p + a * 0.943, p + b * 0.943, p + b - UP * 0.006, p + a - UP * 0.006,
			tone * (1.14 if (a + b).x < -0.3 else 0.76), UP)
	# Small fissures stop short of the far edge.
	if _random.randf() < 0.21 and _palette != "workshop":
		var start := outline[_random.randi_range(0, 7)]
		var mid := start * 0.57 + X * _r(-0.13, 0.13)
		var v := (start - mid).cross(UP).normalized() * 0.017
		var h := p + UP * 0.009
		_floor.tri(h + start, h + mid + v, h + mid - v, tone * 0.56, UP)
		_floor.tri(h + mid + v, h + mid - v, h + mid * 0.32 + Z * 0.09, tone * 0.55, UP)
	if _palette == "forest" and _random.randf() < 0.32:
		for j in _random.randi_range(1, 4):
			var stem := p + Vector3(_r(-0.38, 0.38), 0.013, _r(-0.38, 0.38))
			var tip := X.rotated(UP, _r(0, TAU)) * _r(0.07, 0.21)
			var w := tip.cross(UP) * 0.32
			var leaf: Color = [Color("b86931"), Color("918039"), Color("cf9036")][j % 3]
			_floor.quad(stem, stem + 0.5 * tip + w, stem + tip + UP * 0.016,
				stem + 0.32 * tip - w, leaf, UP)

func _border(p: Vector3, n: Vector3, t: Vector3, anchor: Vector3, phase: int):
	if _palette == "forest":
		_wood(p, n, t)
	elif _palette == "nest":
		_nest(p, n, t, anchor, phase == 2)
	elif _palette == "workshop":
		_foundry(p, n, t, anchor, phase)
	if phase == 2 and _palette == "forest":
		_lantern(p + n * 0.24 + UP * 1.3, n, t, anchor)
	for i in _random.randi_range(1, 3):
		var size := _r(0.037, 0.17)
		_edge.stone(p + n * _r(0.1, 0.46) + t * _r(-0.47, 0.47),
			Vector3(1, 0.88, 1.21) * size, _stone * _r(0.68, 1.36), _r(0.0, 3.1))

func _lantern(p: Vector3, n: Vector3, t: Vector3, anchor: Vector3):
	var bronze := Color("a46c36")
	var iron := Color("35242b")
	_edge.pole(p - n * 0.34, p, 0.1, 0.07, iron, 5)
	for h in [-1, 1]:
		_edge.pole(p + UP * 0.15 * h, p + UP * 0.26 * h, 0.19, 0.07, bronze, 6)
		_edge.pole(p + t * h * 0.125, p + t * h * 0.125 + UP * 0.18, 0.015, 0.018, iron, 4)
	_edge.anchor(anchor, 1.9)
	_edge.pole(p - UP * 0.16, p + UP * 0.16, 0.119, 0.14, Color("ffbc51"), 6)
	_edge.anchor(anchor)
	_lamps.append(p + n * 0.2)

func _wood(p: Vector3, n: Vector3, t: Vector3):
	var moss := Color("52723e")
	# Broken mats of moss and hanging, forked vines.
	var crown := p + UP * 1.95 - n * 0.14
	for j in 3:
		_edge.stone(crown + t * (j - 1) * 0.34 + UP * _r(-0.09, 0.04),
			Vector3(_r(0.28, 0.47), _r(0.18, 0.4), _r(0.31, 0.49)), moss * _r(0.69, 1.07), _r(0, PI))
	var a := crown + n * 0.29 + t * _r(-0.49, 0.49)
	for j in _random.randi_range(2, 9):
		var b := a - UP * 0.128 + t * _r(-0.082, 0.077)
		_edge.pole(a, b, 0.023, 0.014, Color("454221"), 4, Color.TRANSPARENT, false)
		var side := t * (0.12 if j % 2 == 0 else -0.12)
		_edge.quad(a, a + side, b + side * 1.34 - UP * 0.051, b + n * 0.021, moss * _r(0.81, 1.62), n)
		a = b
	var base := p + n * 0.18 + t * _r(-0.36, 0.39)
	# Roots drape the lowest courses and reach out into the path.
	if _random.randf() < 0.155:
		var fork := base + UP * 0.29
		_edge.pole(fork, fork + UP * 0.97 - n * 0.29, 0.135, 0.18, Color("533329"), 6)
		for sign_x in [-1, 1]:
			var knee: Vector3 = base + t * 0.32 * sign_x + n * 0.23 + UP * 0.058
			_edge.pole(fork, knee, 0.11, 0.061, Color("644730"), 6)
			_edge.pole(knee, knee + n * 0.35 + t * 0.25 * sign_x - UP * 0.05, 0.065, 0.006, Color("673e2e"), 5)
	for j in 11:
		var axis := n.rotated(UP, _r(-1.9, 1.9))
		var tip := base + axis * _r(0.14, 0.52) + UP * _r(0.11, 0.57)
		var knee := base.lerp(tip, 0.56) + UP * 0.085
		var side := axis.cross(UP) * _r(0.025, 0.074)
		var tint := Color("709544") * _r(0.65, 1.27)
		_edge.tri(base, knee - side, tip, tint.darkened(0.24), UP)
		_edge.tri(base, knee + side, tip, tint, UP)

func ground_actor(rig: Node3D):
	var contact := Batch.new()
	var p := UP * 0.023
	contact.shade(p, X * 0.53, Z * 0.44, 0.62)
	contact.shade(p + UP * 0.001 + Z * 0.1, X * 0.29, Z * 0.35, 0.54)
	contact.build_shadows(rig)

func _nest(p: Vector3, n: Vector3, t: Vector3, anchor: Vector3, beacon: bool):
	var base := p + n * 0.15
	var shell := Color("9088a7")
	var crag := Color("493553")
	_edge.stone(p + UP * 1.86 - n * 0.19, Vector3(0.64, _r(0.28, 0.84), 0.61), crag, p.x)
	_edge.stone(base, Vector3(0.42, _r(0.22, 0.61), 0.32), crag, p.z)
	if beacon:
		# Fan of quartz, with a blue core, purple stems and broken tips.
		for i in 5:
			var a := base + t * (i - 2) * 0.13 + n * _r(0.05, 0.25)
			var end := a + t * (i - 2) * 0.15 + n * 0.08 + UP * (1.58 - 0.42 * absi(i - 2) + _r(-0.15, 0.14))
			var radius := 0.126 if i != 2 else 0.17
			_edge.anchor(anchor, 0.18)
			_edge.pole(a, a.lerp(end, 0.57), radius * 0.69, radius, Color("73559a"), 5)
			_edge.anchor(anchor, 0.79)
			_edge.pole(a.lerp(end, 0.57), end, radius, radius * 0.76, Color("368dbd"), 5)
			_edge.anchor(anchor, 1.25)
			_edge.pole(end, end + (end - a).normalized() * 0.28, radius * 0.76, 0.0, Color("8fe7ff"), 5)
		_lamps.append(base + UP * 1.28 + n * 0.55)
	elif _random.randf() < 0.27:
		for i in 3:
			var size := _r(0.1, 0.18)
			var egg := base + t * (i - 1) * 0.22 + n * _r(0.18, 0.31)
			_edge.stone(egg, Vector3(1.0, 1.73, 1.0) * size, shell, p.z + i)
			_edge.pole(egg + UP * size, egg + UP * (size + 0.022), size, size, Color("51305a"), 6)
	else:
		# Six radii, three sagging spans on each side of the hub.
		var hub := base + UP * _r(0.68, 1.33) + n * 0.125
		var silk := Color("a8a6bf")
		_edge.anchor(anchor, 0.15)
		var prev := Vector3.ZERO
		var start := Vector3.ZERO
		for j in 8:
			var angle := j * TAU / 7.0 + 0.22
			var spoke := base + t * cos(angle) * 0.66 + UP * (1.12 + sin(angle) * 0.93)
			if j == 0:
				start = spoke
			if j == 7:
				spoke = start
			else:
				_edge.pole(hub, spoke, 0.009, 0.016, silk, 3, Color.TRANSPARENT, false)
			if j > 0:
				for k in [0.25, 0.49, 0.78]:
					var a := hub.lerp(prev, k)
					var b := hub.lerp(spoke, k)
					var sag := a.lerp(b, 0.5).lerp(hub, 0.13) - UP * 0.03
					_edge.pole(a, sag, 0.008, 0.007, silk, 3, Color.TRANSPARENT, false)
					_edge.pole(b, sag, 0.008, 0.007, silk, 3, Color.TRANSPARENT, false)
			prev = spoke
	_edge.anchor(anchor)

func _foundry(p: Vector3, n: Vector3, t: Vector3, anchor: Vector3, phase: int):
	var copper := Color("8c5143")
	var brass := Color("b58451")
	var iron := Color("36323c")
	# Long wall runs share a pitch and are clamped at the tile seams.
	for h in [0.26, 1.68]:
		var pipe: Vector3 = p + UP * h + n * 0.105
		_edge.pole(pipe - t * 0.51, pipe + t * 0.51, 0.091, 0.091, copper, 8)
		_edge.pole(pipe - t * 0.51, pipe - t * 0.433, 0.124, 0.124, brass, 8)
	var hub := p + UP * 0.97 + n * 0.13
	if phase == 2:
		# A bed of hot coals behind the iron slats.
		_edge.pole(hub - n * 0.25, hub, 0.52, 0.49, iron, 8)
		_edge.pole(hub, hub + n * 0.04, 0.464, 0.447, copper, 8)
		_edge.anchor(anchor, 1.7)
		_edge.pole(hub + n * 0.04, hub + n * 0.056, 0.363, 0.358, Color("ff6616"), 8)
		_edge.anchor(anchor)
		for j in range(-2, 3):
			var bar := hub + UP * (j * 0.132) + n * 0.094
			var span := t * (0.38 - absf(j) * 0.039)
			_edge.pole(bar - span, bar + span, 0.039, 0.039, iron, 5)
		_lamps.append(hub + n * 0.49)
	elif phase == 4 or phase == 0:
		_edge.pole(hub - n * 0.21, hub + n * 0.16, 0.114, 0.085, iron, 8, brass)
		# Negative emission encodes a cardinal shaft axis in the trim shader.
		var axis := 1.0 if n.x > 0.5 else 2.0 if n.x < -0.5 else 3.0 if n.z > 0.5 else 4.0
		_edge.anchor(anchor, -axis)
		for i in 12:
			var a := TAU * i / 12
			var spoke := t * cos(a) + UP * sin(a)
			var next := t * cos(a + TAU / 12) + UP * sin(a + TAU / 12)
			var end := hub + spoke * 0.441
			_edge.pole(end, hub + next * 0.441, 0.059, 0.059, copper, 6)
			if i % 2 == 0:
				_edge.pole(hub, end, 0.048, 0.035, brass, 5)
			_edge.pole(end, end + spoke * 0.122, 0.082, 0.073, brass, 4)
		_edge.anchor(anchor)
	else:
		_edge.pole(hub - UP * 0.61, hub + UP * 0.62, 0.077, 0.077, iron, 7)
		for offset in [-0.49, 0.49]:
			var band: Vector3 = hub + UP * offset
			_edge.pole(band, band + UP * 0.099, 0.111, 0.111, brass, 6)
