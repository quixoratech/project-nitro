extends SceneTree
const UserData := preload("res://tests/_userdata.gd")
# Drives both missions with real steering and throttle, no teleporting.
var m
var f := 0
var run := 0
var t0 := 0
var way := 0
var path: Array = []
var back := 0
var still := 0
func _initialize() -> void:
	UserData.wipe()
	m = load("res://main.tscn").instantiate()
	root.add_child(m)
func begin(mode: int) -> void:
	m.mode = mode
	m.start()
	# The ignition is a button in the game; automation presses it directly
	if is_instance_valid(m.player): m.player.engine = true
	t0 = f
	way = 0
	var w = m.world
	if mode == 5: path = m.targets.duplicate()
	else:
		var out: Vector3 = (w.track_point(0.5 + PI) - w.track_point(0.5)).normalized() * 60.0
		path = [w.track_point(0.25), w.track_point(0.5), Vector3.ZERO, out, Vector3(cos(2.5) * 45.0, 0, sin(2.5) * 45.0), m.routes.marks["Glow cave"], w.track_point(2.5)]
		for i in 6: path.append(w.track_point(2.5 + (i + 1) * 0.18))
		path.append(m.routes.marks["Windmill"])
		for i in 5: path.append(w.track_point(3.6 - (i + 1) * 0.2))
		path.append(m.routes.marks["Radio mast"])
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
	if f == 3: begin(5)
	if f < 4: return false
	if not m.racing:
		# the race is torn down when it ends, so the car is gone by now
		var health: float = m.player.health if is_instance_valid(m.player) else 0.0
		print("mode %d: won=%s seconds=%.0f flags=%d/%d time_left=%.0f health=%.0f" % [m.mode, m.leg == m.targets.size() - 1 and m.remaining > 0.0, (f - t0) / 60.0 - 3.0, m.leg, m.targets.size(), m.remaining, health])
		for a in ["gas", "brake", "left", "right"]: Input.action_release(a)
		run += 1
		if run == 2: return true
		begin(6)
		return false
	var p = m.player
	var goal: Vector3 = m.targets[m.leg] if m.mode == 5 else path[way]
	if m.mode == 6 and way < path.size() - 1 and Vector2(p.position.x - goal.x, p.position.z - goal.z).length() < 14.0: way += 1
	var l: Vector3 = p.to_local(goal)
	var turn := atan2(l.x, l.z)
	var v: float = p.linear_velocity.length()
	still = still + 1 if v < 1.5 and m.time > 1.0 else 0
	if still > 90: back = 80
	back -= 1
	for a in ["gas", "brake", "left", "right"]: Input.action_release(a)
	if back > 0:
		Input.action_press("brake")
		Input.action_press("right" if turn > 0 else "left")
	else:
		if v < 17.0 or absf(turn) < 0.3: Input.action_press("gas", 1.0 if v < 24.0 else 0.0)
		if absf(turn) > 0.06: Input.action_press("left" if turn > 0 else "right", clampf(absf(turn) * 2.0, 0.0, 1.0))
	return f > 20000
