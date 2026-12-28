extends Control
var main
# The map outline is drawn from the terrain function, which is trigonometry inside a
# loop: 134 track points, each one a radius with two harmonics. That was rebuilt on
# every redraw, and the redraw happened on every physics tick. The outline never moves
# while a map is loaded, so it is built once here and only the markers are drawn live.
var cached := false
var world_id := 0
var track := PackedVector2Array()
var edge := PackedVector2Array()
var crossings: Array[PackedVector2Array] = []
var marks: Array = []  # [Vector2 on the map, landmark name]

func dot(p: Vector3) -> Vector2: return Vector2(p.x, p.z) * 0.34 + Vector2(90, 90)

func rebuild() -> void:
	var w = main.world
	world_id = w.get_instance_id()
	track = PackedVector2Array()
	for n in 61: track.append(dot(w.track_point(n * TAU / 60.0)))
	# The edge of the map, so the border is a place on the map and not a surprise
	edge = PackedVector2Array()
	for n in 73:
		var a: float = n * TAU / 72.0
		edge.append(dot(Vector3(cos(a) * w.edge_r(a), 0, sin(a) * w.edge_r(a))))
	crossings = []
	for e in w.ENDS:
		crossings.append(PackedVector2Array([dot(w.track_point(e)), dot(w.track_point(e + PI))]))
	marks = []
	for key in main.routes.marks: marks.append([dot(main.routes.marks[key]), key])
	cached = true

func _draw() -> void:
	if main == null or main.world == null: return
	if not cached or world_id != main.world.get_instance_id(): rebuild()
	draw_polyline(track, Color(1, 1, 1, 0.7), 5.0)
	draw_polyline(edge, Color(1.0, 0.55, 0.1, 0.55), 2.0)
	for c in crossings: draw_line(c[0], c[1], Color(0.8, 0.6, 0.4), 3.0)
	for m in marks:
		# The position is cached; whether it has been found is a dictionary lookup, not
		# a rebuild of the map.
		draw_rect(Rect2(m[0] - Vector2(3, 3), Vector2(6, 6)), Color.GREEN if m[1] in main.data.found else Color.GRAY)
	if main.mode == 3:
		for o in main.extras.orbs:
			if o.visible: draw_circle(dot(o.position), 3.0, Color.GOLD)
	if main.racing and main.mode >= 5 and main.targets.size() > 0:
		draw_circle(dot(main.targets[mini(main.leg, main.targets.size() - 1)]), 6.0, Color.GREEN)
	for c in main.cars: draw_circle(dot(c.position), 5.0, Color.CYAN if c == main.player else Color.ORANGE_RED)
