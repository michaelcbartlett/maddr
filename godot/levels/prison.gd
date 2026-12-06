extends Node2D
## Contiguous cellblock and recreation yard, joined by a wide sally port.

const SIZE := Vector2(3200, 2200)
const SPAWN := Vector2(960, 1000)
const CONTROL := Vector2(1220, 705)
const CELL := Vector2(1600, 455)
const EXIT := Vector2(1600, 2070)
const YARD_START := 1260.0
const CHECKPOINT := Vector2(1600, YARD_START)
const CHECKPOINT_WIDTH := 280.0
const INK := Color("#9aa9a2")
const PAINT := Color("#c7b27e")
const THEME := {
	"name": "PRISON BREAK", "ambient": Color(0.76, 0.79, 0.84),
	"wall": Color("#445655"), "trim": PAINT, "lamp": Color("#d4e8dd"),
	"floor": "prison", "prop": "",
}
const FLOOR := preload("res://levels/prison_floor.gdshader")
const FIXTURE := preload("res://levels/prison_fixture.gd")
const FONT := preload("res://ui/fonts/JetBrainsMono-Bold.ttf")
const CELLBLOCK_LIGHTS := [Vector2(744, 1026), Vector2(1246, 906), Vector2(1955, 864), Vector2(2512, 1088), Vector2(1600, 608)]
const TABLES := [Rect2(620, 588, 160, 83), Rect2(926, 588, 160, 83)]
const PULLUP_RIG := Rect2(2134, 1624, 158, 37)
const WEIGHT_BENCH := Rect2(2402, 1632, 133, 68)

var site_id := "prison"
var site_size := SIZE
var site_spawn := SPAWN
var site_theme := THEME
var _cell_gate: Node2D
var _floodlights: Array[Vector2] = []

static func in_yard(at: Vector2) -> bool:
	return at.y >= YARD_START

func _ready() -> void:
	var pixel := Image.create(1, 1, false, Image.FORMAT_RGBA8)
	pixel.fill(Color.WHITE)
	var floor_sprite := Sprite2D.new()
	floor_sprite.texture = ImageTexture.create_from_image(pixel)
	floor_sprite.centered = false
	floor_sprite.scale = SIZE
	floor_sprite.show_behind_parent = true
	var shader := ShaderMaterial.new()
	shader.shader = FLOOR
	shader.set_shader_parameter("world_size", SIZE)
	shader.set_shader_parameter("yard_start", YARD_START)
	floor_sprite.material = shader
	add_child(floor_sprite)

