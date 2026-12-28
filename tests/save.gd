extends SceneTree
# A save file is the one piece of state that survives a crash, so it must never be
# able to stop the game from starting: every value is clamped on load, a torn write
# falls back to save.bak, and junk is dropped instead of crashing the menu.

const Check := preload("res://tests/_check.gd")
const UserData := preload("res://tests/_userdata.gd")
const SAVE := "user://save.json"
const BAK := "user://save.bak"

var m
var f := 0
var c := Check.new()

func _initialize() -> void:
	UserData.wipe()
	m = load("res://main.tscn").instantiate()
	root.add_child(m)

func count_buttons(node: Node) -> int:
	var n := 0
	for child in node.get_children():
		if child is Button: n += 1
		n += count_buttons(child)
	return n

func write(path: String, text: String) -> void:
	var g := FileAccess.open(path, FileAccess.WRITE)
	if g != null:
		g.store_string(text)
		g.close()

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
	# main.gd spends 30 frames getting its first picture out; wait for that to finish
	if f < 40: return false
	if f > 40: return false
	run()
	quit(c.report("save"))
	return false

func run() -> void:
	# 1. A fresh profile is usable immediately
	c.between("default quality", float(m.data.quality), -1.0, 3.0)
	c.between("default aa", float(m.data.aa), -1.0, 3.0)
	c.ok("fps counter on by default", m.data.fps_show)
	c.ok("free car owned", 0 in m.data.owned)
	c.eq("default stats keys", m.data.stats.size(), 4)

	# 2. Round trip: what goes in comes back out
	m.data.credits = 1234
	m.data.car = 2
	m.data.best = 61.5
	if not m.data.owned.has(2): m.data.owned.append(2)
	m.save()
	c.ok("save file written", FileAccess.file_exists(SAVE))
	c.ok("save file is valid json", m.read_json(SAVE) is Dictionary)
	m.data.credits = 0
	m.data.car = 0
	m.load_save()
	c.eq("credits round trip", int(m.data.credits), 1234)
	c.eq("car round trip", int(m.data.car), 2)
	c.near("best round trip", float(m.data.best), 61.5)
	m.save()
	c.ok("previous save kept as backup", FileAccess.file_exists(BAK))

	# 3. Out-of-range and wrongly typed values are clamped, not fatal. This is the
	#    case that used to index Car.CARS[99] from _ready and leave a blank screen.
	write(SAVE, '{"car": 99, "quality": 42, "weather": -3, "tod": 9, "level": 77, "owned": "junk", "up": [[9]], "paint": [7, 7], "orbs": [0, 0, 5, 400], "found": [1, "sky bridge"], "stats": {"km": "abc", "races": -4}, "credits": -5, "sens": 99}')
	m.load_save()
	c.between("bad car clamped", float(m.data.car), 0.0, 2.0)
	# A save with no version is from an older build, and the old build pinned the
	# quality preset; it is re-decided (auto) instead of trusted, which is what
	# un-sticks a phone that was left on the bottom preset for two releases.
	c.eq("old save goes back to auto quality", int(m.data.quality), -1)
	c.between("bad quality clamped", float(m.data.quality), -1.0, 3.0)
	c.between("bad aa clamped", float(m.data.aa), -1.0, 3.0)
	c.between("bad weather clamped", float(m.data.weather), 0.0, 2.0)
	c.between("bad time of day clamped", float(m.data.tod), 0.0, 2.0)
	c.between("bad rivals clamped", float(m.data.level), 0.0, 2.0)
	c.between("bad steer clamped", float(m.data.sens), 0.0, 1.0)
	c.ok("credits not negative", int(m.data.credits) >= 0)
	c.ok("owned always has the free car", 0 in m.data.owned)
	c.eq("owned rebuilt as a list", m.data.owned is Array, true)
	c.eq("paint has one entry per car", m.data.paint.size(), 3)
	c.eq("upgrades rebuilt as 3x3", m.data.up.size(), 3)
	c.eq("upgrade level clamped", int(m.data.up[0][0]), 3)
	c.eq("orbs deduplicated", m.data.orbs.size(), 2)
	c.eq("found keeps only strings", m.data.found.size(), 1)
	c.ok("found keeps the landmark name", "sky bridge" in m.data.found)
	c.near("stats rebuilt", float(m.data.stats.km), 0.0)
	c.eq("stats keys survive", m.data.stats.size(), 4)

	# 4. The menu must still build with that data loaded (this is the brick scenario).
	#    If show_menu() threw on an out-of-range index it would never add its buttons.
	var before := count_buttons(m.ui)
	m.show_menu()
	c.ok("menu built from a junk save", count_buttons(m.ui) > before)

	# 5. Unreadable JSON falls back to the backup instead of wiping progress.
	#    Two saves in a row guarantee the backup is a good file.
	m.data.credits = 777
	m.save()
	m.save()
	write(SAVE, "{\"credits\": 5, \"car\": ")   # torn write
	m.load_save()
	c.eq("torn save recovered from backup", int(m.data.credits), 777)

	# 6. Nothing readable at all: start from defaults rather than crash
	write(SAVE, "not json at all")
	DirAccess.remove_absolute(BAK)
	m.load_save()
	c.eq("garbage save falls back to defaults", int(m.data.credits), 0)

	# 7. Reset puts a clean, saved profile back on disk
	m.data.credits = 5000
	m.save()
	m.reset_profile()
	c.eq("reset clears credits", int(m.data.credits), 0)
	c.ok("reset writes a new save", FileAccess.file_exists(SAVE))
	c.ok("reset is valid json", m.read_json(SAVE) is Dictionary)
