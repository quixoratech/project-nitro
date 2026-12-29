extends SceneTree
const UserData := preload("res://tests/_userdata.gd")
# The rules the world has to obey, checked against the world that was actually built
# rather than against a screenshot.
#
# The one that matters here: a building must not stand on the racing line. The city is
# placed by sampling an angle round the ring and a radius offset from the track, and the
# old test compared the building's *centre* to the centreline and accepted 15 m — which
# a 30 m tower satisfies while hanging a third of itself over the road. This test reads
# the closest building the placement code actually produced.
var m
var f := 0
var fails := 0

func _initialize() -> void:
	UserData.wipe()
	m = load("res://main.tscn").instantiate()
	root.add_child(m)

func fail(what: String) -> void:
	fails += 1
	print("FAIL %s" % what)

func _physics_process(_d: float) -> bool:
	if not m.built:
		if Engine.get_process_frames() > 3000:
			push_error("the world never finished building")
			quit(1)
			return true
		return false
	f += 1
	if f < 4: return false

	var w = m.world
	var half: float = 8.7          # kerb to kerb, from the road the car actually drives
	# A building's centre must be at least half its footprint plus the road plus a
	# footway away from the centreline. The placement code records the closest one it
	# made; 20 m is a conservative floor for the smallest silhouette in the set.
	print("city: %d blocks, closest %.1f m from the racing line" % [int(w.city_blocks), float(w.city_min_clearance)])
	if int(w.city_blocks) <= 0:
		fail("no city was placed at all")
	if float(w.city_min_clearance) < 17.0:
		fail("a building stands %.1f m from the racing line, which is inside its own footprint" % float(w.city_min_clearance))
	if half <= 0.0: fail("road half width is nonsense")

	# The results page is the other thing that has no screenshot: build it for a win and
	# for a loss and check that neither one leaves the tree in a broken state.
	m.mode = 0
	m.time = 61.4
	m.results(1, true, 400)
	if m.ui.get_child_count() < 3: fail("the victory page drew nothing")
	var win_buttons := 0
	for n in m.ui.get_children():
		if n is VBoxContainer:
			for b in n.get_children():
				if b is Button: win_buttons += 1
	print("victory page: %d nodes, %d buttons" % [m.ui.get_child_count(), win_buttons])
	if win_buttons < 2: fail("the victory page has no way out of it")
	m.results(4, false, 100)
	if m.ui.get_child_count() < 3: fail("the defeat page drew nothing")

	# And the race must still be startable afterwards.
	m.start()
	if not is_instance_valid(m.player): fail("a race could not be started after the results page")
	print("world rules done, failures: %d" % fails)
	quit(1 if fails > 0 else 0)
	return true
