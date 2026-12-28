extends RefCounted

## A small stage inside a much deeper ring of trees. Use a private seed:
## decorating the camp must never consume a combat or loot roll.
const Batch = preload("res://scripts/camp/camp_mesh.gd")
var _rng := RandomNumberGenerator.new()
var _earth := Batch.new()
var _shade := Batch.new()
var _wood := Batch.new()

func build(parent: Node3D, seats: Dictionary):
	_rng.seed = 7919
	_soil()
	_undergrowth()
	_treeline()
	parent.camera.fade_foreground(_wood.build(parent, "Undergrowth", false, true))
	_wood = Batch.new()
	for k in seats:
		_seat(seats[k], k.trim_prefix("Seat").to_int())
	_earth.build(parent, "Clearing")
	_wood.build(parent, "Deadwood", false, true)
	_shade.build_shadows(parent)
	_forest(parent)

func _radial(a: float) -> Vector3:
	return Vector3(sin(a), 0, cos(a))

func _seat(p: Vector3, index: int):
	var outward := p.normalized()
	var side := outward.cross(Vector3.UP)
	var length := 0.48 + 0.068 * sin(index * 3.7)
	var a := p + side * length + Vector3.UP * 0.15
	var b := p - side * length + Vector3.UP * 0.145
	var bark := Color("573b30").lightened(0.024 * (index % 3))
	_wood.pole(a, b, 0.158, 0.144, bark, 9, Color("b27b49"))
	# Two cut faces with offset growth rings, a snapped branch and split bark.
	for end in [a, b]:
		var d := side if end == a else -side
		_wood.pole(end, end + d * 0.004, 0.109, 0.108, Color("73452f"), 9)
		_wood.pole(end, end + d * 0.006, 0.083, 0.082, Color("b77b46"), 8)
		_wood.pole(end, end + d * 0.009, 0.04, 0.037, bark, 6)
	var stub := a.lerp(b, 0.18 if index % 2 else 0.83)
	_wood.pole(stub, stub + outward * 0.17 + Vector3.UP * 0.16, 0.07, 0.036, bark, 6, Color("aa7146"))
	for i in 6:
		var normal := outward * cos(i * 0.64) + Vector3.UP * sin(i * 0.64)
		var start := a.lerp(b, _rng.randf_range(0.0, 0.48))
		_wood.pole(start + normal * 0.148, a.lerp(b, _rng.randf_range(0.55, 1)) + normal * 0.14,
			0.012, 0.007, Color("352129"), 4)
	_shade.shade(p + outward * 0.64, side * 0.75, outward * 1.56, 0.55)
	_shade.shade(p + outward * 0.14, side * 0.92, outward * 0.71)
	_shade.shade(p, side * 0.76, outward * 0.32, 0.96)

func _soil():
	# A worn path enters from the near edge. Keep the floor level so feet,
	# stones and pick rings keep contact from any camera angle.
	var rings := 16
	var sides := 52
	var previous := PackedVector3Array()
	for j in range(1, rings + 1):
		var ring := PackedVector3Array()
		for i in sides:
			var r := j * 0.62 + _rng.randf_range(-0.18, 0.18)
			var a := (i + 0.49 * (j % 2) + _rng.randf_range(-0.34, 0.34)) * TAU / sides
			ring.append(_radial(a) * r)
		for i in sides:
			var next := (i + 1) % sides
			var p := ring[i]
			var track := absf(p.x - sin(p.z * 1.4) * 0.38) < 0.85 and p.z > 0
			var grass := smoothstep(2.6, 4.4, p.length()) * (0.31 if track else 1.0)
			var tint := Color("544032").lerp(Color("223936"), grass)
			tint = tint.darkened(0.28 * smoothstep(1.1, 5.0, p.length()))
			if j == 1:
				_earth.tri(Vector3.ZERO, p, ring[next], Color("3b3031"), Vector3.UP)
			else:
				_earth.tri(previous[i], previous[next], p, tint * _rng.randf_range(0.95, 1.04), Vector3.UP)
				_earth.tri(p, previous[next], ring[next], tint * _rng.randf_range(0.96, 1.04), Vector3.UP)
		previous = ring
	# Continue below the trees. The player can look down from the full
	# orbit distance and still see earth beyond the edge of the clearing.
	for i in sides:
		var a := previous[i]
		var b := previous[(i + 1) % sides]
		_earth.quad(a, b, b * 3.0, a * 3.0, Color("112128"), Vector3.UP)
	_shade.shade(Vector3.ZERO, Vector3.RIGHT * 1.32, Vector3.BACK * 1.32, 0.98)
	_shade.shade(Vector3.ZERO, Vector3.RIGHT * 0.94, Vector3.BACK * 0.94, 0.82)

