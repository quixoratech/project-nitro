extends Node3D
const Look := preload("res://look.gd")
const SIZE := 48.0
const ENDS := [0.5, 2.5] # cross-country roads
const RES := 12
const LOD_AT := 120.0
const LOD_FADE := 14.0
const ROAD := 8.0
const AMP := [7.0, 30.0, 10.0, 2.0] # desert, alpine, valley, neon city
const GRIP := [0.7, 0.65, 0.8, 0.95]
const GROUND := [Color(0.76,0.6,0.35), Color(0.42,0.43,0.47), Color(0.2,0.45,0.18), Color(0.1,0.1,0.16)]
var noise := FastNoiseLite.new()
var safe := false
var ground: Material
var chunks: Array[MeshInstance3D] = []

func track_r(a: float) -> float: return 180.0 + 30.0 * sin(3.0 * a)
func base(a: float) -> float: return 4.0 * sin(2.0 * a)
func region(p: Vector3) -> int: return int(fposmod(atan2(p.z, p.x), TAU) / (TAU / 4.0)) % 4
func region_grip(p: Vector3) -> float: return GRIP[region(p)]
func road_dist(p: Vector3) -> float: return absf(Vector2(p.x, p.z).length() - track_r(atan2(p.z, p.x)))
func track_point(a: float) -> Vector3: return Vector3(cos(a) * track_r(a), base(a), sin(a) * track_r(a))

func height(x: float, z: float) -> float:
	var a := atan2(z, x)
	var s := fposmod(a, TAU) / (TAU / 4.0)
	var i := int(s) % 4
	var amp := lerpf(AMP[i], AMP[(i + 1) % 4], smoothstep(0.7, 1.0, s - floorf(s)))
	var rad := Vector2(x, z).length()
	var h := base(a) * smoothstep(0.0, 90.0, rad) + noise.get_noise_2d(x, z) * amp * smoothstep(ROAD + 2.0, 50.0, absf(rad - track_r(a)))

	if rad < track_r(a) - 9.0:
		for e in ENDS:
			h = lerpf(base(e), h, smoothstep(7.0, 30.0, side_dist(Vector2(x, z), e)))
	return h

func side_dist(p: Vector2, e: float) -> float:
	var a := track_point(e)
	var b := track_point(e + PI)
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p, Vector2(a.x, a.z), Vector2(b.x, b.z)))

func color_at(p: Vector3) -> Color:
	var i := region(p)
	if road_dist(p) < ROAD: return Color(0.38, 0.29, 0.2) if i == 0 else Color(0.1, 0.1, 0.12)
	if i == 1 and p.y > 6.0: return Color(0.92, 0.94, 0.98)
	return GROUND[i].darkened(absf(noise.get_noise_2d(p.z * 3.0, p.x * 3.0)) * 0.4)

