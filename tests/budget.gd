extends SceneTree
const UserData := preload("res://tests/_userdata.gd")
# What the game costs, in numbers, so an optimisation can be proved instead of claimed.
#
# There is no phone in this build environment, so nothing here is a frame rate. It
# counts the things that decide a frame and the memory ceiling on a 2 GB device:
# draw items, nodes, distinct meshes and materials (each is an upload and a shader
# resource), collision shapes, static memory, and the engine's own measurement of the
# time spent inside script callbacks.
#
# The dummy renderer reports zero draw calls, so draw *items* are counted by walking
# the tree for visible geometry, which is what the renderer has to submit once per
# pass. Each measurement is one "BUDGET k=v" line; tests/run_all.sh collects them into
# a job notice, which is readable from the checks API where the raw log is not.
var m
var f := 0
var soft := {}

func _initialize() -> void:
	UserData.wipe()
	m = load("res://main.tscn").instantiate()
	root.add_child(m)

func line(tag: String) -> void:
	print("BUDGET %s nodes=%d mem_static=%.1fMB fps=%.0f" % [tag, int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), float(Performance.get_monitor(Performance.MEMORY_STATIC)) / 1048576.0, Performance.get_monitor(Performance.TIME_FPS)])

# Distinct resources and draw items, walked from the live tree. MultiMesh is counted
# as one draw item with N instances, because that is what it costs.
func resources(tag: String) -> Dictionary:
	var meshes := {}
	var mats := {}
	var inst := 0
	var items := 0
	var shapes := 0
	var bodies := 0
	var stack: Array = [m]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		var gi := n as GeometryInstance3D
		if gi != null:
			var mm: MultiMesh = null
			if gi is MultiMeshInstance3D: mm = (gi as MultiMeshInstance3D).multimesh
			if mm != null:
				if mm.mesh != null: meshes[mm.mesh.get_instance_id()] = true
				inst += mm.instance_count
			else:
				var mi := gi as MeshInstance3D
				if mi != null and mi.mesh != null: meshes[mi.mesh.get_instance_id()] = true
			if gi.material_override != null: mats[gi.material_override.get_instance_id()] = true
			if gi.visible: items += 1
		if n is CollisionShape3D: shapes += 1
		if n is StaticBody3D or n is RigidBody3D or n is VehicleBody3D: bodies += 1
	print("BUDGET %s items=%d meshes=%d materials=%d instanced=%d shapes=%d bodies=%d" % [tag, items, meshes.size(), mats.size(), inst, shapes, bodies])
	return {"items": items, "meshes": meshes.size(), "materials": mats.size(), "shapes": shapes, "bodies": bodies}

func sample(tag: String) -> void:
	line(tag)
	var r := resources(tag)
	r["nodes"] = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	soft[tag] = r

# Regression guards, not phone budgets. These are the numbers the tree cost when the
# 1.8 optimisation pass was measured — 1219 nodes, 382 draw items, 329 meshes, 59
# materials, 139 bodies, 598 shapes — with roughly ten per cent of headroom, so
# ordinary feature work fits and a change that doubles the cost of the world fails
# here instead of on a phone.
const CAP := {"nodes": 1300, "items": 430, "meshes": 360, "materials": 80, "bodies": 160, "shapes": 620}

func check() -> int:
	var bad := 0
	for tag in soft:
		for k in CAP:
			var got: int = int(soft[tag].get(k, 0))
			if got > int(CAP[k]):
				bad += 1
				print("FAIL %s %s is %d, budget is %d" % [tag, k, got, CAP[k]])
	return bad

func _physics_process(_d: float) -> bool:
	if not m.built:
		if Engine.get_process_frames() > 3000:
			push_error("the world never finished building")
			quit(1)
			return true
		return false
	f += 1
	# The dummy renderer draws nothing, so the loop only has to be on for the frames
	# where the engine's frame counters are read.
	RenderingServer.render_loop_enabled = f % 60 >= 54
	if f == 5:
		m.data.quality = 0
		m.apply_quality()
		m.start()
		if is_instance_valid(m.player): m.player.engine = true
		Input.action_press("gas")
	if f == 60:
		sample("low_race")
		m.data.quality = 1
		m.apply_quality()
	if f == 120:
		sample("medium_race")
		m.data.quality = 3
		m.apply_quality()
	if f == 180:
		sample("ultra_race")
		# The preset caps the frame rate, which would make the engine's own process
		# timings read as the cap instead of as the work.
		Engine.max_fps = 0
		RenderingServer.render_loop_enabled = false
	if f == 420:
		sample("ultra_uncapped")
		print("BUDGET script physics_ms=%.2f process_ms=%.2f" % [float(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)) * 1000.0, float(Performance.get_monitor(Performance.TIME_PROCESS)) * 1000.0])
		Input.action_release("gas")
		var bad := check()
		print("BUDGET done, %d over budget" % bad)
		quit(1 if bad > 0 else 0)
		return true
	return false
