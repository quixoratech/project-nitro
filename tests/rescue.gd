extends SceneTree
const UserData := preload("res://tests/_userdata.gd")
# Two things that decided whether the game is playable on a real phone and that no
# headless render can demonstrate by itself, so they are tested as behaviour:
#
#   1. The pixel budget. A 1440p panel is four times the pixels of a 720p one, so a
#      scale that is fine on one is a slideshow on the other. The arithmetic is pure
#      and is checked for every preset and both device classes here.
#   2. The rescue floor. A device that reports single-digit frames has to end up at the
#      bottom of the ladder within a couple of seconds, with the expensive effects off,
#      instead of walking down one preset at a time. The frame rate is stubbed, because
#      a CI runner cannot really run at four frames a second.
var m
var f := 0
var stage := 0
var fails := 0
var t0 := 0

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

	if stage == 0:
		pixel_budget()
		m.data.quality = 3
		m.data.ceiling = 3
		m.apply_quality()
		m.start()
		if is_instance_valid(m.player): m.player.engine = true
		# Four frames a second, and the race clock has to be past the point where the
		# governor starts looking at it.
		m.fps_override = 4.0
		t0 = f
		stage = 1
		return false

	# The governor and the rescue only look at the frame rate once the race clock is
	# past its countdown (time > 1.5 is about 4.5 s of race), so this waits long enough
	# for the countdown plus the 1.5 s fuse.
	if stage == 1 and f - t0 > 420:
		var vp: Viewport = m.get_viewport()
		print("rescue after 420 frames at 4 fps: rescue=%s scale=%.2f shadows=%s glow=%s q=%d" % [m.rescue, vp.scaling_3d_scale, m.sun.shadow_enabled, m.env.glow_enabled, int(m.data.quality)])
		if not m.rescue: fail("420 frames at 4 fps did not trip the rescue floor")
		if vp.scaling_3d_scale > 0.55: fail("rescue left the 3D scale at %.2f" % vp.scaling_3d_scale)
		if m.sun.shadow_enabled: fail("rescue left shadows on")
		if m.env.glow_enabled: fail("rescue left bloom on")
		if m.env.adjustment_enabled: fail("rescue left colour grading on")
		if m.get_viewport().screen_space_aa != Viewport.SCREEN_SPACE_AA_DISABLED: fail("rescue left FXAA on")
		# Now the device is fine again: 60 fps for long enough and it should let go.
		m.fps_override = 60.0
		t0 = f
		stage = 2
		return false

	if stage == 2 and f - t0 > 560:
		print("rescue released: rescue=%s scale=%.2f" % [m.rescue, m.get_viewport().scaling_3d_scale])
		if m.rescue: fail("9 seconds at 60 fps did not clear the rescue floor")
		# The preset is the player's decision. At 20 fps with resolution still to give,
		# the governor must spend resolution and leave the preset alone.
		m.data.quality = 3
		m.data.ceiling = 3
		m.apply_quality()
		m.scale_changes = 999        # the governor's ration is spent: nothing else moves
		m.fps_override = 20.0
		m.quality_before = int(m.data.quality)
		t0 = f
		stage = 3
		return false

	if stage == 3 and f - t0 > 210:
		print("20 fps with room in the budget: preset %d -> %d, scale %.2f" % [int(m.quality_before), int(m.data.quality), m.get_viewport().scaling_3d_scale])
		if int(m.data.quality) != int(m.quality_before):
			fail("the preset was lowered from %d to %d while the resolution still had room" % [int(m.quality_before), int(m.data.quality)])
		# ...and once the resolution really is at its floor, it may.
		m.get_viewport().scaling_3d_scale = 0.35
		m.scale_changes = 0
		t0 = f
		stage = 4
		return false

	if stage == 4 and f - t0 > 210:
		print("20 fps at the resolution floor: preset %d" % int(m.data.quality))
		if int(m.data.quality) >= int(m.quality_before):
			fail("the preset was not lowered at 20 fps with the resolution already at 0.35")
		var report: String = m.device_report()
		if not report.contains("gpu:") or not report.contains("preset:"):
			fail("the device report is missing its gpu or preset line")
		print("pixel, rescue and preset checks done, failures: %d" % fails)
		quit(1 if fails > 0 else 0)
		return true
	return false

func pixel_budget() -> void:
	# A 1440p phone must not be handed four megapixels of 3D at any preset
	for q in 4:
		for poor in [false, true]:
			var s: float = m.pixel_scale(Vector2(1440, 3200), q, poor)
			var px: float = s * s * 1440.0 * 3200.0
			if px > 1.6e6:
				fail("%dx%d preset %d poor=%s renders %.2f MP" % [1440, 3200, q, poor, px / 1e6])
			if s <= 0.0 or s > 1.0:
				fail("preset %d poor=%s gives a scale of %.2f" % [q, poor, s])
	# apply_quality() runs at race start as well as from Settings, and both things it
	# touches below are allocations: the 3D framebuffer and the shadow atlas. A second
	# call with nothing changed must not touch either.
	var was_mobile: bool = m.mobile
	m.mobile = true
	m.data.quality = 3
	m.apply_quality()
	var s1: float = m.get_viewport().scaling_3d_scale
	m.apply_quality()
	if not is_equal_approx(s1, m.get_viewport().scaling_3d_scale): fail("a second apply_quality moved the render scale")
	if int(m.atlas_size) != 2048: fail("the shadow atlas at Ultra is %d, expected 2048" % int(m.atlas_size))
	m.mobile = was_mobile
	m.apply_quality()
	# A 720p phone should still reach full resolution at the top preset
	var small: float = m.pixel_scale(Vector2(720, 1280), 3, false)
	print("pixel scale: 1440p ultra=%.2f, 1080p ultra=%.2f, 720p ultra=%.2f" % [m.pixel_scale(Vector2(1440, 3200), 3, false), m.pixel_scale(Vector2(1080, 2400), 3, false), small])
	if small < 0.95: fail("a 720p screen is held back to %.2f at Ultra" % small)
	# And a low-memory device is held further back than a roomy one, everywhere
	for q in 4:
		if m.pixel_scale(Vector2(1080, 2400), q, true) >= m.pixel_scale(Vector2(1080, 2400), q, false):
			fail("preset %d: a low-memory device is not held back at all" % q)
