extends SceneTree
const UserData := preload("res://tests/_userdata.gd")
# The bug in the report, in one sentence: the middle of the map had no floor.
#
# Terrain collision used to be built only for chunks within 95 m of the ring road,
# so the cross-country roads — which run across the middle — had nothing under
# them, and the car fell out of the world. Two things are checked here, both from
# the physics server rather than from the game's own numbers:
#
#   1. A ray dropped at any point of the built map finds ground near where the
#      terrain function says the surface is.
#   2. A car left to settle at mid-map points sits on the ground instead of
#      falling through it.
#
# Plus the rock ring, because driving into a boulder the size of the car in the
# dark is what the other half of the report was about: nothing within 18 m of the
# road centre.
var m
var f := 0
var fails := 0
var stage := 0
var spots: Array = []
var at := 0
var placed := false

func _initialize() -> void:
	UserData.wipe()
	m = load("res://main.tscn").instantiate()
	root.add_child(m)

func fail(what: String) -> void:
	fails += 1
	print("FAIL %s" % what)

func _physics_process(_d: float) -> bool:
	# Wait for the build instead of guessing a frame: the counter is a dead-man
	# switch, not a budget.
	if not m.built:
		if Engine.get_process_frames() > 3000:
			push_error("the world never finished building")
			quit(1)
			return true
		return false
	f += 1
	if stage == 0:
		ray_test()
		rock_test()
		# Mid-map points: the place between the road and the far hills where the
		# report's car went through the floor.
		var w = m.world
		for i in 8:
			var a: float = TAU * i / 8.0 + 0.3
			var rad: float = w.track_r(a) * 0.55
			spots.append(Vector3(cos(a) * rad, 0, sin(a) * rad))
		spots.append(Vector3(0, 0, 0))
		m.mode = 3
		m.start()
		stage = 1
		return false
	if not is_instance_valid(m.player):
		if f > 600:
			fail("free drive never made a car")
			quit(1)
			return true
		return false
	if not placed:
		placed = true
		m.player.engine = true
		place()
		return false
	var p: Vector3 = m.player.position
	var ground: float = m.world.height(p.x, p.z)
	if p.y < ground - 2.5:
		fail("car fell through at (%.0f, %.0f): y=%.1f ground=%.1f" % [p.x, p.z, p.y, ground])
	if f % 90 == 0:
		print("stand at (%.0f, %.0f): y=%.2f ground=%.2f drop=%.2f" % [p.x, p.z, p.y, ground, ground - p.y])
		at += 1
		if at >= spots.size():
			print("mid-map stands checked: %d, failures: %d" % [spots.size(), fails])
			quit(1 if fails > 0 else 0)
			return true
		place()
	return false

func place() -> void:
	var s: Vector3 = spots[at]
	var y: float = m.world.height(s.x, s.z)
	m.player.global_transform = Transform3D(Basis(), Vector3(s.x, y + 1.2, s.z))
	m.player.linear_velocity = Vector3.ZERO
	m.player.angular_velocity = Vector3.ZERO

# Drop a ray from a little above the expected surface and insist it lands. The ray
# start is kept low so a boulder or a tunnel roof above it cannot be the thing that
# is hit, and the hit is only accepted near the surface the terrain function
# predicts: a missing body means no hit at all, which is the bug being tested.
func ray_test() -> void:
	var w = m.world
	var space: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	var hits := 0
	var bad := 0
	var worst := 0.0
	for ring in 7:
		var rad: float = ring * 30.0
		for i in 20:
			var a: float = TAU * i / 20.0
			var x: float = cos(a) * rad
			var z: float = sin(a) * rad
			# The world is a band around the road; 100 m inside its outer edge every
			# point must have a floor. Past that there is deliberately none.
			if Vector2(x, z).length() > w.track_r(a) + 100.0: continue
			var ground: float = w.height(x, z)
			var q := PhysicsRayQueryParameters3D.create(Vector3(x, ground + 7.0, z), Vector3(x, ground - 30.0, z))
			var hit: Dictionary = space.intersect_ray(q)
			if hit.is_empty():
				bad += 1
				if bad <= 4: print("FAIL no ground under (%.0f, %.0f), expected y=%.1f" % [x, z, ground])
				continue
			hits += 1
			var d: float = float(hit.position.y) - ground
			worst = maxf(worst, absf(d))
			# The terrain grid is four metres across, so between grid points the
			# straight triangle edge can sit a little above or below the sampled
			# height. Anything further off than that is a different surface.
			if d > 8.0 or d < -6.0:
				bad += 1
				if bad <= 4: print("FAIL ground under (%.0f, %.0f) is at %.1f, expected %.1f" % [x, z, hit.position.y, ground])
	fails += bad
	print("rays: %d hits, %d bad, worst offset %.2f m" % [hits, bad, worst])

# No boulder near the road. The ring instances are the ones counted 80 per mesh.
func rock_test() -> void:
	var w = m.world
	var near := 0
	var closest := 1e9
	for c in w.get_children():
		if not (c is MultiMeshInstance3D): continue
		var mm: MultiMesh = c.multimesh
		if mm == null or mm.instance_count != 80: continue
		for n in mm.instance_count:
			var p: Vector3 = mm.get_instance_transform(n).origin
			if p.y < -50.0: continue  # hidden to clear a road end
			var a: float = atan2(p.z, p.x)
			var d: float = absf(Vector2(p.x, p.z).length() - w.track_r(a))
			closest = minf(closest, d)
			if d < 18.0:
				near += 1
				if near <= 3: print("FAIL boulder %.1f m from the road at angle %.2f" % [d, a])
	fails += near
	print("rocks: closest %.1f m from the road, %d too close" % [closest, near])
