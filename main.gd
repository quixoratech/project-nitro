extends Node3D
const Car := preload("res://car.gd")
const World := preload("res://world.gd")
const Sound := preload("res://sound.gd")
const Extras := preload("res://extras.gd")
const Minimap := preload("res://minimap.gd")
const MODES := ["Circuit race", "Time trial", "Drift challenge", "Exploration", "Checkpoint rush", "Off-road challenge", "Delivery run"]
const WEATHER := ["Clear", "Rain", "Fog"]
const PAINTS := [Color.TRANSPARENT, Color.ORANGE, Color.PURPLE, Color.WHITE, Color(0.05, 0.05, 0.06),
	Color(0.85, 0.72, 0.25), Color(0.1, 0.55, 0.62), Color(0.45, 0.05, 0.08)]
const Scenery := preload("res://scenery.gd")
const TIMES := ["Day", "Sunset", "Night"]
const LEVELS := ["Easy", "Normal", "Hard"]
# Four presets, the way a racing game labels its graphics menu, plus two switches
# people change on their own. Everything else follows the preset.
const PRESETS := ["Low", "Medium", "High", "Ultra"]
# Camera rigs. "Close" is the over-the-shoulder chase of a modern racer: low, just
# behind the boot, the car in the bottom third of the frame.
const CAM_MODES := ["Chase", "Close", "Hood", "Bumper", "Cinematic"]
const AA_NAMES := ["Off", "FXAA", "MSAA 2x", "MSAA 4x"]
const Routes := preload("res://routes.gd")
const GHOST := "user://ghost.dat"
const Look := preload("res://look.gd")
const Decor := preload("res://decor.gd")
const CPS := 12
const LAPS := 2
const SAVE := "user://save.json"
const SAVE_BAK := "user://save.bak"
const SAVE_TMP := "user://save.tmp"
const SAVE_VERSION := 3
const VER := "1.14"
const STAGE := "user://stage.txt"
const SAFE_FILE := "user://safe.txt"
const DIAG := "user://diag.txt"
var data := {}
var confirm_reset := false
# True while a sub-screen (settings, garage, world map) is open, so the system back
# gesture and Escape know they have somewhere to go.
var in_sub := false
# The value label of every settings row, so changing one rebuilds a word instead of
# the whole screen (which used to flash on every tap).
var row_labels := {}
# True once the world, the road, the decor and the sound are all built. The headless
# tests wait on this instead of guessing a frame number: every await in the build path
# moves the finish line, and a guessed number is a test that fails because the game
# got faster at loading.
var built := false
var world
var player
var cars: Array = []
var cam := Camera3D.new()
# Post effects: the blur sits on a canvas layer below the HUD so the speed smear
# never touches the buttons, and the road mirror is a second camera at a quarter
# resolution that only runs when the road is actually wet.
var blur_layer := CanvasLayer.new()
var blur_rect := ColorRect.new()
var blur_amount := 0.0
var road_mirror := SubViewport.new()
var road_eye := Camera3D.new()
var wet_tick := 0
# A phone gets the low preset until it proves it can hold a better one, and the
# tuning happens once per launch by watching the real frame rate.
var mobile := OS.has_feature("mobile")
# A phone is not automatically a weak device. This used to be "is it mobile", so every
# phone built a lite world with half the trees, a third of the lamps and no city beyond
# sixty metres whatever it could actually do. Measured against the two numbers Android
# will tell us: physical RAM and cores.
var weak: bool = int(OS.get_memory_info().physical) < 3500000000 or OS.get_processor_count() < 4
var cam_mode := 0
var orbit := 0.0
var floor_scale := 0.55
var pad_nitro: TouchScreenButton
var menu_btn: TextureButton
var pause_btn: TextureButton
var cam_btn: TextureButton
var cam_tag: Label
var big_speed: Label
var gear_tag: Label
var tune_time := 0.0
var tune_fps := 0.0
var tune_frames := 0
var scale_ceiling := 1.0
var res_up := 0.0
# The HUD and the minimap are rebuilt 20 times a second instead of on every physics
# tick. Digits a player reads do not animate at 60, and four Label rebuilds plus a
# redrawn minimap every tick is main-thread text shaping and canvas work that a cheap
# phone pays for and nobody can see.
var hud_t := 0.0
const HUD_STEP := 0.05
var wet_on := 0
var wet_strength := -1.0
var blur_drawn := -1.0
var water_at := Vector3.ZERO
var mirror_on := false
var marker_t := 0.0
# See the rescue block in _physics_process.
var rescue := false
var rescue_t := 0.0
var recover_t := 0.0
# Bloom and grading are earned on a phone: see the proof block in _physics_process.
var proven := false
var proven_t := 0.0
var glow_failed := false
# Render-scale changes reallocate the 3D framebuffer. On a handful of mobile drivers
# that reallocation is the one operation that can take the process down, so the
# governor is rationed: one change every SCALE_RATE seconds at most, and a hard cap per
# race. fail_scale remembers the scale that was too expensive, so a device cannot climb
# back into it and oscillate forever.
const SCALE_RATE := 2.5
const SCALE_MAX_CHANGES := 14
var scale_t := 0.0
var scale_changes := 0
var atlas_size := 0
var race_probe: ReflectionProbe = null
var race_probe_at = null
var fail_scale := 1.0
# A seam for the tests: a headless runner cannot really run at four frames a second,
# and the rescue path is the one thing that has to be known to work on a device that
# does.
var fps_override := 0.0
# Read by tests/rescue.gd to check that a slow device loses resolution before it loses
# the preset the player picked.
var quality_before := 0

func measured_fps() -> float:
	return fps_override if fps_override > 0.0 else Engine.get_frames_per_second()
var sun := DirectionalLight3D.new()
var fill := DirectionalLight3D.new()
var env := Environment.new()
var ui := CanvasLayer.new()
var marker := MeshInstance3D.new()
var info: Label
var bar: ProgressBar
var racing := false
var finished := false
var mode := 0
var score := 0.0
var shake := 0.0
var sound := Sound.new()
var extras := Extras.new()
var map: Control
var boosting := false
var safe := false
var decor := Decor.new()
var routes := Routes.new()
var start_a := -1.0
var targets: Array[Vector3] = []
var leg := 0
var ghost := Node3D.new()
var ghost_path: Array = []
var rec: Array = []
var big: Label
var slow := 0.0
var beep_at := 0
var remaining := 20.0
var counted := 0
var last_stage := ""
var stage := ""

func mark(s: String) -> void:
	if s == stage: return
	stage = s
	var f := FileAccess.open(STAGE, FileAccess.WRITE)
	if f: f.store_string(s)
	# Keep the report in step with the stage. If the process dies inside a race, the
	# next launch shows which step it was on instead of "the last run stopped while
	# loading", which is true but useless.
	write_diag()
var time := 0.0

# Everything about this device that decides whether the game will run, in one string.
# It is written to user://diag.txt before the world is built, so if the game dies on the
# way in, boot.gd can show it on the recovery screen instead of leaving the player with
# a blank window and nothing to report.
func device_report() -> String:
	var vp := get_viewport()
	var lines := PackedStringArray()
	lines.append("Project Nitro %s (save %d)" % [VER, SAVE_VERSION])
	lines.append("device: %s %s" % [OS.get_name(), OS.get_version()])
	lines.append("model: %s" % OS.get_model_name())
	lines.append("cpu: %d cores, %.1f GB" % [OS.get_processor_count(), OS.get_memory_info().physical / 1e9])
	lines.append("gpu: %s (%s), %s" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_vendor(), RenderingServer.get_video_adapter_api_version()])
	lines.append("renderer: %s, mobile=%s weak=%s safe=%s" % [RenderingServer.get_current_rendering_method(), mobile, weak, safe])
	lines.append("screen: %dx%d, window %dx%d, scale %.2f of %.2f" % [int(vp.get_visible_rect().size.x), int(vp.get_visible_rect().size.y), int(get_window().size.x), int(get_window().size.y), vp.scaling_3d_scale, scale_ceiling])
	lines.append("preset: %s (%d), ceiling %d, proven=%s glow_failed=%s rescue=%s" % [PRESETS[clampi(int(data.quality), 0, 3)], int(data.quality), int(data.ceiling), proven, glow_failed, rescue])
	lines.append("last stage: %s" % stage)
	return "\n".join(lines)

func write_diag() -> void:
	var f := FileAccess.open(DIAG, FileAccess.WRITE)
	if f:
		f.store_string(device_report())
		f = null

