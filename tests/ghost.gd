extends SceneTree
const UserData := preload("res://tests/_userdata.gd")
var m
var f := 0
var run := 0
var start := 0
func _initialize() -> void:
	UserData.wipe()
	DirAccess.remove_absolute("user://ghost.dat")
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
	if f == 3:
		m.mode = 1
		m.start()
		# The ignition is a button in the game; automation presses it directly
		if is_instance_valid(m.player): m.player.engine = true
		m.player.ai = true
	if f > 3 and run == 0 and not m.racing:
		print("first trial: best=%.1f samples=%d" % [m.data.best_trial, m.rec.size()])
		run = 1
		start = f
		m.start()
		# The ignition is a button in the game; automation presses it directly
		if is_instance_valid(m.player): m.player.engine = true
	if run == 1 and f == start + 600:
		print("second trial: ghost_visible=%s ghost_from_start=%.0f" % [m.ghost.visible, m.ghost.position.distance_to(m.world.track_point(-0.04))])
		m.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
		print("focus lost: paused=", paused)
		m.show_menu()
		print("menu: paused=%s ghost_visible=%s" % [paused, m.ghost.visible])
		return true
	return f > 15000
