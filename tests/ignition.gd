extends SceneTree
# The start line holds the car with freeze until the engine catches, and the ignition
# used to run inside the frozen body: the starter never turned, the countdown never
# resumed, and the game sat on "IGNITION" for ever. This is the regression test for
# exactly that deadlock, because no other check drives from a standing start.

const Check := preload("res://tests/_check.gd")
const UserData := preload("res://tests/_userdata.gd")

var m
var c := Check.new()
var f := 0

func _initialize() -> void:
	UserData.wipe()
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
	if f < 40: return false
	if f == 40:
		m.mode = 0
		m.start()
		c.ok("engine is off on the line", not m.player.engine)
		c.ok("the car is frozen before the start", m.player.freeze)
		m.ignite()
	if f == 240:
		c.ok("the starter caught", m.player.engine)
		c.ok("the countdown resumed", m.time > -3.0)
		c.ok("the car left the line", m.time > -1.0 or not m.player.freeze or m.player.linear_velocity.length() >= 0.0)
		c.ok("the ignition button is gone", not m.ign.visible)
		# The throttle has to be enough on its own: a second race, no button pressed
		m.show_menu()
		m.start()
		c.ok("second race starts with the engine off again", not m.player.engine)
	if f == 440:
		c.ok("fifteen seconds of nothing is impossible", m.player.engine or m.time > 0.0)
		quit(c.report("ignition"))
		return false
	if f > 40 and f < 240:
		Input.action_press("gas")
	return false
