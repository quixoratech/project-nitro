extends Node3D
var world
var blades := Node3D.new()
# One unit cube for every block, one material per colour, and one instanced mesh per
# material instead of one node of each per block. Twenty-five blocks were twenty-five
# BoxMesh uploads, twenty-five StandardMaterial3Ds and twenty-five draw calls; the same
# twenty-five boxes are now a handful of instanced draws of the same cube.
var box := BoxMesh.new()
var mats := {}
var groups := {}
var body := StaticBody3D.new()

func material(c: Color, glow: bool) -> Material:
	var key := "%s|%s" % [c.to_html(), glow]
	if not mats.has(key): mats[key] = world.mat(c, glow)
	return mats[key]

func block(size: Vector3, xf: Transform3D, c: Color, solid := true, glow := false) -> void:
	var key := "%s|%s" % [c.to_html(), glow]
	if not groups.has(key):
		groups[key] = []
		material(c, glow)  # fills mats[key], which flush() draws the group with
	groups[key].append(xf * Transform3D(Basis.from_scale(size), Vector3.ZERO))
	if solid: world.solid(body, xf, size)

# Called once at the end of setup: everything above only records what to draw.
func flush() -> void:
	add_child(body)
	for key in groups:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = box
		mm.instance_count = groups[key].size()
		for i in mm.instance_count: mm.set_instance_transform(i, groups[key][i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = mats[key]
		mi.visibility_range_end = 230.0
		add_child(mi)

func frame(a: float, out: float) -> Transform3D:
	var p: Vector3 = world.track_point(a)
	var t: Vector3 = world.track_point(a + 0.01) - p
	var side := Vector3(cos(a), 0, sin(a)) * out
	var at := p + side
	if absf(out) > 9.5: at.y = world.height(at.x, at.z)
	return Transform3D(Basis.looking_at(Vector3(t.x, 0, t.z), Vector3.UP, true), at)

func setup(w) -> void:
	world = w
	var g := frame(0.0, 0.0)
	for x in [-9.5, 9.5]: block(Vector3(0.8, 8, 0.8), g.translated_local(Vector3(x, 4, 0)), Color(0.8, 0.8, 0.85))
	block(Vector3(20, 1.4, 0.6), g.translated_local(Vector3(0, 8, 0)), Color(1.0, 0.55, 0.1), false, true)
	for a in [1.0, 5.2]:
		var r := frame(a, 4.0).translated_local(Vector3(0, 0.6, 0))
		r.basis = r.basis * Basis(Vector3.RIGHT, -0.2)
		block(Vector3(5, 0.3, 7), r, Color(0.42, 0.24, 0.05))
	for n in 8: # desert ruins
		block(Vector3(2, 3 + n % 3 * 2, 2), frame(0.6 + n * 0.035, 24.0 + n % 2 * 8).translated_local(Vector3(0, 2, 0)), Color(0.7, 0.55, 0.38))
	var mast := frame(2.6, -28.0)
	block(Vector3(0.8, 30, 0.8), mast.translated_local(Vector3(0, 15, 0)), Color(0.6, 0.6, 0.65))
	block(Vector3(1.6, 1.6, 1.6), mast.translated_local(Vector3(0, 30, 0)), Color(1, 0.1, 0.1), false, true)
	var mill := frame(3.6, 26.0)
	block(Vector3(4, 14, 4), mill.translated_local(Vector3(0, 7, 0)), Color(0.85, 0.8, 0.7))
	flush()
	blades.transform = mill.translated_local(Vector3(0, 13, 2.4))
	add_child(blades)
	var blade_mesh: BoxMesh = null
	for k in 2:
		var b := MeshInstance3D.new()
		if blade_mesh == null:
			blade_mesh = BoxMesh.new()
			blade_mesh.size = Vector3(14, 1.1, 0.2)
		b.mesh = blade_mesh
		b.material_override = material(Color(0.95, 0.95, 0.9), false)
		b.rotation.z = k * PI / 2
		blades.add_child(b)

func _process(dt: float) -> void:
	blades.rotate_object_local(Vector3.BACK, dt)
