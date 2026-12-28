extends SceneTree
const UserData := preload("res://tests/_userdata.gd")
var m
var f := 0
func _initialize() -> void:
	UserData.wipe()
	var s := FileAccess.open("user://stage.txt", FileAccess.WRITE)
	s.store_string("race start" if "--safe" in OS.get_cmdline_user_args() else "")
	s.close()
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
		print("safe=", m.safe)
		m.data.credits = 9000
		m.garage()
		for k in 3: m.upgrade(k)
	var step := f % 600
	var run := f / 600
	if run >= 14: 
		print("stress done, credits=", m.data.credits, " stage=", m.stage)
		return true
	if step == 10:
		m.mode = run % 7
		m.data.quality = run % 4
		m.data.weather = run % 3
		m.data.tod = run % 3
		m.data.level = run % 3
		m.apply_quality()
		m.start()
		# The ignition is a button in the game; automation presses it directly
		if is_instance_valid(m.player): m.player.engine = true
		Input.action_press("gas")
	if step == 250: m.player.position = m.world.track_point(m.extras.WATER_A) + Vector3.UP
	if step == 320: m.player.linear_velocity += Vector3(20, 0, 0)
	if step == 360:
		Input.action_press("drift")
		Input.action_press("left")
		Input.action_press("nitro")
	if step == 420 and m.mode == 3: m.player.position = m.extras.orbs[run].position
	if step == 480:
		for a in ["gas", "drift", "left", "nitro"]: Input.action_release(a)
		if m.mode < 2: m.player.passed = 99
		if m.mode == 2: m.time = 91.0
	if step == 520: m.show_menu()
	return false
