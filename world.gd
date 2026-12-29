extends Node3D
const Look := preload("res://look.gd")
const SIZE := 48.0
const ENDS := [0.5, 2.5] # cross-country roads
const RES := 12
const LOD_AT := 120.0
const LOD_FADE := 14.0
const ROAD := 8.0
# Four circuits from one generator. Each map changes the radius and the two
# harmonics that shape the ring, so the corners are in different places and the lap
# is a different drive, not the same road with a different filter on it. It also
# changes the terrain height, the grip, the ground, what is scattered and whether
# there is a city at all.
const MAPS := [
	{
		"name": "Neon City", "r0": 180.0, "h1": [30.0, 3.0, 0.0], "h2": [0.0, 5.0, 0.0],
		"amp": [7.0, 30.0, 10.0, 2.0], "grip": [0.7, 0.65, 0.8, 0.95],
		"ground": [Color(0.76, 0.6, 0.35), Color(0.42, 0.43, 0.47), Color(0.2, 0.45, 0.18), Color(0.1, 0.1, 0.16)],
		"city": true, "trees": 9, "grass": 2400, "sand": Color(0.38, 0.29, 0.2),
		"mist": Color(0.42, 0.42, 0.46),
	},
	{
		"name": "Sunset Coast", "r0": 196.0, "h1": [24.0, 2.0, 0.5], "h2": [14.0, 5.0, 1.2],
		"amp": [5.0, 26.0, 9.0, 2.0], "grip": [0.74, 0.68, 0.8, 0.9],
		"ground": [Color(0.82, 0.7, 0.46), Color(0.52, 0.46, 0.4), Color(0.24, 0.42, 0.2), Color(0.12, 0.12, 0.14)],
		"city": true, "trees": 7, "grass": 1600, "sand": Color(0.5, 0.4, 0.26),
		"mist": Color(0.62, 0.44, 0.36),
	},
	{
		"name": "Alpine Pass", "r0": 168.0, "h1": [34.0, 4.0, 0.2], "h2": [10.0, 7.0, 0.9],
		"amp": [9.0, 34.0, 12.0, 2.0], "grip": [0.66, 0.58, 0.74, 0.9],
		"ground": [Color(0.62, 0.58, 0.48), Color(0.46, 0.5, 0.56), Color(0.3, 0.4, 0.3), Color(0.14, 0.15, 0.18)],
		"city": false, "trees": 13, "grass": 1500, "sand": Color(0.34, 0.3, 0.26),
		"mist": Color(0.6, 0.66, 0.74),
	},
	{
		"name": "Desert Canyon", "r0": 205.0, "h1": [26.0, 3.0, 1.0], "h2": [9.0, 6.0, 0.3],
		"amp": [13.0, 22.0, 7.0, 2.0], "grip": [0.68, 0.7, 0.8, 0.9],
		"ground": [Color(0.8, 0.56, 0.32), Color(0.66, 0.44, 0.28), Color(0.55, 0.42, 0.24), Color(0.16, 0.14, 0.13)],
		"city": false, "trees": 4, "grass": 900, "sand": Color(0.46, 0.32, 0.2),
		"mist": Color(0.72, 0.55, 0.4),
	},
]
# Chosen by main.gd before this node enters the tree
var map_id := 0
var r0 := 180.0
var h1_a := 30.0
var h1_k := 3.0
var h1_p := 0.0
var h2_a := 0.0
var h2_k := 5.0
var h2_p := 0.0
var amps := [7.0, 30.0, 10.0, 2.0]
var grips := [0.7, 0.65, 0.8, 0.95]
var grounds := [Color(0.76, 0.6, 0.35), Color(0.42, 0.43, 0.47), Color(0.2, 0.45, 0.18), Color(0.1, 0.1, 0.16)]
var sand_col := Color(0.38, 0.29, 0.2)
# How lit the city windows are. main.gd sets this from the time of day; the material
# is created later than that (the world yields while it builds), so it is stored here
# and applied when the facade material is first made.
var night := 0.25
var with_city := true
# The closest any building came to the racing line. tests/world_rules.gd reads this:
# a city that is 9 m from the centre of the road is a city on the road.
var city_min_clearance := 9999.0
var city_blocks := 0
var trees_per := 9
var grass_count := 2400
# False on the bottom preset: grass is 1,200 little meshes of fill rate for a detail
# nobody sees at 300 km/h.
var grass_want := true
var noise := FastNoiseLite.new()
var safe := false
var ground: Material
var city_mat: ShaderMaterial
# Lamp heads: an emissive material kept here so main.gd can dim it by time of day.
var lamp_mat: StandardMaterial3D
# The distant skyline's facade, kept separate from the city's so it can be found by
# tests and tuned on its own.
var far_mat: ShaderMaterial
# Set by main.gd before this node enters the tree: a phone gets fewer obstacles,
# fewer collision bodies and less grass so both startup and the frame budget fit.
var lite := false
# Terrain cells across a chunk. 18 everywhere, 22 on Ultra (see main.gd).
var detail := 18
# Set when the whole world has actually been built. main.gd waits on it: the build is
# a coroutine, so returning from add_child() means "the first chunk is started", not
# "the world is there".
var built := false
var chunks: Array[MeshInstance3D] = []

