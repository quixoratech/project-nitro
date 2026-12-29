extends Control
# A 2D screen that only exists when it is needed. A clean launch goes straight into
# the game, because a menu in front of a menu is a loading screen nobody asked for.
# It appears when the last run did not finish loading: that is the crash recovery.

var status: Label

func _ready() -> void:
	var last := "nothing yet"
	if FileAccess.file_exists("user://stage.txt"): last = FileAccess.get_file_as_string("user://stage.txt")
	# main.gd writes a marker at every stage; "menu ok" is the one that means the
	# last run finished loading. Anything else means it died on the way, so the next
	# launch starts in safe mode by itself instead of dying the same way again.
	var crashed: bool = last != "nothing yet" and last != "menu ok"
	if not crashed:
		# One frame later, not in this one: the engine is still completing the change
		# into this scene, and a scene change requested in the same frame as the one
		# that created it is dropped, which leaves the game on a blank screen.
		await get_tree().process_frame
		start(false)
		return
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 20)
	center.add_child(box)
	text(box, "PROJECT NITRO", 64)
	status = text(box, "The last run stopped while loading, at: " + last, 30)
	text(box, "Safe mode turns off the effects and starts the world small. If the game "
		+ "then runs, raise the quality from Settings once you are in.", 26)
	# The last launch left this file behind: version, device, GPU, and the stage it
	# stopped at. Without it, "it crashed" is the only thing anyone can report, and a
	# phone has no log file to find.
	if FileAccess.file_exists("user://diag.txt"):
		var report := FileAccess.get_file_as_string("user://diag.txt")
		if report != "":
			var small := text(box, report, 17)
			small.add_theme_color_override("font_color", Color(0.72, 0.78, 0.9))
			button(box, "Copy this report", func() -> void: DisplayServer.clipboard_set(report))
	button(box, "Continue in Safe mode (recommended)", start.bind(true))
	button(box, "Try normal mode anyway", start.bind(false))
	button(box, "Erase save data (fixes a stuck game)", erase)

func text(box: Node, value: String, size: int) -> Label:
	var l := Label.new()
	l.text = value
	l.add_theme_font_size_override("font_size", size)
	box.add_child(l)
	return l

func button(box: Node, value: String, action: Callable) -> void:
	var b := Button.new()
	b.text = value
	b.custom_minimum_size = Vector2(620, 90)
	b.add_theme_font_size_override("font_size", 34)
	b.pressed.connect(action)
	box.add_child(b)

func start(safe: bool) -> void:
	var f := FileAccess.open("user://safe.txt", FileAccess.WRITE)
	if f: f.store_string("1" if safe else "0")
	f = null
	get_tree().change_scene_to_file("res://main.tscn")

# A corrupt save can stop the game from reaching its own menu, and a phone has no file
# manager: this is the way out that does not mean clearing all app data.
func erase() -> void:
	for path in ["user://save.json", "user://save.bak", "user://save.tmp", "user://ghost.dat", "user://stage.txt"]:
		DirAccess.remove_absolute(path)
	if is_instance_valid(status): status.text = "Save data erased. Start the game."
