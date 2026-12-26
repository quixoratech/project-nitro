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
var drain := 0.35
var wheels: Array[VehicleWheel3D] = []
var dust := CPUParticles3D.new()
# Tyres and spokes share one material across every car: 16 near-identical materials
# per car were being created and thrown away for no visual difference.
static var shared_mats := {}

static func shared_mat(c: Color, metal := 0.0, rough := 0.9) -> StandardMaterial3D:
	var key := "%s|%s|%s" % [c.to_html(), metal, rough]
	if not shared_mats.has(key): shared_mats[key] = Look.std(c, metal, rough)
	return shared_mats[key]

func part(mesh: Mesh, pos: Vector3, c: Color, parent: Node3D = self, glow := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = 0.5
	m.roughness = 0.3
	if glow:
		m.emission_enabled = true
		m.emission = c
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)
	return mi

func add_mesh(mesh: Mesh, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	add_child(mi)
	return mi

func box(s: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = s
	return b

func setup(i: int, w, tint := Color.TRANSPARENT, up: Array = [0, 0, 0]) -> void:
	cfg = CARS[i].duplicate()
	cfg.accel *= 1.0 + 0.08 * up[0]
	cfg.top *= 1.0 + 0.04 * up[0]
	cfg.grip *= 1.0 + 0.08 * up[1]
	drain = 0.35 - 0.06 * up[2]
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
	var half := s.z / 2.0
	var k: float = s.y / 1.1
	var paint := Look.paint(tint if tint.a > 0.0 else cfg.color)
	var glass := Look.std(Color(0.02, 0.03, 0.05), 0.9, 0.05)
	var chrome := Look.std(Color(0.85, 0.87, 0.9), 1.0, 0.12)
	var hw: float = s.x / 2.0
	var tail := -0.88 if s.y > 1.2 else -0.66
	add_mesh(Look.loft([[-half, hw * 0.86, 0.34, 0.4 + 0.38 * k], [-half * 0.86, hw, 0.24, 0.4 + 0.52 * k], [half * 0.34, hw, 0.22, 0.4 + 0.5 * k], [half * 0.76, hw * 0.95, 0.24, 0.4 + 0.34 * k], [half, hw * 0.8, 0.32, 0.4 + 0.18 * k]]), paint)
	var deck := 0.36 + 0.5 * k
	var top := deck + 0.46 * k + 0.05
	add_mesh(Look.loft([[half * tail, hw * 0.86, deck, deck + 0.05], [half * (tail + 0.16), hw * 0.76, deck, top], [half * 0.08, hw * 0.75, deck, top], [half * 0.46, hw * 0.82, deck - 0.04, deck + 0.04]]), glass)
	add_mesh(Look.loft([[half * (tail + 0.15), hw * 0.7, top - 0.05, top + 0.05], [half * 0.09, hw * 0.69, top - 0.05, top + 0.05]]), paint)
	for z in [-half - 0.02, half + 0.02]:
		part(box(Vector3(s.x * 0.86, 0.16, 0.14)), Vector3(0, 0.36, z), Color.WHITE).material_override = chrome
	for x in [-hw * 0.62, hw * 0.62]:
		part(box(Vector3(0.34, 0.12, 0.08)), Vector3(x, 0.4 + 0.12 * k, half + 0.03), Color(1, 0.95, 0.75), self, true)
		part(box(Vector3(0.36, 0.11, 0.08)), Vector3(x, 0.4 + 0.3 * k, -half - 0.03), Color(1, 0.03, 0.01), self, true)
		part(box(Vector3(0.2, 0.1, 0.22)), Vector3(x * 1.72, deck + 0.05, half * 0.36), Color.WHITE).material_override = paint
	part(box(Vector3(0.14, 0.1, 0.25)), Vector3(-hw * 0.5, 0.3, -half - 0.05), Color.WHITE).material_override = Look.rust()
	var blot := PlaneMesh.new()
	blot.size = Vector2(s.x * 1.7, s.z * 1.35)
	add_mesh(blot, Look.soft(Color(0, 0, 0, 0.85))).position.y = -0.12
	for p in [Vector2(1,1), Vector2(-1,1), Vector2(1,-1), Vector2(-1,-1)]:
		var wh := VehicleWheel3D.new()
		wh.position = Vector3(p.x * s.x * 0.52, 0.2, p.y * s.z * 0.33)
		wh.use_as_steering = p.y > 0
		wh.use_as_traction = true
		wh.wheel_radius = 0.42
		wh.wheel_rest_length = cfg.travel
		wh.suspension_travel = cfg.travel
		wh.suspension_stiffness = cfg.stiff
		wh.suspension_max_force = mass * 12.0
		wh.damping_compression = 0.6
		wh.damping_relaxation = 0.8
		wh.wheel_roll_influence = 0.15
		var tyre := TorusMesh.new()
		tyre.inner_radius = 0.23
		tyre.outer_radius = 0.43
		tyre.rings = 16
		tyre.ring_segments = 8
		part(tyre, Vector3.ZERO, Color.WHITE, wh).material_override = shared_mat(Color(0.012, 0.012, 0.014), 0.0, 0.85)
		wh.get_child(0).rotation.z = PI / 2
		for spin in 3:
			var spoke := part(box(Vector3(0.22, 0.52, 0.09)), Vector3.ZERO, Color.WHITE, wh)
			spoke.rotation.x = spin * PI / 3.0
			spoke.material_override = shared_mat(Color(0.8, 0.82, 0.85), 1.0, 0.18)
		add_child(wh)
		wheels.append(wh)
	var puff := QuadMesh.new()
	puff.size = Vector2(1.3, 1.3)
	var smoke := Look.soft(Color(0.6, 0.55, 0.5, 0.45))
	smoke.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	puff.material = smoke
	dust.mesh = puff
	dust.amount = 12
	dust.local_coords = false
	dust.direction = Vector3(0, 1, -1)
	dust.initial_velocity_max = 3.0
	dust.position = Vector3(0, 0.1, -s.z / 2)
	dust.emitting = false
	add_child(dust)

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
	if freeze: return
	var pos := global_position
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
		boost = bold and absf(turn) < 0.12 and nitro > 0.4
	else:
		gas = Input.get_action_strength("gas")
		back = Input.is_action_pressed("brake")
		turn = Input.get_axis("right", "left") * sens
		drift = Input.is_action_pressed("drift")
		boost = Input.is_action_pressed("nitro") and nitro > 0.02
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
	nitro = clampf(nitro + dt * (-drain if boost else 0.06), 0.0, 1.0)
	var force: float = mass * cfg.accel * 0.25
	engine_force = gas * force if v < cfg.top else 0.0
	if boost: engine_force = force * 1.8 if v < cfg.top * 1.3 else 0.0
	brake = 0.0
	if back:
		if v > 1.0: brake = mass * 0.03
		else: engine_force = -force * 0.5 if v > -10.0 else 0.0
	var limit: float = cfg.steer * lerpf(1.0, 0.35, clampf(absf(v) / cfg.top, 0.0, 1.0))
	steering = move_toward(steering, turn * limit, dt * 2.5 * sens)
	for i in 4:
		wheels[i].wheel_friction_slip = grip * (0.4 if drift and i >= 2 else 1.0)
	dust.emitting = absf(v) > 6.0 and (drift or boost or not road)
	if health < 40.0:
		engine_force *= 0.75
		dust.emitting = true
	stuck = stuck + dt if global_basis.y.y < 0.3 or (ai and absf(v) < 1.0) else 0.0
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
