extends RefCounted

## The same Black Hollow wreck on both visits. The camp grows around it,
## using only the milestones already recorded by the roster.
const Batch = preload("res://scripts/camp/camp_mesh.gd")
const Hearth = preload("res://scripts/camp/hearth.gd")
const TIMBER := Color("70442c")
const BARK := Color("442a22")
const BRASS := Color("dca05b")
const ROPE := Color("ae8557")
const CLOTH := Color("882732")

var _props := Batch.new()
var _shadows := Batch.new()
var _lit := Batch.new()

func build(parent: Node3D, restored: bool):
	_wagon()
	_standard(restored)
	if restored:
		_tent()
		_lantern(parent, Vector3(-1.48, 0, -3.46), 1.36)
		_lantern(parent, Vector3(2.11, 0, -3.09), 1.24)
		parent.camera.fade_foreground(_lit.build(parent, "LanternGlass", true, true))
	parent.camera.fade_foreground(_props.build(parent, "GuildSite", false, true))
	_shadows.build_shadows(parent)

func _wagon():
	var center := Vector3(-3.93, 0, -3.57)
	var along := Vector3(0.97, -0.24, -0.27).normalized()
	var side := along.cross(Vector3.UP).normalized()
	var bed := center + Vector3.UP * 0.36
	for i in 6:
		var p := bed + side * (i - 2.5) * 0.134
		_props.pole(p - along * 0.78, p + along * (0.77 - 0.087 * (i % 3)), 0.089, 0.084, TIMBER, 4)
	for sign_x in [-1, 1]:
		var p: Vector3 = bed + side * sign_x * 0.38
		for offset in [-0.63, 0.12, 0.56]:
			var start: Vector3 = p + along * offset
			_props.pole(start, start + Vector3.UP * (0.46 if offset < 0.5 else 0.23), 0.043, 0.04, BARK, 5)
		for i in 3:
			var q := p + Vector3.UP * (0.11 + 0.135 * i)
			var end := 0.73 if i == 0 else 0.39 - i * 0.086
			_props.pole(q - 0.74 * along, q + along * end, 0.074, 0.067, TIMBER.lightened(0.045 * i), 4)
		_props.pole(p + 0.4 * along, center + side * sign_x * 0.31 + Vector3.RIGHT * 1.31, 0.045, 0.023, TIMBER)
	_wheel(center + Vector3(-0.29, 0.405, 0.52), Vector3(0.98, 0, -0.2), Vector3.UP)
	_wheel(center + Vector3(0.75, 0.07, 0.42), Vector3.RIGHT, Vector3(0, 0.11, 0.99))
	_shadows.shade(center, Vector3.RIGHT * 1.85, Vector3.BACK * 1.52, 1.0)

func _wheel(center: Vector3, x: Vector3, y: Vector3):
	var axis := x.cross(y).normalized()
	_props.pole(center - axis * 0.1, center + axis * 0.14, 0.086, 0.072, BARK, 8, BRASS)
	for i in 12:
		var a := TAU * i / 12
		var b := TAU * (i + 1) / 12
		var p := center + (x * cos(a) + y * sin(a)) * 0.38
		var q := center + (x * cos(b) + y * sin(b)) * 0.38
		_props.pole(p, q, 0.043, 0.045, TIMBER.lightened(0.12), 6)
		if i % 2 == 0:
			_props.pole(center, p, 0.031, 0.022, TIMBER, 5)

func _standard(restored: bool):
	var p := Vector3(3.71, 0, -3.96)
	var up := Vector3.UP if restored else Vector3(-0.78, 0.45, -0.03).normalized()
	var side := Vector3(0.92, 0, 0.39) if restored else Vector3(0.64, 0.1, -0.76)
	var top := p + up * 2.22
	_props.pole(p, top + up * 0.17, 0.055, 0.035, TIMBER)
	_props.pole(top + up * 0.13, top + up * 0.33, 0.078, 0.006, BRASS, 6)
	_props.pole(top - side * 0.50, top + side * 0.5, 0.03, 0.03, BRASS)
	_shadows.shade(p, Vector3.RIGHT * 0.63, Vector3.BACK * 0.49)
	var border := PackedVector3Array()
	var hems := PackedVector3Array()
	for i in 7:
		var fold := sin(i * 2.25) * 0.065
		var edge := top + side * (i - 3) * 0.13
		border.append(edge)
		var h := 1.03 - absf(i - 3) * 0.113
		if restored:
			hems.append(edge - up * h + Vector3(fold, 0, 0.05 + fold))
		else:
			var tail := edge + Vector3(0.15 + fold, 0, h * 0.41)
			tail.y = 0.06 + absf(fold)
			hems.append(tail)
	for i in 6:
		var a := border[i]
		var b := border[i + 1]
		var c := hems[i + 1]
		var d := hems[i]
		var normal := Vector3.BACK if restored else Vector3.BACK
		var hem_a := a.lerp(d, 0.9)
		var hem_b := b.lerp(c, 0.9)
		_props.quad(a, b, hem_b, hem_a, CLOTH.darkened(0.11 * (i % 2)), normal)
		_props.quad(hem_a, hem_b, c, d, BRASS, normal)
	if restored:
		var emblem := top + Vector3(0.0, -0.40, 0.14)
		_props.quad(emblem + up * 0.23, emblem + side * 0.127,
			emblem - up * 0.23, emblem - side * 0.127, BRASS, Vector3.BACK)

