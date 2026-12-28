extends VehicleBody3D
const Look := preload("res://look.gd")
const CARS := [
	{"name":"Off-road SUV","price":0,"mass":1600.0,"accel":7.0,"top":34.0,"grip":3.0,"off":0.98,"steer":0.45,"stiff":28.0,"travel":0.35,"color":Color(0.2,0.55,0.3),"size":Vector3(1.9,1.3,3.6)},
	{"name":"Rally car","price":500,"mass":1200.0,"accel":9.0,"top":42.0,"grip":3.4,"off":0.9,"steer":0.5,"stiff":36.0,"travel":0.28,"color":Color(0.1,0.35,0.95),"size":Vector3(1.8,1.05,3.5)},
	{"name":"Sports car","price":1200,"mass":1100.0,"accel":11.0,"top":52.0,"grip":4.2,"off":0.65,"steer":0.42,"stiff":48.0,"travel":0.2,"color":Color(0.9,0.12,0.1),"size":Vector3(1.85,0.8,3.8)}]
var cfg: Dictionary
var world
var ai := false
var health := 100.0
var sens := 1.0
var lane := 0.0
var bold := false
var skill := 1.0
var nitro := 1.0
var passed := 0
var stuck := 0.0
var impact := 0.0
var last_v := Vector3.ZERO
var slip := 0.0
var wet := 1.0
const BOOST_PULL := 20.0 # m/s^2 of extra acceleration while nitro is held
var drain := 0.24
# The fake contact shadow lives beside the car, not inside it (see contact_shadow)
var shadow: MeshInstance3D
var shadow_mat: StandardMaterial3D
# Ignition: the car does not pull until it has been started. crank counts down the
# few tenths of a second the starter motor turns, which is the beat the engine
# sound starts on.
var engine := false
var crank := 0.0
var steer_in := 0.0
var wheels: Array[VehicleWheel3D] = []
var rear_lamp: MeshInstance3D
var beams: Array[MeshInstance3D] = []
var glow_sprites: Array[MeshInstance3D] = []
var half_len := 1.8
# Seconds of hesitation before the AI pulls away, so the grid does not weld itself
# together on the start line.
var delay := 0.0
var dust := CPUParticles3D.new()
# Tyres and spokes share one material across every car: 16 near-identical materials
# per car were being created and thrown away for no visual difference.
static var shared_mats := {}

static func shared_mat(c: Color, metal := 0.0, rough := 0.9) -> StandardMaterial3D:
	var key := "%s|%s|%s" % [c.to_html(), metal, rough]
	if not shared_mats.has(key): shared_mats[key] = Look.std(c, metal, rough)
	return shared_mats[key]

# Everything a car draws that is not the body shape itself is identical on all four
# cars: the paint material, the headlamps, the beams, the tyre, the rim, the contact
# shadow. They were being rebuilt per car — four times the uploads and four times the
# material resources for the same pixels — and rebuilt again on every race. One cache
# for the whole class fixes both.
static var shared_parts := {}

static func part(key: String, make: Callable) -> Variant:
	if not shared_parts.has(key): shared_parts[key] = make.call()
	return shared_parts[key]

static func body() -> Material: return part("body", func(): return Look.car_body())
static func beam_mat() -> Material: return part("beam", func(): return Look.beam())

