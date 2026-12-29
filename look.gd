extends RefCounted
# Procedural materials and meshes (Compatibility renderer)

static var cache := {}

static func noise(freq: float, normal := false, cells := false) -> NoiseTexture2D:
	var key := [freq, normal, cells]
	if not cache.has(key):
		var n := FastNoiseLite.new()
		n.frequency = freq
		n.fractal_octaves = 4
		if cells:
			n.noise_type = FastNoiseLite.TYPE_CELLULAR
			n.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
		var t := NoiseTexture2D.new()
		t.width = 256
		t.height = 256
		t.seamless = true
		t.as_normal_map = normal
		t.bump_strength = 6.0
		t.noise = n
		cache[key] = t
	return cache[key]

static func shader(code: String, params := {}) -> ShaderMaterial:
	if not cache.has(code):
		var s := Shader.new()
		s.code = code
		cache[code] = s
	var m := ShaderMaterial.new()
	m.shader = cache[code]
	for k in params: m.set_shader_parameter(k, params[k])
	return m

static func terrain() -> ShaderMaterial:
	return shader("""shader_type spatial;
uniform sampler2D detail : repeat_enable, filter_linear_mipmap;
uniform sampler2D coarse : repeat_enable, filter_linear_mipmap;
uniform sampler2D bump : hint_normal, repeat_enable, filter_linear_mipmap;
// 0 on the cheapest preset: the coarse layer is one texture fetch per pixel and on a
// phone that is a real cost for a colour change you can barely see at speed. Named
// detail_layers because "detail" is already the fine-grain sampler above.
uniform float detail_layers = 1.0;
varying vec3 w; varying float flatness;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; flatness = NORMAL.y; TANGENT = vec3(1,0,0); BINORMAL = vec3(0,0,1); }
void fragment() {
	float fine = texture(detail, w.xz * 0.32).r;
	float mid = texture(detail, w.xz * 0.09).r;
	float wide = detail_layers > 0.5 ? texture(coarse, w.xz * 0.011).r : 0.5;
	// Three scales: grit, patches, and whole hillsides changing colour. One noise
	// lookup is what makes procedural ground read as a texture rather than as noise.
	vec3 base = pow(COLOR.rgb, vec3(1.5)) * (0.5 + 0.55 * mid) * (0.7 + 0.55 * wide);
	base *= 0.86 + 0.28 * fine;
	// Damp, darker ground where the wide noise dips: reads as shadow and drainage
	base *= mix(0.82, 1.06, smoothstep(0.3, 0.7, wide));
	// Rock on slopes, banded by height, which is what a cliff face looks like
	vec3 rock = mix(vec3(0.17, 0.15, 0.13), vec3(0.3, 0.27, 0.24), fine);
	rock *= 0.7 + 0.5 * sin(w.y * 0.35 + wide * 6.0) * 0.5 + 0.25;
	float steep = 1.0 - flatness;
	ALBEDO = mix(base, rock, smoothstep(0.2, 0.55, steep));
	NORMAL_MAP = texture(bump, w.xz * 0.11).rgb;
	NORMAL_MAP_DEPTH = mix(0.8, 1.5, steep);
	ROUGHNESS = mix(0.95, 0.68, steep);
	SPECULAR = mix(0.16, 0.42, steep);
	// A touch of sky bounce on flat ground so the sand and grass are not flat lit
	EMISSION = COLOR.rgb * 0.03;
}""", {"detail": noise(0.03), "coarse": noise(0.008), "bump": noise(0.02, true)})

static func paint(c: Color) -> ShaderMaterial:
	return shader("""shader_type spatial;
uniform vec4 tint : source_color;
uniform sampler2D grain : repeat_enable;
void fragment() {
	float n = texture(grain, UV * 3.0).r;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = tint.rgb; METALLIC = 0.55; ROUGHNESS = 0.16 + 0.12 * n;
	EMISSION = vec3(0.55, 0.65, 0.9) * rim * 0.3;
}""", {"tint": c, "grain": noise(0.05)})

