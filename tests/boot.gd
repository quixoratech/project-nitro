extends SceneTree
var f := 0
func _initialize() -> void:
	change_scene_to_file("res://boot.tscn")
func _process(_d: float) -> bool:
	f += 1
	if f == 10: current_scene.start("--safe" in OS.get_cmdline_user_args())
	if f == 120:
		print("scene=%s safe=%s stage=%s" % [current_scene.name, current_scene.safe, current_scene.stage])
		current_scene.start()
	if f == 400:
		print("after race start: stage=", current_scene.stage)
		return true
	return false