func theme(i: int) -> Dictionary: return MAPS[clampi(i, 0, MAPS.size() - 1)]

# Called from _ready before anything is generated, so every consumer of track_r()
# (terrain, road, city, AI, minimap) agrees on the shape.
func apply_map() -> void:
	var m: Dictionary = theme(map_id)
	r0 = float(m.r0)
	h1_a = float(m.h1[0]); h1_k = float(m.h1[1]); h1_p = float(m.h1[2])
	h2_a = float(m.h2[0]); h2_k = float(m.h2[1]); h2_p = float(m.h2[2])
	amps = m.amp
	grips = m.grip
	grounds = m.ground
	sand_col = m.sand
	with_city = bool(m.city)
	trees_per = int(m.trees) if not lite else maxi(3, int(m.trees) * 2 / 3)
	grass_count = int(m.grass) if not lite else int(int(m.grass) / 2)

func track_r(a: float) -> float:
	return r0 + h1_a * sin(h1_k * a + h1_p) + h2_a * sin(h2_k * a + h2_p)
func base(a: float) -> float: return 4.0 * sin(2.0 * a)
func region(p: Vector3) -> int: return int(fposmod(atan2(p.z, p.x), TAU) / (TAU / 4.0)) % 4
func region_grip(p: Vector3) -> float: return grips[region(p)]
func road_dist(p: Vector3) -> float: return absf(Vector2(p.x, p.z).length() - track_r(atan2(p.z, p.x)))
func track_point(a: float) -> Vector3: return Vector3(cos(a) * track_r(a), base(a), sin(a) * track_r(a))

