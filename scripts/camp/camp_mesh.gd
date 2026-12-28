extends RefCounted

## Flat, vertex-painted triangles in one draw per material. Built once when
## the clearing opens. 'out' is the intended outside of a face.
var _surface := SurfaceTool.new()

func _init():
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)

func tri(a: Vector3, b: Vector3, c: Vector3, tint: Color, out: Vector3):
	var n := (b - a).cross(c - a).normalized()
	var flip := n.dot(out) < 0.0
	_surface.set_normal(-n if flip else n)
	_surface.set_color(tint)
	_surface.add_vertex(a)
	_surface.add_vertex(b if flip else c)
	_surface.add_vertex(c if flip else b)

func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color, out: Vector3):
	tri(a, b, c, tint, out)
	tri(a, c, d, tint, out)

## A tapered pole, branch or log. Dark and light facets break up the bark.
func pole(a: Vector3, b: Vector3, ra: float, rb: float, tint: Color,
		sides := 7, end_grain := Color.TRANSPARENT, caps := true):
	var axis := (b - a).normalized()
	var u := axis.cross(Vector3.UP if absf(axis.y) < 0.9 else Vector3.BACK).normalized()
	var v := axis.cross(u)
	var cap := end_grain if end_grain.a > 0 else tint
	for i in sides:
		var angle := TAU * i / sides
		var next := TAU * (i + 1) / sides
		var r := u * cos(angle) + v * sin(angle)
		var s := u * cos(next) + v * sin(next)
		quad(a + r * ra, b + r * rb, b + s * rb, a + s * ra,
			tint * [1.0, 0.77, 0.91, 1.07][i % 4], r + s)
		if not caps:
			continue
		tri(a, a + r * ra, a + s * ra, cap, -axis)
		if rb > 0:
			tri(b, b + s * rb, b + r * rb, cap, axis)

## Two offset rings make a chipped stone with a flat, slightly sloped top.
func stone(p: Vector3, size: Vector3, tint: Color, spin: float):
	var lower := PackedVector3Array()
	var upper := PackedVector3Array()
	var peak := p + Vector3(0, size.y, 0)
	for i in 6:
		var a := spin + TAU * i / 6
		var d := Vector3(cos(a), 0, sin(a)) * size
		lower.append(p + d * (0.93 + 0.13 * sin(i * 7.2 + spin)))
		upper.append(peak + d * (0.56 + 0.2 * cos(i * 3.7)) - Vector3.UP * size.y * (0.15 + 0.13 * sin(a)))
	for i in 6:
		var j := (i + 1) % 6
		quad(lower[i], lower[j], upper[j], upper[i], tint, lower[i] - p)
		tri(peak, upper[i], upper[j], tint.lightened(0.05), Vector3.UP)

func build(parent: Node3D, label: String, unlit := false, double_sided := false) -> MeshInstance3D:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	if double_sided:
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if unlit:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var node := MeshInstance3D.new()
	node.name = label
	_surface.index()
	node.mesh = _surface.commit()
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node

## A fan with transparent edges, projected just above the clearing floor.
func shade(p: Vector3, length: Vector3, width: Vector3, strength := 0.8):
	var center := p + Vector3.UP * 0.004
	_surface.set_normal(Vector3.UP)
	for i in 16:
		_surface.set_color(Color(0.025, 0.018, 0.046, strength))
		_surface.add_vertex(center)
		_surface.set_color(Color(0.025, 0.018, 0.046, 0))
		for j in [i, i + 1]:
			var a: float = j * TAU / 16.0
			_surface.add_vertex(center + length * cos(a) + width * sin(a))

func build_shadows(parent: Node3D):
	var layer := build(parent, "Contact", true, true)
	layer.material_override.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