func _tent():
	var front := Vector3(0.23, 0, -4.20)
	var rear := front + Vector3(0.94, 0, -1.57)
	var peak := front + Vector3.UP * 1.58
	var ridge := rear + Vector3.UP * 1.49
	var canvas := Color("834f30")
	_props.pole(front, peak + Vector3.UP * 0.12, 0.043, 0.036, TIMBER)
	_props.pole(peak + Vector3.BACK * 0.16, ridge, 0.048, 0.043, BARK)
	for s in [-1, 1]:
		var side := Vector3.RIGHT * float(s)
		var foot := front + side * 1.17
		var back := rear + side * 1.12
		var fold := foot.lerp(peak, 0.47) - side * 0.09
		_props.quad(foot, back, back.lerp(ridge, 0.48), fold, canvas.darkened(0.07), side)
		_props.quad(fold, back.lerp(ridge, 0.48), ridge, peak, canvas, side)
		_props.tri(peak, foot, front + side * 0.47, Color("98724e"), Vector3.BACK)
		_props.tri(peak, front, front + side * 0.47, Color("2a1e1a"), Vector3.BACK)
		_props.pole(foot, peak, 0.022, 0.015, ROPE)
		_props.pole(foot, back, 0.042, 0.04, BARK)
		var pin := foot + side * 0.36 + Vector3.BACK * 0.32
		_props.pole(pin, pin + Vector3.UP * 0.18, 0.032, 0.03, TIMBER)
		_props.pole(pin + Vector3.UP * 0.1, fold, 0.009, 0.009, ROPE, 4)
		var seam := front + side * 0.47
		_props.pole(seam, peak, 0.022, 0.012, TIMBER, 4)
		_props.pole(foot.lerp(peak, 0.34), seam.lerp(peak, 0.34), 0.016, 0.016, TIMBER, 4)
		for i in 4:
			var tab := foot.lerp(peak, 0.10 + i * 0.19)
			_props.pole(tab, tab - side * 0.067, 0.014, 0.011, BRASS, 5)
		_props.pole(foot.lerp(peak, 0.05), front + side * 0.46, 0.015, 0.014, ROPE, 4)
	_props.tri(ridge, rear + Vector3.RIGHT, rear - Vector3.RIGHT, BARK, Vector3.BACK)
	# Bundle dry wood under the eaves.
	for i in 6:
		var log := front + Vector3(1.2 + (i % 3) * 0.2, 0.095 + floorf(i / 3.0) * 0.18, 0.14)
		_props.pole(log, log + Vector3.BACK * (0.48 + 0.063 * (i % 2)), 0.097, 0.09, BARK, 7, ROPE)
	_shadows.shade(front + Vector3.FORWARD * 0.38, Vector3.RIGHT * 2.0, Vector3.BACK * 1.65)

func _lantern(parent: Node3D, base: Vector3, height: float):
	var top := base + Vector3.UP * height
	var hook := Vector3.RIGHT * (-0.40 if base.x > 0 else 0.33)
	var bulb := top + hook + Vector3.DOWN * 0.27
	_props.pole(base, top + Vector3.UP * 0.1, 0.044, 0.031, BARK)
	_props.pole(top - 0.2 * hook, top + 1.28 * hook, 0.034, 0.027, TIMBER)
	_props.pole(top + hook, bulb, 0.012, 0.012, ROPE)
	_props.pole(bulb + Vector3.UP * 0.12, bulb + Vector3.UP * 0.22, 0.137, 0.054, BARK, 6)
	_props.pole(bulb - Vector3.UP * 0.14, bulb - Vector3.UP * 0.1, 0.106, 0.12, BARK, 6)
	_lit.pole(bulb - Vector3.UP * 0.1, bulb + Vector3.UP * 0.12, 0.085, 0.085, Color("ffca69"), 6)
	for i in 4:
		var edge := bulb + Vector3(cos(i * PI / 2), 0, sin(i * PI / 2)) * 0.091
		_props.pole(edge - Vector3.UP * 0.1, edge + Vector3.UP * 0.14, 0.009, 0.009, BARK, 4)
	parent.camera.fade_foreground(Hearth.halo(parent, bulb, 1.47, Color(1.0, 0.39, 0.085, 0.54)))
	var light := OmniLight3D.new()
	light.position = bulb
	light.light_color = Color("ffa954")
	light.light_energy = 1.38
	light.omni_range = 3.15
	parent.add_child(light)
