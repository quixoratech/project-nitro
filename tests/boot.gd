extends SceneTree
# The boot scene is only a crash recovery screen now: a clean launch forwards straight
# into the game, which means current_scene is null for a frame while the swap happens.
# This checks the forward actually lands on the game and that the game reaches a menu.

var f := 0
var reached := false

func _initialize() -> void:
	DirAccess.remove_absolute("user://stage.txt")
	change_scene_to_file("res://boot.tscn")

func _process(_d: float) -> bool:
	f += 1
	if f == 90:
		var s := current_scene
		if s != null and s.has_method("show_menu"):
			reached = true
			s.show_menu("boot ok. ")
			print("scene=%s stage=%s" % [s.name, s.stage])
		else:
			print("scene=%s" % (s.name if s != null else "none"))
	# Never hang the suite: a boot that does not land is a failure, not a wait.
	if f == 200:
		print("boot reached the game: %s" % reached)
		return true
	return false
