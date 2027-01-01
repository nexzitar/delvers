extends Control

## Small painted silhouettes for the maps and the guild ledger. All distances
## below are fractions of the frame. Use a private seed to leave loot alone.
var region: String
var _rng := RandomNumberGenerator.new()
var w: float
var h: float

func _init(kind: String, height := 192):
	region = kind
	custom_minimum_size.y = height
	clip_contents = true
	mouse_filter = MOUSE_FILTER_IGNORE

func _draw():
	w = size.x
	h = size.y
	if w < 1 or h < 1:
		return
	_rng.seed = 183
	if region == "nest":
		_hollow()
	elif region == "workshop":
		_foundry()
	else:
		_woods()
	draw_rect(Rect2(Vector2.ZERO, size).grow(-1), Color("826142"), false, 2)

func _p(x: float, y: float) -> Vector2:
	return Vector2(w * x, h * y)

func _shape(coords: Array, paint: Color):
	var points := PackedVector2Array()
	for i in range(0, coords.size(), 2):
		points.append(_p(coords[i], coords[i + 1]))
	draw_colored_polygon(points, paint)

func _wash(high: Color, low: Color):
	for i in 64:
		draw_rect(Rect2(0, h * i / 64, w, h / 64 + 1), high.lerp(low, i / 63.0))

func _light(pos: Vector2, radius: float, color: Color):
	for i in range(12, 0, -1):
		draw_circle(pos, radius * i / 12, Color(color, 0.085))

func _ridge(y: float, height: float, paint: Color, n := 14):
	var edge := PackedVector2Array([_p(0, 1.05)])
	for i in range(n + 1):
		edge.append(_p(float(i) / n, y - _rng.randf() * height))
	edge.append(_p(1, 1.05))
	draw_colored_polygon(edge, paint)

func _tree(x: float, y: float, length: float, paint: Color):
	var pos := _p(x, y)
	draw_line(pos, pos + Vector2.UP * h * length * 0.8, paint, maxf(1, h * length * 0.039))
	for i in 4:
		var reach := h * length * (0.093 + 0.036 * i)
		var tip := pos - Vector2.DOWN * h * length * (1.0 - i * 0.178)
		var arm := Vector2(reach, h * length * 0.34)
		draw_colored_polygon(PackedVector2Array([tip, tip + arm, tip + Vector2(0, arm.y * 0.83),
			tip + Vector2(-reach, arm.y)]), paint)

func _woods():
	var guild := region == "guild" or region == "ruin"
	_wash(Color("162847"), Color("e2a967") if guild else Color("81c2ae"))
	var sun := _p(0.66 if not guild else 0.39, 0.36)
	_light(sun, h * 0.34, Color("fdd493"))
	draw_circle(sun, h * 0.118, Color("ffe5b0"))
	_ridge(0.61, 0.29, Color("496684"))
	_ridge(0.67, 0.22, Color("294b5b"))
	for j in 2:
		for i in 53:
			var x := i / 52.0
			var y := 0.82 + j * 0.09 - 0.38 * absf(x - 0.56)
			var height := _rng.randf_range(0.15, 0.5) * (0.46 + absf(x - 0.56))
			_tree(x, y, height, Color("1c3f45") if j == 0 else Color("0e2b33"))
	_ridge(0.85, 0.12, Color("10262e"))
	_shape([0.55,0.75, 0.62,0.75, 0.48,0.86, 0.74,1, 0.34,1, 0.44,0.85], Color("995737") if guild else Color("367071"))
	for x in [0.04, 0.19, 0.87, 0.97]:
		_tree(x, 1.0, _rng.randf_range(0.66, 1.12), Color("091522"))
	if guild:
		var pole := _p(0.5, 0.87)
		var top := _p(0.5, 0.13) if region == "guild" else _p(0.42, 0.61)
		draw_line(pole, top, Color("37241e"), 5)
		draw_line(top - Vector2(33,0), top + Vector2(33,0), Color("d2934d"), 4)
		var length := h * (0.49 if region == "guild" else 0.24)
		draw_colored_polygon(PackedVector2Array([top + Vector2(-27,1), top + Vector2(27,1),
			top + Vector2(26,length), top + Vector2(0,length + 12), top + Vector2(-27,length)]), Color("922e29"))
		draw_colored_polygon(PackedVector2Array([top+Vector2(0,8),top+Vector2(10,28),
			top+Vector2(0,46),top+Vector2(-10,28)]), Color("ffc977"))
		for x in [0.31, 0.68]:
			_light(_p(x,0.81), 36, Color("ff731b"))
			draw_circle(_p(x,0.81), 3, Color("ffe6a0"))
	else:
		# The arch on the ridge repeats the shape of the walkable gate.
		draw_arc(_p(0.59,0.63), 0.13*h, PI, TAU, 12, Color("17262b"), 10, true)
		for s in [-1, 1]:
			var foot := _p(0.59,0.62) + Vector2(s*0.13*h,0)
			draw_line(foot, foot + Vector2(0,0.174*h), Color("17262b"), 12)
			_light(foot, 16, Color("ff9326"))
			draw_circle(foot, 2.6, Color("ffe193"))
	_ridge(1.03, 0.105, Color("09131f"))

