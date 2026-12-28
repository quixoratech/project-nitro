extends SceneTree
const UserData := preload("res://tests/_userdata.gd")
var m
var f := 0
func _initialize() -> void:
	UserData.wipe()
	m = load("res://main.tscn").instantiate()
	root.add_child(m)
func shot(n: String) -> void:
	if DisplayServer.get_name() != "headless": root.get_texture().get_image().save_png(UserData.shots() + "%s.png" % n)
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
	RenderingServer.render_loop_enabled = (f > 20 and f <= 30) or (f > 40 and (f - 40) % 420 > 400 and (f - 40) % 420 <= 410)
	if f == 30:
		shot("menu")
		m.data.credits = 1000
		m.upgrade(0)
		print("upgrade level=", m.data.up[0][0], " credits=", m.data.credits)
		m.data.weather = 1
		m.data.quality = 2
		m.apply_quality()
	for k in 3:
		if f == 40 + k * 420:
			m.mode = [2, 3, 0][k]
			m.start()
			# The ignition is a button in the game; automation presses it directly
			if is_instance_valid(m.player): m.player.engine = true
		if f == 230 + k * 420: Input.action_press("gas")
		if f == 450 + k * 420:
			print("mode=%s speed=%.1f y=%.1f" % [m.mode, m.player.linear_velocity.length(), m.player.position.y])
			shot("mode%d" % m.mode)
			Input.action_release("gas")
	return f > 1300