func _undergrowth():
	for i in 660:
		var a := _rng.randf() * TAU
		var r := _rng.randf_range(0.83, 6.7)
		var p := _radial(a) * r
		var size := _rng.randf_range(0.016, 0.074)
		if i % 4 == 0:
			if r > 3.2 and i % 12 == 0:
				size *= 2.75
			_earth.stone(p, Vector3(size, size * 0.52, size * 0.77),
				Color("605958").darkened(_rng.randf_range(0, 0.47)), a)
		elif i % 11 == 0 and r > 2.7:
			_wood.pole(p, p + _radial(a + 1) * size * 4, size * 0.25, size * 0.15, Color("54392c"), 5)
		else:
			var side := _radial(i * 2.4) * size
			var q := p + Vector3.UP * 0.007
			var across := side.cross(Vector3.UP) * 0.38
			var tint: Color = [Color("453739"), Color("755036"), Color("685636"), Color("614632")][i % 4]
			_earth.tri(q - side, q + side, q + across, tint, Vector3.UP)
	for i in 385:
		var p := _radial(_rng.randf() * TAU) * _rng.randf_range(2.68, 7.9)
		if p.z > 0 and absf(p.x) < 1.08:
			continue
		var h := _rng.randf_range(0.1, 0.43) * smoothstep(2.1, 4.6, p.length())
		for j in 8:
			var a := _rng.randf() * TAU
			var leaf := _radial(a)
			var end := p + (leaf * _rng.randf_range(0.23, 1.25) + Vector3.UP * _rng.randf_range(0.53, 1.32)) * h
			var side := leaf.cross(Vector3.UP) * h * 0.18
			var bend := p.lerp(end, 0.45) + Vector3.UP * h * 0.18
			var tint: Color = [Color("62734a"), Color("394937"), Color("727441")][j % 3]
			_wood.tri(p, bend + side, end, tint, Vector3.UP + leaf)
			_wood.tri(p, bend - side, end, tint.darkened(0.17), Vector3.UP + leaf)

func _forest(parent: Node3D):
	# Increasingly blue silhouettes beyond the reach of the fire. The back
	# two ridges are low enough to reveal the sky down the trail.
	# The far peaks sit outside the orbit. They never need a foreground
	# fade, so let the depth buffer reject covered pixels on those ridges.
	var near_trees := Batch.new()
	var far_trees := Batch.new()
	for layer in 4:
		var horizon := near_trees if layer < 2 else far_trees
		var n: int = [38, 69, 97, 144][layer]
		var ink: Color = [Color("0a1420"), Color("112338"), Color("1c354b"), Color("304764")][layer]
		var radius: float = [8.4, 12.5, 18.0, 26.0][layer]
		for i in n:
			var a := TAU * (i + _rng.randf_range(-0.36, 0.36)) / n
			var gap := smoothstep(0, 0.68, absf(sin(a - 0.21)))
			var p := _radial(a) * (radius + _rng.randf_range(-0.36, 1.8))
			var height := _rng.randf_range(5.4, 10.2) * (0.43 + 0.74 * gap)
			if layer == 0 and (gap < 0.43 or i % 5 == 2):
				continue
			var tint := ink.lightened(_rng.randf_range(0, 0.021))
			if layer < 2:
				horizon.pole(p - Vector3.UP * 0.12, p + Vector3.UP * height, 0.15, 0.038, tint.darkened(0.24), 4, Color.TRANSPARENT, false)
			var base := _rng.randf_range(0.12, 0.35) if layer < 2 else 0.03
			for j in 4:
				var width := (1.0 - j * 0.185) * _rng.randf_range(0.82, 1.3) * height * 0.184
				var foot := p + Vector3.UP * height * (base + j * (1 - base) * 0.20)
				var apex := foot + Vector3.UP * height * (0.32 if j < 3 else 0.4 * (1 - base))
				_boughs(horizon, foot, apex, width, tint.darkened(0.1 * j), 12 if layer < 2 else 6)
			if layer == 0:
				var size := Vector3(1.6, _rng.randf_range(0.33, 1.1), 1.2)
				horizon.stone(p, size, Color("07131e"), a)
		# Mountain sides fill the gaps below the tree roots.
		var ridge := PackedVector3Array()
		for i in 42:
			var a := TAU * i / 42.0
			var h := (0.7 + 0.41 * sin(5 * a + layer) + _rng.randf_range(0, 0.56)) * (0.55 + 0.51 * layer)
			ridge.append(_radial(a) * (radius + 1.5) + Vector3.UP * h)
		for i in ridge.size():
			var a := ridge[i]
			var b := ridge[(i + 1) % ridge.size()]
			horizon.quad(a, b, b - Vector3.UP * 12.0, a - Vector3.UP * 12.0, ink.darkened(0.06), -a)
	parent.camera.fade_foreground(near_trees.build(parent, "Timberline", true, true))
	far_trees.build(parent, "Ridges", true)