func _ready() -> void:
	last_stage = FileAccess.get_file_as_string(STAGE) if FileAccess.file_exists(STAGE) else ""
	# Actions are declared in project.godot; only add default keys while they are empty
	# so a rebinding done in the editor is never overwritten.
	var keys := {"gas": KEY_UP, "brake": KEY_DOWN, "left": KEY_LEFT, "right": KEY_RIGHT, "nitro": KEY_SHIFT, "drift": KEY_SPACE, "reset": KEY_R, "start_engine": KEY_E, "camera": KEY_C}
	for a in keys:
		if not InputMap.has_action(a): InputMap.add_action(a)
		if InputMap.action_get_events(a).is_empty():
			var e := InputEventKey.new()
			e.keycode = keys[a]
			InputMap.action_add_event(a, e)
	load_save()
	safe = FileAccess.file_exists(SAFE_FILE) and FileAccess.get_file_as_string(SAFE_FILE) == "1"
	# A phone that is drawing with a CPU rasteriser is the one case worth detecting
	# before anything is built: every frame of the real game will be single digits, and
	# the rescue floor would get there in twenty seconds of a frozen screen. SwiftShader
	# and llvmpipe are what an Android build falls back to when it cannot get a GLES
	# context at all.
	var gpu := (RenderingServer.get_video_adapter_name() + " " + RenderingServer.get_video_adapter_vendor()).to_lower()
	if gpu.contains("swiftshader") or gpu.contains("llvmpipe") or gpu.contains("softpipe") or gpu.contains("software"):
		safe = true
	write_diag()
	# A phone starts at Low and is raised by the frame-rate check below if it can
	# take it. Handing a phone a preset by its RAM was a guess that crashed one.
	if data.quality < 0: data.quality = 1
	Engine.max_physics_steps_per_frame = 3
	var sky := Sky.new()
	sky.sky_material = Look.sky()
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.55, 0.65)
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.fog_enabled = true
	env.fog_light_color = Color(0.6, 0.45, 0.45)
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun.rotation_degrees = Vector3(-42, 35, 0)
	sun.light_color = Color(1.0, 0.9, 0.75)
	sun.shadow_enabled = true
	add_child(sun)
	# A second, shadowless light from the opposite side. On the presets where the sun
	# casts no shadow the scene would otherwise be lit from one direction with nothing
	# to shape it, which is most of what makes a mobile scene look flat.
	fill.rotation_degrees = Vector3(-24, -145, 0)
	fill.light_color = Color(0.62, 0.72, 0.95)
	fill.light_energy = 0.0
	fill.shadow_enabled = false
	add_child(fill)
	mark("loading world")
	if safe:
		# Safe mode still gets a sky: a flat pink void was the single most alarming
		# thing about it, and a sky shader is not what was costing frames.
		env.fog_enabled = false
	world = World.new()
	world.map_id = int(data.map)
	world.safe = safe
	# World density follows the preset, and the preset starts at Medium on every device,
	# so the lite world is now what a *low* preset means rather than what every default
	# install gets. A phone with little RAM keeps the lite world until High.
	# What a device is asked to draw, as opposed to what it is asked to shade. `lite`
	# cuts the number of props, not the number of effects, and a 2 GB phone gets it at
	# every preset: the alternative is handing it the full world at Ultra, watching it
	# run at 13 fps, and calling that "Ultra".
	world.lite = safe or weak or int(data.quality) < (2 if weak else 1)
	# Ultra builds a denser terrain: 22 cells across a chunk instead of 18, and a
	# 10-cell far mesh instead of 8. It is 50% more triangles on the ground and the
	# far hillside stops being four-metre blocks at 200 m. Only Ultra pays for it.
	world.detail = 22 if int(data.quality) >= 3 and not weak else 18
	add_child(world)
	# The world builds itself across frames, one chunk at a time. Everything below —
	# the camera, the effects, the cars, the menu — reads the world, so this waits for
	# it to exist instead of racing it. The guard means a build that dies cannot hang
	# the launch on a black screen for ever.
	var waited := 0
	while not world.built and waited < 1200:
		waited += 1
		await get_tree().process_frame
	# The pond is at a fixed angle on the ring, so the four cars asking where it is
	# every physics frame was four calls of trigonometry for one constant.
	water_at = world.track_point(Extras.WATER_A)
	# The wet road lives on layer 3 so the road mirror cannot draw it (see extras.gd)
	cam.cull_mask = 1 | 4
	cam.position = Vector3(190, 25, -40)
	add_child(cam)
	cam.look_at(Vector3(180, 0, 30))
	var ring := CylinderMesh.new()
	ring.top_radius = 1.2
	ring.bottom_radius = 1.2
	ring.height = 30.0
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.1, 1.0, 0.8, 0.35)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	marker.mesh = ring
	marker.material_override = m
	add_child(marker)
	blur_layer.layer = 0
	blur_rect.material = Look.motion_blur()
	blur_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	blur_rect.visible = false
	blur_layer.add_child(blur_rect)
	add_child(blur_layer)
	road_mirror.size = Vector2i(256, 144)
	road_mirror.render_target_update_mode = SubViewport.UPDATE_DISABLED
	road_mirror.transparent_bg = false
	# Layer 1 only, on purpose: the road itself lives on layer 3 so this camera never
	# draws the surface whose shader reads this camera's texture
	road_eye.cull_mask = 1
	road_mirror.add_child(road_eye)
	add_child(road_mirror)
	add_child(ui)
	add_child(extras)
	var scenery := Scenery.new()
	add_child(scenery)
	scenery.setup(world)
	await get_tree().process_frame
	add_child(routes)
	routes.setup(world, scenery)
	await get_tree().process_frame
	mark("loading effects")
	await extras.setup(world, safe)
	await get_tree().process_frame
	mark("loading sound")
	sound.silent = safe
	add_child(sound)
	if not safe:
		add_child(decor)
		await decor.setup(world, world.track_point(Extras.WATER_A) + Vector3.UP * 0.3)
		await get_tree().process_frame
	add_child(ghost)
	for part in [[Vector3(1.8, 0.5, 3.5), 0.4], [Vector3(1.5, 0.45, 1.6), 0.9]]:
		var body := BoxMesh.new()
		body.size = part[0]
		extras.mesh(body, extras.flat(Color(0.4, 0.9, 1.0, 0.35)), Vector3(0, part[1], 0)).reparent(ghost, false)
	ghost.hide()
	apply_quality()
	show_menu("Safe mode: last run stopped at %s. " % last_stage if safe else "")
	mark("menu")
	built = true
	ghost.hide()
	if racing: save()
	mark("drawing first frame")
	for n in 30: await get_tree().process_frame
	if stage == "drawing first frame":
		write_diag()
		mark("menu ok")
		# Safe mode is a recovery, not a setting. Reaching the menu proves the app can
		# start, so the next launch goes back to normal by itself; if that launch is
		# the one that fails, boot.gd catches it and offers safe mode again. Being
		# left in safe mode for ever is exactly how the game ended up looking like a
		# flat pink demo with no scenery.
		if safe: clear_safe()

func load_save() -> void:
	data = fresh_data()
	var d = read_json(SAVE)
	if not (d is Dictionary) and FileAccess.file_exists(SAVE_BAK):
		d = read_json(SAVE_BAK)
		if d is Dictionary: print("save.json was unreadable; recovered from save.bak")
	var older: bool = false
	if d is Dictionary:
		older = int(num(d.get("version"), 0.0)) < SAVE_VERSION
		# Only take known keys, so junk from an older or edited file is dropped
		for key in data.keys():
			if d.has(key): data[key] = d[key]
	# A save from before this version has the quality preset pinned to whatever the old
	# build decided, which on every phone was the bottom of the ladder. Re-deciding it
	# once on upgrade is the difference between "the graphics are fixed" and "the game
	# still looks like the old one, because it remembered".
	if older: data.quality = -1
	sanitize()

# A save file can be truncated by the OS killing the app mid-write, so every write
# goes to a temp file and is renamed into place, keeping the previous good file as .bak.
func save() -> void:
	var text := JSON.stringify(data)
	var f := FileAccess.open(SAVE_TMP, FileAccess.WRITE)
	if f == null: return
	f.store_string(text)
	f.close()
	if FileAccess.file_exists(SAVE): DirAccess.copy_absolute(SAVE, SAVE_BAK)
	if DirAccess.rename_absolute(SAVE_TMP, SAVE) != OK:
		var g := FileAccess.open(SAVE, FileAccess.WRITE)
		if g != null:
			g.store_string(text)
			g.close()
		DirAccess.remove_absolute(SAVE_TMP)

func read_json(path: String):
	if not FileAccess.file_exists(path): return null
	var text := FileAccess.get_file_as_string(path)
	if text.strip_edges().is_empty(): return null
	return JSON.parse_string(text)

func fresh_data() -> Dictionary:
	# Built fresh every time: a shared literal would be mutated by every run
	return {
		"version": SAVE_VERSION, "cam": 0, "map": 0,
		"credits": 0, "owned": [0], "car": 0, "best": 0.0, "quality": -1, "far_cam": false,
		"aa": -1, "fps_show": true, "ceiling": 3,
		"up": [[0, 0, 0], [0, 0, 0], [0, 0, 0]],
		"paint": [0, 0, 0],
		"weather": 0, "sfx": 0.8, "music": 0.5,
		"orbs": [], "best_trial": 0.0, "best_drift": 0, "tod": 0, "level": 1,
		"found": [], "sens": 0.5, "done": [],
		"stats": {"races": 0, "wins": 0, "km": 0.0, "top": 0.0},
	}

# Anything read back from disk may be a string, a bool, null or a whole dictionary
func num(v, fallback := 0.0) -> float:
	match typeof(v):
		TYPE_INT, TYPE_FLOAT: return float(v)
		TYPE_BOOL: return 1.0 if v else 0.0
		TYPE_STRING: return v.to_float()
	return fallback

func flag(v) -> bool:
	return v if typeof(v) == TYPE_BOOL else num(v) > 0.5

func int_list(v, lo: int, hi: int) -> Array:
	var out: Array = []
	if v is Array:
		for x in v:
			if typeof(x) == TYPE_INT or typeof(x) == TYPE_FLOAT:
				var i := int(x)
				if i >= lo and i < hi and not out.has(i): out.append(i)
	return out

func stat_block(v) -> Dictionary:
	var out := {"races": 0, "wins": 0, "km": 0.0, "top": 0.0}
	if v is Dictionary:
		out.races = maxi(0, int(num(v.get("races"), 0.0)))
		out.wins = maxi(0, int(num(v.get("wins"), 0.0)))
		out.km = maxf(0.0, num(v.get("km"), 0.0))
		out.top = maxf(0.0, num(v.get("top"), 0.0))
	return out

# Every value used later as an array index or loop bound is clamped here, so one bad
# number in the save file can never stop the game from starting.
func sanitize() -> void:
	data.car = clampi(int(num(data.car)), 0, Car.CARS.size() - 1)
	data.quality = clampi(int(num(data.quality, -1.0)), -1, PRESETS.size() - 1)
	# The preset the player chose in Settings. The automatic tuner may drop below it and
	# come back up to it, but it never climbs past it on its own.
	data.ceiling = clampi(int(num(data.ceiling, 3.0)), 0, PRESETS.size() - 1)
	if int(data.quality) >= 0: data.ceiling = maxi(int(data.ceiling), int(data.quality))
	# -1 means "follow the preset"; the switch also accepts junk from a hand-edited file
	data.aa = clampi(int(num(data.aa, -1.0)), -1, AA_NAMES.size() - 1)
	data.fps_show = flag(data.fps_show if data.has("fps_show") else true)
	data.weather = clampi(int(num(data.weather)), 0, WEATHER.size() - 1)
	data.tod = clampi(int(num(data.tod)), 0, TIMES.size() - 1)
	data.level = clampi(int(num(data.level)), 0, LEVELS.size() - 1)
	data.best = maxf(0.0, num(data.best))
	data.best_trial = maxf(0.0, num(data.best_trial))
	data.best_drift = maxi(0, int(num(data.best_drift)))
	data.credits = maxi(0, int(num(data.credits)))
	data.sens = clampf(num(data.sens, 0.5), 0.0, 1.0)
	data.sfx = clampf(num(data.sfx, 0.8), 0.0, 1.0)
	data.music = clampf(num(data.music, 0.5), 0.0, 1.0)
	data.far_cam = flag(data.far_cam)
	data.cam = clampi(int(num(data.cam, 1.0 if data.far_cam else 0.0)), 0, CAM_MODES.size() - 1)
	data.map = clampi(int(num(data.map)), 0, World.MAPS.size() - 1)
	data.owned = int_list(data.owned, 0, Car.CARS.size())
	if not data.owned.has(0): data.owned.push_front(0)
	if not data.owned.has(data.car): data.car = 0
	data.paint = int_list(data.paint, 0, PAINTS.size())
	while data.paint.size() < Car.CARS.size(): data.paint.append(0)
	data.orbs = int_list(data.orbs, 0, extras.orbs.size() if extras.orbs.size() > 0 else 20)
	var up: Array = []
	for i in Car.CARS.size():
		var src = data.up[i] if data.up is Array and i < data.up.size() else []
		var row: Array = []
		for k in 3:
			row.append(clampi(int(num(src[k] if src is Array and k < src.size() else 0)), 0, 3))
		up.append(row)
	data.up = up
	var found: Array = []
	if data.found is Array:
		for key in data.found:
			if key is String: found.append(key)
	data.found = found
	var done: Array = []
	var ids: Array = []
	for g in GOALS: ids.append(g[0])
	if data.done is Array:
		for key in data.done:
			if key is String and key in ids: done.append(key)
	data.done = done
	data.stats = stat_block(data.stats)
	data.version = SAVE_VERSION

# The ratio that fits the preset's pixel budget on a given screen. Pure arithmetic, so
# tests/rescue.gd can check it without a 1440p phone to run it on.
func pixel_scale(px: Vector2, q: int, poor: bool) -> float:
	var budget: float = [0.85e6, 1.05e6, 1.3e6, 1.55e6][clampi(q, 0, 3)]
	if poor: budget *= 0.75
	return sqrt(budget / maxf(1.0, px.x * px.y))

