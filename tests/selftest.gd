extends SceneTree
var m
var f := 0
var from: Vector3
var top := 0.0
func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	m = load("res://main.tscn").instantiate()
	root.add_child(m)
func _physics_process(_d: float) -> bool:
	f += 1
	if f == 2: m.start()
	if f == 200:
		from = m.player.global_position
		Input.action_press("gas")
	if f == 380:
		var d: Vector3 = m.player.global_position - from
		print("manual gas: moved=%.1f forward=%s upright=%.2f above_ground=%.2f" % [d.length(), d.dot(m.player.global_basis.z) > 0, m.player.global_basis.y.y, m.player.position.y - m.world.height(m.player.position.x, m.player.position.z)])
		Input.action_release("gas")
		m.player.ai = true
	if f > 2 and is_instance_valid(m.player): top = maxf(top, m.player.linear_velocity.length())
	if f % 1200 == 0: print("t=%d player_cp=%d ai_cp=%s" % [f / 60, m.player.passed, m.cars.slice(1).map(func(c): return c.passed)])
	if (f > 380 and not m.racing) or f > 14400:
		print("finished=%s sim_s=%d top_kmh=%d chunks=%d" % [m.finished, f / 60, top * 3.6, m.world.chunks.size()])
		print("save=", FileAccess.get_file_as_string("user://save.json"))
		m.data.credits = -1
		m.load_save()
		print("reload credits=", m.data.credits)
		return true
	return false
