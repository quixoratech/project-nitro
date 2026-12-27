extends Control
var main

func dot(p: Vector3) -> Vector2: return Vector2(p.x, p.z) * 0.34 + Vector2(90, 90)

func _draw() -> void:
	var line := PackedVector2Array()
	for n in 61: line.append(dot(main.world.track_point(n * TAU / 60.0)))
	draw_polyline(line, Color(1, 1, 1, 0.7), 5.0)
	# The edge of the map, so the border is a place on the map and not a surprise
	var edge := PackedVector2Array()
	for n in 73:
		var a: float = n * TAU / 72.0
		edge.append(dot(Vector3(cos(a) * main.world.edge_r(a), 0, sin(a) * main.world.edge_r(a))))
	draw_polyline(edge, Color(1.0, 0.55, 0.1, 0.55), 2.0)
	for e in main.world.ENDS: draw_line(dot(main.world.track_point(e)), dot(main.world.track_point(e + PI)), Color(0.8, 0.6, 0.4), 3.0)
	for key in main.routes.marks: draw_rect(Rect2(dot(main.routes.marks[key]) - Vector2(3, 3), Vector2(6, 6)), Color.GREEN if key in main.data.found else Color.GRAY)
	if main.mode == 3:
		for o in main.extras.orbs:
			if o.visible: draw_circle(dot(o.position), 3.0, Color.GOLD)
	if main.racing and main.mode >= 5 and main.targets.size() > 0:
		draw_circle(dot(main.targets[mini(main.leg, main.targets.size() - 1)]), 6.0, Color.GREEN)
	for c in main.cars: draw_circle(dot(c.position), 5.0, Color.CYAN if c == main.player else Color.ORANGE_RED)
