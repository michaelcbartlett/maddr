extends Node2D
## Solid scenery drawn from art/scenery: street-corner buildings and park pieces, and the finale furniture.
## Widths are world pixels; the footprint is the solid part at the sprite's feet.
const DIR := "res://art/scenery/"
const FLOOR_SHADOW := preload("res://levels/furniture_shadow.gdshader")
const SPECS := {
	"shop_diner": {"width": 680, "foot": Vector2(666, 210)}, "shop_pawn": {"width": 400, "foot": Vector2(388, 230)},
	"shop_laundromat": {"width": 440, "foot": Vector2(426, 210)}, "shop_grocer": {"width": 460, "foot": Vector2(446, 230)},
	"tree": {"width": 210, "foot": Vector2(44, 26)}, "fountain": {"width": 250, "foot": Vector2(236, 92)},
	"market_stall": {"width": 200, "foot": Vector2(186, 52)}, "hedge": {"width": 230, "foot": Vector2(224, 34)},
	"stairwell": {"width": 230, "foot": Vector2(218, 110)}, "water_tower": {"width": 190, "foot": Vector2(150, 70)},
	"helicopter": {"width": 430, "foot": Vector2(270, 70)}, "skylight": {"width": 260, "foot": Vector2(250, 60)},
	"ducts": {"width": 290, "foot": Vector2(276, 50)}, "strongbox": {"width": 104, "foot": Vector2(96, 40)},
	"reception": {"width": 300, "foot": Vector2(290, 62)}, "cell": {"width": 290, "foot": Vector2(282, 100)},
	"lockers": {"width": 200, "foot": Vector2(192, 36)}, "evidence_shelf": {"width": 230, "foot": Vector2(222, 44)},
	"detective_desk": {"width": 180, "foot": Vector2(170, 56)}, "filing": {"width": 130, "foot": Vector2(124, 38)},
	"server_rack": {"width": 170, "foot": Vector2(162, 48)}, "holo_table": {"width": 280, "foot": Vector2(256, 80)},
	"spy_console": {"width": 260, "foot": Vector2(246, 62)}, "gadget_case": {"width": 220, "foot": Vector2(212, 48)},
	"data_core": {"width": 100, "foot": Vector2(90, 46)},
}
## Emissive spots: offset from the feet, colour, energy, radius, glow size.
const GLOWS := {
	"shop_diner": [[Vector2(-170, -70), "#ffd08a", 0.7, 230, 0], [Vector2(170, -70), "#ffd08a", 0.7, 230, 0]],
	"shop_pawn": [[Vector2(0, -60), "#ffcf96", 0.6, 220, 0]], "shop_laundromat": [[Vector2(0, -70), "#cfeaff", 0.7, 240, 0]],
	"shop_grocer": [[Vector2(0, -70), "#ffd79c", 0.65, 230, 0]], "stairwell": [[Vector2(0, -120), "#ffc77d", 0.7, 190, 14]],
	"skylight": [[Vector2(0, -36), "#8fcaff", 0.55, 190, 0]], "server_rack": [[Vector2(0, -70), "#69dfe6", 0.35, 130, 0]],
	"holo_table": [[Vector2(0, -90), "#62e8e3", 0.8, 240, 22]], "spy_console": [[Vector2(0, -80), "#62e8e3", 0.55, 170, 0]],
	"gadget_case": [[Vector2(0, -50), "#dcebff", 0.4, 130, 0]], "data_core": [[Vector2(0, -90), "#b489ff", 0.9, 220, 26]],
}
static var _textures := {}
const SEE_THROUGH := ["tree", "water_tower", "stairwell", "helicopter", "market_stall"]   # fade while the villain is behind them
var kind := ""
var active := true
var foot := Vector2.ZERO
var sprite: Sprite2D
var record: Dictionary = {}

static func ready_for(id: String) -> bool: return ResourceLoader.exists(DIR + id + ".png")

static func footprint(id: String, feet: Vector2) -> Rect2:
	var size: Vector2 = SPECS[id].foot
	if id.begins_with("shop_"): size.y = texture(id).get_height() - 24.0   # nothing can hide behind a building
	return Rect2(feet - Vector2(size.x * 0.5, size.y), size)

static func texture(id: String) -> CanvasTexture:
	if not _textures.has(id):
		var canvas := CanvasTexture.new()
		canvas.diffuse_texture = load(DIR + id + ".png")
		if ResourceLoader.exists(DIR + id + "_n.png"): canvas.normal_texture = load(DIR + id + "_n.png")
		canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_textures[id] = canvas
	return _textures[id]

func setup(id: String, feet: Vector2) -> void:
	kind = id; foot = footprint(id, feet).size; position = feet
	record = {"kind": id, "rect": footprint(id, feet)}
	sprite = Sprite2D.new(); sprite.centered = false; sprite.texture = texture(id)
	sprite.position = Vector2(-sprite.texture.get_width() * 0.5, -sprite.texture.get_height())
	var half := foot * Vector2(0.49, 0.3)
	var shadow := ColorRect.new(); shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE; shadow.z_index = -4
	var cast := Vector2(18, 10); var margin := half + Vector2(18, 18); var contact := Vector2(0, -foot.y * 0.3)
	shadow.position = contact - margin; shadow.size = cast + margin * 2.0
	var material := ShaderMaterial.new(); material.shader = FLOOR_SHADOW
	material.set_shader_parameter("quad_size", shadow.size); material.set_shader_parameter("contact_center", margin)
	material.set_shader_parameter("half_footprint", half); material.set_shader_parameter("cast_offset", cast)
	shadow.material = material
	add_child(shadow); add_child(sprite)
	set_meta("reflection_foot_offset", Vector2.ZERO)

## Only tall props fade; Godot switches _process on when a node enters the tree, so this has to happen here.
func _ready() -> void: set_process(kind in SEE_THROUGH)

func _process(dt: float) -> void:
	var arena := get_parent().get_parent()
	if arena == null or arena.get("P") == null: return
	var at := Vector2(arena.P.x, arena.P.y) - position
	var hidden := at.y < -8.0 and at.y > sprite.position.y - 10.0 and absf(at.x) < sprite.texture.get_width() * 0.5 + 10.0
	sprite.modulate.a = move_toward(sprite.modulate.a, 0.42 if hidden else 1.0, dt * 4.0)

## The objective item leaves with the villain.
func deactivate() -> void:
	active = false; hide()

func art_bounds() -> Rect2: return Rect2(sprite.position, sprite.texture.get_size())

func glows() -> Array:
	if not active: return []
	return GLOWS.get(kind, []).map(func(g): return {"pos": position + g[0], "col": Color(g[1]), "e": g[2], "r": float(g[3]), "glow": float(g[4])})

func wet_emissions() -> Array:
	return glows().map(func(g): return {"pos": Vector2(g.pos.x, position.y + 40), "col": g.col, "e": g.e})

## Adds the prop to a level: a y-sorted sprite plus one solid wall record.
static func place(level, id: String, feet: Vector2) -> Node2D:
	var node: Node2D = load("res://levels/scenery_prop.gd").new(); node.setup(id, feet)
	(level.prop_parent if level.prop_parent != null else level).add_child(node)
	level.prop_nodes.append(node)
	level.walls.append({"rect": footprint(id, feet), "open": false, "scenery": id})
	return node