func apply_quality() -> void:
	# Clamped again here: this is called from _ready before the menu, and an index
	# error at that point would leave the game with no UI at all.
	var q: int = clampi(0 if safe else int(data.quality), 0, PRESETS.size() - 1)
	# The rescue floor overrides whatever preset is selected: see _physics_process.
	if rescue: q = 0
	var vp := get_viewport()
	# Low renders 3D at 55% of the screen and lets the UI stay sharp: on a 720p phone
	# that is the difference between 30 and 45 frames, and the car is the only object
	# close enough for anyone to notice the softening.
	var want_scale: float = [0.68, 0.8, 0.92, 1.0][q]
	# A phone never renders the 3D at native resolution, whatever the preset says: on a
	# 1080p panel that is four times the fill rate for a difference nobody can see on a
	# six-inch screen. This has to happen before scale_ceiling is read, or the dynamic
	# scaler climbs straight back to the value the preset asked for.
	# A phone is capped by pixel count, not by ratio. A 1440p panel is 4.6 million pixels
	# of 3D for a six-inch screen — four times the fill of a 720p one, for a difference
	# nobody can see at arm's length — and a ratio cap cannot express that, because 0.9
	# of 4.6 million is still four megapixels. The 3D buffer is given a budget and the
	# scale is whatever fits inside it, so a high-resolution phone stops paying for
	# pixels it cannot show while a cheap 720p phone still gets all of its own.
	if mobile:
		want_scale = minf(want_scale, pixel_scale(get_viewport().get_visible_rect().size, q, weak))
	elif weak: want_scale = minf(want_scale, [0.68, 0.8, 0.88, 0.95][q])
	# Assigning this reallocates the 3D framebuffer, and apply_quality() is called at
	# race start as well as from Settings. So it is only written when it differs: a
	# reallocation in the frame that also builds four cars is not free on any driver.
	if not is_equal_approx(vp.scaling_3d_scale, want_scale): vp.scaling_3d_scale = want_scale
	scale_ceiling = want_scale
	# The cap is a ceiling, not a target: a device that can only hold 40 still runs at
	# 40. Capping a phone at 30 because it picked the bottom preset made a game that was
	# perfectly capable of 60 feel broken, and "60 fps" is what was asked for.
	Engine.max_fps = 60
	# Anti-aliasing: the preset picks one, unless the player overrode it
	var aa: int = clampi(int(data.aa), -1, AA_NAMES.size() - 1)
	if aa < 0: aa = [0, 1, 2, 3][q]
	# MSAA on a tile-based mobile GPU is paid for in bandwidth, and beyond FXAA the
	# difference is invisible on a 6-inch screen.
	if mobile and aa >= 2: aa = 1
	# FXAA is a full-screen pass. On a device with 2 GB of memory and a render scale
	# already below 0.6 there is nothing left for it to fix, and it is a millisecond
	# the device does not have.
	if mobile and weak: aa = 0
	vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][aa]
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if aa == 1 else Viewport.SCREEN_SPACE_AA_DISABLED
	# Shadows: cascades near the car on the low end, four splits out to the horizon on top
	sun.shadow_enabled = q >= 1
	sun.directional_shadow_mode = [DirectionalLight3D.SHADOW_ORTHOGONAL, DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS, DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS][q]
	sun.directional_shadow_max_distance = [40.0, 65.0, 100.0, 150.0][q]
	sun.shadow_blur = [1.0, 1.4, 1.9, 2.4][q]
	sun.directional_shadow_split_1 = 0.1
	sun.directional_shadow_split_2 = 0.28
	sun.directional_shadow_split_3 = 0.6
	# Bloom and colour grading
	# Bloom and colour grading are the two effects that cost the most fill rate per
	# pixel, and bloom in particular asks a mobile driver for float render targets it
	# may handle badly. On a desktop they come with the top presets; on a phone they
	# are earned — ten seconds at 55 fps or better at High and above switches them on,
	# and if the device then collapses, the rescue floor turns them off and they stay
	# off for the rest of the session instead of being re-tried every minute.
	env.glow_enabled = (q >= 2 and not mobile) or (q >= 3 and proven)
	env.glow_intensity = [0.4, 0.5, 0.7, 0.9][q]
	env.glow_bloom = [0.0, 0.02, 0.06, 0.1][q]
	env.glow_hdr_threshold = 1.05
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT if q >= 3 else Environment.GLOW_BLEND_MODE_ADDITIVE
	env.adjustment_enabled = q >= 3 and (not mobile or proven)
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.1
	# World detail: grass, city lights and the draw distance
	# The world is still building when this runs on the first frame, so the wish is
	# stored on the world and honoured when the grass is actually created.
	world.grass_want = q > 0
	if world.has_node("grass"): world.get_node("grass").visible = q > 0
	world.night = [0.12, 0.3, 0.75][clampi(int(data.tod), 0, 2)]
	if world.lamp_mat != null:
		# Lamp heads: a dim warm bulb by day, the main source of light after dark
		world.lamp_mat.emission_energy_multiplier = [0.25, 0.9, 2.4][clampi(int(data.tod), 0, 2)]
	if world.city_mat != null: world.city_mat.set_shader_parameter("night", world.night)
	if world.far_mat != null: world.far_mat.set_shader_parameter("night", world.night)
	if decor.water != null: decor.water.visible = q >= 1
	env.fog_density = [0.007, 0.0045, 0.003, 0.0022][q]
	cam.far = [180.0, 300.0, 460.0, 620.0][q] if not mobile else [180.0, 260.0, 340.0, 380.0][q]
	# Two cascades instead of four, at every preset on a phone: the third and fourth
	# splits cover ground that is already inside the fog there, and each one is another
	# draw of the whole shadow-casting scene.
	if mobile:
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if q >= 1 else DirectionalLight3D.SHADOW_ORTHOGONAL
		sun.directional_shadow_max_distance = [40.0, 55.0, 75.0, 90.0][q]
		# The shadow atlas is one texture. At Godot's desktop default of 4096 x 4096 it
		# is 67 MB — most of what this game keeps resident — plus the bandwidth to fill
		# it every frame, on a device with 2 GB of memory in total. A phone gets 2048
		# from Medium up and 1024 at Low, whatever the preset says it looks like.
		var atlas: int = [1024, 2048, 2048, 2048][q]
		if atlas != atlas_size:
			atlas_size = atlas
			RenderingServer.directional_shadow_atlas_set_size(atlas, false)
		# The soft-shadow filter is 25 texture taps per shadowed pixel at SOFT_HIGH. It
		# was turned up for Ultra in 1.9 without a phone to try it on, which was a guess;
		# a phone keeps Godot's default and only a desktop pays for the top filter.
		RenderingServer.directional_soft_shadow_filter_set_quality(3)
	# Two shader switches that exist only for the bottom preset
	# Both of these are one extra texture sample in a fragment shader, and both of them
	# are the difference between a landscape and a painted carpet. They are on at every
	# preset now, including the bottom one: a low-end device gets fewer pixels, not a
	# different world.
	if world.ground is ShaderMaterial: world.ground.set_shader_parameter("detail_layers", 1.0)
	if env.sky != null: env.sky.sky_material.set_shader_parameter("cloud_detail", 1.0)
	if data.weather == 2: env.fog_density *= 3.0
	extras.rain.amount = [90, 160, 260, 360][q] if weak else [90, 200, 320, 460][q]
	extras.rain.emitting = data.weather == 1 and not safe
	extras.road.roughness = 0.15 if data.weather == 1 else 0.85
	extras.road.normal_enabled = q >= 2 and not safe
	sun.light_energy = 1.0 if data.weather == 0 else 0.5
	var t: int = clampi(int(data.tod), 0, TIMES.size() - 1)
	sun.light_energy *= [0.95, 0.9, 0.15][t]
	sun.light_color = [Color.WHITE, Color(1.0, 0.82, 0.6), Color(0.5, 0.6, 1.0)][t]
	env.ambient_light_color = [Color(0.36, 0.42, 0.55), Color(0.42, 0.38, 0.48), Color(0.16, 0.18, 0.32)][t]
	env.sky.sky_material.set_shader_parameter("top", [Color(0.2, 0.45, 0.85), Color(0.06, 0.1, 0.25), Color(0.005, 0.008, 0.03)][t])
	var horizon: Color = [Color(0.7, 0.82, 0.95), Color(0.95, 0.55, 0.35), Color(0.05, 0.06, 0.14)][t]
	env.sky.sky_material.set_shader_parameter("horizon", horizon)
	env.fog_light_color = horizon.lerp(World.MAPS[clampi(int(data.map), 0, World.MAPS.size() - 1)].mist, 0.35)
	env.fog_height = 1.0
	env.fog_density *= 0.6
	env.tonemap_exposure = 0.85
	env.tonemap_white = 1.0
	env.fog_height_density = 0.0 if safe else 0.025
	# The rescue floor. Nothing here is subtle: it is the difference between a game and
	# a still image on a device that is failing to draw the one it was given.
	if rescue:
		vp.scaling_3d_scale = minf(vp.scaling_3d_scale, 0.5)
		vp.msaa_3d = Viewport.MSAA_DISABLED
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
		env.glow_enabled = false
		env.adjustment_enabled = false
		env.fog_height_density = 0.0
		sun.shadow_enabled = false
		cam.far = 150.0
		extras.rain.amount = 60
	env.fog_sky_affect = 0.25
	# Fill light only where the sun does not cast: it stands in for the shadowing
	# that shapes the scene on the cheaper presets.
	fill.light_energy = 0.0 if safe else [0.3, 0.24, 0.12, 0.08][q]
	fill.light_color = [Color(0.62, 0.72, 0.95), Color(0.95, 0.72, 0.5), Color(0.35, 0.45, 0.85)][clampi(int(data.tod), 0, 2)]
	# Headlight beams only when the air is dark or thick enough to show them, and
	# longer and brighter on the presets that can afford the fill rate.
	if is_instance_valid(player):
		var dark: bool = t == 2 or data.weather != 0
		# Beams are two big additive cones: on the bottom preset they are pure fill
		# rate, so there they are simply absent.
		player.show_beams(dark and not safe and q >= 1, [0.1, 0.14, 0.18, 0.22][q], [10.0, 13.0, 16.0, 20.0][q])
	blur_rect.visible = q >= 1 and not safe
	road_mirror.size = [Vector2i(160, 90), Vector2i(224, 126), Vector2i(288, 162), Vector2i(384, 216)][q]
	sound.volumes(data.sfx, data.music)
	sound.loop("rain", data.weather == 1)
	sound.loop("music", true)

# Cycle a value into range, so a tap on "<" at the top wraps to the bottom
func cyc(v: int, step: int, n: int) -> int:
	return posmod(v + step, n)

# One line of the settings screen: name, a value in the middle, and arrows either
# side, which is how a console racing game lays this out and it works with touch.
func row(v: Node, title: String, value: String, step: Callable) -> void:
	var slab := PanelContainer.new()
	slab.add_theme_stylebox_override("panel", Clay.flat(Color(0.86, 0.9, 1.0), 20.0, 12.0, 0.55))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	slab.add_child(h)
	var l := label(h, title, 26)
	l.custom_minimum_size.x = 250
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_color", Clay.INK)
	l.add_theme_constant_override("outline_size", 0)
	var mid := label(h, value, 26)
	row_labels[title] = mid
	mid.custom_minimum_size.x = 200
	mid.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mid.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	mid.add_theme_color_override("font_color", Clay.INK)
	mid.add_theme_constant_override("outline_size", 0)
	for dir in [-1, 1]:
		var b := Button.new()
		b.text = "<" if dir < 0 else ">"
		b.custom_minimum_size = Vector2(60, 50)
		b.add_theme_font_size_override("font_size", 26)
		Clay.dress(b, Clay.CREAM if dir < 0 else Clay.MINT)
		b.pressed.connect(step.bind(dir), CONNECT_DEFERRED)
		h.add_child(b)
	v.add_child(slab)