func furnish(level) -> void:
	_solid(level, Rect2(0, 0, SIZE.x, 40), "masonry", 102, "NORTH CELLBLOCK")
	_solid(level, Rect2(0, 40, 36, YARD_START - 40), "masonry", 68)
	_solid(level, Rect2(SIZE.x - 36, 40, 36, YARD_START - 40), "masonry", 68)
	_solid(level, Rect2(0, YARD_START, 36, SIZE.y - YARD_START))
	_solid(level, Rect2(SIZE.x - 36, YARD_START, 36, SIZE.y - YARD_START))
	_solid(level, Rect2(0, SIZE.y - 28, 1454, 28), "fence", 93)
	_solid(level, Rect2(1746, SIZE.y - 28, 1454, 28), "fence", 93)
	_solid(level, Rect2(1454, SIZE.y - 28, 292, 28), "barred_gate", 94, "SERVICE EXIT")
	for start in [140.0, 2110.0]:
		for i in range(3):
			var x: float = start + i * 258.0
			_cell(level, x, 136.0, 220.0, 355.0, "CELL %02d" % (i + (1 if start < 1000.0 else 5)))
	_cell(level, 1460.0, 168.0, 280.0, 515.0, "CELL 04", true)
	_solid(level, Rect2(550, 841, 522, 32), "masonry", 83, "INTAKE")
	_solid(level, Rect2(2140, 856, 454, 34), "masonry", 86, "VISITATION")
	for table in TABLES:
		_solid(level, table, "communal_table", 34)
	for at in [Vector2(642, 945), Vector2(2210, 945), Vector2(2445, 945), Vector2(2780, 721)]:
		_solid(level, Rect2(at, Vector2(142, 30)), "bench", 28)
	for at in [Vector2(348, 705), Vector2(2400, 715), Vector2(825, 902)]:
		_solid(level, Rect2(at, Vector2(132, 35)), "cabinet", 56)
	_solid(level, Rect2(CONTROL + Vector2(-26, -68), Vector2(52, 34)), "terminal", 52)
	for light_center in CELLBLOCK_LIGHTS:
		_add_fixture(level, {"rect": Rect2(light_center, Vector2.ZERO), "open": true}, "ceiling_light", 0.0, "")
	_checkpoint(level)
	for at in [Vector2(1210, 1855), Vector2(1910, 1892)]:
		_solid(level, Rect2(at, Vector2(113, 42)), "barrier", 38)
	for at in [Vector2(700, 1500), Vector2(2385, 1510)]:
		_solid(level, Rect2(at, Vector2(113, 42)), "recycling_bin", 66)
	for at in [Vector2(389, 1700), Vector2(1310, 1755), Vector2(2250, 1765), Vector2(2765, 1930)]:
		_solid(level, Rect2(at, Vector2(96, 26)), "yard_bench", 43)
	for at in [Vector2(465, 1751), Vector2(1225, 1751)]:
		_solid(level, Rect2(at - Vector2(13, 12), Vector2(26, 12)), "hoop", 77)
	_solid(level, PULLUP_RIG, "pullup_rig", 94)
	_solid(level, WEIGHT_BENCH, "weight_bench", 33)
	for at in [Vector2(527, 1546), Vector2(1244, 1447), Vector2(1956, 1447), Vector2(2673, 1546), Vector2(1287, 2052), Vector2(1913, 2052)]:
		_floodlights.append(at)
		_solid(level, Rect2(at - Vector2(13, 16), Vector2(26, 16)), "floodlight", 112)
	queue_redraw()

func release_cell() -> bool:
	if not is_instance_valid(_cell_gate) or _cell_gate.record.open: return false
	_cell_gate.record.open = true
	_cell_gate.queue_redraw()
	return true

func _cell(level, x: float, north: float, width: float, south: float, label: String, rescue := false) -> void:
	_solid(level, Rect2(x, north, width, 18), "masonry", 86)
	_solid(level, Rect2(x, north + 18, 20, south - north - 18), "masonry", 78)
	_solid(level, Rect2(x + width - 20, north + 18, 20, south - north - 18), "masonry", 78)
	_solid(level, Rect2(x + 40, north + 70, width - 80, 44), "bunk", 38)
	_solid(level, Rect2(x + width - 74, north + 139, 40, 46), "toilet", 27)
	var gate := _solid(level, Rect2(x + 20, south - 16, width - 40, 16), "cell_gate" if rescue else "barred_gate", 83, label)
	if rescue: _cell_gate = gate

func _checkpoint(level) -> void:
	var half := CHECKPOINT_WIDTH * 0.5
	var left := CHECKPOINT.x - half
	var right := CHECKPOINT.x + half
	var wall_y := YARD_START - 25.0
	_solid(level, Rect2(36, wall_y, left - 84, 52), "masonry", 98, "RECREATION YARD")
	_solid(level, Rect2(right + 48, wall_y, SIZE.x - right - 84, 52), "masonry", 98, "AUTHORIZED PERSONNEL")
	_solid(level, Rect2(left - 48, wall_y, 48, 52), "jamb", 104)
	_solid(level, Rect2(right, wall_y, 48, 52), "jamb", 104)

func _solid(level, rect: Rect2, visual := "", height := 0.0, caption := "") -> Node2D:
	var wall := {"rect": rect, "open": false, "kind": "prison_" + visual}
	level.walls.append(wall)
	if visual.is_empty(): return null
	return _add_fixture(level, wall, visual, height, caption)

