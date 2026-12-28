extends SceneTree
# Nitro. Twice now the button has been reported as doing nothing, and both times the
# cause was that the boost only ever multiplied engine_force: on a VehicleBody3D that
# is a request the tyres are free to refuse, and refusing it looks exactly like a dead
# button. This drives the real car, with the throttle off, and insists that the bottle
# moves the car on its own.

const Check := preload("res://tests/_check.gd")
const UserData := preload("res://tests/_userdata.gd")

var m
var c := Check.new()
var f := 0
var start_x := 0.0
var empty := 1.0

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
	if f == 20:
		# A solo car on the road, past the countdown, engine running, car released
		m.mode = 1
		m.start()
		m.time = 4.0
		m.player.freeze = false
		c.ok("the engine is already running", m.player.engine)
		c.ok("the bottle starts full", m.player.nitro > 0.95)
	if f == 30:
		# Stopped dead, and no throttle at all: whatever happens next is nitro's doing
		m.player.linear_velocity = Vector3.ZERO
		start_x = m.player.global_position.length()
		Input.action_press("nitro")
	if f == 90:
		empty = m.player.nitro
		c.ok("nitro empties while it is held", empty < 0.9)
		var moved: float = absf(m.player.global_position.length() - start_x)
		c.ok("nitro moves the car on its own (%.1f m in a second)" % moved, moved > 3.0)
		Input.action_release("nitro")
	if f == 200:
		# And it comes back, so a player who uses it once is not left dry for the race
		c.ok("nitro refills", m.player.nitro > empty + 0.05)
		quit(c.report("nitro"))
		return false
	return false