# One material for every painted, chromed or blacked part of a car. The finish
# comes from the vertex colour's alpha (0 = matte black trim, 1 = chrome), so a
# whole body is one draw call instead of one per bracket, mirror and light.
#
# The paint is a two-lobe approximation of clear coat: a metallic base that takes
# its colour from the environment reflection, plus a Fresnel-weighted second lobe
# standing in for the lacquer layer. Godot's CLEARCOAT built-in is Forward+ only,
# so on the Compatibility renderer this is how you get the same read: dark in the
# middle, sharp highlights at grazing angles, and a flake sparkle that fades out
# with distance instead of aliasing into noise.
static func car_body() -> ShaderMaterial:
	return shader("""shader_type spatial;
uniform float flake = 0.4;
uniform float coat = 0.55;
void fragment() {
	vec3 c = COLOR.rgb;
	float m = COLOR.a;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	// Metallic flake: a per-cell hash, faded by screen-space derivative so a pixel
	// that covers many cells averages to the base colour instead of sparkling
	vec2 fg = UV * 220.0;
	float cell = fract(sin(dot(floor(fg), vec2(12.9898, 78.233))) * 43758.5453);
	float fade = 1.0 - clamp(length(fwidth(fg)) * 2.0, 0.0, 1.0);
	float sparkle = step(0.86, cell) * fade * flake * m;
	ALBEDO = c + vec3(sparkle) * 0.35;
	METALLIC = mix(0.12, 0.96, m);
	ROUGHNESS = mix(0.72, 0.07, m) - sparkle * 0.25;
	SPECULAR = mix(0.35, 0.9, m);
	RIM = fres * coat * m;
	RIM_TINT = 0.85;
	// Lacquer lobe: a cool sheen at grazing angles that also lifts the silhouette
	EMISSION = c * fres * 0.10 * m + vec3(0.45, 0.55, 0.8) * fres * 0.12;
}""")

# ---------------------------------------------------------------- headlight beams
# A cone with additive blending is the classic cheap stand-in for a volumetric
# beam: it needs no depth texture, no full-screen pass, and it fades along its
# length and by how edge-on it is, so it reads as light in the air rather than as
# a solid cone.
static func beam() -> ShaderMaterial:
	return shader("""shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 tint : source_color = vec4(1.0, 0.94, 0.78, 1.0);
uniform float strength = 0.18;
uniform float near_fade = 0.15;
uniform float beam_len = 14.0;
varying float along;
void vertex() {
	// The cone mesh runs along its local Y, so 0 is the lamp end and 1 the far end
	along = clamp(VERTEX.y / beam_len + 0.5, 0.0, 1.0);
}
void fragment() {
	// Light thins out with distance and vanishes at the cone's edge
	float far = pow(1.0 - along, 1.7);
	float edge = clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	float body = mix(1.0, 0.25, pow(edge, 2.0));
	float near = smoothstep(0.0, near_fade, along);
	float a = strength * far * body * near;
	ALBEDO = tint.rgb;
	ALPHA = clamp(a, 0.0, 1.0);
}""", {"strength": 0.18})

# ------------------------------------------------------------------- wet asphalt
# Wet road: darker albedo, puddles from a low-frequency mask, gloss inside the
# puddles, and the planar reflection (a low-res mirrored camera) added where the
# puddle is, faded with distance so the reflection cannot stretch to the horizon.
static func wet_road() -> ShaderMaterial:
	return shader("""shader_type spatial;
render_mode cull_disabled;
uniform sampler2D asphalt : repeat_enable, filter_linear_mipmap;
uniform sampler2D puddles : repeat_enable, filter_linear_mipmap;
uniform sampler2D bump : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D mirror : source_color, filter_linear;
uniform float wetness = 1.0;
uniform float mirror_strength = 0.55;
varying vec3 w;
void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	TANGENT = vec3(1, 0, 0);
	BINORMAL = vec3(0, 0, 1);
}
void fragment() {
	float grain = texture(asphalt, w.xz * 0.09).r;
	float pool = smoothstep(0.44, 0.72, texture(puddles, w.xz * 0.018).r);
	float puddle = pool * wetness;
	vec3 n = texture(bump, w.xz * 0.13).rgb;
	NORMAL_MAP = n;
	NORMAL_MAP_DEPTH = mix(0.2, 0.6, wetness) * mix(1.0, 0.35, puddle);
	ALBEDO = vec3(0.2, 0.2, 0.22) * (0.78 + 0.44 * grain) * mix(1.0, 0.4, wetness);
	METALLIC = 0.0;
	ROUGHNESS = mix(0.86, 0.1, puddle);
	SPECULAR = mix(0.28, 0.85, puddle);
	float far = 1.0 - smoothstep(18.0, 70.0, length(w - CAMERA_POSITION_WORLD));
	vec2 uv = SCREEN_UV + (n.xy - 0.5) * 0.05;
	vec3 refl = texture(mirror, vec2(uv.x, 1.0 - uv.y)).rgb;
	EMISSION = refl * puddle * mirror_strength * far;
}""", {"asphalt": noise(0.25), "puddles": noise(0.015), "bump": noise(0.14, true)})

