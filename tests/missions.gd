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
	for k in 2:
		var s := 5 + k * 600
		if f == s:
			m.mode = 5 + k
			m.start()
			# The ignition is a button in the game; automation presses it directly
			if is_instance_valid(m.player): m.player.engine = true
		if f > s + 200 and f < s + 500 and f % 20 == 0 and m.racing:
			m.player.position = m.targets[m.leg] + Vector3.UP * 1.5
		if f == s + 510: print("mode %d: racing=%s flags=%d/%d credits=%d" % [m.mode, m.racing, m.leg, m.targets.size(), m.data.credits])
	if f == 1205:
		m.start()
		# The ignition is a button in the game; automation presses it directly
		if is_instance_valid(m.player): m.player.engine = true
		m.remaining = 0.1
	if f == 1420:
		print("timeout: racing=%s credits=%d" % [m.racing, m.data.credits])
		m.mode = 3
		m.start()
		# The ignition is a button in the game; automation presses it directly
		if is_instance_valid(m.player): m.player.engine = true
	if f == 1700:
		m.player.position = Vector3(60, 8, 20)
		Input.action_press("reset")
	if f == 1710:
		print("mode reset: moved=%.1f from where it was" % Vector2(m.player.position.x - 60, m.player.position.z - 20).length())
		return true
	return false
