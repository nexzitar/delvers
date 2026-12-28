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
	for k in seats:
		_seat(seats[k], k.get_slice("Seat", 1).to_int())
	_earth.build(parent, "Clearing")
	_wood.build(parent, "Deadwood")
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
	_shade.shade(p + outward * 0.14, side * 0.92, outward * 0.64)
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
			var a := (i + _rng.randf_range(-0.38, 0.38)) * TAU / sides
			ring.append(_radial(a) * r)
		for i in sides:
			var next := (i + 1) % sides
			var p := ring[i]
			var track := absf(p.x - sin(p.z * 1.4) * 0.38) < 0.85 and p.z > 0
			var grass := smoothstep(2.6, 4.4, p.length()) * (0.31 if track else 1.0)
			var tint := Color("655046").lerp(Color("304237"), grass)
			if j == 1:
				_earth.tri(Vector3.ZERO, p, ring[next], Color("3b3031"), Vector3.UP)
			else:
				_earth.tri(previous[i], previous[next], p, tint * _rng.randf_range(0.91, 1.04), Vector3.UP)
				_earth.tri(p, previous[next], ring[next], tint * _rng.randf_range(0.94, 1.08), Vector3.UP)
		previous = ring
	_shade.shade(Vector3.ZERO, Vector3.RIGHT * 1.32, Vector3.BACK * 1.32, 0.98)
	_shade.shade(Vector3.ZERO, Vector3.RIGHT * 0.94, Vector3.BACK * 0.94, 0.82)

func _undergrowth():
	for i in 660:
		var a := _rng.randf() * TAU
		var r := _rng.randf_range(0.83, 6.7)
		var p := _radial(a) * r
		var size := _rng.randf_range(0.024, 0.096)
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
			var tint: Color = [Color("453739"), Color("92643e"), Color("8a724a"), Color("614632")][i % 4]
			_earth.tri(q - side, q + side, q + across, tint, Vector3.UP)
	for i in 255:
		var p := _radial(_rng.randf() * TAU) * _rng.randf_range(2.68, 7.9)
		if p.z > 0 and absf(p.x) < 1.08:
			continue
		var h := _rng.randf_range(0.1, 0.4) * smoothstep(2.1, 4.6, p.length())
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
	var horizon := Batch.new()
	for layer in 4:
		var n: int = [33, 52, 84, 124][layer]
		var ink: Color = [Color("0e1824"), Color("16283b"), Color("223950"), Color("33516b")][layer]
		var radius: float = [8.4, 12.5, 18.0, 26.0][layer]
		for i in n:
			var a := TAU * (i + _rng.randf_range(-0.36, 0.36)) / n
			var gap := smoothstep(0, 0.68, absf(sin(a - 0.21)))
			var p := _radial(a) * (radius + _rng.randf_range(-0.36, 1.8))
			var height := _rng.randf_range(5.4, 10.2) * (0.54 + 0.57 * gap)
			if layer == 0 and (gap < 0.29 or i % 5 == 2):
				continue
			var tint := ink.lightened(_rng.randf_range(0, 0.025))
			if layer < 2:
				horizon.pole(p - Vector3.UP * 0.12, p + Vector3.UP * height, 0.15, 0.038, tint.darkened(0.24), 5)
			var base := 0.24 if layer < 2 else 0.02
			for j in 4:
				var width := (1.0 - j * 0.185) * _rng.randf_range(0.82, 1.3) * height * 0.184
				var foot := p + Vector3.UP * height * (base + j * (1 - base) * 0.20)
				var apex := foot + Vector3.UP * height * (0.32 if j < 3 else 0.4 * (1 - base))
				_boughs(horizon, foot, apex, width, tint)
			if layer == 0:
				var size := Vector3(1.9, _rng.randf_range(0.4, 1.4), 1.6)
				horizon.stone(p, size, Color("101c27"), a)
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
	horizon.build(parent, "Timberline", true, true)

func _boughs(mesh, foot: Vector3, apex: Vector3, width: float, tint: Color):
	var skirt := PackedVector3Array()
	var spin := _rng.randf() * TAU
	for i in 12:
		var r := width * (1.0 if i % 2 else 0.49)
		var drop := (-0.24 if i % 2 else 0.12) * width
		skirt.append(foot + _radial(spin + i * TAU / 12.0) * r + Vector3.UP * drop)
	for i in 12:
		var c := tint.lightened(0.022) if i % 2 else tint
		mesh.tri(skirt[i], skirt[(i + 1) % 12], apex, c, skirt[i] - foot)
