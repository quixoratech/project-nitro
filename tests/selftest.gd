extends SceneTree
# Headless smoke test: a 2-lap race with three AI cars, a burst of manual throttle,
# and a save reload. Each check now decides the exit code instead of being read by eye.

const Check := preload("res://tests/_check.gd")
const UserData := preload("res://tests/_userdata.gd")

var m
var c := Check.new()
var f := 0
var from: Vector3
var top := 0.0
var drove := false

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
	if f == 2:
		m.start()
		# The ignition is a button in the game; automation presses it directly
		if is_instance_valid(m.player): m.player.engine = true
	if f == 200:
		from = m.player.global_position
		Input.action_press("gas")
	if f == 380 and is_instance_valid(m.player):
		drove = true
		var d: Vector3 = m.player.global_position - from
		var forward: bool = d.dot(m.player.global_basis.z) > 0.0
		var above: float = m.player.position.y - m.world.height(m.player.position.x, m.player.position.z)
		# Printed, not asserted: this burst of throttle sends the car straight off a
		# curving track into the scenery, so how it ends up says more about the track
		# than about the car. drive.gd is the test that steers.
		print("manual gas: moved=%.1f forward=%s upright=%.2f above_ground=%.2f" % [d.length(), forward, m.player.global_basis.y.y, above])
		Input.action_release("gas")
		c.ok("gas moves the car forward", d.length() > 5.0 and forward)
		m.player.ai = true
	if f > 2 and is_instance_valid(m.player):
		top = maxf(top, m.player.linear_velocity.length())
	if f % 1200 == 0 and is_instance_valid(m.player):
		print("t=%d player_cp=%d ai_cp=%s" % [f / 60, m.player.passed, m.cars.slice(1).map(func(car): return car.passed)])
	if (f > 380 and not m.racing) or f > 14400:
		summary()
		quit(c.report("selftest"))
		return false
	return false

func summary() -> void:
	print("finished=%s sim_s=%d top_kmh=%d chunks=%d" % [m.finished, f / 60, top * 3.6, m.world.chunks.size()])
	c.ok("throttle was applied", drove)
	c.ok("top speed above 10 km/h", top * 3.6 > 10.0)
	c.ok("world built terrain chunks", m.world.chunks.size() > 0)
	c.ok("race reached a result", m.finished)
	# A finished race tears its cars down and saves the profile; reloading must keep it
	m.data.credits = -1
	m.load_save()
	print("reload credits=", m.data.credits, " done=", m.data.done)
	c.ok("reload keeps a non-negative balance", int(m.data.credits) >= 0)
	c.ok("reload rebuilds stats", m.data.stats.size() == 4)