func _add_fixture(level, wall: Dictionary, visual: String, height: float, caption: String) -> Node2D:
	var fixture := FIXTURE.new()
	fixture.setup(wall, visual, height, caption)
	var parent: Node = level.prop_parent if level.prop_parent != null else level
	parent.add_child(fixture)
	level.prop_nodes.append(fixture)
	return fixture

func _draw() -> void:
	_draw_cellblock_floor()
	_draw_yard_floor()
	_draw_wear()

func _draw_cellblock_floor() -> void:
	var passage := Rect2(1420, 517, 360, YARD_START - 517)
	draw_rect(passage, Color("#47675c25"))
	for x in [1422.0, 1776.0]:
		draw_rect(Rect2(x, passage.position.y, 4.0, passage.size.y), Color(PAINT, 0.48))
		draw_rect(Rect2(x + (12 if x < 1500 else -12), passage.position.y, 2.0, passage.size.y), Color(INK, 0.24))
	for at in [Vector2(1600, 726), Vector2(1600, 925), Vector2(1600, 1100)]:
		_chevron(at, PAINT, 12.0)
	for floor_box in [Rect2(553, 860, 536, 184), Rect2(2148, 869, 436, 160)]:
		draw_rect(floor_box, Color("#94a99b1d"))
		draw_rect(floor_box.grow(-6), Color(INK, 0.35), false, 2)
	_stencil(Vector2(853, 708), "COMMON AREA", 15, INK)
	_stencil(Vector2(1600, 585), "CELLBLOCK", 18, INK)
	for at in CELLBLOCK_LIGHTS:
		var tint := Color("#a0e5ce")
		_floor_light(at, Vector2(195, 117), tint, 0.11)
		var strip := Rect2(at + Vector2(-52, -2), Vector2(104, 4))
		draw_rect(strip, Color(tint, 0.36))
		draw_rect(strip.grow(3), Color(0.07, 0.13, 0.13, 0.62), false, 2)
	var threshold := Rect2(CHECKPOINT + Vector2(-140, -34), Vector2(CHECKPOINT_WIDTH, 76))
	draw_rect(threshold, Color("#586467"))
	draw_rect(threshold, Color("#192c32"), false, 3)
	for x in range(int(threshold.position.x + 8), int(threshold.end.x - 14), 17):
		draw_line(Vector2(x, threshold.position.y + 6), Vector2(x + 12, threshold.position.y + 18), PAINT, 3)
		draw_line(Vector2(x, threshold.end.y - 18), Vector2(x + 12, threshold.end.y - 6), PAINT, 3)
	_stencil(CHECKPOINT + Vector2(0, 10), "YARD ACCESS", 14, Color("#eddfb0"))

func _draw_yard_floor() -> void:
	var path := Rect2(1474, YARD_START + 42, 252, SIZE.y - YARD_START - 42)
	draw_rect(path, Color("#66747c42"))
	for x in [path.position.x, path.end.x]:
		for y in range(int(path.position.y) + 12, int(path.end.y) - 25, 66):
			draw_rect(Rect2(x, y, 4, 42), Color(PAINT, 0.53))
	for y in [1438.0, 1670.0, 1948.0]:
		_chevron(Vector2(1600, y), PAINT, 14.0)
	_court(Rect2(432, 1508, 826, 486))
	var lanes := Rect2(2038, 1496, 808, 500)
	draw_rect(lanes, Color("#322f4e70"))
	for i in range(5):
		var track := lanes.grow(-20.0 - i * 39.0)
		var outline := StyleBoxFlat.new()
		outline.bg_color = Color.TRANSPARENT
		outline.border_color = Color("#9c9dac58")
		outline.set_border_width_all(2)
		outline.set_corner_radius_all(ceili(track.size.y * 0.45))
		draw_style_box(outline, track)
	var gym := PULLUP_RIG.merge(WEIGHT_BENCH).grow(18)
	draw_rect(gym, Color("#233941db"))
	draw_rect(gym, Color("#77938e70"), false, 2)
	_stencil(Vector2(2442, 1841), "EXERCISE YARD", 22, Color("#a6a8b7"))
	for pole in _floodlights:
		_floor_light(pole + Vector2(0, 65), Vector2(190, 138), Color("#ffe2a5"), 0.19)
	for at in [Vector2(1380, 1362), Vector2(1820, 1362), Vector2(1360, 1620), Vector2(1840, 1620), Vector2(1400, 2000), Vector2(1800, 2000)]:
		var grate := Rect2(at - Vector2(34, 8), Vector2(68, 16))
		draw_rect(grate, Color("#1d2a33"))
		draw_rect(grate, Color("#505d62"), false, 2)
		for x in range(5, 64, 5):
			draw_line(grate.position + Vector2(x, 3), grate.position + Vector2(x, 13), Color("#667779"), 1)
	draw_rect(Rect2(EXIT - Vector2(123, 34), Vector2(246, 83)), Color("#4a615b"))
	draw_rect(Rect2(EXIT - Vector2(123, 34), Vector2(246, 83)), Color("#91a891"), false, 2)
	_stencil(EXIT + Vector2(0, 38), "SERVICE EXIT", 16, Color("#c4dbc2"))