# ------------------------------------------------------------------- motion blur
# Radial blur towards the screen centre, drawn on a canvas layer under the HUD.
# Six taps is enough for a convincing smear and cheap enough for a phone.
static func motion_blur() -> ShaderMaterial:
	return shader("""shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float strength = 0.0;
void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 dir = uv - vec2(0.5);
	vec3 sum = texture(screen_tex, uv).rgb;
	float w = 1.0;
	for (int i = 1; i < 6; i++) {
		float t = float(i) / 5.0;
		float k = strength * 0.055 * t;
		sum += texture(screen_tex, uv - dir * k).rgb;
		w += 1.0;
	}
	COLOR = vec4(sum / w, 1.0);
}""", {"strength": 0.0})

# Lamps glow by vertex colour; "energy" is raised when braking.
static func car_lamp() -> ShaderMaterial:
	return shader("""shader_type spatial;
uniform float energy = 1.6;
void fragment() {
	ALBEDO = COLOR.rgb * 0.25;
	ROUGHNESS = 0.15;
	EMISSION = COLOR.rgb * energy;
}""", {"energy": 1.6})

static func water() -> ShaderMaterial:
	return shader("""shader_type spatial;
render_mode cull_disabled;
uniform sampler2D ripples : hint_normal, repeat_enable;
uniform sampler2D cells : repeat_enable;
uniform sampler2D mirror : source_color;
uniform float use_mirror = 0.0;
varying vec3 w;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; VERTEX.y += sin(w.x * 1.3 + TIME * 2.0) * 0.03; TANGENT = vec3(1,0,0); BINORMAL = vec3(0,0,1); }
void fragment() {
	vec2 uv = w.xz * 0.12;
	vec3 n = texture(ripples, uv + TIME * 0.03).rgb;
	NORMAL_MAP = n;
	float k = texture(cells, uv * 1.3 + TIME * 0.04).r;
	float k2 = texture(cells, uv * 1.1 - TIME * 0.03).r;
	float caustic = pow(clamp(1.0 - abs(k - k2), 0.0, 1.0), 14.0);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 refl = texture(mirror, vec2(SCREEN_UV.x, 1.0 - SCREEN_UV.y) + (n.xy - 0.5) * 0.05).rgb;
	ALBEDO = vec3(0.02, 0.09, 0.11); ROUGHNESS = 0.07; METALLIC = 0.2;
	EMISSION = vec3(0.35, 0.6, 0.55) * caustic * 0.3 + refl * use_mirror * (0.25 + fres);
	ALPHA = (0.6 + 0.35 * fres) * (1.0 - smoothstep(0.65, 1.0, length(UV * 2.0 - 1.0)));
}""", {"ripples": noise(0.03, true), "cells": noise(0.04, false, true)})

