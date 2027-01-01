extends Node3D

## Venomous spider: dark chitin, eight two-segment legs on scuttling
## pivots, red eyes and a venom-green abdomen marking. Faces +Z, and
## shares the slime family's pose API (idle/travel/attack/death).

const Batch = preload("res://scripts/camp/camp_mesh.gd")
const Builder = preload("res://scripts/theater3d/delver_builder.gd")

const ATTACK_T := 0.8
const DEATH_T := 0.9

## Per-leg outward yaw, front to back.
const FAN := [0.5, 0.18, -0.18, -0.5]
const SIDES := [-1, 1]

const CHITIN := Color("332823")
const CHITIN_DARK := Color("241b17")
const MARKING := Color("7fae3c")
const EYES := Color("c03434")
const FANG := Color("d8cfc0")

var body: Node3D
## Leg pivots: [side(-1|1)][0..3 front-to-back].
var legs := []

## opts: chitin/chitin_dark/marking/eyes colors, and "bulky" for the
## armored crawler build (bigger abdomen, shorter legs).
func _init(opts := {}):
	var chitin: Color = opts.get("chitin", CHITIN)
	var chitin_dark: Color = opts.get("chitin_dark", CHITIN_DARK)
	var marking: Color = opts.get("marking", MARKING)
	var eye_color: Color = opts.get("eyes", EYES)
	var bulky: bool = opts.get("bulky", false)
	body = Node3D.new()
	body.position.y = 0.22
	add_child(body)

	# Cephalothorax (front) and abdomen (rear).
	var head := SphereMesh.new()
	head.radius = 0.14
	head.height = 0.28
	head.radial_segments = 8
	head.rings = 4
	Builder._add(body, head, chitin, Vector3(0, 0.02, 0.14))

	var abdomen := SphereMesh.new()
	abdomen.radius = 0.2
	abdomen.height = 0.4
	abdomen.radial_segments = 8
	abdomen.rings = 4
	var rear := Builder._add(body, abdomen, chitin_dark, Vector3(0, 0.05, -0.16))
	rear.scale = Vector3(1.3, 1.05, 1.35) if bulky else Vector3(1.0, 0.85, 1.15)

	# Two paired chevrons follow the curved abdomen. Keep each species'
	# own pigment so the small forms read even in the roster.
	var shell := Batch.new()
	var crown := Vector3(0, 0.05, -0.16)
	for step in [0.10, -0.38]:
		for side in SIDES:
			var a := crown + Vector3(0, 0.209, step * 0.2) * rear.scale
			var b := crown + Vector3(0.148 * side, 0.144, (step - 0.24) * 0.2) * rear.scale
			shell.tri(a, b, a + Vector3(0, -0.008, -0.071), marking, Vector3.UP)
	shell.build(body, "Carapace", false, true)

	# Eyes and fangs up front.
	for side in [-1, 1]:
		var eye := Builder._box(body, Vector3(0.042, 0.04, 0.026), eye_color,
			Vector3(side * 0.05, 0.06, 0.27))
		eye.material_override.emission_enabled = true
		eye.material_override.emission = eye_color
		var fang := CylinderMesh.new()
		fang.top_radius = 0.018
		fang.bottom_radius = 0.0
		fang.height = 0.09
		fang.radial_segments = 5
		Builder._add(body, fang, FANG, Vector3(side * 0.05, -0.06, 0.25))

	# Eight thin two-segment legs, fanned front-to-back: pivot at the
	# flank yawed outward, upper segment slanting up-and-out, lower
	# segment dropping to the ground.
	for side in SIDES:
		var row := []
		for i in 4:
			var pivot := Node3D.new()
			pivot.position = Vector3(side * 0.08, 0.05, 0.12 - i * 0.11)
			pivot.rotation.y = -side * FAN[i]
			body.add_child(pivot)
			# Keep both segments on one existing pivot. Join at an actual
			# knee and taper the shin right down to the floor.
			var leg := Batch.new()
			var knee := Vector3(side * (0.16 if bulky else 0.22), 0.11 + 0.035 * sin(i), 0)
			var foot := Vector3(side * (0.25 if bulky else 0.32), -0.269, 0)
			var thick := 0.044 if bulky else 0.029
			leg.pole(Vector3.ZERO, knee, thick, thick * 0.81, chitin, 5)
			leg.pole(knee, knee.lerp(foot, 0.21), thick * 1.08, thick * 0.91, marking.darkened(0.21), 5)
			leg.pole(knee.lerp(foot, 0.21), foot, thick, 0.005, chitin_dark, 5)
			leg.build(pivot, "Leg")
			row.append(pivot)
		legs.append(row)

func _reset_pose():
	body.position = Vector3(0, 0.22, 0)
	body.rotation = Vector3.ZERO
	body.scale = Vector3.ONE
	# Legs keep their fan yaw; poses drive rotation.x on top of it.
	for s in 2:
		for i in 4:
			legs[s][i].rotation = Vector3(0, -SIDES[s] * FAN[i], 0)
			legs[s][i].scale = Vector3.ONE

## At rest: a slow breath and tiny leg shifts.
func pose_idle(t: float):
	_reset_pose()
	body.position.y = 0.22 + 0.012 * sin(t * 2.2)
	for s in 2:
		for i in 4:
			legs[s][i].rotation.x = 0.03 * sin(t * 2.2 + i * 1.7 + s * 0.8)

## Scuttle: alternating-tripod leg swings while the root slides.
## t is continuous seconds.
func pose_travel(t: float):
	_reset_pose()
	var stride := t * 14.0
	body.position.y = 0.22 + 0.015 * absf(sin(stride))
	for s in 2:
		for i in 4:
			# Neighbouring legs move in anti-phase.
			var phase = stride + PI * ((i + s) % 2)
			legs[s][i].rotation.x = 0.35 * sin(phase)

## Rear up and lunge with the fangs; contact lands around t=0.4.
func pose_attack(t: float):
	_reset_pose()
	var p := clampf(t / ATTACK_T, 0.0, 1.0)
	if p < 0.4:
		# Rear back onto the hind legs, front legs raised.
		var k := smoothstep(0.0, 1.0, p / 0.4)
		body.rotation.x = -0.55 * k
		body.position.y = 0.22 + 0.1 * k
		for s in 2:
			legs[s][0].rotation.x = -0.9 * k
			legs[s][1].rotation.x = -0.5 * k
	else:
		# Strike down and forward, then settle.
		var k := smoothstep(0.0, 1.0, (p - 0.4) / 0.6)
		var lunge := sin(minf(k * 1.6, 1.0) * PI)
		body.rotation.x = lerpf(-0.55, 0.12 * (1.0 - k), k)
		body.position.z = 0.28 * lunge
		body.position.y = 0.22 + 0.1 * (1.0 - k)
		for s in 2:
			legs[s][0].rotation.x = lerpf(-0.9, 0.0, k)
			legs[s][1].rotation.x = lerpf(-0.5, 0.0, k)

## Collapses, legs curling underneath; holds as a corpse.
func pose_death(t: float):
	_reset_pose()
	var k := smoothstep(0.0, 1.0, clampf(t / DEATH_T, 0.0, 1.0))
	body.position.y = 0.22 - 0.13 * k
	body.rotation.z = 0.5 * k
	for s in 2:
		for i in 4:
			legs[s][i].rotation.x = 1.1 * k * (1 if (i + s) % 2 == 0 else -1)
			legs[s][i].scale = Vector3.ONE * (1.0 - 0.25 * k)
