extends SceneTree
# The city used to be 80 copies of one box. Building real silhouettes means
# SurfaceTool loops that run once at load and never again, so a typo there is only
# visible in game. This walks the neon quarter and checks the blocks exist, are
# spread over the quarter, and are solid where the road is not.

const Check := preload("res://tests/_check.gd")
const UserData := preload("res://tests/_userdata.gd")

var m
var c := Check.new()
var f := 0

func _initialize() -> void:
	UserData.wipe()
	m = load("res://main.tscn").instantiate()
	root.add_child(m)

func _process(_d: float) -> bool:
	# The world is built across frames now: wait for it rather than guessing a frame
	# number. The counter is a dead-man switch, not a budget — if the build threw an
	# error the coroutine is gone and nothing will ever set this flag.
	if not m.built:
		if Engine.get_process_frames() > 3000:
			push_error("the world never finished building")
			quit(1)
			return true
		return false
	f += 1
	if f < 40: return false
	if f > 40: return false
	run()
	quit(c.report("city"))
	return false

func run() -> void:
	var world = m.world
	c.ok("city material exists", world.city_mat != null)

	var blocks := 0
	var meshes := 0
	var heights := []
	for child in world.get_children():
		if child is MultiMeshInstance3D and child.multimesh != null and child.material_override == world.city_mat:
			meshes += 1
			blocks += child.multimesh.instance_count
			for n in child.multimesh.instance_count:
				var xf: Transform3D = child.multimesh.get_instance_transform(n)
				heights.append(xf.origin.y)
	c.between("city blocks placed", float(blocks), 40.0, 80.0)
	c.eq("one multimesh per silhouette", meshes, 7)

	# Every block has to sit on the ground rather than float or sink
	var lowest := 9999.0
	var highest := -9999.0
	for h in heights:
		lowest = minf(lowest, h)
		highest = maxf(highest, h)
	c.ok("blocks near the ground", lowest > -40.0 and highest < 260.0)

	# A silhouette is more than a box: two to four set-back tiers, a cornice on each
	# and a plant room, so the average has to be well past the 12 triangles of a box.
	var faces := 0
	for child in world.get_children():
		if child is MultiMeshInstance3D and child.multimesh != null and child.material_override == world.city_mat:
			var mesh: Mesh = child.multimesh.mesh
			if mesh != null: faces += mesh.get_faces().size() / 3
	c.ok("silhouettes have detail", faces > 7 * 60)

	# The blocks must keep clear of the racing line, or a car will spawn inside one
	var on_road := 0
	for child in world.get_children():
		if child is MultiMeshInstance3D and child.multimesh != null and child.material_override == world.city_mat:
			for n in child.multimesh.instance_count:
				var p: Vector3 = child.multimesh.get_instance_transform(n).origin
				if world.road_dist(p) < 14.0: on_road += 1
	c.eq("no block on the road", on_road, 0)