static func sky() -> ShaderMaterial:
	return shader("""shader_type sky;
uniform sampler2D clouds : repeat_enable;
uniform vec3 top : source_color;
uniform vec3 horizon : source_color;
// Cloud density. Below 1 the second layer and the sun halo are dropped, which is
// most of the sky's cost on a low-end GPU.
uniform float cloud_detail = 1.0;
void sky() {
	float h = clamp(EYEDIR.y, 0.0, 1.0);
	// Steeper curve near the horizon: that band is what makes a sky read as air
	vec3 c = mix(horizon, top, pow(h, 0.35));
	float sun = 0.0;
	if (LIGHT0_ENABLED) sun = max(dot(EYEDIR, LIGHT0_DIRECTION), 0.0);
	// The horizon warms towards the sun instead of being one flat colour
	c = mix(c, horizon * 1.08 + LIGHT0_COLOR * 0.08, sun * 0.35 * (1.0 - h));
	// Two cloud layers at different scales: one big shape, one broken detail
	vec2 uv = EYEDIR.xz / (h + 0.3) * 0.3;
	float n1 = texture(clouds, uv * 0.65).r;
	float m = smoothstep(0.5, 0.78, n1) * 0.72;
	if (cloud_detail > 0.5) {
		float n2 = texture(clouds, uv * 1.9 + vec2(0.37, 0.11)).r;
		m += smoothstep(0.58, 0.86, n2) * 0.28;
	}
	float lift = smoothstep(0.02, 0.22, h) * clamp(top.b * 2.2, 0.1, 0.95);
	// Clouds catch the sun on the side they face it
	vec3 lit = horizon * 0.45 + vec3(0.6) + LIGHT0_COLOR * sun * 0.35;
	c = mix(c, lit, clamp(m, 0.0, 1.0) * lift);
	if (LIGHT0_ENABLED) {
		// Broad halo plus a tight disc, both dimmed behind cloud
		float clear = 1.0 - clamp(m * 1.4, 0.0, 0.9) * lift;
		float broad = cloud_detail > 0.5 ? pow(sun, 8.0) * 0.07 : 0.0;
		c += LIGHT0_COLOR * LIGHT0_ENERGY * (broad + pow(sun, 900.0) * 2.6) * clear;
	}
	COLOR = EYEDIR.y < 0.0 ? horizon * 0.6 : c;
}""", {"clouds": noise(0.012)})

# Facade for the city blocks. The window grid is computed with fwidth(), so a
# window smaller than a pixel fades to its average instead of turning into the
# cyan/magenta pixel noise the old tower() shader produced at distance.
# Upward faces are concrete: no windows on roofs, which is what makes the
# silhouettes read as buildings rather than painted boxes.
# "night" is driven by main.gd from the time of day, so the same material is
# daylight glass at noon and lit windows after dark.
static func facade(night := 0.25) -> ShaderMaterial:
	var m := shader("""shader_type spatial;
uniform float floor_h = 3.5;
uniform float pane_w = 3.2;
uniform float lit_ratio = 0.5;
uniform float night = 0.25;
uniform float shop_h = 4.6;
uniform vec3 glass : source_color = vec3(0.055, 0.075, 0.105);
varying vec3 lp;
varying vec3 tint;
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void vertex() {
	lp = VERTEX;
	tint = COLOR.rgb;
}
void fragment() {
	vec3 an = abs(NORMAL);
	float up = smoothstep(0.55, 0.92, NORMAL.y);
	// Same window size on every face, whichever axis the face runs along
	float u = an.x > an.z ? lp.z : lp.x;
	vec2 g = vec2(u / pane_w, lp.y / floor_h);
	vec2 cell = fract(g);
	vec2 px = max(fwidth(g), vec2(0.0001));
	float wx = smoothstep(0.16 - px.x, 0.16 + px.x, cell.x) * (1.0 - smoothstep(0.84 - px.x, 0.84 + px.x, cell.x));
	float wy = smoothstep(0.22 - px.y, 0.22 + px.y, cell.y) * (1.0 - smoothstep(0.80 - px.y, 0.80 + px.y, cell.y));
	float win = wx * wy * (1.0 - up);
	vec2 id = floor(g);
	float r = hash(id);
	float lit = step(1.0 - lit_ratio, r) * step(0.4, hash(id + 5.0));
	float wall_n = hash(id * 0.31 + 11.0);
	vec3 wall = tint * (0.86 + 0.22 * wall_n);
	vec3 pane = mix(glass, glass * 1.8, wall_n);
	vec3 warm = mix(vec3(1.0, 0.78, 0.45), vec3(0.72, 0.85, 1.0), step(0.6, hash(id + 23.0)));
	// Floor slabs: a darker horizontal band at the bottom of every storey. This is
	// the strongest cue that a facade is floors stacked, not a painted grid.
	float slab = 1.0 - smoothstep(0.02, 0.06, cell.y);
	float grime = 1.0 - 0.25 * smoothstep(0.55, 0.95, hash(vec2(id.x, 0.5) + 3.0)) * (1.0 - cell.y);
	ALBEDO = mix(wall * grime, pane, win) * (1.0 - slab * 0.22);
	METALLIC = mix(0.04, 0.9, win);
	ROUGHNESS = mix(0.92, 0.06, win) + slab * 0.1;
	EMISSION = warm * win * lit * (0.35 + 1.9 * night) * (0.6 + 0.8 * wall_n);
	// Ground floor: taller shopfront panes, brighter glow, a plinth of stone.
	float shop = 1.0 - step(shop_h, lp.y);
	vec2 sg = vec2(u / (pane_w * 1.7), lp.y / shop_h);
	vec2 scell = fract(sg);
	float sw = smoothstep(0.1, 0.14, scell.x) * (1.0 - smoothstep(0.86, 0.9, scell.x))
	         * smoothstep(0.16, 0.2, scell.y) * (1.0 - smoothstep(0.9, 0.94, scell.y));
	sw *= (1.0 - up) * shop;
	vec3 shoplight = mix(vec3(1.0, 0.82, 0.5), vec3(0.7, 0.9, 1.0), step(0.62, hash(floor(sg) + 17.0)));
	ALBEDO = mix(ALBEDO, pane * 1.35, sw);
	METALLIC = mix(METALLIC, 0.85, sw);
	ROUGHNESS = mix(ROUGHNESS, 0.08, sw);
	EMISSION = mix(EMISSION, shoplight * (0.5 + 2.4 * night), sw * step(0.35, hash(floor(sg) + 7.0)));
	// A stone plinth under the glazing, so the building meets the pavement
	float plinth = 1.0 - step(0.7, lp.y);
	ALBEDO = mix(ALBEDO, vec3(0.24, 0.23, 0.22), plinth * (1.0 - up));
}""", {"night": night})
	return m

