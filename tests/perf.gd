extends SceneTree
const UserData := preload("res://tests/_userdata.gd")
var m
var f := 0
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
	RenderingServer.render_loop_enabled = f > 16 and (f % 60) > 54
	if f == 5:
		m.data.quality = 0
		m.apply_quality()
		m.start()
		# The ignition is a button in the game; automation presses it directly
		if is_instance_valid(m.player): m.player.engine = true
	if f % 60 == 0:
		print("draws=%d triangles=%d" % [Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
	return f >= 120
