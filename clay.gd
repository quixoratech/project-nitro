class_name Clay
extends RefCounted
# Claymorphism, made out of the two things Godot actually gives you: a style box with
# a soft shadow, and a second style box that draws only its border. The look is four
# rules — one fat pastel body, a big blurred shadow sitting under it, a light inner
# edge along the top-left, and a darker inner edge along the bottom-right. Sliding the
# shadow in and shrinking it when the element is pressed is what makes it feel like a
# soft lump of clay being pushed rather than a flat button changing colour.

const R := 26.0
const INK := Color(0.13, 0.16, 0.24)

# Palette: pastel bodies on the dark menu, so the panel reads as clay and the game
# behind it stays visible.
const SKY := Color(0.78, 0.88, 1.0)
const MINT := Color(0.79, 0.94, 0.85)
const PEACH := Color(1.0, 0.87, 0.78)
const LILAC := Color(0.87, 0.83, 1.0)
const CREAM := Color(0.98, 0.96, 0.9)
const CARD := Color(0.93, 0.95, 1.0)

static func flat(tint: Color, radius := R, pad := 14.0, depth := 1.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = tint
	s.set_corner_radius_all(int(radius))
	s.set_content_margin_all(pad)
	s.anti_aliasing = true
	s.anti_aliasing_size = 1.4
	# The rim is what makes it clay rather than a rounded rectangle: a light edge all
	# the way round, catching the light the way a soft body does, over a heavier
	# shadow than the flat one it had. A StyleBoxFlat has one border colour, so the
	# edge is light all round and the shadow does the direction.
	s.border_width_top = 2
	s.border_width_left = 2
	s.border_width_right = 2
	s.border_width_bottom = 3
	s.border_color = Color(1, 1, 1, 0.5 * depth) if depth > 0.4 else Color(0.15, 0.18, 0.28, 0.25)
	s.shadow_color = Color(0.05, 0.06, 0.12, 0.46 * depth)
	s.shadow_size = int(18.0 * depth)
	s.shadow_offset = Vector2(0.0, 9.0 * depth)
	return s

# Pressed: the lump sinks. The shadow almost disappears and the body darkens a shade,
# which is the whole press animation.
static func sunk(tint: Color, radius := R, pad := 14.0) -> StyleBoxFlat:
	var s := flat(tint.darkened(0.1), radius, pad, 0.18)
	s.shadow_size = 3
	s.shadow_offset = Vector2(0.0, 2.0)
	return s

static func edge(tint: Color, radius: float, side: String) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.draw_center = false
	s.set_corner_radius_all(int(maxf(radius - 3.0, 4.0)))
	s.border_color = tint
	s.anti_aliasing = true
	if side == "top":
		s.border_width_top = 3
		s.border_width_left = 3
	else:
		s.border_width_bottom = 4
		s.border_width_right = 3
	return s

static func dress_panel(p: PanelContainer, tint: Color, radius := R, pad := 14.0) -> void:
	p.add_theme_stylebox_override("panel", flat(tint, radius, pad))

# Every menu button goes through this, so the whole game shares one material.
static func dress(b: Button, tint: Color) -> void:
	b.add_theme_stylebox_override("normal", flat(tint))
	b.add_theme_stylebox_override("hover", flat(tint.lightened(0.05)))
	b.add_theme_stylebox_override("pressed", sunk(tint))
	b.add_theme_stylebox_override("disabled", flat(tint.darkened(0.22)))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_color_override("font_color", INK)
	b.add_theme_color_override("font_hover_color", INK)
	b.add_theme_color_override("font_pressed_color", INK)
	b.add_theme_color_override("font_disabled_color", Color(0.32, 0.34, 0.4))
	b.add_theme_color_override("font_outline_color", Color(1, 1, 1, 0.25))
	b.add_theme_constant_override("outline_size", 0)

static func dress_slider(s: HSlider) -> void:
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.72, 0.77, 0.9)
	track.set_corner_radius_all(9)
	track.content_margin_top = 7
	track.content_margin_bottom = 7
	track.shadow_color = Color(0.05, 0.06, 0.12, 0.5)
	track.shadow_size = 3
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.42, 0.78, 1.0)
	fill.set_corner_radius_all(9)
	fill.content_margin_top = 7
	fill.content_margin_bottom = 7
	s.add_theme_stylebox_override("slider", track)
	s.add_theme_stylebox_override("grabber_area", fill)
	s.add_theme_stylebox_override("grabber_area_highlight", fill)
	s.add_theme_color_override("grabber_color", Color(1, 1, 1))

# A card is drawn rather than styled because the bevel is two borders and a Panel
# only carries one style box. Its children still lay out and scroll normally.
class Card extends Control:
	var tint := Clay.CARD
	var radius := 34.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		draw_style_box(Clay.flat(tint, radius, 0.0, 1.6), Rect2(Vector2.ZERO, size))
		# A broad, weak sheen across the top third. It is one extra rounded rect and it
		# is the difference between a card and a slab of clay with a lamp over it.
		var gloss := StyleBoxFlat.new()
		gloss.bg_color = Color(1, 1, 1, 0.13)
		gloss.set_corner_radius_all(int(radius - 8.0))
		gloss.anti_aliasing = true
		draw_style_box(gloss, Rect2(Vector2(9, 7), Vector2(size.x - 18.0, size.y * 0.26)))
		var inner := Rect2(Vector2(5, 5), size - Vector2(10, 10))
		draw_style_box(Clay.edge(Color(1, 1, 1, 0.8), radius, "top"), inner)
		draw_style_box(Clay.edge(Color(0.2, 0.26, 0.42, 0.16), radius, "bottom"), inner)