func height(x: float, z: float) -> float:
	var a := atan2(z, x)
	var s := fposmod(a, TAU) / (TAU / 4.0)
	var i := int(s) % 4
	var amp := lerpf(amps[i], amps[(i + 1) % 4], smoothstep(0.7, 1.0, s - floorf(s)))
	var rad := Vector2(x, z).length()
	var d := absf(rad - track_r(a))
	var h := base(a) * smoothstep(0.0, 90.0, rad) + noise.get_noise_2d(x, z) * amp * smoothstep(ROAD + 2.0, 50.0, d)
	# A shallow dip under the road corridor. The road is a ribbon drawn on top of the
	# terrain and the terrain grid is four metres across, so in a dip the straight edge
	# between two grid points rises above the ribbon and the road disappears into the
	# dirt — a black wedge at every crest and every hollow. Twelve centimetres of dip
	# under the corridor means the road always wins, and it is nothing under a wheel.
	if d < 12.0:
		h -= 0.12 * (1.0 - smoothstep(4.0, 12.0, d))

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
	var d := road_dist(p)
	if d < 7.4: return Color(0.17, 0.17, 0.19)
	if d < ROAD: return sand_col if i == 0 else Color(0.19, 0.18, 0.17)
	if i == 1 and p.y > 6.0: return Color(0.92, 0.94, 0.98)
	return grounds[i].darkened(absf(noise.get_noise_2d(p.z * 3.0, p.x * 3.0)) * 0.4)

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
	apply_map()
	noise.seed = 7
	noise.frequency = 0.015
	ground = Look.terrain()
	var built := 0
	for cx in range(-6, 6):
		for cz in range(-6, 6):
			var mid := Vector3((cx + 0.5) * SIZE, 0, (cz + 0.5) * SIZE)
			if Vector2(mid.x, mid.z).length() > track_r(atan2(mid.z, mid.x)) + 140.0: continue
			var mi := terrain(cx, cz, RES if lite else detail, mid)
			# Overlap the two detail levels and dither one out as the other fades in,
			# so the swap at LOD_AT is not a visible pop.
			mi.visibility_range_end = LOD_AT if not lite else 0.0
			mi.visibility_range_end_margin = LOD_FADE
			mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			# Casting shadows is a second draw of the same terrain per cascade. The
			# ground only casts a visible shadow right next to the car, so the far
			# chunks do not do it at all.
			if road_dist(mid) > 70.0:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			# Every chunk gets collision. This used to be "only chunks near the ring
			# road", which meant the whole middle of the map — where both cross-country
			# roads and the sky bridge run — had no collision at all, so driving onto
			# one of them drove you straight through the ground and out of the world.
			# A concave body for a 288-triangle mesh is a few kilobytes and a
			# millisecond at build time; falling through the map is not survivable.
			mi.create_trimesh_collision()
			# The lite world skips the far mesh entirely: half the chunk objects and half
			# the terrain memory, in exchange for full detail at distance, which is the
			# trade a weak GPU wants. The near chunk above is told to stay visible for
			# ever in that case, or there would be a hole at LOD_AT.
			if not lite:
				var far := terrain(cx, cz, 8 if detail <= 18 else 10, mid)
				far.visibility_range_begin = LOD_AT - LOD_FADE
				far.visibility_range_begin_margin = LOD_FADE
				far.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
				far.position.y -= 0.4
				far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			chunks.append(mi)
			built += 1
			# Yield every few chunks. Building the whole world in one frame blocked the
			# main thread for seconds on a phone, which Android reports as an ANR and
			# kills the app: that is a crash with no error in it.
			await get_tree().process_frame
	# Each of these builds hundreds of instances. Yielding between them is the
	# difference between one four-hundred-millisecond frame (which Android may kill
	# the app for) and five ordinary ones.
	if not safe: scatter()
	await get_tree().process_frame
	if not safe and with_city: city()
	await get_tree().process_frame
	tunnel()
	await get_tree().process_frame
	if not safe: grass()
	await get_tree().process_frame
	if not safe: street()
	await get_tree().process_frame
	if not safe: roadside()
	await get_tree().process_frame
	border()
	# Compiling a shader is the one piece of work that cannot be split up: it happens
	# the first time a material is drawn, in the frame that draws it. Ten materials in
	# one frame is between half a second and three seconds of stall on a phone, and a
	# stall that long is what Android answers with "System UI isn't responding". So the
	# first draw is staggered: everything starts hidden, and a few objects are shown per
	# frame until it is all visible again. Nobody sees it — this happens behind the menu.
	# A headless runner has no shaders to compile, so the stagger would only cost frames
	if DisplayServer.get_name() == "headless":
		built = true
		return
	var parts: Array = []
	for c in get_children():
		if c is GeometryInstance3D: parts.append(c)
	for c in parts: c.visible = false
	var shown := 0
	for c in parts:
		if c.name == "grass" and not grass_want: continue
		c.visible = true
		shown += 1
		if shown % 5 == 0: await get_tree().process_frame
	built = true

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
	var meshes: Array = [null, null, null, null]
	for k in 4: meshes[k] = Look.prop(k)
	# Four kinds of thing at four distances: boulders and shrubs near the road where
	# they read as detail, pines and broadleaves further out where they build the
	# skyline. One MultiMesh each, so the extra kind costs one draw call and the
	# mountain gets a treeline instead of a row of identical triangles.
	var counts: Array[int] = [76, 78, 54, 70]
	if lite: counts = [52, 54, 36, 44]
	for r in 4:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = meshes[r]
		mm.instance_count = counts[r]
		for n in counts[r]:
			var a := (r + n / float(counts[r])) * TAU / 4.0
			# Away from the road, not beside it: a 2.6 m boulder 6 m off the tarmac is
			# something you drive into at speed in the dark, which is what the report
			# was. Rotation of the whole instance hides that every rock is one mesh.
			# Trees stand further back than rocks: a 7 m pine 19 m from the racing line
			# is a wall you clip at speed, a boulder 19 m away is scenery.
			var band: Vector2 = Vector2(19.0, 46.0) if r < 2 else Vector2(26.0, 74.0)
			var rad := track_r(a) + (1.0 if n % 2 else -1.0) * rng.randf_range(band.x, band.y)
			var p := Vector3(cos(a) * rad, 0, sin(a) * rad)
			var h: float = [2.0, 7.6, 5.4, 1.3][r]
			p.y = height(p.x, p.z) - 0.2
			if rad < track_r(a) and (side_dist(Vector2(p.x, p.z), ENDS[0]) < 12.0 or side_dist(Vector2(p.x, p.z), ENDS[1]) < 12.0): p.y = -100.0
			var turn := Basis(Vector3.UP, rng.randf() * TAU)
			var scl := rng.randf_range(0.75, 1.35) if r == 0 else rng.randf_range(0.75, 1.45)
			var xf := Transform3D(turn.scaled(Vector3(scl, scl, scl)), p)
			mm.set_instance_transform(n, xf)
			mm.set_instance_color(n, Color.WHITE * rng.randf_range(0.78, 1.22))
			# The collision matches the rock instead of being one fixed box
			# A shrub is not something worth stopping a car for, and a box round a
			# 1 m bush is a fence in the grass.
			if r != 3:
				var w: float = (1.9 if r == 0 else 1.1) * scl
				solid(body, Transform3D(turn, p + Vector3.UP * h * scl * 0.45), Vector3(w, h * scl * 0.9, w))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = Look.stone() if r == 0 else Look.foliage()
		mmi.visibility_range_end = 320.0 if r < 2 else 420.0
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)