func mat(c: Color, unshaded := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.vertex_color_use_as_albedo = true
	if unshaded: m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m

func solid(body: StaticBody3D, xf: Transform3D, size: Vector3) -> void:
	var c := CollisionShape3D.new()
	c.shape = BoxShape3D.new()
	c.shape.size = size
	c.transform = xf
	body.add_child(c)

func _ready() -> void:
	noise.seed = 7
	noise.frequency = 0.015
	ground = mat(Color.WHITE) if safe else Look.terrain()
	for cx in range(-6, 6):
		for cz in range(-6, 6):
			var mid := Vector3((cx + 0.5) * SIZE, 0, (cz + 0.5) * SIZE)
			if Vector2(mid.x, mid.z).length() > track_r(atan2(mid.z, mid.x)) + 140.0: continue
			var mi := terrain(cx, cz, RES, mid)
			# Overlap the two detail levels and dither one out as the other fades in,
			# so the swap at LOD_AT is not a visible pop.
			mi.visibility_range_end = LOD_AT
			mi.visibility_range_end_margin = LOD_FADE
			mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			mi.create_trimesh_collision()
			var far := terrain(cx, cz, 8, mid)
			far.visibility_range_begin = LOD_AT - LOD_FADE
			far.visibility_range_begin_margin = LOD_FADE
			far.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			far.position.y -= 0.4
			chunks.append(mi)
	if not safe: scatter()
	tunnel()
	if not safe: grass()

func terrain(cx: int, cz: int, res: int, mid: Vector3) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var step := SIZE / res
	var hs := PackedFloat32Array()
	for i in res + 3:
		for j in res + 3: hs.append(height(cx * SIZE + (i - 1) * step, cz * SIZE + (j - 1) * step))
	var row := res + 3
	for i in res:
		for j in res:
			for o in [Vector2(0,0), Vector2(1,0), Vector2(0,1), Vector2(1,0), Vector2(1,1), Vector2(0,1)]:
				var x: float = cx * SIZE + (i + o.x) * step
				var z: float = cz * SIZE + (j + o.y) * step
				var k: int = (i + int(o.x) + 1) * row + j + int(o.y) + 1
				var p := Vector3(x, hs[k], z)
				var ao := clampf(1.0 + (hs[k] - (hs[k - 1] + hs[k + 1] + hs[k - row] + hs[k + row]) * 0.25) * 0.5, 0.55, 1.1)
				st.set_color(color_at(p) * Color(ao, ao, ao))
				st.add_vertex(p - mid)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = ground
	mi.position = mid
	add_child(mi)
	return mi

func scatter() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var body := StaticBody3D.new()
	add_child(body)
	var meshes: Array = [null, null, null, BoxMesh.new()]
	meshes[3].size = Vector3(3.6, 14, 3.6)
	for k in 3: meshes[k] = Look.prop(k)
	var tints := [Color(0.55,0.33,0.2), Color(0.1,0.28,0.22), Color(0.12,0.4,0.1), Color.WHITE]
	for r in 4:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = meshes[r]
		mm.instance_count = 80
		for n in 80:
			var a := (r + n / 80.0) * TAU / 4.0
			var rad := track_r(a) + (1.0 if n % 2 else -1.0) * rng.randf_range(14.0, 32.0)
			var p := Vector3(cos(a) * rad, 0, sin(a) * rad)
			var h: float = [2.0, 6.0, 6.0, 14.0][r]
			p.y = height(p.x, p.z) + (h * 0.4 if r == 3 else -0.2)
			if rad < track_r(a) and (side_dist(Vector2(p.x, p.z), ENDS[0]) < 10.0 or side_dist(Vector2(p.x, p.z), ENDS[1]) < 10.0): p.y = -100.0
			mm.set_instance_transform(n, Transform3D(Basis(), p))
			mm.set_instance_color(n, Color.WHITE * rng.randf_range(0.8, 1.2) if r < 3 else (Color(0,0.9,1) if n % 4 < 2 else Color(1,0.1,0.7)))
			solid(body, Transform3D(Basis(), p + Vector3.UP * (0.0 if r == 3 else h * 0.5)), Vector3(1.6, h, 1.6) if r < 3 else Vector3(3.6, h, 3.6))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = Look.tower() if r == 3 else (Look.stone() if r == 0 else Look.std(Color.WHITE))
		add_child(mmi)

func grass() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 5:
		var out := Vector3(cos(k * 1.3), 0, sin(k * 1.3))
		Look.tri(st, out * 0.3 + out.cross(Vector3.UP) * 0.09, out * 0.3 - out.cross(Vector3.UP) * 0.09, out * 0.6 + Vector3.UP * (0.55 + k * 0.08), Vector3.DOWN)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = st.commit()
	mm.instance_count = 2400
	var rng := RandomNumberGenerator.new()
	# Fixed seed: the world has to look the same on every launch, otherwise visual
	# and performance checks cannot be reproduced.
	rng.seed = 11
	for n in 2400:
		var a := n * TAU / 2400.0
		var r := track_r(a) + (1.0 if n % 2 else -1.0) * rng.randf_range(8.6, 20.0)
		var p := Vector3(cos(a) * r, 0, sin(a) * r)
		p.y = height(p.x, p.z)
		var i := region(p)
		if i == 3: p.y = -100.0
		mm.set_instance_transform(n, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.6, 1.4)), p))
		mm.set_instance_color(n, [Color(0.55, 0.4, 0.14), Color(0.35, 0.33, 0.22), Color(0.1, 0.3, 0.05), Color.BLACK][i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.name = "grass"
	var m := Look.std(Color.WHITE)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mmi.material_override = m
	mmi.visibility_range_end = 400.0
	add_child(mmi)

func tunnel() -> void:
	var body := StaticBody3D.new()
	add_child(body)
	var rock := mat(Color(0.22, 0.18, 0.17))
	for n in 14:
		var a := 2.0 + n * 0.03
		var p := track_point(a)
		var basis := Basis.looking_at(track_point(a + 0.01) - p)
		for part in [[Vector3(-10, 3, 0), Vector3(1, 8, 7)], [Vector3(10, 3, 0), Vector3(1, 8, 7)], [Vector3(0, 7.5, 0), Vector3(21, 1, 7)]]:
			var xf := Transform3D(basis, p + basis * part[0])
			solid(body, xf, part[1])
			var mi := MeshInstance3D.new()
			mi.mesh = BoxMesh.new()
			mi.mesh.size = part[1]
			mi.material_override = rock
			mi.transform = xf
			add_child(mi)
		var lamp := MeshInstance3D.new()
		lamp.mesh = BoxMesh.new()
		lamp.mesh.size = Vector3(1.5, 0.2, 0.6)
		lamp.material_override = mat(Color(1.0, 0.7, 0.3), true)
		lamp.position = p + Vector3.UP * 6.8
		add_child(lamp)