func _court(rect: Rect2) -> void:
	var center := rect.get_center()
	var faded := Color("#b1bbbd85")
	draw_rect(rect, Color("#3e5f6b84"))
	draw_rect(rect, faded, false, 3)
	draw_line(Vector2(center.x, rect.position.y), Vector2(center.x, rect.end.y), faded, 3)
	draw_arc(center, 78.0, 0.0, TAU, 50, faded, 3, true)
	for side in [-1.0, 1.0]:
		var x: float = center.x + rect.size.x * 0.5 * side
		var key := Rect2(Vector2(x + minf(0, -142.0 * side), center.y - 72.0), Vector2(142, 144))
		draw_rect(key, Color("#7f696955"))
		draw_rect(key, faded, false, 3)
		var angle := PI if side > 0.0 else 0.0
		draw_arc(Vector2(x - side * 45.0, center.y), 187.0, angle - PI * 0.5, angle + PI * 0.5, 32, faded, 3, true)

func _draw_wear() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 673214
	for mark in range(300):
		var at := Vector2(rng.randf_range(48, SIZE.x - 48), rng.randf_range(60, SIZE.y - 42)).floor()
		var dir := Vector2.from_angle(rng.randf_range(-0.35, 0.55)) * rng.randf_range(5, 36)
		var shade := Color(0.09, 0.14, 0.15, rng.randf_range(0.10, 0.24))
		draw_line(at, at + dir, shade, 1.0)
		if in_yard(at) and mark % 3 == 0:
			draw_line(at + dir, at + dir * 1.4 + Vector2(0, 10), shade, 1.0)
			draw_line(at + Vector2(0, 1), at + dir + Vector2(0, 1), Color(0.32, 0.39, 0.43, 0.12), 1.0)

func _floor_light(at: Vector2, radius: Vector2, tint: Color, alpha: float) -> void:
	var points := PackedVector2Array([at])
	var colors := PackedColorArray([Color(tint, alpha)])
	for i in range(40):
		points.append(at + Vector2.from_angle(float(i) / 40.0 * TAU) * radius)
		colors.append(Color(tint, 0))
	for i in range(1, 41):
		var next := i % 40 + 1
		draw_polygon(PackedVector2Array([points[0], points[i], points[next]]), PackedColorArray([colors[0], colors[i], colors[next]]))

func _chevron(at: Vector2, color: Color, scale_factor: float) -> void:
	var v := Vector2(scale_factor, scale_factor * 0.5)
	draw_polyline(PackedVector2Array([at - v, at, at + Vector2(v.x, -v.y)]), Color(color, 0.63), 3.0)

func _stencil(at: Vector2, label: String, point: int, color: Color) -> void:
	var width := FONT.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, point).x
	draw_string(FONT, at + Vector2(-width * 0.5 + 1.0, 1.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, point, Color("#253535"))
	draw_string(FONT, at - Vector2(width * 0.5, 0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, point, color)