# The way out of any sub-screen. It is a Control added last, in the corner, at a
# position measured from the viewport, so nothing that scrolls, rebuilds or is drawn
# later can cover it: the settings screen used to put "Back" in the header grid, where
# the clay card started 13 pixels below it and the button disappeared underneath.
func back_button() -> void:
	var vs: Vector2 = get_viewport().get_visible_rect().size
	var b := Button.new()
	b.text = "Back"
	b.custom_minimum_size = Vector2(170, 60)
	b.size = Vector2(170, 60)
	b.position = Vector2(vs.x - 186.0, 12.0)
	b.add_theme_font_size_override("font_size", 28)
	Clay.dress(b, Clay.PEACH)
	b.pressed.connect(show_menu, CONNECT_DEFERRED)
	b.process_mode = Node.PROCESS_MODE_ALWAYS
	ui.add_child(b)
	in_sub = true

func head(v: Node, text: String) -> void:
	# A section title that is itself a lump of clay, so the panel reads top to bottom
	# as one material instead of a list with bold words splashed on it.
	var pill := PanelContainer.new()
	pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	pill.add_theme_stylebox_override("panel", Clay.flat(Color(0.42, 0.78, 1.0), 18.0, 8.0, 0.4))
	var l := label(pill, text, 28)
	l.add_theme_color_override("font_color", Color(0.06, 0.16, 0.3))
	l.add_theme_constant_override("outline_size", 0)
	var wrap := HBoxContainer.new()
	wrap.add_child(pill)
	v.add_child(wrap)

# What a row should say, worked out from the data. One function, so a row that is
# changed in place and a row that is built cannot disagree.
func row_text(title: String) -> String:
	var q: int = clampi(int(data.quality), 0, PRESETS.size() - 1)
	match title:
		"Quality preset": return PRESETS[q]
		"Anti-aliasing":
			var aa: int = clampi(int(data.aa), -1, AA_NAMES.size() - 1)
			return "Auto (" + AA_NAMES[[0, 1, 2, 3][q]] + ")" if aa < 0 else AA_NAMES[aa]
		"Show FPS": return "On" if data.fps_show else "Off"
		"Camera": return CAM_MODES[clampi(int(data.cam), 0, CAM_MODES.size() - 1)]
		"Map (rebuilds)": return map_name()
		"Weather": return WEATHER[clampi(int(data.weather), 0, WEATHER.size() - 1)]
		"Time of day": return TIMES[clampi(int(data.tod), 0, TIMES.size() - 1)]
		"Rivals": return LEVELS[clampi(int(data.level), 0, LEVELS.size() - 1)]
	return ""

func refresh_rows() -> void:
	for title in row_labels:
		var l = row_labels[title]
		if is_instance_valid(l): l.text = row_text(title)

func settings() -> void:
	row_labels.clear()
	var g := screen("Settings. ")
	if safe: button(g, "Safe mode is ON: turn it off and rebuild", safe_off)
	# Eleven rows and three sliders do not fit on a phone in portrait, so they live on
	# a card that scrolls instead of running off the bottom of the screen.
	var vs: Vector2 = get_viewport().get_visible_rect().size
	var top: float = 196.0 if vs.y > 640.0 else 150.0
	var card := Clay.Card.new()
	card.tint = Clay.CARD
	card.position = Vector2(52, top)
	card.size = Vector2(vs.x - 104.0, vs.y - top - 30.0)
	ui.add_child(card)
	var sc := ScrollContainer.new()
	sc.position = card.position + Vector2(26, 22)
	sc.size = card.size - Vector2(52, 38)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	ui.add_child(sc)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 14)
	sc.add_child(box)
	head(box, "VIDEO")
	row(box, "Quality preset", row_text("Quality preset"), func(d: int): set_opt("quality", cyc(clampi(int(data.quality), 0, 3), d, PRESETS.size())))
	row(box, "Anti-aliasing", row_text("Anti-aliasing"), func(d: int): set_opt("aa", cyc(clampi(int(data.aa), -1, 3) + 1, d, AA_NAMES.size() + 1) - 1))
	row(box, "Show FPS", row_text("Show FPS"), func(_d: int): set_opt("fps_show", not data.fps_show))
	head(box, "CONTROLS")
	row(box, "Camera", row_text("Camera"), func(d: int): set_opt("cam", cyc(clampi(int(data.cam), 0, CAM_MODES.size() - 1), d, CAM_MODES.size())))
	head(box, "RACE")
	row(box, "Map (rebuilds)", row_text("Map (rebuilds)"), func(d: int): change_map(d))
	row(box, "Weather", row_text("Weather"), func(d: int): set_opt("weather", cyc(clampi(int(data.weather), 0, 2), d, WEATHER.size())))
	row(box, "Time of day", row_text("Time of day"), func(d: int): set_opt("tod", cyc(clampi(int(data.tod), 0, 2), d, TIMES.size())))
	row(box, "Rivals", row_text("Rivals"), func(d: int): set_opt("level", cyc(clampi(int(data.level), 0, 2), d, LEVELS.size())))
	head(box, "THIS DEVICE")
	row(box, "Graphics budget", "%.0f%% of the screen" % (get_viewport().scaling_3d_scale * 100.0), func(_d: int): show_diag())
	var copy := button(box, "Copy device report", copy_diag)
	copy.custom_minimum_size = Vector2(460, 74)
	head(box, "AUDIO")
	slider(box, "Steering", "sens")
	slider(box, "Sound", "sfx")
	slider(box, "Music", "music")
	back_button()

# Change one option and rebuild the screen in place: same save path as change(),
# but it comes back to Settings instead of dumping the player in the main menu.
func set_opt(key: String, value) -> void:
	data[key] = value
	if key == "quality" and int(value) >= 0:
		data.ceiling = int(value)
		# Choosing a preset in Settings is a decision about quality, not a bug report,
		# so it clears the rescue floor and gives the device its preset back.
		rescue = false
		rescue_t = 0.0
		recover_t = 0.0
	sanitize()
	save()
	apply_quality()
	# Update the word, not the screen: rebuilding on every tap made the whole page
	# flash, which reads as the game interrupting you.
	refresh_rows()

const PASTELS := [Color(0.78, 0.88, 1.0), Color(0.79, 0.94, 0.85), Color(1.0, 0.87, 0.78), Color(0.87, 0.83, 1.0), Color(0.98, 0.96, 0.9)]

func button(parent: Node, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(460, 62)
	b.add_theme_font_size_override("font_size", 30)
	Clay.dress(b, PASTELS[parent.get_child_count() % PASTELS.size()])
	b.pressed.connect(action, CONNECT_DEFERRED)
	parent.add_child(b)
	return b

func label(parent: Node, text: String, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 6)
	parent.add_child(l)
	return l

func clear_ui() -> void:
	for c in ui.get_children(): c.queue_free()

# Leaving a race used to leave the cars simulating behind the menu, and freeing them
# immediately in start() left dangling references behind. Do it in one place.
func teardown() -> void:
	racing = false
	boosting = false
	blur_amount = 0.0
	road_mirror.render_target_update_mode = SubViewport.UPDATE_DISABLED
	for c in cars:
		if is_instance_valid(c):
			c.set_physics_process(false)
			c.queue_free()
	cars = []
	player = null
	race_probe = null
	race_probe_at = null
	ghost.hide()

# The report on screen. A phone has no log and no file manager, and "it crashed" is not
# something anyone can act on; this is the sentence to send instead.
func show_diag() -> void:
	var g := screen("Device report. Copy it and send it if something goes wrong.")
	var vs: Vector2 = get_viewport().get_visible_rect().size
	var card := Clay.Card.new()
	card.tint = Clay.CARD
	card.position = Vector2(40, 170)
	card.size = Vector2(vs.x - 80.0, vs.y - 250.0)
	ui.add_child(card)
	var sc := ScrollContainer.new()
	sc.position = card.position + Vector2(24, 18)
	sc.size = card.size - Vector2(48, 34)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	ui.add_child(sc)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(box)
	var l := label(box, device_report(), 22)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(sc.size.x - 24.0, 0)
	button(box, "Copy to clipboard", copy_diag)
	back_button()

func copy_diag() -> void:
	DisplayServer.clipboard_set(device_report())
	print(device_report())

func reset_profile() -> void:
	for path in [SAVE, SAVE_BAK, SAVE_TMP, GHOST, STAGE]:
		DirAccess.remove_absolute(path)
	data = fresh_data()
	if data.quality < 0: data.quality = 1
	confirm_reset = false
	save()
	apply_quality()
	show_menu("Profile erased. ")

func clear_safe() -> void:
	var f := FileAccess.open(SAFE_FILE, FileAccess.WRITE)
	if f != null:
		f.store_string("0")
		f.close()

func safe_off() -> void:
	clear_safe()
	safe = false
	# No restart needed any more: the scene rebuilds itself from the same save.
	get_tree().paused = false
	get_tree().reload_current_scene()

func map_name() -> String:
	return World.MAPS[clampi(int(data.map), 0, World.MAPS.size() - 1)].name

# Each map generates its own ring, terrain and scenery, so switching one is a scene
# reload rather than patching a built world. It costs a second of black screen on the
# way in, which is the same thing a cold start costs.
func change_map(d: int) -> void:
	data.map = posmod(int(data.map) + d, World.MAPS.size())
	save()
	get_tree().paused = false
	get_tree().reload_current_scene()

func change(key: String, value) -> void:
	data[key] = value
	save()
	apply_quality()
	show_menu()

func screen(message: String) -> GridContainer:
	mark("menu")
	in_sub = false
	get_tree().paused = false
	confirm_reset = false
	teardown()
	marker.hide()
	for k in ["engine", "tyre"]: sound.loop(k, false)
	clear_ui()
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.03, 0.08, 0.6)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.add_child(shade)
	var v := VBoxContainer.new()
	v.position = Vector2(60, 30)
	v.add_theme_constant_override("separation", 8)
	ui.add_child(v)
	var vs: Vector2 = get_viewport().get_visible_rect().size
	# The title and this line are the whole header. It is measured, not guessed: the
	# corner buttons and the cards below start under whatever this actually is.
	var title := label(v, "PROJECT NITRO", 64 if vs.y < 800.0 else 78)
	title.add_theme_color_override("font_color", Color(1.0, 0.65, 0.15))
	label(v, "%sCredits %d   ·   v%s" % [message, data.credits, VER], 26)
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 14)
	g.add_theme_constant_override("v_separation", 8)
	v.add_child(g)
	return g

func slider(g: Node, title: String, key: String) -> void:
	var h := HBoxContainer.new()
	g.add_child(h)
	label(h, title, 28).custom_minimum_size.x = 120
	var s := HSlider.new()
	s.max_value = 1.0
	s.step = 0.1
	s.value = data[key]
	s.custom_minimum_size = Vector2(330, 60)
	Clay.dress_slider(s)
	# Update in memory while dragging, write the file once the drag ends: a save is a
	# rename plus a backup copy, which is too much work to do ten times a second.
	s.value_changed.connect(func(x):
		data[key] = x
		sound.volumes(data.sfx, data.music))
	s.drag_ended.connect(func(_changed: bool): save())
	h.add_child(s)

