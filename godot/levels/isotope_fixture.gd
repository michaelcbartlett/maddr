extends Node2D
## Research props share their world footprints with the navigation grid.
const Surface = preload("res://levels/fixture_surface.gd")
const INK := Color("#18242d")
const CYAN := Color("#9aeee1")
const AMBER := Color("#e8bd7c")
const ART := {
	"bench": [preload("res://art/isotope_lab/bench.png"), preload("res://art/isotope_lab/bench_n.png")],
	"analyzer": [preload("res://art/isotope_lab/analyzer.png"), preload("res://art/isotope_lab/analyzer_n.png")],
	"pod": [preload("res://art/isotope_lab/pod.png"), preload("res://art/isotope_lab/pod_n.png")],
	"cart": [preload("res://art/isotope_lab/cart.png"), preload("res://art/isotope_lab/cart_n.png")],
	"cabinet": [preload("res://art/isotope_lab/cabinet.png"), preload("res://art/isotope_lab/cabinet_n.png")],
	"crate": [preload("res://art/isotope_lab/crate.png"), preload("res://art/isotope_lab/crate_n.png")],
	"bench_side": [preload("res://art/isotope_lab/bench_side.png"), preload("res://art/isotope_lab/bench_side_n.png")],
	"analyzer_side": [preload("res://art/isotope_lab/analyzer_side.png"), preload("res://art/isotope_lab/analyzer_side_n.png")],
	"manifold": [preload("res://art/isotope_lab/manifold.png"), preload("res://art/isotope_lab/manifold_n.png")],
	"transfer": [preload("res://art/isotope_lab/transfer.png"), preload("res://art/isotope_lab/transfer_n.png")],
	"shielded": [preload("res://art/isotope_lab/shielded.png"), preload("res://art/isotope_lab/shielded_n.png")],
}

static var _textures: Dictionary = {}
var kind: String
var face: Rect2
var active := true

func setup(id: String, footprint: Rect2) -> void:
	kind = id
	face = Rect2(Vector2(-footprint.size.x / 2.0, -footprint.size.y), footprint.size)
	position = Vector2(footprint.get_center().x, footprint.end.y)

func deactivate() -> void:
	active = false
	queue_redraw()

func art_bounds() -> Rect2:
	var texture := _texture()
	var extent := texture.get_size() * (face.size.x / texture.get_width())
	return Rect2(Vector2(-extent.x * 0.5, -extent.y), extent)

func _draw() -> void:
	draw_ellipse(Vector2(5, -face.size.y * 0.33), face.size.x * 0.56, face.size.y * 0.42, Color(0.025, 0.036, 0.045, 0.38))
	if ART.has(kind):
		draw_texture_rect(_texture(), art_bounds(), false)
	elif kind == "sample":
		_sample()
	elif kind == "console":
		_console()

func _texture() -> CanvasTexture:
	if not _textures.has(kind):
		var texture := CanvasTexture.new()
		texture.diffuse_texture = ART[kind][0]
		texture.normal_texture = ART[kind][1]
		texture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_textures[kind] = texture
	return _textures[kind]

func _metal(rect: Rect2, color: Color) -> void:
	draw_rect(rect.grow(2), INK)
	draw_texture_rect(Surface.metal(color), rect, false)

func _sample() -> void:
	_metal(face, Color("#4a7076"))
	_metal(Rect2(face.position - Vector2(0, 12), face.size - Vector2(0, 4)), Color("#709093"))
	var holder := Vector2(0, -45)
	draw_ellipse(holder + Vector2(0, 6), 35, 22, INK)
	draw_ellipse(holder, 33, 15, Color("#31575e"))
	draw_ellipse(holder, 24, 9, Color("#22434b"))
	draw_arc(holder, 24, PI * 1.1, TAU * 0.95, 24, CYAN if active else Color("#56777b"), 3.0, true)
	for x in [-34.0, 34.0]:
		draw_rect(Rect2(x - 3, -20, 6, 4), AMBER)
	if not active: return
	var capsule := Rect2(-12, -95, 24, 49)
	draw_rect(capsule.grow(3), Color("#244751"))
	draw_rect(capsule, Color("#6abcb1"))
	draw_rect(capsule.grow(-5), Color("#d8ffca"))
	draw_rect(Rect2(capsule.position + Vector2(3, 7), Vector2(3, 33)), Color("#b8f8de"))
	draw_rect(Rect2(capsule.end - Vector2(7, 38), Vector2(4, 31)), Color("#569796"))
	for y in [capsule.position.y - 2, capsule.end.y - 6]:
		_metal(Rect2(-15, y, 30, 8), Color("#9db7b1"))

func _console() -> void:
	_metal(face, Color("#586e74"))
	_metal(Rect2(face.position - Vector2(0, 22), Vector2(face.size.x, 36)), Color("#7d9295"))
	var screen := Rect2(-28, -57, 56, 20)
	_metal(screen.grow(4), Color("#40575f"))
	draw_rect(screen, Color("#183943"))
	for i in 3:
		draw_rect(Rect2(screen.position + Vector2(7, 4 + i * 5), Vector2(screen.size.x * (0.72 - i * 0.11), 2)), CYAN)
	for i in 4:
		draw_rect(Rect2(-24 + i * 13, -15, 5, 4), AMBER if active and i == 0 else CYAN)

func glows() -> Array:
	if kind == "sample" and active:
		return [{"pos": position - Vector2(0, 70), "col": CYAN, "e": 0.26, "r": 78.0, "glow": 8.0}]
	if kind == "pod":
		return [{"pos": position - Vector2(0, 70), "col": CYAN, "e": 0.16, "r": 88.0, "glow": 10.0}]
	return []
