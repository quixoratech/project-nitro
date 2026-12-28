extends SceneTree
# The HUD is built from pixel positions, and pixel positions are what put buttons
# half off the edge of a phone screen with grey rectangles floating over them. This
# drives the real scene and then checks three things that were all wrong at once:
# every control is on screen, every control is bound to an action that exists, and
# holding the nitro button actually empties the bottle.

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
	if f == 40:
		m.mode = 0
		m.start()
		c.ok("the hud is built", m.ui.get_child_count() > 0)
		c.ok("the nitro pad exists", is_instance_valid(m.pad_nitro))
	if f == 44:
		# Past the countdown, engine on, car released: otherwise Car._physics_process
		# returns at the freeze check before it ever looks at the bottle, and the
		# race scene re-freezes the car on the start line every frame.
		m.time = 4.0
		m.player.engine = true
		m.player.freeze = false
		Input.action_press("nitro")
	if f == 104:
		Input.action_release("nitro")
		c.ok("nitro drains while it is held", m.player.nitro < 0.99)
		c.ok("the nitro button is on screen", is_inside(m.pad_nitro))
		layout()
		quit(c.report("hud"))
		return false
	return false

# Every pad and every button, measured against the viewport the game is actually
# rendering into, not against the 1280x720 the layout was written for.
func layout() -> void:
	var vp: Vector2 = root.get_visible_rect().size
	var pads := 0
	var buttons := 0
	for n in m.ui.get_children():
		if n is TouchScreenButton:
			pads += 1
			c.ok("%s is a known action" % n.action, InputMap.has_action(n.action))
			c.ok("%s is on screen" % n.action, is_inside(n))
		elif n is TextureButton:
			if not n.visible: continue
			buttons += 1
			c.ok("a button is on screen", Rect2(n.position, n.size).end.x <= vp.x + 1.0 and Rect2(n.position, n.size).end.y <= vp.y + 1.0)
			c.ok("a button has a corner inside", n.position.x >= 0.0 and n.position.y >= 0.0)
		elif n is Button:
			# The old HUD was made of plain Buttons wearing the default dark theme
			# box: that is where the grey rectangles over the track came from.
			c.ok("no plain button in the race hud", false)
	# Two thumbs, seven pads: no two drawn rectangles may overlap, or one button is
	# stealing the other's presses. This is the check that would have caught the nitro
	# pad sitting on top of the throttle.
	var rects := []
	for n in m.ui.get_children():
		if n is TouchScreenButton:
			var tex: Texture2D = n.texture_normal
			if tex == null: continue
			rects.append(Rect2(n.position, Vector2(tex.get_width(), tex.get_height()) * n.scale))
	for i in rects.size():
		for j in range(i + 1, rects.size()):
			if rects[i].intersects(rects[j]):
				c.ok("pads do not overlap", false)
	c.ok("all seven pads are there", pads >= 7)
	c.ok("the corner buttons are there", buttons >= 2)

func is_inside(n: Node) -> bool:
	if not is_instance_valid(n) or not (n is TouchScreenButton): return false
	var vp: Vector2 = root.get_visible_rect().size
	var tex: Texture2D = n.texture_normal
	if tex == null: return false
	var size: Vector2 = Vector2(tex.get_width(), tex.get_height()) * n.scale
	var r := Rect2(n.position, size)
	return r.position.x >= -0.5 and r.position.y >= -0.5 and r.end.x <= vp.x + 0.5 and r.end.y <= vp.y + 0.5
