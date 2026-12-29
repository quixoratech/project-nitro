extends Node3D
var world
var marks := {}

# One quad per 6 m of the link road, following the ground under it. `at` is the width
# offset from the centreline; `dashed` leaves every other segment out, which is a lane
# marking for the price of the triangles that are not drawn.
func strip(a: Vector3, b: Vector3, side: Vector3, half: float, lift: float, col: Color, dashed: bool, at := 0.0, segs := 26) -> void:
	var dir: Vector3 = (b - a).normalized()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for n in segs:
		if dashed and n % 2: continue
		var t0: float = n / float(segs)
		var t1: float = (n + 1) / float(segs)
		var row: Array[Vector3] = []
		for t in [t0, t1]:
			var c: Vector3 = a.lerp(b, t) + side * at
			for s in [-1.0, 1.0]:
				var p: Vector3 = c + side * half * s
				p.y = world.height(p.x, p.z) + lift
				row.append(p)
		for i in [0, 1, 2, 1, 3, 2]:
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(row[i].x, row[i].z) / 8.0)
			st.add_vertex(row[i])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.9
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	add_child(mi)

func setup(w, scenery) -> void:
	world = w
	for i in 2:
		var from: Vector3 = world.track_point(world.ENDS[i])
		var to: Vector3 = world.track_point(world.ENDS[i] + PI)
		var y: float = world.base(world.ENDS[i]) + 0.08
		var dir := Vector3(to.x - from.x, 0, to.z - from.z).normalized()
		var a := Vector3(from.x, y, from.z) + dir * 8.0
		var b := Vector3(to.x, y, to.z) - dir * 8.0
		# The link road used to be one flat quad lying on the terrain — a dark smear
		# with a hard edge, which is what "the shortcut does not look like a road" was
		# about. It is now laid out like the ring road: asphalt that follows the ground,
		# a white edge line down each side and a dashed centre.
		var side: Vector3 = dir.cross(Vector3.UP)
		strip(a, b, side, 6.0, 0.10, Color(0.26, 0.25, 0.26), false)
		strip(a, b, side, 0.15, 0.13, Color(0.9, 0.9, 0.86), false, 5.6)
		strip(a, b, side, 0.15, 0.13, Color(0.9, 0.9, 0.86), false, -5.6)
		strip(a, b, side, 0.12, 0.13, Color(0.9, 0.9, 0.86), true)
		var face := Basis.looking_at(dir, Vector3.UP, true)
		if i == 0: # bridge over the second road
			# The deck used to be 12 m wide with the parapets at 6 m, which is inside
			# the 7.6 m road it carries: the car drove into its own bridge and the
			# orange rails hung off the edge of the strip. The deck is now wider than
			# the road, runs the whole span instead of stopping short of both ends,
			# and every parapet segment near the ring road is left out, because a rail
			# across a junction is a wall in the middle of the road.
			var deck: float = y - 0.28
			var span: float = a.distance_to(b) + 6.0
			var mid: Vector3 = (a + b) * 0.5
			scenery.block(Vector3(17.0, 0.5, span), Transform3D(face, Vector3(mid.x, deck, mid.z)), Color(0.46, 0.43, 0.41))
			var segs := 19
			for n in segs:
				var at: Vector3 = a.lerp(b, (n + 0.5) / float(segs))
				if world.road_dist(at) < 13.0: continue
				var seg_len: float = span / float(segs) + 0.25
				for s in [-7.9, 7.9]:
					scenery.block(Vector3(0.45, 0.9, seg_len), Transform3D(face, Vector3(at.x, y + 0.45, at.z) + face.x * s), Color(0.66, 0.64, 0.62))
					# One glowing line along each parapet: this is the "Sky bridge",
					# and a lit edge is what makes it a landmark instead of a wall.
					scenery.block(Vector3(0.16, 0.12, seg_len), Transform3D(face, Vector3(at.x, y + 0.94, at.z) + face.x * s), Color(0.25, 0.9, 1.0), false, true)
			# Piers only where the deck actually stands above the ground, and never in
			# the ring road: a support that stops at the ground is structure, one that
			# hovers is the glitch being complained about.
			for n in 7:
				var at: Vector3 = a.lerp(b, (n + 0.5) / 7.0)
				var ground: float = world.height(at.x, at.z)
				var drop: float = deck - ground
				if drop > 0.9 and world.road_dist(at) > 12.0:
					scenery.block(Vector3(3.4, drop, 3.4), Transform3D(face, Vector3(at.x, ground + drop * 0.5, at.z)), Color(0.4, 0.38, 0.37))
			marks["Sky bridge"] = Vector3(0, y, 0)
		else: # cave
			for n in 6:
				var c := from.lerp(to, 0.22 + n * 0.022)
				c.y = y
				for part in [[Vector3(-8, 3, 0), Vector3(2, 7, 9)], [Vector3(8, 3, 0), Vector3(2, 7, 9)], [Vector3(0, 7, 0), Vector3(19, 1.5, 9)]]:
					scenery.block(part[1], Transform3D(face, c + face * part[0]), Color(0.2 + n % 2 * 0.05, 0.16, 0.15))
				scenery.block(Vector3(0.4, 0.4, 0.4), Transform3D(face, c + Vector3.UP * 6.0), Color(0.2, 0.9, 1.0), false, true)
				if n == 3: marks["Glow cave"] = c
	marks["Windmill"] = scenery.frame(3.6, 26.0).origin
	marks["Radio mast"] = scenery.frame(2.6, -28.0).origin
