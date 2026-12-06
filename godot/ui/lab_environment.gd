extends RefCounted
## Per-sprite lighting and depth of field for the editable lab stage.
const SCENERY = preload("res://ui/lab_scenery.tscn")
const SHADER = preload("res://ui/lab_room.gdshader")
const EMPTY = "res://art/lab/scenery/return_vat_empty"
enum { SCENERY_PIECE, WINDOW, TUBE, VAT, FLOOR }
const ROLES = {"window": WINDOW, "tube": TUBE, "vat": VAT, "floor": FLOOR}
# Fluid and figure layers share the scenery sprite's canvas and normal map.
const FLOATING_ART = {
	&"clone_vat_left": [
		preload("res://art/lab/scenery/clone_vat_left_fluid.png"),
		preload("res://art/lab/scenery/clone_vat_left_doctor.png"),
	],
	&"return_vat_glass": [
		preload("res://art/lab/scenery/return_vat_glass_fluid.png"),
		preload("res://art/lab/scenery/return_vat_glass_doctor.png"),
	],
	&"clone_vat_middle": [
		preload("res://art/lab/scenery/clone_vat_middle_fluid.png"),
		preload("res://art/lab/scenery/clone_vat_middle_doctor.png"),
	],
	&"clone_vat_right": [
		preload("res://art/lab/scenery/clone_vat_right_fluid.png"),
		preload("res://art/lab/scenery/clone_vat_right_doctor.png"),
	],
}
const BOB_AMPLITUDE := 4.0
const BOB_PERIOD := 4.8

var materials: Array[ShaderMaterial] = []
var window: Sprite2D
var foreground: Node2D
var tube: ShaderMaterial
var vat: ShaderMaterial
var floating_vats: Array[ShaderMaterial] = []
var return_bob := 0.0
var focus_y := -1.0
var storm_flash := -1.0

func build() -> Node2D:
	var stage := SCENERY.instantiate() as Node2D
	foreground = stage.get_node("Foreground")
	stage.get_node("Surfaces").z_index = -4
	stage.get_node("Architecture").z_index = -4
	stage.get_node("Equipment").z_index = -1
	for group in stage.get_children():
		for child in group.get_children():
			_setup_piece(child as Sprite2D)
	return stage

func _setup_piece(piece: Sprite2D) -> void:
	var material := ShaderMaterial.new()
	material.shader = SHADER
	var role: int = ROLES.get(piece.get_meta("role", ""), SCENERY_PIECE)
	var extent := piece.texture.get_size() * piece.scale
	material.set_shader_parameter("part_rect", Vector4(
		piece.position.x / UiKit.DESIGN.x, piece.position.y / UiKit.DESIGN.y,
		extent.x / UiKit.DESIGN.x, extent.y / UiKit.DESIGN.y))
	material.set_shader_parameter("part_depth", piece.get_meta("depth"))
	material.set_shader_parameter("role", role)
	material.set_shader_parameter("part_art", piece.texture)
	material.set_shader_parameter("part_normal", load(piece.texture.resource_path.trim_suffix(".png") + "_n.png"))
	piece.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	piece.material = material
	materials.append(material)
	if FLOATING_ART.has(piece.name):
		var layers: Array = FLOATING_ART[piece.name]
		material.set_shader_parameter("part_art", layers[0])
		material.set_shader_parameter("clone_art", layers[1])
		material.set_shader_parameter("has_floating_clone", true)
		floating_vats.append(material)
	match role:
		WINDOW:
			window = piece
		TUBE:
			tube = material
		VAT:
			vat = material
			vat.set_shader_parameter("empty_glass", load(EMPTY + ".png"))
			vat.set_shader_parameter("empty_normal", load(EMPTY + "_n.png"))

func set_focus(depth: float, dt: float) -> void:
	var next := lerpf(focus_y, depth, 1.0 - exp(-7.0 * dt)) if dt > 0.0 and focus_y >= 0.0 else depth
	if absf(next - focus_y) < 0.02:
		return
	focus_y = next
	for material in materials:
		material.set_shader_parameter("focus_y", focus_y)

func set_weather(clock: float, flash: float) -> void:
	(window.material as ShaderMaterial).set_shader_parameter("storm_clock", clock)
	if is_equal_approx(storm_flash, flash):
		return
	storm_flash = flash
	for material in materials:
		material.set_shader_parameter("storm_flash", flash)

func set_sky_shift(shift: Vector2) -> void:
	(window.material as ShaderMaterial).set_shader_parameter("sky_shift", shift)

func set_activity(drain: float, reveal: float, tube_clock: float, clock: float) -> void:
	vat.set_shader_parameter("drain", drain)
	vat.set_shader_parameter("vat_reveal", reveal)
	tube.set_shader_parameter("tube_clock", tube_clock)
	for i in floating_vats.size():
		var material := floating_vats[i]
		var phase := TAU * (clock / BOB_PERIOD + float(i) / floating_vats.size())
		var offset := sin(phase) * BOB_AMPLITUDE
		if material == vat:
			return_bob = offset * (1.0 - drain)
			offset = return_bob
		material.set_shader_parameter("clone_bob", offset)

static func ellipse(canvas: CanvasItem,center: Vector2,radius: Vector2,color: Color,width:=2.0) -> void:
	var points:=PackedVector2Array()
	for i in 65:points.append(center+Vector2(cos(i*TAU/64.0)*radius.x,sin(i*TAU/64.0)*radius.y))
	canvas.draw_polyline(points,color,width,true)
