extends RefCounted

## Painted compass behind the live 3D paper doll. Decorative strokes live on
## the holder, outside the subviewport, so the preview still accepts gear.
const Gilt = preload("res://scripts/ui/guild_theme.gd")

static func seal(holder: Control):
	var center := holder.size * 0.5
	var r := minf(center.x, center.y) - 6.0
	if r < 12:
		return
	for i in range(24,0,-1):
		holder.draw_circle(center, (r + 5) * i / 24, Color("5481ba11"))
	for distance in [r, r-5, r*0.82]:
		holder.draw_arc(center, distance, 0, TAU, 96, Color("b7936068"), 1.4, true)
	for i in 64:
		var direction := Vector2.UP.rotated(i * TAU / 64)
		var spoke := 0.82 if i%4 == 0 else 0.91
		holder.draw_line(center + direction * r * spoke, center + direction * (r - 5),
			Color("daac67a0"), 1.2, true)
		if i%8 == 0:
			Gilt.diamond(holder, center + direction * (r-3), 6.0, Gilt.BRASS)
			Gilt.diamond(holder, center + direction * (r-3), 3.0, Gilt.GOLD)
			var tip := center + direction * r * 0.57
			var base := center + direction * r * 0.8
			var side := direction.orthogonal() * 7.0
			holder.draw_colored_polygon(PackedVector2Array([tip, base+side, base-side]), Color("c9a66758"))

static func dress(vp: SubViewport):
	for def in [[-46,-37,Color("ffdda9"),1.25],[-24,146,Color("ffae60"),1.8],
			[-17,37,Color("7aabe3"),0.54]]:
		var lamp := DirectionalLight3D.new()
		lamp.rotation_degrees = Vector3(def[0],def[1],0)
		lamp.light_color = def[2]
		lamp.light_energy = def[3]
		vp.add_child(lamp)
	for def in [[0.57,-0.08,0.102,Color("213244")], [0.58,-0.038,0.022,Color("ae7544")],
			[0.53,-0.016,0.026,Color("394150")]]:
		var base := MeshInstance3D.new()
		var drum := CylinderMesh.new()
		drum.radial_segments = 16
		drum.top_radius = def[0]
		drum.bottom_radius = def[0] + 0.012
		drum.height = def[2]
		var mat := StandardMaterial3D.new()
		mat.albedo_color = def[3]
		drum.material = mat
		base.mesh = drum
		base.position.y = def[1]
		vp.add_child(base)

static func slots(grid: GridContainer, columns: int, side: int):
	# Empty outlines sit behind real icons and are never drop targets.
	var stride := side + 6
	var rows := mini(5, int(grid.size.y / stride))
	for j in rows:
		for i in columns:
			var pos := Vector2(i,j) * stride
			grid.draw_rect(Rect2(pos,Vector2.ONE * side), Color("202e3c"))
			grid.draw_rect(Rect2(pos,Vector2.ONE * side).grow(-0.5), Color("415060"), false, 1)
			Gilt.diamond(grid, pos + Vector2.ONE * side * 0.5, 3, Color("46525d"))
