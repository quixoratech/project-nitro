extends Node3D
const Look := preload("res://look.gd")
const WATER_A := 3.9
var world
var rain := CPUParticles3D.new()
var sparks := CPUParticles3D.new()
var splash := CPUParticles3D.new()
var road := StandardMaterial3D.new()
var road_wet: ShaderMaterial
var road_mesh: MeshInstance3D
var mirror_tex: Texture2D
var orbs: Array[MeshInstance3D] = []

var flats := {}

func flat(c: Color) -> StandardMaterial3D:
	# Nine road markings, three particle systems and twenty orbs were asking for
	# unshaded materials in the same handful of colours, and each call built a new
	# one. The callers only ever set cull_mode on them, and always to the same value,
	# so one material per colour is enough.
	var key := c.to_html()
	if not flats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		if c.a < 1.0: m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		flats[key] = m
	return flats[key]

func mesh(shape: Mesh, m: Material, pos := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = shape
	mi.material_override = m
	mi.position = pos
	add_child(mi)
	return mi

func ribbon(from: float, to: float, m: Material, lift: float, dashed: bool) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for n in 360:
		if dashed and n % 3: continue
		var q: Array[Vector3] = []
		for k in 2:
			var a := (n + k) * TAU / 360.0
			var c: Vector3 = world.track_point(a) + Vector3.UP * lift
			var out := Vector3(cos(a), 0, sin(a))
			q.append(c + out * from)
			q.append(c + out * to)
		for i in [0, 1, 2, 1, 3, 2]:
			st.set_uv(Vector2(q[i].x, q[i].z) / 8.0)
			st.add_vertex(q[i])
	st.generate_normals()
	st.generate_tangents()
	return mesh(st.commit(), m)

func particles(p: CPUParticles3D, size: Vector3, c: Color, amount: int, speed: float, gravity: float, once: bool) -> void:
	var b := BoxMesh.new()
	b.size = size
	b.material = flat(c)
	p.mesh = b
	p.amount = amount
	p.lifetime = 0.6
	p.one_shot = once
	p.explosiveness = 0.9 if once else 0.0
	p.local_coords = false
	p.direction = Vector3.UP
	p.spread = 60.0
	p.initial_velocity_min = speed * 0.5
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, -gravity, 0)
	p.emitting = false
	add_child(p)

# A coroutine: the road is eleven ribbons of 360 quads each, and doing all of them in
# one frame is half a second of main-thread work on a phone. Yielding between them turns
# one unacceptable frame into a dozen ordinary ones.
func setup(w, safe := false) -> void:
	world = w
	var noise := NoiseTexture2D.new()
	noise.seamless = true
	noise.as_normal_map = true
	noise.width = 256
	noise.height = 256
	noise.noise = FastNoiseLite.new()
	# The albedo texture is a 0..1 noise map, so this colour is multiplied by roughly
	# 0.5: 0.24 here meant a road with a reflectance of 0.12, which is black. This is
	# asphalt.
	road.albedo_color = Color(0.56, 0.56, 0.59)
	road.albedo_texture = Look.noise(0.25)
	road.metallic_specular = 0.25
	if not safe: road.normal_texture = noise
	road.normal_scale = 0.2
	road.cull_mode = BaseMaterial3D.CULL_DISABLED
	road_mesh = ribbon(-7.6, 7.6, road, 0.16, false)
	await get_tree().process_frame
	# Layer 3 only, and the main camera is told to see it. The wet shader samples the
	# road mirror's viewport texture, so a camera that renders the road while that
	# viewport is being drawn is a feedback loop: undefined on desktop GL, a driver
	# reset on a phone. The mirror camera keeps cull_mask 1 and therefore never draws
	# the road it feeds.
	road_mesh.layers = 4
	var white := flat(Color(0.9, 0.9, 0.85))
	white.cull_mode = BaseMaterial3D.CULL_DISABLED
	# Edge lines, lane dividers and a dashed centre: four lanes of markings is what
	# makes a wide strip of asphalt read as a road you are allowed to be fast on.
	ribbon(-7.35, -7.05, white, 0.21, false)
	ribbon(7.05, 7.35, white, 0.21, false)
	await get_tree().process_frame
	ribbon(-0.16, 0.16, white, 0.21, true)
	ribbon(-3.95, -3.65, white, 0.21, true)
	ribbon(3.65, 3.95, white, 0.21, true)
	await get_tree().process_frame
	# Kerb, then pavement. A raised edge and a footway are the two things every real
	# street has and a painted road on bare terrain does not.
	var kerb := flat(Color(0.66, 0.65, 0.63))
	kerb.cull_mode = BaseMaterial3D.CULL_DISABLED
	for side in [1.0, -1.0]:
		var a: float = 7.6 if side > 0.0 else -8.7
		ribbon(a, a + 1.1, kerb, 0.26, false)
		ribbon(a + 1.1, a + 1.1 + 2.6, flat(Color(0.48, 0.48, 0.5)), 0.38, false)
		await get_tree().process_frame
	particles(rain, Vector3(0.02, 0.7, 0.02), Color(0.7, 0.8, 1.0, 0.5), 220, 2.0, 40.0, false)
	rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain.emission_box_extents = Vector3(18, 1, 18)
	particles(sparks, Vector3.ONE * 0.12, Color(1.0, 0.7, 0.1), 20, 9.0, 18.0, true)
	particles(splash, Vector3.ONE * 0.2, Color(0.8, 0.9, 1.0, 0.8), 24, 7.0, 15.0, false)
	var ball := SphereMesh.new()
	ball.radius = 0.9
	ball.height = 1.8
	ball.radial_segments = 8
	ball.rings = 4
	var gold := flat(Color(1.0, 0.8, 0.1))
	for n in 20:
		var a := n * TAU / 20.0 + 0.17
		var r: float = world.track_r(a) + (11.0 if n % 2 else -11.0)
		var x := cos(a) * r
		var z := sin(a) * r
		orbs.append(mesh(ball, gold, Vector3(x, world.height(x, z) + 1.3, z)))

# Swap the road material for the wet one. Kept separate from `road` because the
# dry StandardMaterial3D is what apply_quality pokes at for roughness and normals,
# and a ShaderMaterial has neither of those properties.
func wet(on: bool, mirror: Texture2D, wetness: float, strength: float) -> void:
	if road_mesh == null: return
	if on and road_wet == null: road_wet = Look.wet_road()
	road_mesh.material_override = road_wet if on else road
	if not on or road_wet == null: return
	road_wet.set_shader_parameter("mirror", mirror)
	road_wet.set_shader_parameter("wetness", wetness)
	road_wet.set_shader_parameter("mirror_strength", strength)

func burst(at: Vector3) -> void:
	sparks.position = at
	sparks.restart()