# One box, wound so it is visible from outside whichever order the corners come in
static func hull(st: SurfaceTool, at: Vector3, size: Vector3, col := Color.WHITE) -> void:
	var h: Vector3 = size * 0.5
	var c: Array[Vector3] = []
	for i in 8:
		c.append(at + Vector3(h.x * (1.0 if i & 1 else -1.0), h.y * (1.0 if i & 2 else -1.0), h.z * (1.0 if i & 4 else -1.0)))
	for f in [[1, 3, 7, 5], [0, 4, 6, 2], [2, 6, 7, 3], [0, 1, 5, 4], [4, 5, 7, 6], [0, 2, 3, 1]]:
		tri(st, c[f[0]], c[f[1]], c[f[2]], at, col)
		tri(st, c[f[0]], c[f[2]], c[f[3]], at, col)

# A building is a glazed shopfront under a canopy, then two or three set-back tiers
# with a cornice on each, balconies on the taller ones, and a roof with a tank, an
# air-conditioning bank and a stair head. Every one of those is a 12-triangle hull,
# instanced, so the whole street costs a handful of draw calls: what a car passes at
# speed reads from silhouette and shadow, not from polygons.
static func building(kind: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1009 + kind * 131
	var sizes := [[15.0, 26.0], [10.0, 44.0], [21.0, 15.0], [12.0, 33.0], [8.5, 58.0], [17.0, 21.0], [23.0, 12.0]]
	var w: float = sizes[kind % sizes.size()][0]
	var h: float = sizes[kind % sizes.size()][1]
	var d: float = w * rng.randf_range(0.72, 1.32)
	var stone := Color(0.3, 0.29, 0.28)
	var dark := Color(0.16, 0.16, 0.18)
	var shop: float = 4.6
	# Ground floor: plinth, glazing, a canopy over the pavement on both long faces and
	# a sign band above the canopy. The shader turns the glazing box into panes.
	hull(st, Vector3(0, 0.35, 0), Vector3(w + 0.5, 0.7, d + 0.5), stone)
	hull(st, Vector3(0, shop * 0.5 + 0.35, 0), Vector3(w, shop - 0.7, d), Color(0.34, 0.34, 0.36))
	for side in [1.0, -1.0]:
		hull(st, Vector3(0, shop - 0.25, side * (d * 0.5 + 0.9)), Vector3(w + 1.4, 0.28, 2.2), dark)
		hull(st, Vector3(0, shop + 0.15, side * (d * 0.5 + 0.06)), Vector3(w * 0.62, 0.62, 0.18), Color(1.0, 0.78, 0.42))
		# Pilasters framing the shopfront
		for x in [-1.0, 1.0]:
			hull(st, Vector3(x * w * 0.5, shop * 0.5, side * (d * 0.5 + 0.03)), Vector3(0.5, shop - 0.5, 0.12), stone)
	var tiers := 2 + kind % 3
	var y: float = shop
	var cw := w
	var cd := d
	for t in tiers:
		var th: float = h / tiers * rng.randf_range(0.82, 1.18)
		hull(st, Vector3(0, y + th * 0.5, 0), Vector3(cw, th, cd))
		# Cornice: a lip at the top of every tier, the thing that sells the scale
		hull(st, Vector3(0, y + th + 0.22, 0), Vector3(cw + 0.7, 0.44, cd + 0.7), stone)
		# Balconies on the first tier: a slab and a rail every storey
		if t == 1 and cw > 9.0:
			var rows: int = mini(4, int(th / 3.6))
			for r in rows:
				var by: float = y + 2.4 + r * 3.6
				if by > y + th - 1.0: break
				for side in [1.0, -1.0]:
					hull(st, Vector3(0, by, side * (cd * 0.5 + 0.55)), Vector3(cw * 0.82, 0.16, 1.1), Color(0.44, 0.44, 0.46))
					hull(st, Vector3(0, by + 0.5, side * (cd * 0.5 + 1.05)), Vector3(cw * 0.82, 0.9, 0.08), Color(0.22, 0.24, 0.26))
		y += th + 0.44
		cw = maxf(cw * rng.randf_range(0.68, 0.88), 4.0)
		cd = maxf(cd * rng.randf_range(0.68, 0.88), 4.0)
	# Roof: parapet, plant room, a water tank and an air-conditioning bank
	for side in [1.0, -1.0]:
		hull(st, Vector3(0, y + 0.5, side * cd * 0.5), Vector3(cw + 0.3, 1.0, 0.3), stone)
		hull(st, Vector3(side * cw * 0.5, y + 0.5, 0), Vector3(0.3, 1.0, cd + 0.3), stone)
	hull(st, Vector3(0, y + 1.15, 0), Vector3(cw * 0.34, 2.3, cd * 0.3), Color(0.46, 0.45, 0.43))
	hull(st, Vector3(cw * 0.26, y + 1.0, -cd * 0.24), Vector3(2.4, 2.0, 1.8), Color(0.5, 0.5, 0.52))
	hull(st, Vector3(-cw * 0.24, y + 0.9, cd * 0.16), Vector3(1.8, 1.8, 1.8), Color(0.34, 0.32, 0.3))
	if rng.randf() < 0.6:
		hull(st, Vector3(cw * 0.2, y + 1.8 + 3.0, -cd * 0.2), Vector3(0.3, 6.0, 0.3), dark)
	return st.commit()

# Emissive strips for the neon quarter: signs and window bands, kept small and
# tinted per instance so the city glows without repainting every wall.
static func neon() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color.WHITE
	m.vertex_color_use_as_albedo = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.emission_enabled = true
	m.emission = Color.WHITE
	m.emission_energy_multiplier = 2.2
	return m

static func std(c: Color, metal := 0.0, rough := 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = metal
	m.roughness = rough
	m.vertex_color_use_as_albedo = true
	return m

static func rust() -> StandardMaterial3D:
	var m := std(Color(0.45, 0.2, 0.08), 0.6, 1.0)
	m.roughness_texture = noise(0.04)
	m.normal_enabled = true
	m.normal_texture = noise(0.05, true)
	return m

# Backlight is the Compatibility renderer's stand-in for subsurface scattering:
# light comes through the leaves instead of stopping dead at them.
static func foliage() -> StandardMaterial3D:
	var m := std(Color.WHITE)
	m.backlight_enabled = true
	m.backlight = Color(0.34, 0.5, 0.22)
	m.roughness = 0.92
	return m

static func stone() -> StandardMaterial3D:
	var m := std(Color.WHITE)
	m.normal_enabled = true
	# Tighter, less cellular normal detail: the old one put one huge bump across a
	# whole boulder, which is why they looked like painted foam.
	m.normal_texture = noise(0.11, true, false)
	m.normal_scale = 1.6
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * 0.6
	m.roughness = 1.0
	m.metallic = 0.0
	return m

# One flat triangle facing away from "inside", whatever order it is given in
static func tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, inside: Vector3, col := Color.WHITE) -> void:
	var n := (c - a).cross(b - a)
	if n.dot((a + b + c) / 3.0 - inside) < 0.0:
		var t := b
		b = c
		c = t
		n = -n
	for p in [a, b, c]:
		st.set_color(col)
		st.set_normal(n.normalized())
		st.set_uv(Vector2(p.x + p.y, p.z + p.y) * 0.25)
		st.add_vertex(p)

# Stations are [z, half width, bottom, top]; the cross section has rounded shoulders
static func loft(rows: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := []
	for r in rows:
		var w: float = r[1]
		var lo: float = r[2]
		var hi: float = r[3]
		var z: float = r[0]
		var ring := []
		for p in [[-0.82, 0.0], [-1.0, 0.25], [-0.98, 0.7], [-0.8, 0.96], [-0.4, 1.0], [0.4, 1.0], [0.8, 0.96], [0.98, 0.7], [1.0, 0.25], [0.82, 0.0]]:
			ring.append(Vector3(p[0] * w, lerpf(lo, hi, p[1]), z))
		rings.append(ring)
	for i in rings.size() - 1:
		var mid := Vector3(0, (rows[i][2] + rows[i][3]) * 0.5, (rows[i][0] + rows[i + 1][0]) * 0.5)
		for k in 10:
			var j := (k + 1) % 10
			tri(st, rings[i][k], rings[i][j], rings[i + 1][k], mid)
			tri(st, rings[i][j], rings[i + 1][j], rings[i + 1][k], mid)
	for e in [0, rings.size() - 1]:
		var inner := Vector3(0, (rows[e][2] + rows[e][3]) * 0.5, rows[e][0] + (0.3 if e == 0 else -0.3))
		for k in 10:
			tri(st, rings[e][k], rings[e][(k + 1) % 10], Vector3(0, inner.y, rows[e][0]), inner)
	return st.commit()

static func blob(st: SurfaceTool, at: Vector3, size: Vector3, col: Color, jitter: float, seed_: int) -> void:
	var s := SphereMesh.new()
	s.radius = 1.0
	s.height = 2.0
	s.radial_segments = 7
	s.rings = 4
	var arr := s.get_mesh_arrays()
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var n := FastNoiseLite.new()
	n.seed = seed_
	n.frequency = 0.9
	for i in range(0, idx.size(), 3):
		var p := []
		for k in 3:
			var q: Vector3 = v[idx[i + k]]
			p.append(at + q * size * (1.0 + jitter * n.get_noise_3dv(q * 2.0)))
		# darker underneath: baked ambient occlusion
		var shade := clampf(0.75 + ((p[0].y - at.y) / size.y) * 0.45, 0.4, 1.15)
		tri(st, p[0], p[1], p[2], at, col * Color(shade, shade, shade))

# A rock: a twelve-sided sphere pushed around by two noises (one broad for the overall
# shape, one tight for the chipped edges), shaded per facet with a little moss on
# whatever faces the sky.
static func rock(st: SurfaceTool, at: Vector3, size: Vector3, seed_: int) -> void:
	var s := SphereMesh.new()
	s.radius = 1.0
	s.height = 2.0
	s.radial_segments = 11
	s.rings = 6
	var arr := s.get_mesh_arrays()
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var broad := FastNoiseLite.new()
	broad.seed = seed_
	broad.frequency = 0.75
	var fine := FastNoiseLite.new()
	fine.seed = seed_ + 91
	fine.frequency = 2.6
	var base := Color(0.3, 0.28, 0.26)
	for i in range(0, idx.size(), 3):
		var p := []
		var up := 0.0
		for k in 3:
			var q: Vector3 = v[idx[i + k]]
			var d: float = 0.72 + 0.55 * broad.get_noise_3dv(q * 1.7) + 0.14 * fine.get_noise_3dv(q * 4.0)
			p.append(at + q * size * d)
			up += q.y
		up /= 3.0
		# Facet-to-facet variation, darker underneath, moss where it faces up
		var shade: float = clampf(0.72 + ((p[0].y - at.y) / size.y) * 0.4, 0.35, 1.15)
		var tint: Color = base * Color(shade, shade, shade) * Color(1.0, 1.0, 1.0 + 0.12 * fine.get_noise_3dv(p[0] * 3.0))
		if up > 0.35:
			tint = tint.lerp(Color(0.2, 0.3, 0.12), clampf((up - 0.35) * 1.2, 0.0, 0.45))
		tri(st, p[0], p[1], p[2], at, tint)

static func cone(st: SurfaceTool, y0: float, y1: float, r: float, col: Color) -> void:
	for k in 9:
		var a := Vector3(cos(k * TAU / 9.0) * r, y0 + (k % 2) * 0.25, sin(k * TAU / 9.0) * r)
		var b := Vector3(cos((k + 1) * TAU / 9.0) * r, y0 + ((k + 1) % 2) * 0.25, sin((k + 1) * TAU / 9.0) * r)
		tri(st, a, b, Vector3(0, y1, 0), Vector3(0, y0, 0), col * Color(0.8, 0.8, 0.8) if k % 2 else col)
		tri(st, a, b, Vector3(0, y0 + 0.5, 0), Vector3(0, y1, 0), col * Color(0.35, 0.35, 0.35))

static func prop(kind: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if kind == 0:
		# A boulder, not a lump of clay: more facets, an angular displacement instead of
		# a smooth bulge, and a colour that varies per facet so the light catches the
		# edges. Moss on the top faces is what makes it read as stone outdoors.
		rock(st, Vector3(0, 0.75, 0), Vector3(1.9, 1.35, 1.6), 3)
		rock(st, Vector3(1.55, 0.3, 0.65), Vector3(0.85, 0.62, 0.75), 7)
		rock(st, Vector3(-1.2, 0.2, -0.8), Vector3(0.6, 0.45, 0.55), 11)
	elif kind == 1:
		# A pine is a trunk you can see and a stack of slowly narrowing skirts. The old
		# one was four cones with the top painted white, which on a green mountainside
		# reads as a placeholder: a white triangle on a stick. Six skirts, darker at the
		# bottom and lighter at the tip, is what makes the silhouette a tree.
		cone(st, 0.0, 2.4, 0.26, Color(0.19, 0.11, 0.06))
		for k in 6:
			var y0: float = 1.15 + k * 1.22
			var r: float = 2.35 - k * 0.33
			var tint: Color = Color(0.028, 0.095, 0.05).lerp(Color(0.09, 0.26, 0.12), k / 5.0)
			cone(st, y0, y0 + 2.15 - k * 0.13, r, tint)
	elif kind == 2:
		cone(st, 0.0, 3.6, 0.3, Color(0.22, 0.13, 0.07))
		for p in [Vector3(0, 4.0, 0), Vector3(1.35, 3.3, 0.4), Vector3(-1.2, 3.5, -0.5), Vector3(0.3, 4.9, -0.25), Vector3(-0.5, 4.4, 0.9), Vector3(0.6, 5.3, 0.2)]:
			var tone: Color = Color(0.06, 0.18, 0.035) if p.y < 4.6 else Color(0.1, 0.26, 0.05)
			blob(st, p, Vector3(1.45, 1.2, 1.45), tone, 0.85, int(p.x * 7.0) + int(p.y * 3.0) + 11)
	else:
		# Anything else is the low shrub that fills the gaps between the trees.
		cone(st, 0.0, 1.0, 0.2, Color(0.2, 0.12, 0.06))
		for p in [Vector3(0, 1.2, 0), Vector3(0.6, 0.85, 0.25), Vector3(-0.55, 0.95, -0.2)]:
			blob(st, p, Vector3(0.85, 0.7, 0.85), Color(0.07, 0.19, 0.04), 0.75, int(p.x * 9.0) + 5)
	return st.commit()

static func soft(c: Color, add := false) -> StandardMaterial3D:
	var g := Gradient.new()
	g.set_color(0, c)
	g.set_color(1, Color(c.r, c.g, c.b, 0.0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(0.5, 0.0)
	var m := StandardMaterial3D.new()
	m.albedo_texture = t
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if add: m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	return m
