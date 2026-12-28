extends SceneTree
const UserData := preload("res://tests/_userdata.gd")
var m
var f := 0
func _initialize() -> void:
	UserData.wipe()
	DirAccess.remove_absolute("user://safe.txt")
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
	if f == 2:
		m.data.quality = 1
		m.apply_quality()
		m.start()
		# The ignition is a button in the game; automation presses it directly
		if is_instance_valid(m.player): m.player.engine = true
		m.time = 0.0
		m.data.tod = 0
		m.apply_quality()
	RenderingServer.render_loop_enabled = f > 24
	var a := [3.62, 1.0]
	if f == 4 or f == 30:
		m.player.place(a[int(f == 30)], -2.0)
		m.time = 6.0
		m.cam.position = m.player.position - m.player.global_basis.z * 6.0 + Vector3(0, 2.4, 0) + m.player.global_basis.x * 2.5
	if f == 28 or f == 54:
		if DisplayServer.get_name() != "headless": root.get_texture().get_image().save_png(UserData.shots() + "v%d.png" % int(f == 54))
	return f >= 28