func add_mesh(mesh: Mesh, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	add_child(mi)
	return mi

# Same cross-section as Look.loft, but appended to a shared SurfaceTool with a
# colour per station, so the whole shell ends up in one mesh.
func loft_into(st: SurfaceTool, rows: Array) -> void:
	var rings := []
	for r in rows:
		var w: float = r[1]
		var lo: float = r[2]
		var hi: float = r[3]
		var col: Color = r[4]
		var ring := []
		for p in [[-0.82, 0.0], [-1.0, 0.25], [-0.98, 0.7], [-0.8, 0.96], [-0.4, 1.0], [0.4, 1.0], [0.8, 0.96], [0.98, 0.7], [1.0, 0.25], [0.82, 0.0]]:
			ring.append({"p": Vector3(p[0] * w, lerpf(lo, hi, p[1]), r[0]), "c": col})
		rings.append(ring)
	for i in rings.size() - 1:
		var mid := Vector3(0, (rows[i][2] + rows[i][3]) * 0.5, (rows[i][0] + rows[i + 1][0]) * 0.5)
		for k in 10:
			var j := (k + 1) % 10
			Look.tri(st, rings[i][k].p, rings[i][j].p, rings[i + 1][k].p, mid, rings[i][k].c)
			Look.tri(st, rings[i][j].p, rings[i + 1][j].p, rings[i + 1][k].p, mid, rings[i][j].c)
	for e in [0, rings.size() - 1]:
		var inner := Vector3(0, (rows[e][2] + rows[e][3]) * 0.5, rows[e][0] + (0.3 if e == 0 else -0.3))
		for k in 10:
			Look.tri(st, rings[e][k].p, rings[e][(k + 1) % 10].p, Vector3(0, inner.y, rows[e][0]), inner, rings[e][k].c)

# Rim disc with five spokes and a hub, as one mesh
func rim(radius: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var silver := Color(0.78, 0.8, 0.84, 0.95)
	var dark := Color(0.05, 0.05, 0.06, 0.2)
	# The wheel spins about X, so the dish plane is YZ: a backing disc just inside
	# the tyre, a hub, and four spokes on the cardinals (an axis-aligned box is
	# exactly a radial spoke there).
	Look.hull(st, Vector3.ZERO, Vector3(radius * 0.36, radius * 1.06, radius * 1.06), dark)
	Look.hull(st, Vector3(radius * 0.1, 0, 0), Vector3(radius * 0.22, radius * 0.24, radius * 0.24), silver)
	# Brake disc and caliper. Behind a five-spoke rim this is most of what a wheel
	# looks like from a chase camera, and it costs two hulls in a mesh that already
	# exists.
	Look.hull(st, Vector3(-radius * 0.02, 0, 0), Vector3(radius * 0.14, radius * 0.72, radius * 0.72), Color(0.34, 0.34, 0.36, 0.85))
	Look.hull(st, Vector3(-radius * 0.04, radius * 0.44, radius * 0.2), Vector3(radius * 0.18, radius * 0.34, radius * 0.26), Color(0.85, 0.2, 0.12, 0.5))
	for k in 4:
		var a := k * TAU / 4.0
		var up: bool = absf(cos(a)) > 0.5
		var off := Vector3(radius * 0.12, cos(a) * radius * 0.32, sin(a) * radius * 0.32)
		var size := Vector3(radius * 0.16, radius * 0.62, radius * 0.16) if up else Vector3(radius * 0.16, radius * 0.16, radius * 0.62)
		Look.hull(st, off, size, silver)
	return st.commit()

func setup(i: int, w, tint := Color.TRANSPARENT, up: Array = [0, 0, 0]) -> void:
	var kind := i
	cfg = CARS[i].duplicate()
	cfg.accel *= 1.0 + 0.08 * up[0]
	cfg.top *= 1.0 + 0.04 * up[0]
	cfg.grip *= 1.0 + 0.08 * up[1]
	drain = 0.24 - 0.05 * up[2]
	world = w
	mass = cfg.mass
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, -0.2, 0)
	var s: Vector3 = cfg.size
	var col := CollisionShape3D.new()
	col.shape = BoxShape3D.new()
	col.shape.size = Vector3(s.x, 0.6, s.z)
	col.position.y = 0.4
	add_child(col)
	contact_shadow(s)

	var half := s.z / 2.0
	half_len = half
	var k: float = s.y / 1.1
	var hw: float = s.x / 2.0
	var body_col: Color = tint if tint.a > 0.0 else cfg.color
	# The whole shell is built into two SurfaceTools instead of forty MeshInstance3D
	# nodes: one for painted metal, glass and trim (vertex colour + alpha = finish),
	# one for the lamps. Fewer nodes means fewer draw calls, which is what a phone
	# at 18 FPS needs, and the shell can have real shape for free.
	var shell := SurfaceTool.new()
	shell.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lamps_f := SurfaceTool.new()
	lamps_f.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lamps_r := SurfaceTool.new()
	lamps_r.begin(Mesh.PRIMITIVE_TRIANGLES)
	var belly := 0.26
	var belt: float = 0.40 + 0.5 * k
	var roof: float = belt + (0.56 if s.y < 1.2 else 0.66) * k
	var boot: float = 0.30 if s.y < 1.2 else 0.22
	var glass_col := Color(0.03, 0.045, 0.07, 0.9)
	var chrome := Color(0.86, 0.88, 0.92, 1.0)
	var trim := Color(0.06, 0.06, 0.07, 0.0)
	# Lower body: nine stations from nose to tail, so there is a bumper, a hood, a
	# shoulder and a boot. A single extruded slab is what made it look like a wedge.
	loft_into(shell, [
		[-half, hw * 0.78, belly + 0.16, belt - 0.03, body_col],
		[-half * 0.95, hw * 0.93, belly + 0.06, belt - 0.07, body_col],
		[-half * 0.74, hw * 0.99, belly, belt - 0.03, body_col],
		[-half * 0.34, hw, belly - 0.01, belt, body_col],
		[0.0, hw, belly, belt, body_col],
		[half * 0.36, hw * 0.995, belly, belt - 0.01, body_col],
		[half * 0.72, hw * 0.97, belly + 0.03, belt - 0.06, body_col],
		[half * 0.92, hw * 0.9, belly + 0.08, belt - 0.13, body_col],
		[half, hw * 0.76, belly + 0.14, belt - 0.19, body_col],
	])
	# Greenhouse: inset from the body, dark glass, A and C pillars in paint
	loft_into(shell, [
		[half * 0.88, hw * 0.72, belt - 0.04, roof - 0.10, glass_col],
		[half * boot, hw * 0.70, belt - 0.02, roof, glass_col],
		[-half * 0.06, hw * 0.70, belt - 0.02, roof, glass_col],
		[-half * 0.32, hw * 0.72, belt - 0.04, roof - 0.12, glass_col],
	])
	loft_into(shell, [
		[half * 0.86, hw * 0.74, belt - 0.08, roof - 0.06, body_col],
		[half * boot - 0.02, hw * 0.72, belt - 0.06, roof + 0.02, body_col],
	])
	loft_into(shell, [
		[half * boot, hw * 0.72, belt - 0.04, roof + 0.05, body_col],
		[-half * 0.06, hw * 0.72, belt - 0.04, roof + 0.05, body_col],
	])
	loft_into(shell, [
		[-half * 0.04, hw * 0.72, belt - 0.06, roof + 0.04, body_col],
		[-half * 0.32, hw * 0.74, belt - 0.08, roof - 0.10, body_col],
	])
	# Wheel arches, mirrors and a wing give the silhouette something to read
	for p2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		Look.hull(shell, Vector3(p2.x * (hw + 0.04), 0.44, p2.y * half * 0.66), Vector3(0.14, 0.46, 1.15), body_col)
	for x in [-1.0, 1.0]:
		Look.hull(shell, Vector3(x * (hw + 0.14), belt + 0.10, -half * 0.24), Vector3(0.2, 0.11, 0.24), body_col)
		Look.hull(shell, Vector3(x * (hw + 0.04), belt + 0.08, -half * 0.20), Vector3(0.12, 0.06, 0.1), trim)
	# Livery: two stripes over the bonnet and the roof, tinted per car. It is the
	# cheapest way for the sports and rally cars to look like a racing car rather
	# than a painted one.
	if kind != 0:
		var stripe := Color(1.0, 1.0, 1.0, 0.75) if body_col.get_luminance() < 0.5 else Color(0.06, 0.06, 0.07, 0.0)
		for x in [-1.0, 1.0]:
			Look.hull(shell, Vector3(x * hw * 0.26, belt + 0.015, -half * 0.52), Vector3(hw * 0.16, 0.04, half * 0.62), stripe)
			Look.hull(shell, Vector3(x * hw * 0.26, roof + 0.045, half * 0.06), Vector3(hw * 0.16, 0.04, half * 0.5), stripe)
	if kind != 0:
		var wing_y: float = belt + 0.20
		for x in [-1.0, 1.0]:
			Look.hull(shell, Vector3(x * hw * 0.62, wing_y - 0.06, half * 0.86), Vector3(0.1, 0.22, 0.12), trim)
		Look.hull(shell, Vector3(0, wing_y + 0.09, half * 0.88), Vector3(hw * 1.5, 0.07, 0.42), body_col)
	else:
		for x in [-1.0, 1.0]: # roof rails, so the SUV reads as one
			Look.hull(shell, Vector3(x * hw * 0.62, roof + 0.09, half * 0.1), Vector3(0.09, 0.07, s.z * 0.42), chrome)
	# Hard-surface detail. Each of these is a 12-triangle hull: the point is that a
	# manufactured car has seams, intakes and vents, and their shadow lines are most
	# of what makes paint read as moulded panels rather than as a coloured shell.
	var seam := Color(0.02, 0.02, 0.03, 0.0)
	# Hood vents and a cowl seam
	for x in [-1.0, 1.0]:
		Look.hull(shell, Vector3(x * hw * 0.34, belt - 0.015, -half * 0.52), Vector3(hw * 0.5, 0.05, 0.5), seam)
		Look.hull(shell, Vector3(x * hw * 0.34, belt - 0.03, -half * 0.52), Vector3(hw * 0.34, 0.05, 0.34), seam)
	Look.hull(shell, Vector3(0, belt + 0.005, -half * 0.30), Vector3(hw * 1.94, 0.05, 0.05), seam)
	Look.hull(shell, Vector3(0, belt + 0.005, half * 0.70), Vector3(hw * 1.9, 0.05, 0.05), seam)
	# Door shut lines, two per side
	for x in [-1.0, 1.0]:
		for z in [-half * 0.12, half * 0.34]:
			Look.hull(shell, Vector3(x * (hw + 0.005), belt - 0.16, z), Vector3(0.03, 0.34, 0.04), seam)
		# Side vent behind the front wheel: three slats
		for slat in 3:
			Look.hull(shell, Vector3(x * (hw + 0.006), belt - 0.1 - slat * 0.075, -half * 0.34), Vector3(0.04, 0.05, 0.42), seam)
	# Front bumper intakes
	for x in [-1.0, 1.0]:
		Look.hull(shell, Vector3(x * hw * 0.52, 0.5, -half - 0.01), Vector3(hw * 0.5, 0.3, 0.12), trim)
	# Rear diffuser: five fins under the tail
	for fin in 5:
		Look.hull(shell, Vector3((fin - 2) * hw * 0.34, 0.3, half * 0.94), Vector3(0.05, 0.22, 0.5), trim)
	Look.hull(shell, Vector3(0, 0.26, half * 0.9), Vector3(hw * 1.7, 0.06, 0.6), trim)
	# Lamp housings: a dark surround so the lamp sits in a recess
	for x in [-1.0, 1.0]:
		Look.hull(shell, Vector3(x * hw * 0.62, belt - 0.16, -half * 0.99), Vector3(0.42, 0.19, 0.03), seam)
		Look.hull(shell, Vector3(x * hw * 0.62, belt - 0.14, half * 0.99), Vector3(0.44, 0.18, 0.03), seam)
	# Bumpers, grille, skid plate, plate lamps, exhaust
	for z in [-half - 0.02, half + 0.02]:
		Look.hull(shell, Vector3(0, 0.36, z * 1.001), Vector3(s.x * 0.86, 0.16, 0.14), chrome)
	Look.hull(shell, Vector3(0, belt - 0.26, -half - 0.04), Vector3(s.x * 0.52, 0.20, 0.10), trim)
	Look.hull(shell, Vector3(0, 0.28, -half + 0.10), Vector3(s.x * 0.66, 0.09, 0.34), chrome)
	Look.hull(shell, Vector3(0, belt - 0.30, half + 0.03), Vector3(0.42, 0.14, 0.05), Color(0.9, 0.9, 0.86, 0.0))
	var pipe := CylinderMesh.new()
	pipe.top_radius = 0.055
	pipe.bottom_radius = 0.055
	pipe.height = 0.22
	var exhaust := add_mesh(pipe, body())
	exhaust.position = Vector3(-hw * 0.45, 0.30, -half - 0.06)
	exhaust.rotation_degrees = Vector3(90, 0, 0)
	for x in [-1.0, 1.0]:
		Look.hull(lamps_f, Vector3(x * hw * 0.62, belt - 0.16, -half * 0.985), Vector3(0.34, 0.13, 0.06), Color(1.0, 0.95, 0.78))
		Look.hull(lamps_r, Vector3(x * hw * 0.62, belt - 0.14, half * 0.985), Vector3(0.36, 0.12, 0.06), Color(1.0, 0.05, 0.02))
	var shell_mi := add_mesh(shell.commit(), body())
	shell_mi.name = "shell"
	# The front lamps never change, so all four cars share one material. The rear ones
	# are lit per car when that car brakes, so each keeps its own.
	add_mesh(lamps_f.commit(), part("lamps_f", func(): return Look.car_lamp())).name = "lamps_f"
	rear_lamp = add_mesh(lamps_r.commit(), Look.car_lamp())
	rear_lamp.name = "lamps_r"
	# Wheels: one tyre, one rim mesh, both shared across all four
	var rim_r: float = 0.42
	var tyre: TorusMesh = part("tyre", func():
		var t := TorusMesh.new()
		t.inner_radius = rim_r * 0.62
		t.outer_radius = rim_r
		t.rings = 18
		t.ring_segments = 10
		return t)
	var rim_mesh: Mesh = part("rim", func(): return rim(rim_r))
	for p2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		var wh := VehicleWheel3D.new()
		wh.position = Vector3(p2.x * s.x * 0.52, 0.2, p2.y * s.z * 0.33)
		wh.use_as_steering = p2.y > 0
		wh.use_as_traction = true
		wh.wheel_radius = rim_r
		wh.wheel_rest_length = cfg.travel
		wh.suspension_travel = cfg.travel
		wh.suspension_stiffness = cfg.stiff
		wh.suspension_max_force = mass * 12.0
		wh.damping_compression = 0.6
		wh.damping_relaxation = 0.8
		wh.wheel_roll_influence = 0.15
		var t := MeshInstance3D.new()
		t.mesh = tyre
		t.material_override = shared_mat(Color(0.014, 0.014, 0.016), 0.0, 0.9)
		t.rotation.z = PI / 2
		wh.add_child(t)
		var r := MeshInstance3D.new()
		r.mesh = rim_mesh
		r.material_override = body()
		wh.add_child(r)
		add_child(wh)
		wheels.append(wh)
	# A glow sprite on each lamp: at night it is what makes the headlight read as
	# switched on rather than as a white box, and it costs one quad per lamp.
	var glow_quad: QuadMesh = part("glow_quad", func():
		var q := QuadMesh.new()
		q.size = Vector2(1.5, 1.5)
		return q)
	var glow: Material = part("glow", func():
		var g := Look.soft(Color(1.0, 0.96, 0.82, 0.55), true)
		g.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		return g)
	for x in [-1.0, 1.0]:
		var gm := add_mesh(glow_quad, glow)
		gm.position = Vector3(x * hw * 0.62, belt - 0.16, -half - 0.12)
		gm.visible = false
		glow_sprites.append(gm)
	var size_key := "%.2f x %.2f" % [s.x, s.z]
	var blot: PlaneMesh = part("blot|" + size_key, func():
		var b := PlaneMesh.new()
		b.size = Vector2(s.x * 1.7, s.z * 1.35)
		return b)
	add_mesh(blot, part("blot_mat", func(): return Look.soft(Color(0, 0, 0, 0.85)))).position.y = -0.12
	# Headlight beams: two cones of additive fog, narrow at the lamp, wide ahead.
	# They live on the car so they always point where the lamps point.
	var cone: CylinderMesh = part("beam_cone", func():
		var c := CylinderMesh.new()
		c.top_radius = 2.3
		c.bottom_radius = 0.14
		c.height = 15.0
		c.radial_segments = 10
		c.rings = 1
		c.cap_top = false
		c.cap_bottom = false
		return c)
	for x in [-1.0, 1.0]:
		var b := MeshInstance3D.new()
		b.mesh = cone
		b.material_override = beam_mat()
		b.position = Vector3(x * hw * 0.62, belt - 0.16, -half - 7.6)
		b.rotation = Vector3(-PI / 2.0, 0, 0)
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b.visible = false
		add_child(b)
		beams.append(b)
	var puff: QuadMesh = part("puff", func():
		var q := QuadMesh.new()
		q.size = Vector2(1.3, 1.3)
		var smoke := Look.soft(Color(0.6, 0.55, 0.5, 0.45))
		smoke.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		q.material = smoke
		return q)
	dust.mesh = puff
	dust.amount = 12
	dust.local_coords = false
	dust.direction = Vector3(0, 1, -1)
	dust.initial_velocity_max = 3.0
	dust.position = Vector3(0, 0.1, -s.z / 2)
	dust.emitting = false
	add_child(dust)

# Called by the HUD and by the keyboard action. Cranking, not starting: engine
# becomes true a few frames later, so the sound and the RPM blip have somewhere to
# begin.
func start_engine() -> void:
	if engine or crank > 0.0: return
	crank = 0.35

# Beams are only worth their fill rate when the air is dark or thick, so the game
# decides when they exist and how strong they are.
# The cone runs from the lamp (narrow end, at z = -half) forward (wide end), so it
# is centred half a beam ahead of the front bumper.
func show_beams(on: bool, strength := 0.16, span := 15.0) -> void:
	for g in glow_sprites:
		g.visible = on
	for b in beams:
		b.visible = on
		if not on: continue
		var m = b.material_override
		m.set_shader_parameter("strength", strength)
		m.set_shader_parameter("beam_len", span)
		var cone = b.mesh
		cone.height = span
		b.position.z = -half_len - span * 0.5

# A soft dark blob on the ground under the car. It is one transparent quad and it does
# more to sit the car on the road than any other single object in the scene: without it
# the car looks pasted onto the terrain, especially on the low preset where the sun
# casts no shadows at all. It lives on the car's parent, not on the car, because a
# child of a rolling rigid body rolls with it.
func contact_shadow(s: Vector3) -> void:
	var parent := get_parent()
	if parent == null: return
	var grad := Gradient.new()
	grad.set_color(0, Color(0, 0, 0, 0.75))
	grad.set_color(1, Color(0, 0, 0, 0.0))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 64
	tex.height = 64
	shadow_mat = StandardMaterial3D.new()
	shadow_mat.albedo_texture = tex
	shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shadow_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	shadow_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var quad := QuadMesh.new()
	quad.size = Vector2(s.x * 1.5, s.z * 1.15)
	shadow = MeshInstance3D.new()
	shadow.mesh = quad
	shadow.material_override = shadow_mat
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Flat on the ground: the quad faces +Z out of the box, so tip it a quarter turn
	shadow.basis = Basis(Vector3.RIGHT, -PI * 0.5)
	shadow.top_level = true
	parent.add_child(shadow)
	update_shadow(world.height(global_position.x, global_position.z) if world != null else 0.0)

func update_shadow(ground: float) -> void:
	if not is_instance_valid(shadow) or world == null: return
	var p := global_position
	var g: float = ground + 0.07
	shadow.global_position = Vector3(p.x, g, p.z)
	# Fade out as the car leaves the ground, and shrink a little with height
	var lift: float = clampf(1.0 - (p.y - g) / 3.5, 0.0, 1.0)
	shadow.visible = lift > 0.05
	shadow.scale = Vector3.ONE * (1.0 - (1.0 - lift) * 0.35)
	shadow_mat.albedo_color = Color(1, 1, 1, lift)

func place(a: float, lane: float) -> void:
	var p: Vector3 = world.track_point(a)
	var t: Vector3 = world.track_point(a + 0.02) - p
	t.y = 0
	t = t.normalized()
	global_transform = Transform3D(Basis.looking_at(t, Vector3.UP, true), p + t.cross(Vector3.UP) * lane + Vector3.UP * 0.8)
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	stuck = 0.0
	last_v = Vector3.ZERO

func _physics_process(dt: float) -> void:
	# The ignition runs before the freeze check on purpose. The start line holds the
	# car with freeze, and this function used to return at the top: the starter motor
	# never turned, the engine never caught, the countdown never resumed, and the
	# game sat on "IGNITION" for ever. A frozen body still has an engine.
	if ai: engine = true
	if crank > 0.0:
		crank -= dt
		if crank <= 0.0:
			crank = 0.0
			engine = true
	# One terrain sample per car per frame. The shadow and the out-of-the-world net both
	# need the ground under the car, and both were asking the terrain function for it
	# separately, four cars deep.
	var pos := global_position
	var ground: float = world.height(pos.x, pos.z) if world != null else 0.0
	update_shadow(ground)
	if freeze: return
	var v := linear_velocity.dot(global_basis.z)
	var gas := 0.0
	var turn := 0.0
	var back := false
	var drift := false
	var boost := false
	if ai:
		var a := atan2(pos.z, pos.x) + 0.11
		var l := to_local(world.track_point(a) + Vector3(cos(a), 0, sin(a)) * lane)
		turn = clampf(atan2(l.x, l.z) * 2.5, -1.0, 1.0)
		# Reach the field through the parent instead of assuming it exists, so a car
		# outside the race scene cannot crash the AI.
		var parent := get_parent()
		var field = parent.get("cars") if parent != null else null
		if field is Array:
			for other in field:
				if other == self or not is_instance_valid(other): continue
				var rel := to_local(other.global_position)
				if rel.z > 0.0 and rel.z < 14.0 and absf(rel.x) < 2.8:
					turn = clampf(turn - (0.45 if rel.x >= 0.0 else -0.45), -1.0, 1.0)
		gas = skill if absf(turn) < 0.6 or v < 16.0 else 0.0
		# Roll off the line instead of all four cars shoving the leader at once
		gas *= clampf(1.0 - delay / 1.5, 0.0, 1.0)
		boost = bold and absf(turn) < 0.12 and nitro > 0.4
	else:
		gas = Input.get_action_strength("gas")
		back = Input.is_action_pressed("brake")
		turn = Input.get_axis("right", "left") * sens
		drift = Input.is_action_pressed("drift")
		boost = Input.is_action_pressed("nitro") and nitro > 0.02
	delay = maxf(0.0, delay - dt)
	if rear_lamp != null:
		# Brake lamps come on when slowing, and this is what a following car sees
		var lit: bool = back or gas < 0.05 or (impact > 1.0)
		rear_lamp.material_override.set_shader_parameter("energy", 2.4 if lit else 0.7)
	var road: bool = world.road_dist(pos) < world.ROAD
	var grip: float = cfg.grip * (1.0 if road else cfg.off * world.region_grip(pos))
	grip *= wet
	# Only horizontal speed loss counts as an impact. Landings off the jump ramps and
	# suspension travel are vertical, and they were costing a third of the car's health.
	var dv: Vector3 = linear_velocity - last_v
	dv.y = 0.0
	impact = maxf(0.0, dv.length() - 3.0)
	last_v = linear_velocity
	slip = absf(linear_velocity.dot(global_basis.x))
	if drift and v > 8.0: apply_torque(global_basis.y * turn * mass * 2.5)
	var force: float = mass * cfg.accel * 0.25
	var running: bool = engine or ai
	# The bottle only empties while it is actually pushing: holding the button with the
	# engine off, or at terminal speed, used to drain it and give nothing back, which
	# reads as a button that does not work.
	var pushing: bool = boost and absf(v) < cfg.top * 1.35
	nitro = clampf(nitro + dt * (-drain if pushing else 0.1), 0.0, 1.0)
	engine_force = (gas * force if v < cfg.top else 0.0) if running else 0.0
	if pushing:
		engine_force = force * 3.0
		# Engine force alone is only ever a request: a VehicleBody3D puts it through the
		# tyres, and the tyres are allowed to refuse it. The boost is also a force on
		# the body, applied through the physics server rather than by writing
		# linear_velocity, because the wheel solver runs after this function and a
		# hand-written velocity was being overwritten in the same step.
		var flat := Vector3(linear_velocity.x, 0.0, linear_velocity.z)
		var dir: Vector3
		if flat.length() > 3.0:
			dir = flat.normalized()
		else:
			# Standing still: push the way the circuit goes. Guessing which way the
			# model's nose points is what made this push backwards into the engine.
			var ang: float = atan2(global_position.z, global_position.x)
			dir = world.track_point(ang + 0.02) - world.track_point(ang)
			dir.y = 0.0
			dir = dir.normalized()
		apply_central_force(dir * mass * BOOST_PULL)
	brake = 0.0
	if running and back:
		# Brakes are a pedal, not a switch: they bite hard above walking pace and
		# only become reverse when the car has actually stopped.
		if v > 1.0: brake = mass * 0.055
		else: engine_force = -force * 0.55 if v > -12.0 else 0.0
	elif not ai and running and gas < 0.05 and v > 3.0:
		# Engine braking, so lifting off the throttle scrubs speed the way it does
		# in a real car instead of coasting forever.
		engine_force = -force * 0.10
	var speed_frac: float = clampf(absf(v) / cfg.top, 0.0, 1.0)
	# Lock gets smaller with speed (a car does not steer 25 degrees at 200 km/h) and
	# the wheel turns faster at low speed than at high speed.
	var limit: float = cfg.steer * lerpf(1.0, 0.30, pow(speed_frac, 0.65))
	var rate: float = lerpf(4.4, 2.4, speed_frac) * sens
	if absf(turn) < 0.05:
		# Self-centring: the wheel returns to straight on its own, quicker than it
		# turns in, which is what stops a touch-driven car from weaving.
		rate *= 1.5
	steer_in = move_toward(steer_in, turn * limit, dt * rate)
	# Slide assist: with a thumb on a button there is no way to apply the exact
	# opposite lock, so when the player is not steering and the car is going
	# sideways, a little of that correction is applied for them. Small on purpose:
	# it damps a slide, it does not drive the car.
	if not ai and not drift and slip > 2.0 and absf(turn) < 0.2:
		var lat: float = linear_velocity.dot(global_basis.x)
		steer_in = clampf(steer_in + lat * 0.02, -limit, limit)
	steering = steer_in
	for i in 4:
		wheels[i].wheel_friction_slip = grip * (0.4 if drift and i >= 2 else 1.0)
	dust.emitting = absf(v) > 6.0 and (drift or boost or not road)
	if health < 40.0:
		engine_force *= 0.75
		dust.emitting = true
	# Wedged on a slope with the throttle held is the case the old check missed: the
	# car stays upright, so it never counted as stuck and never recovered.
	# The map has an edge. The barrier is solid, but a physics glitch, a ram from
	# behind or a respawn should never be able to put a car outside the world, so
	# there is a clamp behind the wall as well.
	if world != null and world.out_of_bounds(pos):
		var a := atan2(pos.z, pos.x)
		var r: float = world.edge_r(a) - 2.0
		global_position = Vector3(cos(a) * r, pos.y, sin(a) * r)
		linear_velocity *= 0.35
		angular_velocity *= 0.5
	# Out of the world is not a state: if the car is more than a car's height below the
	# ground it is under the terrain, whatever the reason, so put it back on the road.
	if world != null and pos.y < ground - 6.0:
		place(atan2(pos.z, pos.x), 0.0)
		impact = 0.0
		return
	var throttle := gas > 0.5
	var pinned: bool = absf(v) < 1.2 and throttle
	stuck = stuck + dt if global_basis.y.y < 0.3 or (ai and absf(v) < 1.0) or pinned else 0.0
	if stuck > 3.0 or pos.y < -30.0 or (not ai and Input.is_action_just_pressed("reset")):
		# Reset away from the ring road stands the car up where it is
		if not ai and pos.y > -30.0 and world.road_dist(pos) > 15.0:
			var ahead := Vector3(global_basis.z.x, 0.0, global_basis.z.z).normalized()
			if ahead == Vector3.ZERO: ahead = Vector3.BACK
			global_transform = Transform3D(Basis.looking_at(ahead, Vector3.UP, true), Vector3(pos.x, maxf(pos.y, world.height(pos.x, pos.z)) + 1.0, pos.z))
			linear_velocity = Vector3.ZERO
			angular_velocity = Vector3.ZERO
			last_v = Vector3.ZERO
			stuck = 0.0
		else:
			place(atan2(pos.z, pos.x), 0.0)
