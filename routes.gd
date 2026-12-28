extends Node3D
var world
var marks := {}

func setup(w, scenery) -> void:
	world = w
	for i in 2:
		var from: Vector3 = world.track_point(world.ENDS[i])
		var to: Vector3 = world.track_point(world.ENDS[i] + PI)
		var y: float = world.base(world.ENDS[i]) + 0.08
		var dir := Vector3(to.x - from.x, 0, to.z - from.z).normalized()
		var side := dir.cross(Vector3.UP) * 6.0
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var a := Vector3(from.x, y, from.z) + dir * 8.0
		var b := Vector3(to.x, y, to.z) - dir * 8.0
		for p in [a - side, a + side, b - side, a + side, b + side, b - side]:
			st.set_normal(Vector3.UP)
			st.add_vertex(p)
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		var m: StandardMaterial3D = world.mat(Color(0.2, 0.17, 0.15))
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		mi.material_override = m
		add_child(mi)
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