func show_menu(message := "") -> void:
	# The confirm state survives exactly one rebuild of this screen
	var confirm := confirm_reset
	confirm_reset = false
	var g := screen(message)
	var c: Dictionary = Car.CARS[data.car]
	var owned: bool = data.car in data.owned
	button(g, "Car: %s%s" % [c.name, "" if owned else " (locked)"], func(): change("car", (data.car + 1) % 3))
	button(g, "Mode: " + MODES[mode], func():
		mode = (mode + 1) % MODES.size()
		show_menu())
	button(g, "Start", func():
		start_a = -1.0
		start()).disabled = not owned
	if owned: button(g, "Garage", garage)
	else: button(g, "Buy for %d" % c.price, buy).disabled = data.credits < c.price
	button(g, "Map: " + map_name(), func(): change_map(1))
	button(g, "Weather: " + WEATHER[data.weather], func(): change("weather", (data.weather + 1) % 3))
	button(g, "Settings: " + PRESETS[clampi(int(data.quality), 0, PRESETS.size() - 1)], settings)
	button(g, "Camera: " + CAM_MODES[data.cam], func(): change("cam", (int(data.cam) + 1) % CAM_MODES.size()))
	label(g, "Best: race %.1fs, trial %.1fs, drift %d" % [data.best, data.best_trial, data.best_drift], 22)
	if safe: button(g, "Safe mode is ON: turn it off", safe_off)
	if confirm:
		button(g, "Tap again to erase everything", reset_profile)
	else:
		button(g, "Reset profile", func():
			confirm_reset = true
			show_menu("Warning: the next tap erases credits, cars and records. "))
	button(g, "Time: " + TIMES[data.tod], func(): change("tod", (data.tod + 1) % 3))
	button(g, "Rivals: " + LEVELS[data.level], func(): change("level", (data.level + 1) % 3))
	button(g, "World map", world_map)
	button(g, "Profile", profile)
	slider(g, "Steer", "sens")
	slider(g, "Sound", "sfx")
	slider(g, "Music", "music")

const GOALS := [["first", "First finish", 100], ["win", "Win a circuit race", 200], ["fast", "Reach 150 km/h", 200], ["km", "Drive 10 km", 250], ["drift", "500 drift points", 300], ["orbs", "Collect all 20 orbs", 500], ["marks", "Find all 4 landmarks", 400], ["garage", "Own all 3 cars", 300]]

func met(id: String) -> bool:
	var s: Dictionary = data.stats
	match id:
		"first": return s.races >= 1
		"win": return s.wins >= 1
		"fast": return s.top >= 150.0
		"km": return s.km >= 10.0
		"drift": return data.best_drift >= 500
		"orbs": return data.orbs.size() >= 20
		"marks": return data.found.size() >= 4
	return data.owned.size() >= 3

func award() -> void:
	for g in GOALS:
		if g[0] not in data.done and met(g[0]):
			data.done.append(g[0])
			data.credits = int(data.credits) + g[2]
			sound.shot("coin")
			save()

func profile() -> void:
	award()
	var g := screen("Profile. ")
	var s: Dictionary = data.stats
	back_button()
	label(g, "Races %d  Wins %d\n%.1f km  Top %d km/h" % [s.races, s.wins, s.km, s.top], 24)
	for goal in GOALS:
		label(g, "%s %s (+%d)" % ["DONE" if goal[0] in data.done else "-", goal[1], goal[2]], 28)

func world_map() -> void:
	var g := screen("Explore: pick a start. ")
	var places := ["Desert", "Alpine", "Valley", "Neon city"]
	for i in 4:
		button(g, places[i], func():
			mode = 3
			start_a = 0.3 + i * PI / 2.0
			start()).disabled = data.car not in data.owned
	back_button()
	var chart := Minimap.new()
	chart.main = self
	chart.position = Vector2(1000, 180)
	chart.scale = Vector2(1.4, 1.4)
	ui.add_child(chart)
	var found := ""
	for key in routes.marks: found += (key if key in data.found else "???") + "\n"
	var l := label(ui, found, 28)
	l.position = Vector2(1000, 460)

func garage() -> void:
	var g := screen("Garage. ")
	var i: int = data.car
	button(g, "Paint %d of %d" % [int(data.paint[i]) + 1, PAINTS.size()], func():
		data.paint[i] = (int(data.paint[i]) + 1) % PAINTS.size()
		save()
		garage())
	for k in 3:
		var lv := int(data.up[i][k])
		var b := button(g, "%s %d/3%s" % [["Engine", "Tyres", "Nitro"][k], lv, "" if lv == 3 else ": %d" % (200 * (lv + 1))], upgrade.bind(k))
		b.disabled = lv == 3 or data.credits < 200 * (lv + 1)
	back_button()

func upgrade(k: int) -> void:
	var lv := int(data.up[data.car][k])
	var cost := 200 * (lv + 1)
	if lv < 3 and data.credits >= cost:
		data.credits = int(data.credits) - cost
		data.up[data.car][k] = lv + 1
		save()
	garage()

func buy() -> void:
	var price: int = Car.CARS[data.car].price
	if data.credits >= price and data.car not in data.owned:
		data.credits = int(data.credits) - price
		data.owned.append(data.car)
		save()
	show_menu()

# The icons are drawn by tools/make_icons.py and cached once: twelve loads is twelve
# files, not twelve textures per race. Missing art falls back to a text button, so a
# broken import is a plain HUD rather than an invisible control.
static var icons := {}

func icon(name: String) -> Texture2D:
	if not icons.has(name):
		var path := "res://ui/%s.png" % name
		icons[name] = load(path) if ResourceLoader.exists(path) else null
	return icons[name]

# A held button. TouchScreenButton is used rather than a Control because it keeps its
# own press handling through a finger sliding off it, which is the case that leaves a
# throttle stuck on.
func pad(action: String, art: String, pos: Vector2, width := 170.0) -> TouchScreenButton:
	var tex := icon(art)
	if tex == null:
		touch(action, action.to_upper(), pos, Vector2(width, width * 0.8))
		return null
	var b := TouchScreenButton.new()
	var k: float = width / float(tex.get_width())
	b.scale = Vector2.ONE * k
	# The shape lives in the node's local space, so it is the texture's size (plus a
	# little forgiveness for a thumb), not the on-screen size: multiplying both the
	# node and the shape by the scale would shrink the touch area by the square.
	b.shape = RectangleShape2D.new()
	b.shape.size = Vector2(tex.get_width(), tex.get_height()) * 1.12
	b.position = fit(pos - tex.get_size() * k * 0.5, tex.get_size() * k)
	b.action = action
	b.passby_press = true
	b.texture_normal = tex
	ui.add_child(b)
	return b

# A button you press once. TextureButton, not Button with an icon: a Button sizes
# itself to its icon's native pixels, so a 192-pixel icon made every one of these
# buttons 200 pixels wide whatever size was asked for, and they overlapped each other
# across the top of the screen.
func icon_button(art: String, action: Callable, at: Vector2, width: float) -> TextureButton:
	var b := TextureButton.new()
	b.texture_normal = icon(art)
	b.ignore_texture_size = true
	b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	b.custom_minimum_size = Vector2(width, width)
	b.size = Vector2(width, width)
	b.position = fit(at, Vector2(width, width))
	b.modulate = Color(1, 1, 1, 0.92)
	b.pressed.connect(action, CONNECT_DEFERRED)
	b.button_down.connect(func(): b.modulate = Color(0.62, 0.8, 1.0, 1.0))
	b.button_up.connect(func(): b.modulate = Color(1, 1, 1, 0.92))
	b.process_mode = Node.PROCESS_MODE_ALWAYS
	ui.add_child(b)
	return b

# Keep a rect inside the screen with a margin. The layout is already measured from the
# corners, but a button that is off-screen cannot be pressed and cannot be seen, and
# that is not a failure mode worth leaving to arithmetic on a device nobody has tested.
func fit(at: Vector2, size: Vector2) -> Vector2:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var m := 6.0
	return Vector2(clampf(at.x, m, maxf(m, vp.x - size.x - m)), clampf(at.y, m, maxf(m, vp.y - size.y - m)))

func touch(action: String, text: String, pos: Vector2, size := Vector2(150, 130)) -> void:
	var b := TouchScreenButton.new()
	b.shape = RectangleShape2D.new()
	b.shape.size = size
	b.position = fit(pos - size * 0.5, size)
	b.action = action
	b.passby_press = true
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.05, 0.1, 0.5)
	bg.size = size
	bg.position = -size / 2
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(bg)
	var l := label(bg, text, 28)
	l.size = size
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ui.add_child(b)

# No button, no fixed engine-off state: this is now only the keyboard action (E) and
# the way a test starts a car by hand.
func ignite() -> void:
	if not is_instance_valid(player) or player.engine or player.crank > 0.0: return
	player.start_engine()
	sound.shot("beep")

func recover() -> void:
	if not is_instance_valid(player) or not racing: return
	player.place(TAU * (player.passed % CPS) / CPS, 0.0)
	player.freeze = false
	sound.shot("beep")

func cycle_cam() -> void:
	cam_mode = (cam_mode + 1) % CAM_MODES.size()
	data.cam = cam_mode
	save()
	if is_instance_valid(cam_tag): cam_tag.text = CAM_MODES[cam_mode]

