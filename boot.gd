extends Control
# 2D only: if this screen appears, the engine runs on the phone

func _ready() -> void:
	var last := "nothing yet"
	if FileAccess.file_exists("user://stage.txt"): last = FileAccess.get_file_as_string("user://stage.txt")
	var box := VBoxContainer.new()
	box.position = Vector2(320, 120)
	box.add_theme_constant_override("separation", 24)
	add_child(box)
	text(box, "PROJECT NITRO", 64)
	text(box, "Last step reached: " + last, 30)
	text(box, "If it closes, open again and use Safe mode.", 26)
	button(box, "Start game", false)
	button(box, "Start in Safe mode", true)

func text(box: Node, value: String, size: int) -> void:
	var l := Label.new()
	l.text = value
	l.add_theme_font_size_override("font_size", size)
	box.add_child(l)

func button(box: Node, value: String, safe: bool) -> void:
	var b := Button.new()
	b.text = value
	b.custom_minimum_size = Vector2(620, 100)
	b.add_theme_font_size_override("font_size", 36)
	b.pressed.connect(start.bind(safe))
	box.add_child(b)

func start(safe: bool) -> void:
	var f := FileAccess.open("user://safe.txt", FileAccess.WRITE)
	if f: f.store_string("1" if safe else "0")
	f = null
	get_tree().change_scene_to_file("res://main.tscn")
