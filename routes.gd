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
			scenery.block(Vector3(12, 0.6, 68), Transform3D(face, Vector3(0, y - 0.3, 0)), Color(0.45, 0.4, 0.38))
			for s in [-6.0, 6.0]:
				scenery.block(Vector3(0.5, 1.2, 68), Transform3D(face, Vector3(0, y + 0.6, 0) + face.x * s), Color(1.0, 0.55, 0.1))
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