func start() -> void:
	mark("race start")
	# A new race gets a new measurement: the changes spent in the last one do not count,
	# and neither does the scale that failed there.
	scale_changes = 0
	fail_scale = 1.0
	scale_t = 0.0
	slow = 0.0
	res_up = 0.0
	clear_ui()
	teardown()
	cars = []
	for i in (4 if mode == 0 else 1):
		var c = Car.new()
		add_child(c)
		c.setup(data.car, world, PAINTS[int(data.paint[data.car])] if i == 0 else [Color.YELLOW, Color.PURPLE, Color.WHITE][i - 1], data.up[data.car] if i == 0 else [0, 0, 0])
		c.ai = i > 0
		c.skill = 0.85 + i * 0.05
		if i > 0:
			c.cfg.top *= [0.82, 0.92, 1.02][data.level]
			c.lane = (i - 2) * 3.0
			c.bold = data.level == 2
		if i == 0 and data.tod == 2:
			var lamp := SpotLight3D.new()
			lamp.position = Vector3(0, 1.0, 2.0)
			lamp.rotation = Vector3(-0.08, PI, 0)
			lamp.spot_range = 45.0
			lamp.spot_angle = 32.0
			lamp.light_energy = 5.0
			c.add_child(lamp)
		# Two rows of two, nine metres apart: the old grid put every car inside the
		# one in front, which is why the field arrived at turn one as a cube of cars.
		c.place(-0.03 - 0.045 * (i / 2), -2.6 if i % 2 == 0 else 2.6)
		c.delay = 0.3 * i
		if i == 0:
			# A probe parented to the player: the paint reflects the valley instead of
			# a flat sky colour. Only the top two presets pay for it.
			var probe := ReflectionProbe.new()
			probe.size = Vector3(26, 12, 26)
			probe.update_mode = ReflectionProbe.UPDATE_ONCE
			probe.box_projection = true
			probe.intensity = 0.8
			# A single cube bake, not a per-frame render: cheap enough to keep on a
			# phone once it has been tuned up to High, and it is what stops the paint
			# looking like flat plastic.
			# A phone gets one only after it has proved it can hold 55 fps, and the bake
			# is deferred past race start: a cubemap of the whole valley in the same
			# frame as four cars, the HUD and eight touch pads is the most expensive
			# frame this game has, and on a mobile driver it is also the first cube
			# allocation of the session.
			# A phone gets one only after it has proved it can hold 55 fps, and it is not
			# added to the tree here at all: adding a ReflectionProbe is what bakes it —
			# six faces of the whole valley in one frame — and this is the frame that
			# also builds four cars, the HUD and eight touch pads. It joins the car
			# during the countdown instead, where a frame costs nothing.
			probe.visible = not safe and int(data.quality) >= 2 and (not mobile or proven)
			if probe.visible:
				race_probe = probe
				race_probe_at = c
		c.freeze = true
		cars.append(c)
	player = cars[0]
	mark("race: cars")
	apply_quality()
	mark("race: effects")
	rec = []
	ghost_path = []
	if mode == 1 and FileAccess.file_exists(GHOST):
		var stored = FileAccess.open(GHOST, FileAccess.READ).get_var()
		if stored is Array: ghost_path = stored
	ghost.hide()
	if mode == 3 and start_a >= 0.0: player.place(start_a, 0.0)
	time = -3.0
	for c in cars: c.engine = true
	cam_mode = clampi(int(data.cam), 0, CAM_MODES.size() - 1)
	orbit = 0.0
	racing = true
	finished = false
	marker.visible = mode != 2 and mode != 3
	counted = 0
	leg = 0
	targets.clear()
	remaining = 45.0 if mode == 6 else (75.0 if mode == 5 else 20.0)
	if mode == 5:
		for i in 10:
			var a := (i + 1) * TAU / 30.0
			var r: float = world.track_r(a) + (12.5 if i % 2 else -12.5)
			targets.append(Vector3(cos(a) * r, world.height(cos(a) * r, sin(a) * r), sin(a) * r))
	if mode == 6:
		for key in ["Sky bridge", "Glow cave", "Windmill", "Radio mast"]: targets.append(routes.marks[key])
	score = 0.0
	for n in extras.orbs.size(): extras.orbs[n].visible = mode == 3 and n not in data.orbs
	var s := get_viewport().get_visible_rect().size
	info = label(ui, "", 30)
	info.position = Vector2(24, 16)
	mark("race: hud")
	big = label(ui, "", 130)
	big.size = s
	big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	big.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	big.mouse_filter = Control.MOUSE_FILTER_IGNORE
	beep_at = 0
	slow = 0.0
	# The speed readout is the one number a player looks at, so it gets the middle of
	# the top of the screen at a size you can read at a glance, with the gear beside
	# it and the nitro bar underneath.
	big_speed = label(ui, "0", 96)
	big_speed.position = Vector2(s.x * 0.5 - 200, 0)
	big_speed.size = Vector2(400, 104)
	big_speed.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var unit := label(ui, "KM/H", 24)
	unit.position = Vector2(s.x * 0.5 - 200, 100)
	unit.size = Vector2(400, 28)
	unit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	unit.add_theme_color_override("font_color", Color(1.0, 0.72, 0.2))
	# The gear sits beside the unit rather than floating over the corner of the number,
	# where it read as a stray digit next to the speed.
	gear_tag = label(ui, "", 26)
	gear_tag.position = Vector2(s.x * 0.5 + 86, 98)
	gear_tag.size = Vector2(120, 30)
	gear_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	gear_tag.add_theme_color_override("font_color", Color(0.7, 0.92, 1.0, 0.95))
	bar = ProgressBar.new()
	bar.position = Vector2(s.x * 0.5 - 150, 132)
	bar.size = Vector2(300, 14)
	var filled := StyleBoxFlat.new()
	filled.bg_color = Color(0.2, 0.85, 1.0, 0.95)
	filled.set_corner_radius_all(7)
	var empty := StyleBoxFlat.new()
	empty.bg_color = Color(0.05, 0.08, 0.14, 0.75)
	empty.set_corner_radius_all(7)
	bar.add_theme_stylebox_override("fill", filled)
	bar.add_theme_stylebox_override("background", empty)
	bar.max_value = 1.0
	bar.step = 0.01
	bar.show_percentage = false
	ui.add_child(bar)
	map = Minimap.new()
	map.main = self
	map.position = fit(Vector2(s.x - 196.0, 104.0), Vector2(156.0, 156.0))
	map.scale = Vector2(0.8, 0.8)
	ui.add_child(map)
	# Thumbs live in the bottom corners, and every position is measured from a corner
	# with a margin, because a phone is not 1280x720 and hard-coded pixels put buttons
	# half off the screen. r is the radius of the biggest pad.
	var w: float = s.x
	var h: float = s.y
	var m: float = 14.0
	var r: float = clampf(minf(w, h) * 0.105, 50.0, 92.0)
	var step: float = r * 2.4
	# Steering, bottom left
	pad("left", "left", Vector2(m + r, h - m - r), r * 2.0)
	pad("right", "right", Vector2(m + r + step, h - m - r), r * 2.0)
	# Pedals, bottom right
	pad("gas", "gas", Vector2(w - m - r, h - m - r), r * 2.0)
	pad("brake", "brake", Vector2(w - m - r - step, h - m - r), r * 2.0)
	# Nitro and handbrake above the pedals, where a right thumb can reach without
	# letting go of the throttle.
	# 3r up from the bottom margin clears the pedal row by a thumb's width: the old
	# 2.16r spacing put nitro and drift on top of gas and brake.
	pad_nitro = pad("nitro", "nitro", Vector2(w - m - r * 0.9, h - m - r * 3.1), r * 1.6)
	pad("drift", "drift", Vector2(w - m - r * 0.9 - step * 0.86, h - m - r * 3.1), r * 1.6)
	# Once-per-race buttons, top left under the readout, and top right beside the map.
	var ic: float = clampf(r * 0.86, 44.0, 74.0)
	cam_btn = icon_button("cam", cycle_cam, Vector2(m, 134.0), ic)
	cam_tag = label(ui, CAM_MODES[clampi(cam_mode, 0, CAM_MODES.size() - 1)], 18)
	cam_tag.position = Vector2(m + 2.0, 134.0 + ic + 2.0)
	pad("reset", "reset", Vector2(m + ic * 0.5, 134.0 + ic * 2.6), ic)
	menu_btn = icon_button("menu", show_menu, Vector2(w - m - ic, 8.0), ic)
	mark("race: pads")
	pause_btn = icon_button("pause", func(): get_tree().paused = not get_tree().paused, Vector2(w - m - ic * 2.2, 8.0), ic)

func progress(c) -> float:
	var t: Vector3 = world.track_point(TAU * (c.passed % CPS) / CPS)
	return c.passed * 1000.0 - Vector2(c.position.x - t.x, c.position.z - t.z).length()

# Android's back gesture and the Escape key. From a sub-screen it goes back to the
# menu, from a race it opens the menu, and from the menu it does nothing rather than
# quitting the game out from under someone who brushed the gesture.
func _input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"): return
	if in_sub: show_menu()
	elif racing: show_menu()
	get_viewport().set_input_as_handled()

