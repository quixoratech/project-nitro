extends Node3D
const Look := preload("res://look.gd")
var world
var mirror := SubViewport.new()
var eye := Camera3D.new()
var water: MeshInstance3D

func put(mesh: Mesh, m: Material, at: Vector3, parent: Node3D = self) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = at
	parent.add_child(mi)
	return mi

# A coroutine so the flags and the water can be built across frames instead of in the
# one frame that would otherwise be the longest of the launch.
func setup(w, water_at: Vector3) -> void:
	world = w
	var pool := PlaneMesh.new()
	pool.size = Vector2(24, 24)
	pool.subdivide_width = 16
	pool.subdivide_depth = 16
	water = put(pool, Look.water(), water_at)
	# Layer 3 (bit value 4), the same one the road uses. The main camera sees layers
	# 1 and 3; the mirrors see layer 1 only. Water has to be on 3 or it is invisible
	# to the main camera, and it must not be on 1 or the decor mirror would draw the
	# surface that samples its own texture.
	water.layers = 4
	mirror.size = Vector2i(400, 225)
	# A SubViewport added to the tree starts updating when visible, which means the
	# whole scene rendered a second time every frame — on a phone, for a reflection the
	# phone is not allowed to have. It has to be switched off at birth, not by the first
	# call that decides it is not needed, because that call may never come.
	mirror.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(mirror)
	eye.cull_mask = 1
	mirror.add_child(eye)
	water.material_override.set_shader_parameter("mirror", mirror.get_texture())
	await get_tree().process_frame
	var cloth := Look.shader("""shader_type spatial;
render_mode cull_disabled;
void vertex() { VERTEX.z += sin(VERTEX.x * 2.5 - TIME * 6.0) * 0.25 * (VERTEX.x + 1.2); }
void fragment() { ALBEDO = vec3(0.6, 0.05, 0.03); ROUGHNESS = 0.9; BACKLIGHT = vec3(0.8, 0.25, 0.1); }""")
	var flag := PlaneMesh.new()
	flag.size = Vector2(2.4, 1.4)
	flag.orientation = PlaneMesh.FACE_Z
	flag.subdivide_width = 12
	var pole := CylinderMesh.new()
	pole.top_radius = 0.08
	pole.bottom_radius = 0.1
	pole.height = 6.0
	# Eight poles and eight flags as two instanced meshes instead of sixteen separate
	# MeshInstance3Ds. Same geometry, same cloth shader animating the same vertices,
	# fourteen fewer draw calls on every device.
	var poles := MultiMesh.new()
	poles.transform_format = MultiMesh.TRANSFORM_3D
	poles.mesh = pole
	poles.instance_count = 8
	var flags := MultiMesh.new()
	flags.transform_format = MultiMesh.TRANSFORM_3D
	flags.mesh = flag
	flags.instance_count = 8
	for n in 8:
		var a := 0.08 + n * TAU / 8.0
		var p: Vector3 = world.track_point(a) + Vector3(cos(a), 0, sin(a)) * 10.5
		p.y = world.height(p.x, p.z)
		poles.set_instance_transform(n, Transform3D(Basis(), p + Vector3.UP * 3.0))
		flags.set_instance_transform(n, Transform3D(Basis(), p + Vector3(1.25, 5.3, 0)))
	var pole_mi := MultiMeshInstance3D.new()
	pole_mi.multimesh = poles
	pole_mi.material_override = Look.std(Color(0.8, 0.82, 0.85), 1.0, 0.25)
	add_child(pole_mi)
	var flag_mi := MultiMeshInstance3D.new()
	flag_mi.multimesh = flags
	flag_mi.material_override = cloth
	add_child(flag_mi)
	await get_tree().process_frame
	for x in [-11.5, 11.5]: fire(world.track_point(0.0) + Vector3(x, 0, 0))

func fire(at: Vector3) -> void:
	var bowl := CylinderMesh.new()
	bowl.top_radius = 0.7
	bowl.bottom_radius = 0.35
	bowl.height = 1.2
	put(bowl, Look.rust(), at + Vector3.UP * 0.6)
	var q := QuadMesh.new()
	q.size = Vector2(1.1, 1.4)
	var m := Look.soft(Color(1.0, 0.45, 0.08), true)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.albedo_color = Color(2.5, 1.8, 1.2)
	q.material = m
	var f := CPUParticles3D.new()
	f.mesh = q
	f.amount = 10
	f.lifetime = 0.7
	f.direction = Vector3.UP
	f.spread = 10.0
	f.gravity = Vector3(0, 2.0, 0)
	f.initial_velocity_max = 1.5
	f.scale_amount_min = 0.5
	f.position = at + Vector3.UP * 1.5
	add_child(f)

# Planar reflection: a second camera mirrored below the water, High preset only
func reflect(cam: Camera3D, on: bool) -> void:
	var live := on and cam.position.distance_to(water.position) < 70.0
	mirror.render_target_update_mode = SubViewport.UPDATE_ALWAYS if live else SubViewport.UPDATE_DISABLED
	water.material_override.set_shader_parameter("use_mirror", 1.0 if live else 0.0)
	if not live: return
	var b := cam.global_basis
	var flip := Vector3(1, -1, 1)
	eye.global_transform = Transform3D(Basis(b.x * flip, -(b.y * flip), b.z * flip), Vector3(cam.position.x, 2.0 * water.position.y - cam.position.y, cam.position.z))
	eye.fov = cam.fov
	eye.far = 150.0