# The neon quarter used to be 80 identical 3.6 x 14 x 3.6 boxes painted with a
# pixel-noise shader. It is now a set of seven silhouettes (see Look.building)
# instanced at street scale, so the skyline has setbacks, cornices and roof plant
# instead of a row of cubes.
func city() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var body := StaticBody3D.new()
	add_child(body)
	var pal := [Color(0.52, 0.54, 0.6), Color(0.63, 0.59, 0.52), Color(0.44, 0.48, 0.56), Color(0.7, 0.66, 0.6), Color(0.47, 0.5, 0.54)]
	# Buildings are not trees: this used to borrow the tree count, so the lite world cut
	# the neon quarter by a third as a side effect of scattering fewer bushes.
	var per: int = 8 if not lite else 6
	var tops: Array[Transform3D] = []
	for v in 7:
		var mesh: ArrayMesh = Look.building(v)
		var box: AABB = mesh.get_aabb()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = mesh
		mm.instance_count = per
		var placed := 0
		var guard := 0
		while placed < per and guard < 600:
			guard += 1
			# Region 3 is the neon quarter: angles from 3/4 of a turn to a full turn
			var a: float = TAU * 0.75 + rng.randf() * TAU * 0.25
			var out: bool = rng.randf() < 0.55
			var rad: float = track_r(a) + (rng.randf_range(20.0, 105.0) if out else -rng.randf_range(24.0, 130.0))
			if absf(rad - track_r(a)) < 15.0 or rad < 40.0: continue
			var p := Vector3(cos(a) * rad, 0.0, sin(a) * rad)
			# A building is a box and the road is a ribbon. The old test compared the
			# building's *centre* with the centreline and accepted anything 15 m away,
			# so a 30 m tower could stand with a third of itself over the racing line —
			# which is exactly what it did. Clearance is half the footprint plus the
			# road half-width plus a footway, measured to the road itself.
			var reach: float = maxf(box.size.x, box.size.z) * 0.55 + 13.0
			if road_dist(p) < reach: continue
			if road_dist(p) < city_min_clearance: city_min_clearance = road_dist(p)
			p.y = height(p.x, p.z) - 0.6
			var xf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU), p)
			mm.set_instance_transform(placed, xf)
			var c: Color = pal[rng.randi() % pal.size()] * Color(1, 1, 1, 1)
			mm.set_instance_color(placed, c * rng.randf_range(0.85, 1.15))
			var b := box.size
			# Only the blocks a car could ever reach need to be solid
			if road_dist(p) < 70.0:
				solid(body, Transform3D(xf.basis, p + Vector3.UP * b.y * 0.5), Vector3(b.x, b.y, b.z))
			if rng.randf() < 0.7:
				tops.append(Transform3D(xf.basis, p + Vector3.UP * b.y))
			placed += 1
			city_blocks += 1
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		if city_mat == null:
			city_mat = Look.facade()
			city_mat.set_shader_parameter("night", night)
		mmi.material_override = city_mat
		mmi.visibility_range_end = 700.0
		# Buildings are 40 m and more from the road, outside the shadow distance on
		# every preset, so drawing them into the shadow map is pure cost.
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)
	neon_signs(tops)