func _physics_process(dt: float) -> void:
	if not racing: return
	time += dt
	# There is no ignition any more. The engine is on from the start of the race, the
	# countdown runs itself, and nothing about driving depends on finding a button
	# first: "press START before the car will move" was a deadlock in three releases
	# and it gated the nitro boost, which is why nitro looked broken too.
	if is_instance_valid(player) and not player.engine: player.engine = true
	if Input.is_action_just_pressed("start_engine"): ignite()
	if Input.is_action_just_pressed("camera"): cycle_cam()
	# The reset button was drawn from the start and never connected to anything. It is
	# now a real recover: back onto the road at the current progress, upright, stopped.
	if Input.is_action_just_pressed("reset"): recover()
	if mode == 1 and time >= 0.0: replay()
	if time > 10.0: mark("racing fine")
	# The reflection bake, half a second into the countdown, where a frame is free.
	if is_instance_valid(race_probe) and time > -2.4:
		if is_instance_valid(race_probe_at): race_probe_at.add_child(race_probe)
		race_probe = null
		race_probe_at = null
	var place := 1
	var player_prog := progress(player)
	for c in cars:
		c.freeze = time < 0.0
		# Only count checkpoints once the race is actually running. The grid is placed
		# inside the first checkpoint's radius, so without this every car is credited
		# with a checkpoint (and Checkpoint Rush a free five seconds) before the start.
		if time > 0.0:
			var t: Vector3 = world.track_point(TAU * (c.passed % CPS) / CPS)
			if Vector2(c.position.x - t.x, c.position.z - t.z).length() < 18.0: c.passed += 1
		if c != player and progress(c) > player_prog: place += 1
	feel(dt)
	# The pillar marks the next checkpoint; it is 30 m tall and it does not need to be
	# re-derived from the terrain function sixty times a second.
	marker_t += dt
	if marker_t > 0.1:
		marker_t = 0.0
		marker.position = world.track_point(TAU * (player.passed % CPS) / CPS) + Vector3.UP * 15.0
	var v_signed: float = player.linear_velocity.dot(player.global_basis.z)
	var kmh: float = absf(v_signed) * 3.6
	var gear := mini(int(kmh / 35.0) + 1, 6)
	var rpm := 900 + int(fmod(kmh, 35.0) / 35.0 * 6000.0)
	var lap := clampi(player.passed / CPS + 1, 1, LAPS)
	if mode == 4 and time > 0.0:
		remaining += (player.passed - counted) * 5.0 - dt
		counted = player.passed
	var fps := measured_fps()
	var success := false
	if mode >= 5 and time > 0.0:
		remaining -= dt
		var goal_at := targets[leg]
		marker.position = goal_at + Vector3.UP * 15.0
		if Vector2(player.position.x - goal_at.x, player.position.z - goal_at.z).length() < (9.0 if mode == 5 else 28.0):
			leg += 1
			sound.shot("coin")
			if mode == 6: remaining += 25.0
			success = leg == targets.size()
			leg = mini(leg, targets.size() - 1)
	hud_t += dt
	var hud_now := hud_t >= HUD_STEP
	if hud_now: hud_t = 0.0
	big.text = str(ceili(-time)) if time < 0.0 else ("GO" if time < 1.0 else "")
	if hud_now:
		var status := "%.1f s   %d FPS" % [maxf(time, 0.0), fps] if data.fps_show else "%.1f s" % maxf(time, 0.0)
		var goal := "Lap %d/%d   position %d/%d" % [lap, LAPS, place, cars.size()]
		if mode == 2: goal = "Drift score %d   time left %d" % [score, maxi(0, 90 - int(maxf(time, 0.0)))]
		if mode == 3: goal = "Orbs %d/20   landmarks %d/4" % [data.orbs.size(), data.found.size()]
		if mode == 4: goal = "Checkpoints %d   time left %d" % [player.passed, ceili(remaining)]
		if mode >= 5: goal = "%s %d/%d   time left %d" % ["Flag" if mode == 5 else "Parcel stop", leg, targets.size(), ceili(remaining)]
		if is_instance_valid(big_speed): big_speed.text = "%d" % int(kmh)
		if is_instance_valid(gear_tag): gear_tag.text = "gear N" if absf(v_signed) < 1.0 else "gear %d" % gear
		info.text = "%d km/h   gear %d   %d rpm\n%s\n%s" % [kmh, gear, rpm, goal, status + "   car %d%%" % player.health]
		bar.value = player.nitro
		# The nitro pad fades out as the bottle empties: the button was "not working"
		# because nothing on screen said the bottle was dry.
		if is_instance_valid(pad_nitro):
			pad_nitro.modulate = Color(1, 1, 1, 0.35 + 0.65 * clampf(player.nitro, 0.0, 1.0))
		map.queue_redraw()
	var tick := ceili(-time) if time < 0.0 else 0
	if time < 1.0 and tick + 1 != beep_at:
		beep_at = tick + 1
		sound.shot("beep" if tick > 0 else "coin")
	# One preset step in either direction, once per launch, after a few seconds of
	# real racing. Dynamic resolution handles dips; this handles a phone that was
	# simply given the wrong preset, without asking the player to guess.
	# The preset adapts for the whole race instead of being decided once, four seconds
	# in. "Ultra does not run on my phone" is not a setting problem, it is a game that
	# handed a phone a preset it could not hold and then never took it back. It now walks
	# down until the frame rate is playable, and back up (never above the preset chosen in
	# Settings) when there is room.
	if time > 3.0:
		tune_time += dt
		tune_fps += fps
		tune_frames += 1
		if tune_time > 3.0 and tune_frames > 30:
			var avg: float = tune_fps / maxf(1.0, float(tune_frames))
			tune_time = 0.0
			tune_fps = 0.0
			tune_frames = 0
			var q: int = clampi(int(data.quality), 0, PRESETS.size() - 1)
			var cap: int = clampi(int(data.ceiling), 0, PRESETS.size() - 1)
			# The preset is the player's decision — choosing Ultra and being handed High
			# is the thing they complained about. Resolution absorbs a slow device first;
			# the preset only gives way once the resolution is already at its floor and
			# the game is still unplayable.
			var floor_scale: bool = get_viewport().scaling_3d_scale <= 0.36
			if avg < 24.0 and q > 0 and floor_scale:
				data.quality = q - 1
				# A new preset is a new render budget, so the ration starts again: with
				# ten changes spent at Ultra the governor had no moves left for High.
				scale_changes = 0
				fail_scale = 1.0
				save()
				apply_quality()
				print("quality %d -> %d at %.0f fps" % [q, data.quality, avg])
			elif avg > 57.0 and q < cap and get_viewport().scaling_3d_scale >= scale_ceiling * 0.98:
				data.quality = q + 1
				scale_changes = 0
				save()
				apply_quality()
				print("quality %d -> %d at %.0f fps" % [q, data.quality, avg])
	# Dynamic resolution: if the device cannot hold a playable rate, give up 3D
	# resolution rather than the preset. Far less visible than dropping detail, and
	# it is what keeps the frame rate up on a phone the preset was too generous for.
	# Catastrophic frames get a much shorter fuse: at four frames a second, a second
	# and a half of waiting is six wasted frames.
	if time > 1.5:
		var vps := get_viewport()
		var terrible: bool = fps < 20.0
		var now := Time.get_ticks_msec() / 1000.0
		slow = slow + dt if fps < 26.0 else maxf(0.0, slow - dt * 0.5)
		# Everything below moves the render scale, and moving it is a framebuffer
		# reallocation. One every SCALE_RATE seconds, at most SCALE_MAX_CHANGES in a race.
		var can_move: bool = now - scale_t > SCALE_RATE and scale_changes < SCALE_MAX_CHANGES
		if can_move and slow > (0.6 if terrible else 1.5):
			slow = 0.0
			scale_t = now
			scale_changes += 1
			# The scale that just failed is remembered: climbing straight back into it
			# is what made the old governor breathe in and out every few seconds.
			fail_scale = maxf(0.36, vps.scaling_3d_scale - 0.01)
			vps.scaling_3d_scale = maxf(0.35, vps.scaling_3d_scale - (0.12 if terrible else 0.06))
			# Bloom and grading go first, because they are a chain of full-screen passes
			# and the least missed at a small render scale. Shadows are not a switch: the
			# distance they cover shrinks instead, so the car still has one.
			if vps.scaling_3d_scale <= 0.6:
				env.glow_enabled = false
				env.adjustment_enabled = false
			if vps.scaling_3d_scale <= 0.5:
				sun.directional_shadow_max_distance = minf(sun.directional_shadow_max_distance, 55.0)
		elif can_move and fps > 56.0 and vps.scaling_3d_scale < minf(scale_ceiling, fail_scale):
			# Give the resolution back when the frame budget has room, but never past
			# the scale that already failed. Without this one bad moment early in a race
			# left the game permanently soft.
			res_up += dt
			if res_up > 3.0:
				res_up = 0.0
				scale_t = now
				scale_changes += 1
				vps.scaling_3d_scale = minf(minf(scale_ceiling, fail_scale), vps.scaling_3d_scale + 0.05)
				sun.directional_shadow_max_distance = [40.0, 65.0, 100.0, 150.0][clampi(int(data.quality), 0, 3)]
		else:
			res_up = 0.0
		# Rescue. Everything above walks down a ladder, one step every second or so,
		# which assumes the device is merely a bit slow. A phone sitting at one to four
		# frames a second is not a bit slow: something is pathological — a driver on a
		# software path, a shader a particular GPU hates, a panel with four times the
		# pixels the preset was written for, a device in a thermal hole — and nine
		# seconds of walking is nine seconds of a frozen screen. This is the floor: one
		# preset, half resolution, no shadows, no bloom, no grading, no MSAA, a short
		# draw distance. It only lets go after eight seconds of holding 50 fps.
		# Was 12, which a phone sitting at 13-14 fps never reached: the whole rescue
		# existed to save a device that was failing and the exact device that reported
		# the problem sat one frame above the trigger.
		if fps < 18.0:
			rescue_t += dt
		else:
			rescue_t = maxf(0.0, rescue_t - dt * 2.0)
		if not rescue and rescue_t > 1.5:
			rescue = true
			rescue_t = 0.0
			recover_t = 0.0
			# Whatever was switched on when this collapsed is not to be switched on
			# again on this device today.
			if proven:
				proven = false
				glow_failed = true
			scale_t = Time.get_ticks_msec() / 1000.0
			scale_changes = 0
			apply_quality()
			print("rescue: %.0f fps, going to the floor" % fps)
		elif rescue:
			recover_t = recover_t + dt if fps > 50.0 else 0.0
			if recover_t > 8.0:
				rescue = false
				recover_t = 0.0
				scale_t = Time.get_ticks_msec() / 1000.0
				scale_changes = 0
				fail_scale = 1.0
				apply_quality()
				print("rescue cleared at %.0f fps" % fps)
		# Quality the device has proved it can afford. Ten seconds above 55 fps at High
		# or better is the evidence; a collapse afterwards is the counter-evidence, and
		# it is remembered.
		var cur: int = clampi(int(data.quality), 0, PRESETS.size() - 1)
		if cur >= 2 and fps > 55.0 and not proven and not glow_failed and not rescue:
			proven_t += dt
			if proven_t > 10.0:
				proven = true
				proven_t = 0.0
				apply_quality()
				print("quality proven at %.0f fps: bloom and grading on" % fps)
		elif not proven:
			proven_t = maxf(0.0, proven_t - dt)
	sound.loop("engine", player.engine, 0.7 + rpm / 4000.0 + gear * 0.08)
	if (mode < 2 and player.passed >= LAPS * CPS) or (mode == 2 and time > 90.0) or (mode == 4 and (remaining <= 0.0 or player.passed >= LAPS * CPS)) or (mode >= 5 and (success or remaining <= 0.0)): finish(place, success)

# Ten samples a second: x, y, z and heading
func replay() -> void:
	var at := time * 10.0
	var i := int(at)
	if i >= rec.size():
		var p: Vector3 = player.position
		rec.append(Vector4(p.x, p.y, p.z, player.rotation.y))
	ghost.visible = i + 1 < ghost_path.size()
	if not ghost.visible: return
	var a: Vector4 = ghost_path[i]
	var b: Vector4 = ghost_path[i + 1]
	ghost.position = Vector3(a.x, a.y, a.z).lerp(Vector3(b.x, b.y, b.z), at - i)
	ghost.rotation.y = lerp_angle(a.w, b.w, at - i)

func _notification(what: int) -> void:
	# A call or app switch pauses the race
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and racing:
		get_tree().paused = true
		if is_instance_valid(big): big.text = "PAUSED"
		sound.loop("engine", false)
		sound.loop("tyre", false)
		save()
	# Android back button: leave the race instead of letting the OS kill the app and
	# drop the run. quit_on_go_back is false in project.godot, so this is the only path.
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if racing: show_menu("Paused. ")
		else: get_tree().quit()

# Wetness comes from the weather, the reflection from a mirrored camera. The mirror
# is a quarter-resolution render of the scene, refreshed every frame on the top
# preset and every other frame below it: it is the single most expensive thing in
# the wet look, so it is the first thing to give up.
func update_wet() -> void:
	if not is_instance_valid(player) or not racing:
		if wet_on != -1:
			wet_on = -1
			extras.wet(false, null, 0.0, 0.0)
		road_mirror.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	var want: float = 1.0 if data.weather == 1 else (0.5 if data.weather == 2 else 0.15)
	var q: int = clampi(int(data.quality), 0, 3)
	# Never on a phone: it is a second render of the scene, and it is the one effect
	# that can reset a mobile driver. Wet paint and puddles stay.
	var mirrored: bool = q >= 2 and want > 0.25 and not mobile
	# Swapping a material and setting three uniforms every single frame is work for
	# nothing: the road only changes when the weather or the preset does.
	var key: int = (1 if want > 0.2 else 0) * 8 + q
	var strength: float = [0.0, 0.3, 0.5, 0.7][q]
	if key != wet_on or strength != wet_strength:
		wet_on = key
		wet_strength = strength
		extras.wet(want > 0.2, road_mirror.get_texture(), want, strength)
	if not mirrored:
		road_mirror.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	# Mirror the camera through the road plane under the car
	var h: float = world.height(player.global_position.x, player.global_position.z) + 0.05
	var b := cam.global_basis
	var flip := Vector3(1, -1, 1)
	road_eye.global_transform = Transform3D(Basis(b.x * flip, -(b.y * flip), b.z * flip), Vector3(cam.global_position.x, 2.0 * h - cam.global_position.y, cam.global_position.z))
	road_eye.fov = cam.fov
	road_eye.far = 110.0
	wet_tick += 1
	if wet_tick % (1 if q >= 3 else 2) == 0:
		road_mirror.render_target_update_mode = SubViewport.UPDATE_ONCE

# Radial blur that grows with speed and nitro. Nothing at walking pace, so the
# road stays readable when precision matters.
func update_blur() -> void:
	if blur_rect == null: return
	# Below a couple of percent the pass cannot be seen, so do not pay for it
	blur_rect.visible = not safe and int(data.quality) >= 1 and blur_amount > 0.02
	if not blur_rect.visible:
		blur_drawn = -1.0
		return
	blur_rect.size = get_viewport().get_visible_rect().size
	# The uniform was pushed on every frame, including the frames where the value had
	# not moved by enough to change a pixel.
	if absf(blur_amount - blur_drawn) < 0.002: return
	blur_drawn = blur_amount
	var m: ShaderMaterial = blur_rect.material
	m.set_shader_parameter("strength", blur_amount)

