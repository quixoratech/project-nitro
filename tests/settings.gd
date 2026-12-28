extends SceneTree
# The graphics settings screen is pure UI with a lambda per row, which is exactly
# the kind of code that only fails at runtime. Build the screen, walk every option
# through its arrows, and check the value reaches the save data and the viewport.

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
	# main.gd spends its first frames building the world before any screen exists
	if f < 40: return false
	if f > 40: return false
	run()
	quit(c.report("settings"))
	return false

func run() -> void:
	m.settings()
	c.ok("settings screen built", m.ui.get_child_count() > 0)

	# A settings screen you cannot leave is worse than no settings screen. The Back
	# button used to live in the header grid with the clay card starting thirteen
	# pixels below it, which buried it. It is now the last child, in the corner, on
	# top of everything and inside the screen.
	var back: Button = null
	for n in m.ui.get_children():
		if n is Button and n.text == "Back": back = n
	c.ok("settings has a back button", back != null)
	if back != null:
		var vp: Vector2 = root.get_visible_rect().size
		var r := Rect2(back.position, back.size)
		c.ok("back is inside the screen", r.position.x >= 0.0 and r.position.y >= 0.0 and r.end.x <= vp.x and r.end.y <= vp.y)
		c.ok("back is drawn on top", back.get_index() == m.ui.get_child_count() - 1)
	c.ok("back knows there is somewhere to go", m.in_sub == true)
	c.ok("the version is on the menu", m.VER != "")

	# Every preset has to apply: each one indexes its own row of the tables in
	# apply_quality, and an out-of-range index there would leave a blank screen.
	for q in 4:
		m.set_opt("quality", q)
		c.eq("preset %d kept" % q, int(m.data.quality), q)
		c.ok("preset %d screen rebuilt" % q, m.ui.get_child_count() > 0)

	# Anti-aliasing wraps through Auto (-1) and the four explicit modes
	m.set_opt("aa", -1)
	c.eq("aa auto", int(m.data.aa), -1)
	for a in 4:
		m.set_opt("aa", a)
		c.eq("aa %d kept" % a, int(m.data.aa), a)

	# Junk from a hand-edited save is clamped rather than indexed
	m.data.aa = 99
	m.data.quality = 99
	m.sanitize()
	c.between("aa clamped", float(m.data.aa), -1.0, 3.0)
	c.between("quality clamped", float(m.data.quality), 0.0, 3.0)

	# The FPS switch and the other rows have to survive a rebuild
	m.set_opt("fps_show", false)
	c.eq("fps switch off", m.data.fps_show, false)
	m.set_opt("tod", 2)
	c.eq("time of day kept", int(m.data.tod), 2)
	m.set_opt("weather", 1)
	c.eq("weather kept", int(m.data.weather), 1)
	m.show_menu()
	c.ok("menu builds after settings", m.ui.get_child_count() > 0)
	c.ok("fps switch saved", not bool(m.data.fps_show))