func _treeline():
	# Large roots, leaning trunks and low saplings between the clearing
	# and the unlit distance. Keep an opening down the far path.
	for i in 31:
		var a := i * TAU / 31.0 + _rng.randf_range(-0.08, 0.08)
		var dir := _radial(a)
		var p := dir * _rng.randf_range(6.2, 8.3)
		var radius := _rng.randf_range(0.095, 0.32)
		var bark := Color("292431").lightened(_rng.randf_range(0, 0.05))
		if absf(dir.x) < 0.33:
			continue
		var offset := _radial(i * 1.52) * _rng.randf_range(0.1, 0.6)
		var end := p + Vector3.UP * 5.8 + offset
		_wood.pole(p, end, radius, radius * 0.56, bark, 8, Color.TRANSPARENT, false)
		for j in 6:
			var toe := p + _radial(a + j) * radius * _rng.randf_range(1.7, 4.4)
			_wood.pole(p + Vector3.UP * radius * 1.55, toe, radius * 0.73, 0.026, bark, 4, Color.TRANSPARENT, false)
			var joint := p.lerp(end, 0.26 + 0.11 * j)
			var branch := joint + _radial(i * 1.8 + j * 2.4) * (0.5 + 0.12 * j) + Vector3.UP * 0.32
			_wood.pole(joint, branch, 0.074, 0.009, bark, 5)
			_wood.pole(joint.lerp(branch, 0.6), branch + Vector3.UP * 0.42, 0.032, 0.008, bark, 4, Color.TRANSPARENT, false)
		_shade.shade(p, Vector3.RIGHT * 1.8, Vector3.BACK * 1.6)
	for i in 68:
		var a := _rng.randf() * TAU
		var p := _radial(a) * _rng.randf_range(5.8, 8.9)
		var h := _rng.randf_range(0.51, 2.7)
		var tint := Color("153134").lightened(_rng.randf_range(0, 0.046))
		if absf(p.x) < 1.37:
			continue
		_wood.pole(p, p + Vector3.UP * h, h * 0.042, 0.012, Color("201621"), 4, Color.TRANSPARENT, false)
		for j in 3:
			var foot := p + Vector3.UP * h * (0.17 + j * 0.215)
			_boughs(_wood, foot, foot + Vector3.UP * h * 0.45, h * (0.32 - j * 0.071), tint)
	for i in 37:
		var a := _rng.randf() * TAU
		var p := _radial(a) * _rng.randf_range(4.6, 6.8)
		var size := _rng.randf_range(0.22, 0.83)
		if absf(p.x) < 1.18:
			continue
		_earth.stone(p, Vector3(1, 0.77, 0.89) * size, Color("323a45"), a)
		_shade.shade(p, Vector3.RIGHT * size * 1.8, Vector3.BACK * size * 1.8)
		for j in 3:
			var root := p + _radial(a + 2.5 + j) * size
			var stem := root + Vector3.UP * _rng.randf_range(0.07, 0.18)
			_wood.pole(root, stem, 0.015, 0.012, Color("a08a76"), 4)
			_wood.stone(stem, Vector3(0.065, 0.039, 0.065), Color("af4a2d"), a)


func _boughs(mesh, foot: Vector3, apex: Vector3, width: float, tint: Color, sides := 10):
	var skirt := PackedVector3Array()
	var spin := _rng.randf() * TAU
	for i in sides:
		var r := width * (1.0 if i % 2 or sides == 6 else 0.49)
		var drop := (-0.24 if i % 2 else 0.12) * width
		skirt.append(foot + _radial(spin + i * TAU / sides) * r + Vector3.UP * drop)
	for i in sides:
		var c := tint.lightened(0.013) if i % 2 else tint
		mesh.tri(skirt[i], skirt[(i + 1) % sides], apex, c, skirt[i] - foot)