func feel(dt: float) -> void:
	for c in cars:
		c.wet = 0.8 if data.weather == 1 else 1.0
		var wet_spot: bool = c.position.distance_to(water_at) < 9.0
		if wet_spot: c.apply_central_force(-c.linear_velocity * c.mass * 0.35)
		if c == player:
			extras.splash.position = c.position
			extras.splash.emitting = not safe and wet_spot and c.linear_velocity.length() > 5.0
	player.sens = 0.6 + data.sens * 0.8
	if time > 0.0:
		var speed: float = player.linear_velocity.length()
		data.stats.km += speed * dt / 1000.0
		data.stats.top = maxf(data.stats.top, speed * 3.6)
	if player.impact > 1.0:
		player.health = maxf(0.0, player.health - player.impact * 3.0)
		shake = minf(player.impact * 0.08, 0.7)
		if not safe: extras.burst(player.position + Vector3.UP * 0.5)
		sound.shot("hit")
	# Motion blur target: nothing below 50 km/h, full at top speed, plus a push
	# while nitro is lit. Smoothed here so the smear eases instead of stepping.
	var speed_ms: float = player.linear_velocity.length()
	var target: float = clampf((speed_ms - 14.0) / maxf(1.0, player.cfg.top - 14.0), 0.0, 1.0)
	if Input.is_action_pressed("nitro") and player.nitro > 0.02: target = minf(1.0, target + 0.3)
	blur_amount = lerpf(blur_amount, target * 0.85, clampf(dt * 5.0, 0.0, 1.0))
	var drifting: bool = player.slip > 3.0 and player.linear_velocity.length() > 8.0
	sound.loop("tyre", drifting)
	if mode == 2 and drifting and time > 0.0 and time < 90.0 and world.road_dist(player.position) < world.ROAD: score += player.slip * dt * 10.0
	var boost: bool = Input.is_action_pressed("nitro") and player.nitro > 0.02
	if boost and not boosting: sound.shot("nitro")
	boosting = boost
	if mode == 3:
		for key in routes.marks:
			if key not in data.found and player.position.distance_to(routes.marks[key]) < 32.0:
				data.found.append(key)
				data.credits = int(data.credits) + 200
				sound.shot("coin")
				save()
		for n in extras.orbs.size():
			var o := extras.orbs[n]
			if o.visible and o.position.distance_to(player.position) < 3.5:
				o.visible = false
				data.orbs.append(n)
				data.credits = int(data.credits) + 50
				sound.shot("coin")
				save()

func finish(place: int, success := false) -> void:
	finished = true
	var reward: int = [[400, 250, 150, 100][place - 1], 150, int(score / 10.0), 0, player.passed * 25, 300 if success else 0, 450 if success else 0][mode]
	data.credits = int(data.credits) + reward
	if mode == 1 and (data.best_trial == 0.0 or time < data.best_trial or not FileAccess.file_exists(GHOST)):
		var out := FileAccess.open(GHOST, FileAccess.WRITE)
		if out: out.store_var(rec)
	var key: String = "best" if mode == 0 else "best_trial"
	if mode < 2 and (data[key] == 0.0 or time < data[key]): data[key] = time
	if mode == 2: data.best_drift = maxi(int(data.best_drift), int(score))
	if mode < 5 or success: data.stats.races += 1
	if mode == 0 and place == 1: data.stats.wins += 1
	award()
	save()
	results(place, success, reward)

# The end of a race used to be the main menu with a sentence in front of it, which is a
# strange thing to see the moment you cross the line. This is a card over the track: the
# number you came for, then the numbers you want, then two buttons.
func results(place: int, success: bool, reward: int) -> void:
	racing = false
	finished = true
	mark("results")
	for c in cars:
		if is_instance_valid(c): c.freeze = true
	for k in ["engine", "tyre"]: sound.loop(k, false)
	clear_ui()
	var win: bool = (mode == 0 and place == 1) or (mode >= 5 and success)
	var vs: Vector2 = get_viewport().get_visible_rect().size
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.03, 0.08, 0.0)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.add_child(shade)
	var tw := create_tween()
	tw.tween_property(shade, "color:a", 0.55, 0.4)
	# The card is a clay lump that arrives: it grows from 82%, overshoots, settles, and
	# slides up 46 px on the way. A loss gets one sideways shake and no overshoot.
	var card := Clay.Card.new()
	var cw: float = minf(vs.x - 90.0, 720.0)
	var ch: float = minf(vs.y - 100.0, 470.0)
	card.tint = Clay.MINT if win else Clay.SKY
	card.size = Vector2(cw, ch)
	card.position = Vector2((vs.x - cw) * 0.5, (vs.y - ch) * 0.5 + 46.0)
	card.pivot_offset = card.size * 0.5
	card.scale = Vector2(0.82, 0.82)
	card.modulate.a = 0.0
	ui.add_child(card)
	var a := create_tween().set_parallel(true)
	a.tween_property(card, "modulate:a", 1.0, 0.28)
	if win:
		a.tween_property(card, "scale", Vector2.ONE, 0.62).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		a.tween_property(card, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	a.tween_property(card, "position:y", card.position.y - 46.0, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if not win:
		var sh := create_tween()
		sh.tween_interval(0.3)
		for k in 3:
			sh.tween_property(card, "position:x", card.position.x + (8.0 if k % 2 == 0 else -8.0), 0.06)
		sh.tween_property(card, "position:x", card.position.x + 0.0, 0.06)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	box.position = card.position + Vector2(38, 26)
	box.size = card.size - Vector2(76, 52)
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	ui.add_child(box)
	var head_txt: String = "VICTORY" if win else ("RACE OVER" if mode == 0 else MODES[mode].to_upper())
	var title := label(box, head_txt, 54)
	title.add_theme_color_override("font_color", Color(0.13, 0.16, 0.24) if not win else Color(0.1, 0.28, 0.16))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var big_txt: String = "%d%s" % [place, ["st", "nd", "rd", "th"][clampi(place - 1, 0, 3)]] if mode == 0 else ""
	if big_txt != "":
		var sub := label(box, "%s of %d" % [big_txt, cars.size()], 34)
		sub.add_theme_color_override("font_color", Color(0.22, 0.26, 0.36))
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var rows: Array = []
	if mode < 2: rows.append(["Time", "%.2f s" % time])
	if mode < 2: rows.append(["Best", "%.2f s" % float(data.best if mode == 0 else data.best_trial)])
	if mode >= 2 and mode <= 4: rows.append(["Score", "%d" % int(score)])
	rows.append(["Credits", "+%d" % reward])
	rows.append(["Total", "%d" % int(data.credits)])
	for r in rows:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 16)
		var k1 := label(line, r[0], 30)
		k1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var v1 := label(line, r[1], 32)
		v1.add_theme_color_override("font_color", Color(0.16, 0.2, 0.3))
		box.add_child(line)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 12)
	box.add_child(gap)
	var again := button(box, "Race again" if mode == 0 else "Run it again", start)
	again.custom_minimum_size = Vector2(0, 74)
	var out := button(box, "Menu", show_menu)
	out.custom_minimum_size = Vector2(0, 74)
	out.add_theme_stylebox_override("normal", Clay.flat(Clay.CREAM))
	if win: confetti(card, 22)

# Paper over the finish. Twenty-two tweened squares is a celebration that costs nothing
# and needs no texture; on a loss it is not called at all.
func confetti(parent: Node, n: int) -> void:
	if n <= 0: return
	var cols := [Clay.PEACH, Clay.MINT, Clay.LILAC, Clay.SKY, Clay.CREAM]
	for i in n:
		var dot := ColorRect.new()
		dot.color = cols[i % cols.size()]
		dot.size = Vector2(14, 14)
		dot.position = parent.size * 0.5 + Vector2(randf_range(-90.0, 90.0), randf_range(-40.0, 40.0))
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		parent.add_child(dot)
		var tw := create_tween().set_parallel(true)
		tw.tween_property(dot, "position", dot.position + Vector2(randf_range(-360.0, 360.0), randf_range(120.0, 520.0)), randf_range(0.9, 1.6)).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		tw.tween_property(dot, "rotation", randf_range(-6.0, 6.0), 1.4)
		tw.tween_property(dot, "modulate:a", 0.0, randf_range(0.8, 1.4)).set_delay(0.3)
		tw.chain().tween_callback(dot.queue_free)

# One function per rig, all returning [transform, fov, rigid, lag, look_at].
# Chase/Close are smoothed in world space so a slide does not spin the camera;
# Hood/Bumper are rigid in car space, which is what makes them read as onboard.
func chase_rig(mode: int, dt: float) -> Array:
	var xf: Transform3D = player.global_transform
	match clampi(mode, 0, 3):
		0: # Chase: a little further back and up, the classic third person
			var back_a: Vector3 = -xf.basis.z
			back_a.y = 0.0
			back_a = back_a.normalized() if back_a.length() > 0.01 else Vector3.BACK
			var want_a: Vector3 = player.global_position + back_a * 8.8 + Vector3.UP * 3.4
			return [Transform3D(Basis(), want_a), 62.0, false, 6.5, player.global_position + Vector3.UP * 1.5]
		1: # Close: low and tight, the car filling the bottom third of the frame
			var back_b: Vector3 = -xf.basis.z
			back_b.y = 0.0
			back_b = back_b.normalized() if back_b.length() > 0.01 else Vector3.BACK
			var want_b: Vector3 = player.global_position + back_b * 5.9 + Vector3.UP * 2.05
			return [Transform3D(Basis(), want_b), 70.0, false, 9.0, player.global_position + Vector3.UP * 1.05]
		2: # Hood: on the bonnet line, looking over the wings
			var off := Vector3(0.0, 1.18, -0.15)
			return [Transform3D(xf.basis, xf * off), 76.0, true, 0.0, xf * (off + Vector3(0.0, -0.02, -30.0))]
	# Bumper: at the road, the fastest-reading camera in the game
	var off := Vector3(0.0, 0.55, -player.half_len - 0.35)
	return [Transform3D(xf.basis, xf * off), 82.0, true, 0.0, xf * (off + Vector3(0.0, 0.05, -30.0))]

func orbit_rig(dt: float) -> Array:
	orbit += dt * 0.42
	var d: float = 9.0 + 2.2 * sin(orbit * 0.8)
	var at: Vector3 = player.global_position + Vector3(cos(orbit), 0.62, sin(orbit)) * d
	return [Transform3D(Basis(), at), 55.0, false, 3.5, player.global_position + Vector3.UP * 1.1]

func _process(dt: float) -> void:
	if not is_instance_valid(player):
		# No race: make sure a smear from the last one is not left on screen
		blur_amount = 0.0
		update_blur()
		return
	var speed: float = player.linear_velocity.length()
	var rig := orbit_rig(dt) if cam_mode >= 4 else chase_rig(cam_mode, dt)
	var fov: float = rig[1] + minf(speed * 0.34, 18.0)
	shake = move_toward(shake, 0.0, dt * 2.0)
	var jitter := Vector3.ZERO
	if shake > 0.001: jitter = Vector3(randf() - 0.5, randf() - 0.5, 0.0) * shake
	if rig[2]: # the rig already set the transform: hood and bumper cameras ride the car
		cam.global_transform = rig[0]
	else:
		cam.position = cam.position.lerp(rig[0].origin, 1.0 - exp(-rig[3] * dt))
	# look_at() refuses a direction parallel to its up vector, which is a rolled car
	# on the hood camera. Keep the last good orientation instead of spamming errors.
	var focus: Vector3 = rig[4] + jitter
	var to_focus: Vector3 = focus - cam.global_position
	if to_focus.length() > 0.01 and absf(to_focus.normalized().dot(Vector3.UP)) < 0.995:
		cam.look_at(focus)
	cam.fov = fov
	# A mirrored camera is a second render of the scene every frame. It is the one thing
	# that made the pond areas drop to single-digit frames, so it is desktop only — and
	# when it is off, this does not call into the decor at all. It used to re-set the
	# disabled viewport mode and an unused shader uniform on every frame of every race.
	var want_mirror: bool = not safe and int(data.quality) >= 2 and racing and not mobile
	if want_mirror or want_mirror != mirror_on:
		mirror_on = want_mirror
		decor.reflect(cam, want_mirror)
	extras.rain.position = cam.position + Vector3.UP * 9.0
	update_wet()
	update_blur()
