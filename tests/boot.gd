extends SceneTree
# The boot scene is only a crash recovery screen now: a clean launch forwards straight
# into the game. This checks the forwarding actually lands, and quits with a code
# instead of returning true, because quitting during a pending scene change takes the
# engine down with a segfault.

var f := 0

func _initialize() -> void:
	DirAccess.remove_absolute("user://stage.txt")
	change_scene_to_file("res://boot.tscn")

func _process(_d: float) -> bool:
	f += 1
	var s := current_scene
	if s != null and s.has_method("show_menu"):
		print("boot landed on the game at frame %d" % f)
		quit(0)
		return false
	if f > 400:
		print("boot did not land on the game")
		quit(1)
	return false