# Emissive signage hanging off the blocks. It costs one draw call, it is the only
# thing that puts saturated colour into the neon quarter, and it gives the bloom
# pass something real to bloom: without it "neon city" is lit windows on concrete.
func neon_signs(tops: Array[Transform3D]) -> void:
	if tops.is_empty(): return
	var palette := [Color(0.1, 0.9, 1.0), Color(1.0, 0.15, 0.8), Color(1.0, 0.75, 0.15), Color(0.35, 1.0, 0.45)]
	var n: int = tops.size() * 2
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	Look.hull(st, Vector3(0, 0.6, 0), Vector3(7.0, 1.2, 0.35))
	Look.hull(st, Vector3(0, -2.4, 0), Vector3(0.5, 5.0, 0.5))
	mm.mesh = st.commit()
	mm.instance_count = n
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	for i in n:
		var t: Transform3D = tops[i % tops.size()]
		var yaw: float = rng.randf() * TAU
		var off := Vector3(cos(yaw), 0, sin(yaw)) * (6.0 + rng.randf() * 3.0)
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, yaw), t.origin + off))
		mm.set_instance_color(i, palette[(i + int(rng.randf() * 4.0)) % palette.size()])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = Look.neon()
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_end = 700.0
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
	mm.instance_count = clampi(int(grass_count), 300, 3000)
	var rng := RandomNumberGenerator.new()
	# Fixed seed: the world has to look the same on every launch, otherwise visual
	# and performance checks cannot be reproduced.
	rng.seed = 11
	for n in mm.instance_count:
		var a := n * TAU / float(mm.instance_count)
		var r := track_r(a) + (1.0 if n % 2 else -1.0) * rng.randf_range(12.4, 24.0)
		var p := Vector3(cos(a) * r, 0, sin(a) * r)
		p.y = height(p.x, p.z)
		var i := region(p)
		# The neon quarter has no grass, but only where there is a city to have one
		if i == 3 and with_city: p.y = -100.0
		mm.set_instance_transform(n, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.6, 1.4)), p))
		mm.set_instance_color(n, [Color(0.55, 0.4, 0.14), Color(0.35, 0.33, 0.22), Color(0.1, 0.3, 0.05), Color.BLACK][i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.name = "grass"
	var m := Look.foliage()
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mmi.material_override = m
	mmi.visibility_range_end = 400.0
	mmi.visible = grass_want
	add_child(mmi)

# A box built in the given frame, merged into one surface. The tunnel used to be 56
# separate MeshInstance3D nodes — 42 rock blocks and 14 lamps — which is 56 draw calls
# every frame that a single merged mesh does once. The collision stays one box per
# block, because the shape of a tunnel is exactly what a box is good at.
func hull_at(st: SurfaceTool, xf: Transform3D, size: Vector3, c: Color) -> void:
	var t := SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	Look.hull(t, Vector3.ZERO, size, c)
	st.append_from(t.commit(), 0, xf)

func tunnel() -> void:
	var body := StaticBody3D.new()
	add_child(body)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lamps := SurfaceTool.new()
	lamps.begin(Mesh.PRIMITIVE_TRIANGLES)
	for n in 14:
		var a := 2.0 + n * 0.03
		var p := track_point(a)
		var basis := Basis.looking_at(track_point(a + 0.01) - p)
		for part in [[Vector3(-10, 3, 0), Vector3(1, 8, 7)], [Vector3(10, 3, 0), Vector3(1, 8, 7)], [Vector3(0, 7.5, 0), Vector3(21, 1, 7)]]:
			var xf := Transform3D(basis, p + basis * part[0])
			solid(body, xf, part[1])
			hull_at(st, xf, part[1], Color(0.22, 0.18, 0.17) * (1.0 + 0.05 * float(n % 3)))
		hull_at(lamps, Transform3D(basis, p + Vector3.UP * 6.8), Vector3(1.5, 0.2, 0.6), Color(1.0, 0.7, 0.3))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat(Color(0.22, 0.18, 0.17))
	add_child(mi)
	var lm := MeshInstance3D.new()
	lm.mesh = lamps.commit()
	lm.material_override = mat(Color(1.0, 0.7, 0.3), true)
	lm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(lm)

# The edge of the map. A ring of jersey barriers follows the outside of the road at
# a fixed distance, so it is always where the player can see it, and every segment is
# one static box: eighty-one of them cost less than a single car's collision hull.
# Without this the playable zone simply ended in open terrain and a player who drove
# far enough fell off the edge of the generated world.
const EDGE_OUT := 42.0

func edge_r(a: float) -> float: return track_r(a) + EDGE_OUT

func border() -> void:
	var body := StaticBody3D.new()
	add_child(body)
	var segs := 81
	# One barrier segment, 1 m long on Z: foot, waist and cap, then a reflective band.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Skirt: the same barrier, continued a metre and a bit further down. The ring is
	# one straight chord per segment over rolling ground, so without this the foot
	# lifts off on the crests and vanishes into the hollows.
	Look.hull(st, Vector3(0, -0.55, 0), Vector3(0.64, 1.70, 1.0), Color(0.55, 0.55, 0.58))
	Look.hull(st, Vector3(0, 0.30, 0), Vector3(0.62, 0.60, 1.0), Color(0.68, 0.68, 0.7))
	Look.hull(st, Vector3(0, 0.78, 0), Vector3(0.41, 0.42, 1.0), Color(0.62, 0.62, 0.65))
	Look.hull(st, Vector3(0, 1.02, 0), Vector3(0.5, 0.1, 1.0), Color(0.54, 0.54, 0.57))
	var base := st.commit()
	var band := SurfaceTool.new()
	band.begin(Mesh.PRIMITIVE_TRIANGLES)
	Look.hull(band, Vector3(0, 0.62, 0), Vector3(0.46, 0.16, 0.34), Color(1.0, 0.62, 0.1))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = base
	mm.instance_count = segs
	var band_mm := MultiMesh.new()
	band_mm.transform_format = MultiMesh.TRANSFORM_3D
	band_mm.use_colors = true
	band_mm.mesh = band.commit()
	band_mm.instance_count = segs
	var rng := RandomNumberGenerator.new()
	rng.seed = 31337
	for n in segs:
		var a: float = n * TAU / float(segs)
		var b: float = (n + 1) * TAU / float(segs)
		var p := Vector3(cos(a) * edge_r(a), 0, sin(a) * edge_r(a))
		var q := Vector3(cos(b) * edge_r(b), 0, sin(b) * edge_r(b))
		var mid := (p + q) * 0.5
		var span: float = p.distance_to(q) * 1.06
		var flat := Vector3(q.x - p.x, 0, q.z - p.z).normalized()
		if flat == Vector3.ZERO: flat = Vector3.RIGHT
		var basis := Basis.looking_at(flat, Vector3.UP)
		mid.y = maxf(height(p.x, p.z), height(q.x, q.z)) - 0.35
		# Basis columns are the local axes, so scaling the Z column stretches the
		# barrier segment along the wall without touching its width or height.
		var xf := Transform3D(Basis(basis.x, basis.y, basis.z * span), mid)
		mm.set_instance_transform(n, xf)
		mm.set_instance_color(n, Color(0.86, 0.86, 0.88) * rng.randf_range(0.9, 1.08))
		# Same stretch as the barrier, or the band is one short block every 19 metres
		band_mm.set_instance_transform(n, Transform3D(Basis(basis.x, basis.y, basis.z * span), mid))
		# Alternate the band so the edge reads as a marking rather than a fence
		band_mm.set_instance_color(n, Color(1.0, 0.62, 0.1) if n % 2 == 0 else Color(0.9, 0.9, 0.92))
		solid(body, Transform3D(basis, mid + Vector3.UP * 1.2), Vector3(0.7, 2.6, span))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = Look.stone()
	add_child(mmi)
	var bandmi := MultiMeshInstance3D.new()
	bandmi.multimesh = band_mm
	bandmi.material_override = Look.neon()
	bandmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bandmi)

# How far from the centre of the map anything drivable may be. Used by car.gd as a
# last-resort clamp, so even a physics glitch cannot put a car outside the ring.
func out_of_bounds(p: Vector3) -> bool:
	return Vector2(p.x, p.z).length() > edge_r(atan2(p.z, p.x)) + 2.5

# Street furniture, because a road with nothing beside it is a ribbon on a hillside.
# Lamp posts down both sides with heads that glow after dark, marker boards on the
# outside of the tightest corners, and a distant skyline behind the fog so the horizon
# is not empty. Four instanced meshes in total.
# What a real road has along its edge. The ring road had a kerb and a painted line and
# nothing else, which is most of why it reads as a strip of asphalt in a field rather
# than a road: every road outside a town has a barrier, and the barrier is what tells
# you where the edge is at speed. Two instanced meshes, two draw calls.
func roadside() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 8080
	var segs: int = 72 if lite else 108
	var post := BoxMesh.new()
	post.size = Vector3(0.13, 0.95, 0.13)
	var rail := BoxMesh.new()
	rail.size = Vector3(0.07, 0.34, 4.4)
	var post_mm := MultiMesh.new()
	post_mm.transform_format = MultiMesh.TRANSFORM_3D
	post_mm.use_colors = true
	post_mm.mesh = post
	post_mm.instance_count = segs * 2
	var rail_mm := MultiMesh.new()
	rail_mm.transform_format = MultiMesh.TRANSFORM_3D
	rail_mm.use_colors = true
	rail_mm.mesh = rail
	rail_mm.instance_count = segs * 2
	var at := 0
	for n in segs:
		var a: float = n * TAU / float(segs)
		var c: Vector3 = track_point(a)
		var nxt: Vector3 = track_point(a + TAU / float(segs))
		var seg_len: float = maxf(2.0, Vector2(nxt.x - c.x, nxt.z - c.z).length() + 0.25)
		var t: Vector3 = track_point(a + 0.01) - c
		var face := Basis.looking_at(Vector3(t.x, 0.0, t.z).normalized(), Vector3.UP, true)
		for side: float in [1.0, -1.0]:
			var out: Vector3 = Vector3(cos(a), 0, sin(a)) * 9.25 * side
			var p := Vector3(c.x + out.x, 0.0, c.z + out.z)
			# No barrier across a junction: the link roads leave the ring at the two
			# ends, and a rail through the mouth of one is a wall in the road.
			var gap: bool = side_dist(Vector2(p.x, p.z), ENDS[0]) < 16.0 or side_dist(Vector2(p.x, p.z), ENDS[1]) < 16.0
			if gap:
				post_mm.set_instance_transform(at, Transform3D(Basis(), Vector3(0, -200, 0)))
				rail_mm.set_instance_transform(at, Transform3D(Basis(), Vector3(0, -200, 0)))
			else:
				# Height comes from the road, not the terrain: the rail belongs to the
				# road edge, and the terrain beside it drops away exactly where a barrier
				# is most needed.
				post_mm.set_instance_transform(at, Transform3D(face, Vector3(p.x, c.y + 0.48, p.z)))
				rail_mm.set_instance_transform(at, Transform3D(face.scaled(Vector3(1.0, 1.0, seg_len / 4.4)), Vector3(p.x, c.y + 0.74, p.z)))
			post_mm.set_instance_color(at, Color(0.86, 0.87, 0.9) * rng.randf_range(0.92, 1.05))
			rail_mm.set_instance_color(at, Color(0.62, 0.64, 0.68) * rng.randf_range(0.92, 1.05))
			at += 1
	for mm in [post_mm, rail_mm]:
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = Look.std(Color(0.66, 0.68, 0.72), 0.45, 0.55)
		mmi.visibility_range_end = 180.0
		# A barrier is 9 m from the road, inside the shadow distance on the top presets:
		# it casts, because a rail without a shadow line under it looks painted on.
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(mmi)

func street() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5150
	# One lamp post: column, arm and a shallow shade over the head
	var post := SurfaceTool.new()
	post.begin(Mesh.PRIMITIVE_TRIANGLES)
	Look.hull(post, Vector3(0, 3.6, 0), Vector3(0.17, 7.2, 0.17), Color(0.36, 0.37, 0.4))
	Look.hull(post, Vector3(0, 0.25, 0), Vector3(0.44, 0.5, 0.44), Color(0.3, 0.3, 0.32))
	Look.hull(post, Vector3(0, 7.15, 0.55), Vector3(0.14, 0.14, 1.3), Color(0.36, 0.37, 0.4))
	Look.hull(post, Vector3(0, 7.0, 1.15), Vector3(0.62, 0.2, 0.5), Color(0.28, 0.28, 0.3))
	var count := 34 if lite else 54
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = post.commit()
	mm.instance_count = count
	var heads := MultiMesh.new()
	heads.transform_format = MultiMesh.TRANSFORM_3D
	heads.use_colors = true
	var bulb := SurfaceTool.new()
	bulb.begin(Mesh.PRIMITIVE_TRIANGLES)
	Look.hull(bulb, Vector3.ZERO, Vector3(0.46, 0.1, 0.34), Color.WHITE)
	heads.mesh = bulb.commit()
	heads.instance_count = count
	for n in count:
		var a: float = n * TAU / float(count)
		var side: float = 1.0 if n % 2 == 0 else -1.0
		var out := Vector3(cos(a), 0, sin(a))
		var p: Vector3 = Vector3(out.x, 0, out.z) * (track_r(a) + side * 11.6)
		p.y = height(p.x, p.z) - 0.1
		# Facing the road, arm reaching over the carriageway
		var face := Basis.looking_at(-out * side, Vector3.UP)
		mm.set_instance_transform(n, Transform3D(face, p))
		mm.set_instance_color(n, Color(0.9, 0.9, 0.92) * rng.randf_range(0.85, 1.1))
		heads.set_instance_transform(n, Transform3D(face, p + face * Vector3(0, 6.9, 1.15)))
		heads.set_instance_color(n, Color(1.0, 0.86, 0.6))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = Look.std(Color.WHITE, 0.4, 0.55)
	mmi.visibility_range_end = 420.0
	add_child(mmi)
	lamp_mat = StandardMaterial3D.new()
	lamp_mat.albedo_color = Color(1.0, 0.92, 0.75)
	lamp_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lamp_mat.vertex_color_use_as_albedo = true
	lamp_mat.emission_enabled = true
	lamp_mat.emission = Color(1.0, 0.85, 0.6)
	lamp_mat.emission_energy_multiplier = 0.3
	var hmi := MultiMeshInstance3D.new()
	hmi.multimesh = heads
	hmi.material_override = lamp_mat
	hmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(hmi)

	# Marker boards on the outside of the tightest corners: a black board with three
	# chevrons, which is what actually tells a driver a corner is coming.
	var board := SurfaceTool.new()
	board.begin(Mesh.PRIMITIVE_TRIANGLES)
	Look.hull(board, Vector3(0, 1.35, 0), Vector3(2.4, 1.1, 0.12), Color(0.06, 0.06, 0.07))
	var board_mesh: ArrayMesh = board.commit()
	var marks := MultiMesh.new()
	marks.transform_format = MultiMesh.TRANSFORM_3D
	marks.use_colors = true
	var chev := SurfaceTool.new()
	chev.begin(Mesh.PRIMITIVE_TRIANGLES)
	Look.hull(chev, Vector3(0, 0, 0), Vector3(0.5, 0.5, 0.16), Color(1.0, 0.75, 0.15))
	marks.mesh = chev.commit()
	# Sample the ring and keep the eight places where it turns hardest
	var bends: Array = []
	for i in 96:
		var a: float = i * TAU / 96.0
		var turn: float = absf(track_r(a + 0.06) - track_r(a - 0.06))
		bends.append([turn, a])
	bends.sort_custom(func(x, y): return x[0] > y[0])
	marks.instance_count = 8
	var used: Array = []
	var placed := 0
	for b in bends:
		if placed >= 8: break
		var a: float = b[1]
		var clash := false
		for u in used:
			if absf(angle_difference(u, a)) < 0.4: clash = true
		if clash: continue
		used.append(a)
		var out := Vector3(cos(a), 0, sin(a))
		var p: Vector3 = Vector3(out.x, 0, out.z) * (track_r(a) + 10.6)
		p.y = height(p.x, p.z)
		var face := Basis.looking_at(out, Vector3.UP)
		marks.set_instance_transform(placed, Transform3D(face, p + face * Vector3(0, 1.3, 0)))
		marks.set_instance_color(placed, Color.WHITE)
		var bmi := MeshInstance3D.new()
		bmi.mesh = board_mesh
		bmi.material_override = Look.std(Color.WHITE, 0.1, 0.7)
		bmi.transform = Transform3D(face, p)
		bmi.visibility_range_end = 300.0
		add_child(bmi)
		placed += 1
	var mmi3 := MultiMeshInstance3D.new()
	mmi3.multimesh = marks
	mmi3.material_override = Look.neon()
	mmi3.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi3)

	# A distant skyline, well outside the barrier and mostly inside the fog. It costs
	# one draw call and it is what stops the horizon being a colour.
	if with_city:
		var far := SurfaceTool.new()
		far.begin(Mesh.PRIMITIVE_TRIANGLES)
		Look.hull(far, Vector3(0, 0.5, 0), Vector3(1.0, 1.0, 1.0))
		var sky := MultiMesh.new()
		sky.transform_format = MultiMesh.TRANSFORM_3D
		sky.use_colors = true
		sky.mesh = far.commit()
		sky.instance_count = 40
		for n in 40:
			var a: float = rng.randf() * TAU
			var rad: float = track_r(a) + rng.randf_range(170.0, 320.0)
			var p := Vector3(cos(a) * rad, 0, sin(a) * rad)
			p.y = height(p.x, p.z) - 4.0
			var w: float = rng.randf_range(18.0, 44.0)
			var h: float = rng.randf_range(30.0, 120.0)
			# The hull is built from 0 to 1 in Y, so scaling it and standing it on the
			# ground is the whole placement: no half-height offset, or it floats.
			sky.set_instance_transform(n, Transform3D(Basis(Vector3.UP, rng.randf() * TAU), p).scaled(Vector3(w, h, w * rng.randf_range(0.7, 1.3))))
			sky.set_instance_color(n, Color(0.4, 0.42, 0.48) * rng.randf_range(0.8, 1.15))
		var smi := MultiMeshInstance3D.new()
		smi.multimesh = sky
		far_mat = Look.facade()
		far_mat.set_shader_parameter("night", night)
		smi.material_override = far_mat
		smi.visibility_range_end = 900.0
		add_child(smi)
