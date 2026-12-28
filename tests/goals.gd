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
	if f == 5:
		m.start()
		# The ignition is a button in the game; automation presses it directly
		if is_instance_valid(m.player): m.player.engine = true
	if f == 200: Input.action_press("gas")
	if f == 320: m.player.linear_velocity += Vector3(15, 0, 0)
	if f == 330:
		print("health=", m.player.health)
		m.player.passed = 99
	if f == 340:
		m.load_save()
		print("done=", m.data.done, " races=", m.data.stats.races, " credits=", m.data.credits)
		m.profile()
	if f == 345 and DisplayServer.get_name() != "headless": root.get_texture().get_image().save_png(UserData.shots() + "p.png")
	if f == 346: m.show_menu()
	RenderingServer.render_loop_enabled = f > 341
	if f == 350 and DisplayServer.get_name() != "headless": root.get_texture().get_image().save_png(UserData.shots() + "q.png")
	return f >= 350