func _hollow():
	_wash(Color("161833"), Color("d9809f"))
	_light(_p(0.55,0.53), h * 0.51, Color("cb77b2"))
	for j in 3:
		var tint: Color = [Color("673d68"), Color("3c2954"), Color("190f2c")][j]
		for i in 15:
			var x := _rng.randf()
			var height := (0.12 + absf(x - 0.5)) * _rng.randf_range(0.5,1.32)
			var base := 0.0 if i % 2 else 1.0
			_shape([x-0.067,base,x+0.06,base,x+0.016,base + (1-2*base) * height], tint)
	_ridge(0.92,0.19,Color("24152e"))
	for x in [0.04, 0.94]:
		var from := _p(x,0)
		var sign_x := 1.0 if x < 0.5 else -1.0
		for i in 7:
			var direction := Vector2(sign_x,1).rotated(sign_x * (i - 3) * 0.23)
			draw_line(from,from + direction * 0.48*h,Color("b4bbde75"),1.3,true)
		for i in range(1,5):
			var start := 0.10 if sign_x > 0 else 1.66
			draw_arc(from, h * i * 0.14, start, start+1.38, 8, Color("e3dbec7b"),1.4,true)
	var body := _p(0.52, 0.65)
	draw_circle(body, 0.115*h, Color("120e20"))
	for s in [-1,1]:
		for j in 4:
			var tip := body + Vector2(s*h*(0.15+j*0.048), h*(-0.22+j*0.065))
			draw_polyline(PackedVector2Array([body,tip,tip + Vector2(s*0.095*h, h*0.28)]),Color("120e20"),3.6,true)
		for j in 2:
			var eye := body + Vector2(s*(4 + 8*j), -4*j)
			_light(eye, 11, Color("ff3366"))
			draw_circle(eye, 2.6,Color("ffd4c4"))
	_ridge(1,0.135, Color("120e20"))

func _foundry():
	_wash(Color("142939"), Color("ea8640"))
	for j in 2:
		for i in 13:
			var x := _rng.randf()
			var y := _rng.randf_range(0.14,0.75) + j * 0.16
			var tint := Color("344353") if j == 0 else Color("172430")
			draw_rect(Rect2(_p(x,y), _p(0.08,1)), tint)
			draw_rect(Rect2(_p(x-0.008,y), _p(0.098,0.03)), tint.darkened(0.34))
			draw_rect(Rect2(_p(x+0.02,y+0.09), _p(0.012,0.07)), Color("ed9648"))
	var core := _p(0.51,0.61)
	_light(core,h*0.66,Color("ff7710"))
	draw_circle(core, h*0.25, Color("ffac44"))
	for i in 16:
		var axis := Vector2.RIGHT.rotated(TAU*i/16)
		draw_line(core + axis*h*0.26,core+axis*h*0.36,Color("261e23"),h*0.068)
		if i%2 == 0:
			draw_line(core,core+axis*h*0.255,Color("261e23"),h*0.035)
	draw_arc(core,h*0.252,0,TAU,32,Color("261e23"),h*0.081,true)
	draw_arc(core,h*0.234,0,TAU,32,Color("bd6534"),2,true)
	draw_circle(core,h*0.09,Color("261e23"))
	draw_circle(core,h*0.04,Color("ffe590"))
	_ridge(1.0,0.16,Color("111924"))
	for i in 34:
		draw_circle(_p(_rng.randf(),_rng.randf()), _rng.randf_range(0.4,1.6),Color("ffcf76"))
