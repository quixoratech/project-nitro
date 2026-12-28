extends SceneTree
const UserData := preload("res://tests/_userdata.gd")
var m
var f := 0
var mid := 0.0
func _initialize() -> void:
	UserData.wipe()
	m = load("res://main.tscn").instantiate()
	root.add_child(m)
func _physics_process(_d: float) -> bool:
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
	for i in 2:
		var s := 5 + i * 1100
		if f == s:
			mid = -999.0
			m.mode = 3
			m.start()
			# The ignition is a button in the game; automation presses it directly
			if is_instance_valid(m.player): m.player.engine = true
		if f == s + 200:
			var w = m.world
			var a: Vector3 = w.track_point(w.ENDS[i])
			var b: Vector3 = w.track_point(w.ENDS[i] + PI)
			var dir := Vector3(b.x - a.x, 0, b.z - a.z).normalized()
			m.player.global_transform = Transform3D(Basis.looking_at(dir, Vector3.UP, true), a + dir * 10.0 + Vector3.UP)
			Input.action_press("gas")
		if f > s + 200 and f < s + 1000 and Vector2(m.player.position.x, m.player.position.z).length() < 3.0: mid = m.player.position.y - m.world.base(m.world.ENDS[i])
		if f == s + 1000:
			var p: Vector3 = m.player.position
			var e: Vector3 = m.world.track_point(m.world.ENDS[i] + PI)
			print("road %d: height_at_centre=%.2f left_to_end=%.0f upright=%.2f found=%s" % [i, mid, Vector2(p.x - e.x, p.z - e.z).length(), m.player.global_basis.y.y, m.data.found])
			Input.action_release("gas")
	if f == 2300:
		m.world_map()
		return true
	return false
