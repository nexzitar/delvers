extends Node3D

## A quiet bed of coals on the first night, a high, lively fire on return.
const Batch = preload("res://scripts/camp/camp_mesh.gd")
const FLAME = preload("res://art/shaders/camp_flame.gdshader")

var _flame := ShaderMaterial.new()
var _reflection := ShaderMaterial.new()
var _light := OmniLight3D.new()
var _sparks: Array[MeshInstance3D] = []
var _vigor: float
var _aura: MeshInstance3D

func build(intensity: float):
	_vigor = intensity
	var hearth := Batch.new()
	var coals := Batch.new()
	for i in 13:
		var a := TAU * i / 13.0
		var p := Vector3(cos(a), 0, sin(a)) * (0.61 + 0.033 * sin(4.2 * i))
		hearth.stone(p, Vector3(0.15, 0.14 + 0.05 * cos(i * 1.7), 0.14),
			[Color("70696a"), Color("554f4d"), Color("83786c")][i % 3], a * 3.0)
	hearth.stone(Vector3.ZERO, Vector3(0.56, 0.064, 0.55), Color("261d21"), 0.6)
	for i in 62:
		var r := sqrt(i / 62.0) * 0.44
		var p := Vector3(cos(i * 2.4) * r, 0.052, sin(i * 2.4) * r)
		coals.stone(p, Vector3(0.057, 0.045 + 0.02 * sin(i), 0.048),
			[Color("9a2614"), Color("fa5412"), Color("ffab31"), Color("6d2018")][i % 4], i)
	for i in 5:
		var d := Vector3(cos(1.26 * i), 0, sin(1.26 * i))
		var a := d * 0.5 + Vector3.UP * 0.10
		var b := d.rotated(Vector3.UP, 0.65) * 0.1 + Vector3.UP * (0.18 + 0.047 * (i % 3))
		hearth.pole(a, b, 0.075, 0.053, Color("34201e"), 7, Color("693727"))
		for n in 3:
			var p := a.lerp(b, 0.32 + 0.2 * n) + Vector3.UP * 0.061
			coals.pole(p, p - 0.047 * d, 0.009, 0.004, Color("ff691c"), 4)
	hearth.build(self, "Firepit")
	coals.build(self, "Coals", true)
	_build_flames()
	_build_sparks()
	_aura = halo(self, Vector3(0, 0.44, 0), 2.25, Color(1.0, 0.32, 0.045, 0.42))
	_light.light_color = Color("ffac65")
	_light.omni_range = 8.0
	_light.position = Vector3(0, 1.02, 0)
	# The soil and props have soft contact shadows. The light is inside
	# the flames, so a shadow map here would project the fuel onto the party.
	add_child(_light)
	_reflection.shader = preload("res://art/shaders/camp_reflection.gdshader")
	_reflection.set_shader_parameter("source", _light.global_position)

func reflect_on_helmet(rig: Node3D):
	if rig is AnimatedActor:
		for helmet in rig.worn_mounts.get("helm", []):
			var parts: Array[Node] = helmet.find_children("*", "MeshInstance3D", true, false)
			if helmet is MeshInstance3D:
				parts.append(helmet)
			for part in parts:
				if part.material_overlay == null:
					part.material_overlay = _reflection

func _build_flames():
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var profile := [0.65, 1.0, 0.7, 0.52, 0.25, 0.0]
	for i in 9:
		var phase := 2.4 * i
		var direction := Vector3(sin(phase), 0, cos(phase))
		var root := direction * (0.0 if i == 0 else 0.19 + 0.12 * (i % 2))
		var height := (0.91 if i == 0 else 0.36 + 0.105 * (i * 3 % 5)) * (0.76 + 0.61 * _vigor)
		var radius := 0.148 if i == 0 else 0.080 + 0.014 * (i % 3)
		for j in profile.size():
			var h := j / 5.0
			var center := root * (1.0 - 0.42 * h) + Vector3.UP * height * h
			center += direction * (0.07 * sin(5.2 * h + phase) * h)
			for k in 6:
				var a := TAU * k / 6.0 + phase + 0.23 * j
				st.set_uv(Vector2(phase, h))
				st.add_vertex(center + Vector3(cos(a), 0, sin(a)) * radius * profile[j])
				if j == 0:
					continue
				var idx := (i * profile.size() + j) * 6
				var next := (k + 1) % 6
				for corner in [k - 6, next - 6, k, k, next - 6, next]:
					st.add_index(idx + corner)
	_flame.shader = FLAME
	var tongues := MeshInstance3D.new()
	tongues.name = "Flame"
	tongues.mesh = st.commit()
	tongues.material_override = _flame
	tongues.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tongues.extra_cull_margin = 0.4
	tongues.position.y = 0.13
	add_child(tongues)

func _build_sparks():
	var spark := BoxMesh.new()
	spark.size = Vector3(0.014, 0.030, 0.014)
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color("ffbc5a")
	gold.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spark.material = gold
	for i in 8 + int(_vigor * 10):
		var mote := MeshInstance3D.new()
		mote.mesh = spark
		mote.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mote)
		_sparks.append(mote)

func animate(t: float):
	_flame.set_shader_parameter("clock", t)
	var pulse := 0.06 * sin(t * 4.3) + 0.038 * sin(t * 9.7) + 0.023 * cos(t * 13.4)
	_reflection.set_shader_parameter("strength", 0.89 * (1.0 + pulse))
	_aura.scale = Vector3.ONE * (1.0 + pulse + 0.25 * _vigor)
	_light.light_energy = (1.85 + _vigor * 1.75) * (1.0 + pulse)
	for i in _sparks.size():
		var k := fposmod(t * (0.51 + 0.12 * sin(i * 2.7)) + i * 0.618, 1.0)
		var a := i * 2.4 + k * 2.9
		var r := 0.15 + 0.19 * k + 0.07 * sin(t * 3.1 + i)
		var mote := _sparks[i]
		mote.position = Vector3(r * sin(a) + 0.2 * k * k, 0.32 + k * (1.25 + 0.46 * cos(i)), r * cos(a))
		mote.rotation.z = sin(a + k * 3.0) * 0.5
		mote.scale = Vector3.ONE * maxf(0.001, sin(PI * k) * (1.0 - 0.6 * k))

## A soft halo visible with or without post-process bloom.
static func halo(parent: Node3D, p: Vector3, diameter: float, color: Color) -> MeshInstance3D:
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0, 0.28, 0.55, 1.0])
	ramp.colors = PackedColorArray([Color.WHITE, Color(1,1,1,0.55), Color(1,1,1,0.17), Color(1,1,1,0)])
	var texture := GradientTexture2D.new()
	texture.gradient = ramp
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1, 0.5)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.albedo_texture = texture
	mat.albedo_color = color
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * diameter
	quad.material = mat
	var node := MeshInstance3D.new()
	node.mesh = quad
	node.position = p
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node
