extends SceneTree
const UserData := preload("res://tests/_userdata.gd")
# What the game costs, in numbers, so an optimisation can be proved instead of claimed.
#
# Nothing here is a pass/fail on a phone's frame rate — there is no phone. It counts
# the things that decide a frame on a 2 GB device: draw calls, primitives, nodes,
# distinct meshes and materials (each of those is RAM and a shader program), collision
# shapes, and the script time of a physics frame while a race is actually running.
#
# The render loop is off in a headless run, so it is switched on for a short window and
# the RenderingServer's own counters are read there — the same numbers perf.gd reports.
# Each measurement is printed as one "BUDGET k=v" line; tests/run_all.sh collects them
# into a single job notice so they are readable from the checks API.
var m
var f := 0
var t_start := 0
var t_done := 0
var marks := {}
var phase := 0

func _initialize() -> void:
	UserData.wipe()
	m = load("res://main.tscn").instantiate()
	root.add_child(m)

func line(tag: String) -> void:
	var draws := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var tris := int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	var objs := int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))
	print("BUDGET %s draws=%d prims=%d objs=%d nodes=%d mem_static=%d" % [tag, draws, tris, objs, int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), int(Performance.get_monitor(Performance.MEMORY_STATIC))])

# Distinct resources, walked from the live tree: two meshes or two materials that look
# the same but are separate objects are two uploads and two shader programs.
func resources(tag: String) -> void:
	var meshes := {}
	var mats := {}
	var inst := 0
	var shapes := 0
	var stack: Array = [m]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if n is MeshInstance3D:
			if n.mesh != null: meshes[n.mesh.get_instance_id()] = true
			if n.material_override != null: mats[n.material_override.get_instance_id()] = true
			var mm: MultiMesh = null
			if n is MultiMeshInstance3D: mm = (n as MultiMeshInstance3D).multimesh
			if mm != null:
				inst += mm.instance_count
				if mm.mesh != null: meshes[mm.mesh.get_instance_id()] = true
		elif n is GeometryInstance3D:
			if n.material_override != null: mats[n.material_override.get_instance_id()] = true
		if n is CollisionShape3D: shapes += 1
	print("BUDGET %s meshes=%d materials=%d instances=%d shapes=%d" % [tag, meshes.size(), mats.size(), inst, shapes])

func _physics_process(_d: float) -> bool:
	if not m.built:
		if Engine.get_process_frames() > 3000:
			push_error("the world never finished building")
			quit(1)
			return true
		return false
	f += 1
	# Render a handful of real frames before each measurement: the counters are only
	# filled by frames that were actually submitted.
	RenderingServer.render_loop_enabled = f % 60 >= 52
	if f == 5:
		m.data.quality = 1
		m.apply_quality()
		m.start()
		if is_instance_valid(m.player): m.player.engine = true
		Input.action_press("gas")
	if f == 60:
		line("medium_mid_race")
		resources("medium_mid_race")
		marks["medium"] = [int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))]
		m.data.quality = 3
		m.apply_quality()
	if f == 120:
		line("ultra_mid_race")
		resources("ultra_mid_race")
		marks["ultra"] = [int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))]
		# From here to the end the loop stays off and only the scripts run, which is
		# what the script-time number is about.
		RenderingServer.render_loop_enabled = false
		t_start = Time.get_ticks_usec()
	if f == 380:
		t_done = Time.get_ticks_usec()
		var per := float(t_done - t_start) / 260.0 / 1000.0
		print("BUDGET script ms_per_frame=%.2f over 260 physics frames" % per)
		print("BUDGET summary medium=%s ultra=%s" % [str(marks.get("medium")), str(marks.get("ultra"))])
		Input.action_release("gas")
		quit(0)
		return true
	return false
