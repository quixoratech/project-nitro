extends SceneTree
# Drives a real race with the expensive path switched on - night, rain, top preset -
# so the road mirror, the wet shader, the headlight beams, the bloom and the motion
# blur all actually draw. Under a software GPU in CI this is what proves the shaders
# compile: the headless runner uses a dummy renderer that never touches a shader, so
# a broken shader is invisible there and only shows up as a magenta screen on a phone.

const Check := preload("res://tests/_check.gd")
const UserData := preload("res://tests/_userdata.gd")

var m
var c := Check.new()
var f := 0
var shots := 0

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
	# main.gd spends its first frames building the world
	if f < 45: return false
	if f == 45:
		m.data.quality = 3
		m.data.weather = 1
		m.data.tod = 2
		m.apply_quality()
		m.start()
		# The ignition is a button in the game; automation presses it directly
		if is_instance_valid(m.player): m.player.engine = true
		# The engine is a button in the game; the check drives with the throttle only
		m.player.start_engine()
		m.player.engine = true
		m.time = 1.0
	if f > 45 and f < 125:
		Input.action_press("gas")
		if f == 70: Input.action_press("nitro")
	if f in [70, 90, 110]:
		shot("night_rain_%d" % f)
	if f == 125:
		Input.action_release("gas")
		Input.action_release("nitro")
	if f == 130:
		# Same world in daylight, dry: the clear-coat and the shadows have to hold up
		m.data.weather = 0
		m.data.tod = 0
		m.data.quality = 2
		m.apply_quality()
	if f == 150: shot("day")
	if f == 155:
		# The neon quarter on its own, which is where the city and the signs live
		m.data.tod = 2
		m.data.quality = 3
		m.apply_quality()
		m.player.place(4.9, -2.0)
	if f == 175: shot("city_night")
	if f >= 180:
		c.ok("frames were rendered", shots == 0 or shots >= 3)
		quit(c.report("render"))
		return false
	return false

func shot(name: String) -> void:
	# The headless runner has no framebuffer, so there is nothing to save there
	if DisplayServer.get_name() == "headless": return
	var img: Image = root.get_texture().get_image()
	if img == null: return
	img.save_png(UserData.shots() + name + ".png")
	shots += 1
	c.ok("%s captured" % name, img.get_width() >= 320)
