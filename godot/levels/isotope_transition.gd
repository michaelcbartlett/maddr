extends Node2D
## The public arrival hall and the heavy freight platform at opposite ends of the annex.

const Surface = preload("res://levels/fixture_surface.gd")
const LabFixture = preload("res://levels/isotope_fixture.gd")
const LobbyFurniture = preload("res://levels/bank_hall.gd")
const FONT = preload("res://ui/fonts/JetBrainsMono-Bold.ttf")
const LIGHT_PROJECTION = preload("res://levels/isotope_transition_light.gdshader")
const LOBBY_SIZE := Vector2(3200, 2200)
const LIFT_SIZE := Vector2(2464, 1792)
const LIFT_EDGE := 104.0
const RECEPTION := Rect2(1360, 1110, 480, 90)
const LOBBY_DIVIDERS := [Rect2(32, 398, 1392, 36), Rect2(1776, 398, 1392, 36)]
const WAITING_AREAS := [Rect2(148, 695, 720, 1420), Rect2(2332, 695, 720, 1420)]
const CYAN := Color("#7ce0e2")
const AMBER := Color("#efbc69")
const INK := Color("#17232b")

var site_id: String
var site_size: Vector2
var site_spawn: Vector2
var site_theme: Dictionary
var boss_entry := Vector2(1232, 570)
var _lift: bool
var _projection: ShaderMaterial
var _shaft_lamps: Array[PointLight2D] = []
var _light_clock := 0.0

class Reception extends Node2D:
	func glows() -> Array:
		var lit := []
		for x: float in [-159.0, 159.0]:
			lit.append({"pos": global_position + Vector2(x, -119), "col": CYAN, "e": 0.16, "r": 78.0, "glow": 8.0})
		return lit

func _init(is_lift := false) -> void:
	_lift = is_lift
	site_id = "isotope_elevator" if _lift else "isotope_lobby"
	site_size = LIFT_SIZE if _lift else LOBBY_SIZE
	site_spawn = Vector2(1232, 1232) if _lift else Vector2(1600, 1320)
	site_theme = {
		"name": "FREIGHT ELEVATOR" if _lift else "RESEARCH ANNEX LOBBY",
		"ambient": Color("#939eb5") if _lift else Color("#bbcddc"),
		"wall": Color("#35404c"), "trim": AMBER if _lift else CYAN,
		"lamp": Color("#e8c797") if _lift else Color("#d7eeff"),
		"floor": "freight_deck" if _lift else "lobby_terrazzo", "prop": "",
	}

func _ready() -> void:
	_build_light_projection()
	if _lift:
		for at in [Vector2(390, 306), Vector2(2074, 306), Vector2(390, 1458), Vector2(2074, 1458)]:
			_lamp(at, AMBER, 346, 0.43)
		_lamp(boss_entry + Vector2(-42, -60), Color("#ffe3c2"), 262, 0.48)
		_lamp(Vector2(1232, 909), Color("#b5d6ef"), 660, 0.31)
		_shaft_lamps.append(_lamp(Vector2(264, 438), Color("#ffd68e"), 578, 0.0))
		_shaft_lamps.append(_lamp(Vector2(2200, 780), Color("#88cce9"), 568, 0.0))
	else:
		for at in [Vector2(547, 978), Vector2(2653, 978), Vector2(547, 1665), Vector2(2653, 1665)]:
			_lamp(at, Color("#ffd5a3"), 303, 0.42)
		_lamp(Vector2(1600, 1178), Color("#c1efff"), 512, 0.37)
		_lamp(Vector2(1600, 1550), Color("#a5d5f7"), 472, 0.31)

func _build_light_projection() -> void:
	_projection = ShaderMaterial.new()
	_projection.shader = LIGHT_PROJECTION
	_projection.set_shader_parameter("world_size", site_size)
	_projection.set_shader_parameter("freight", _lift)
	var layer := ColorRect.new()
	layer.size = site_size
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.material = _projection
	add_child(layer)

func _process(dt: float) -> void:
	_light_clock += dt
	_projection.set_shader_parameter("clock", _light_clock)
	for i in _shaft_lamps.size():
		var lamp := _shaft_lamps[i]
		lamp.position.y = fposmod(_light_clock * (228.0 if i == 0 else 174.0) + 432.0 + i * 510.0, site_size.y)
		var edge := minf(lamp.position.y, site_size.y - lamp.position.y)
		lamp.energy = smoothstep(0.0, 228.0, edge) * 0.39

func furnish(level) -> void:
	var edge := LIFT_EDGE if _lift else 32.0
	for rect in [Rect2(0, 0, site_size.x, edge), Rect2(0, site_size.y - edge, site_size.x, edge),
		Rect2(0, edge, edge, site_size.y - 2.0 * edge), Rect2(site_size.x - edge, edge, edge, site_size.y - 2.0 * edge)]:
		_solid(level, rect)
	if _lift:
		_furnish_lift(level)
	else:
		_furnish_lobby(level)

func _furnish_lobby(level) -> void:
	for rect in LOBBY_DIVIDERS:
		_solid(level, rect)
	_solid(level, RECEPTION)
	var desk := Reception.new()
	desk.position = Vector2(RECEPTION.get_center().x, RECEPTION.end.y)
	desk.draw.connect(_draw_reception.bind(desk))
	_actor_layer(level).add_child(desk)
	level.prop_nodes.append(desk)
	for x: float in [390.0, 690.0, 2510.0, 2810.0]:
		for y: float in [908.0, 1530.0, 1982.0]:
			LobbyFurniture.place(level, LobbyFurniture.record("couch", Vector2(x, y)))
		for y: float in [1042.0, 1667.0, 2112.0]:
			LobbyFurniture.place(level, LobbyFurniture.record("coffee_table", Vector2(x, y)))
	for x: float in [1004.0, 2196.0]:
		LobbyFurniture.place(level, LobbyFurniture.record("column", Vector2(x, 754)))
		LobbyFurniture.place(level, LobbyFurniture.record("column", Vector2(x, 1620)))
	for x: float in [1195.0, 2005.0]:
		_fixture(level, "console", Rect2(x - 38, 1282, 76, 51))
	for x: float in [108.0, 3092.0]:
		LobbyFurniture.place(level, LobbyFurniture.record("water_cooler", Vector2(x, 1248)))
	for x: float in [692.0, 1144.0, 2056.0, 2508.0]:
		_fixture(level, "cabinet", Rect2(x - 46, 495, 92, 48))

func _furnish_lift(level) -> void:
	for x: float in [252.0, 2042.0]:
		for y: float in [309.0, 1394.0]:
			_fixture(level, "crate", Rect2(x, y, 170, 104))
			_fixture(level, "crate", Rect2(x + 206, y + 16, 126, 84))
	for x: float in [188.0, 2184.0]:
		for y: float in [684.0, 1000.0]:
			_fixture(level, "cabinet", Rect2(x, y, 92, 52))
	for rect in [Rect2(744, 632, 143, 88), Rect2(1575, 704, 143, 88), Rect2(675, 1050, 170, 66), Rect2(1619, 1148, 170, 66)]:
		_fixture(level, "crate", rect)
	_fixture(level, "console", Rect2(2057, 1118, 76, 51))

func _actor_layer(level) -> Node:
	return level.prop_parent if level.prop_parent != null else self

func _solid(level, rect: Rect2) -> void:
	level.walls.append({"rect": rect, "open": false})

func _fixture(level, kind: String, rect: Rect2) -> void:
	_solid(level, rect)
	var fixture := LabFixture.new()
	fixture.setup(kind, rect)
	_actor_layer(level).add_child(fixture)
	level.prop_nodes.append(fixture)

func _lamp(at: Vector2, tint: Color, radius: float, energy: float) -> PointLight2D:
	var light := PointLight2D.new()
	light.texture = LightPool.light_tex()
	light.texture_scale = radius / 128.0
	light.position = at
	light.color = tint
	light.energy = energy
	light.height = 96.0
	add_child(light)
	return light

func _draw() -> void:
	if _lift:
		_draw_lift()
	else:
		_draw_lobby()

func _draw_lobby() -> void:
	var floor_area := Rect2(Vector2.ZERO, LOBBY_SIZE)
	draw_texture_rect(Surface.concrete(Color("#4a626b")), floor_area, true)
	for y in range(64, int(LOBBY_SIZE.y), 128):
		draw_line(Vector2(32, y), Vector2(3168, y), Color("#435456"), 2)
		for x in range(64 + 64 * (int(y / 128.0) % 2), 3168, 128):
			draw_line(Vector2(x, y), Vector2(x, y + 128), Color("#47595c"), 1)
	for area in WAITING_AREAS:
		draw_texture_rect(Surface.concrete(Color("#394858")), area, true)
		draw_rect(area.grow(-14), Color("#758582"), false, 2)
	for x: float in [1160.0, 2040.0]:
		draw_rect(Rect2(x - 3, 560, 6, 1570), Color("#3d7275"))
		draw_rect(Rect2(x - 1, 560, 2, 1570), Color("#9bbeb8"))
	var approach := Vector2(1600, 1510)
	draw_circle(approach, 104.0, Color("#466369"), false, 4.0, true)
	draw_circle(approach, 96.0, Color("#8ba3a1"), false, 2.0, true)
	_arrow(approach, Color("#d3e6dd"), 43.0)
	for rect in LOBBY_DIVIDERS:
		_wall_face(rect, Color("#485e68"), CYAN)
	_threshold(Rect2(1424, 398, 352, 36), CYAN)
	draw_texture_rect(Surface.metal(Color("#26343c")), Rect2(0, 0, LOBBY_SIZE.x, 34), false)
	draw_texture_rect(Surface.metal(Color("#364b54")), Rect2(0, LOBBY_SIZE.y - 32, LOBBY_SIZE.x, 32), false)

func _draw_reception(desk: Node2D) -> void:
	var front := Rect2(-240, -80, 480, 77)
	var countertop := Rect2(-249, -123, 498, 57)
	desk.draw_ellipse(Vector2(0, -29), 254.0, 47.0, Color(0.02, 0.03, 0.038, 0.46))
	desk.draw_texture_rect(Surface.metal(Color("#354e59")), front, false)
	for x: float in [-231.0, 0.0, 231.0]:
		desk.draw_texture_rect(Surface.metal(Color("#6b7c82")), Rect2(x - 6, -71, 12, 64), false)
	desk.draw_texture_rect(Surface.metal(Color("#b5c6c8")), countertop, false)
	desk.draw_texture_rect(Surface.metal(Color("#7e959d")), Rect2(-249, -75, 498, 11), false)
	for x: float in [-159.0, 159.0]:
		var monitor := Rect2(x - 35, -145, 70, 46)
		desk.draw_texture_rect(Surface.metal(Color("#3a4b54")), monitor, false)
		desk.draw_rect(monitor.grow(-8), Color("#1d3e49"))
		for y in [-131, -123, -115]:
			desk.draw_line(Vector2(x - 20, y), Vector2(x + 13, y), CYAN, 2)
		desk.draw_texture_rect(Surface.metal(Color("#546b73")), Rect2(x - 30, -95, 60, 11), false)
	var label := "RECEPTION"
	var width := FONT.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 25).x
	desk.draw_string(FONT, Vector2(-width * 0.5, -24), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 25, Color("#cfedef"))

func _draw_lift() -> void:
	var floor_area := Rect2(Vector2.ZERO, LIFT_SIZE)
	draw_rect(floor_area, Color("#111923"))
	var deck := floor_area.grow(-LIFT_EDGE)
	draw_texture_rect(Surface.concrete(Color("#394957")), deck, true)
	for y in range(144, int(deck.end.y), 128):
		draw_line(Vector2(deck.position.x, y), Vector2(deck.end.x, y), Color("#293940"), 2)
		for x in range(144, int(deck.end.x), 128):
			draw_circle(Vector2(x, y + 6), 2, Color("#859095"))
	for x: float in [766.0, 1698.0]:
		var track := Rect2(x - 15, 178, 30, 1436)
		draw_texture_rect(Surface.metal(Color("#354a54")), track, false)
		draw_line(Vector2(x, 190), Vector2(x, 1590), Color(AMBER, 0.58), 3)
		for y in range(214, 1614, 112):
			draw_rect(Rect2(x - 11, y, 22, 5), Color("#88989b"))
		for y: float in [840.0, 1267.0]:
			var grate := Rect2(x - 74, y, 148, 39)
			draw_texture_rect(Surface.metal(Color("#67777d")), grate, false)
			for rib in range(-61, 62, 11):
				draw_rect(Rect2(x + rib, y + 8, 5, 23), Color("#28373f"))
	for x: float in [190.0, 1998.0]:
		for y: float in [212.0, 1311.0]:
			_draw_pallet_bay(Rect2(x, y, 276, 206))
	var center := Vector2(1232, 883)
	draw_rect(Rect2(center - Vector2(420, 292), Vector2(840, 584)), Color("#8a9b9f"), false, 3)
	for side: float in [-1.0, 1.0]:
		for x_side: float in [-1.0, 1.0]:
			var corner := center + Vector2(x_side * 420.0, side * 292.0)
			draw_line(corner, corner - Vector2(x_side * 57, 0), Color("#c1cbc8"), 6)
			draw_line(corner, corner - Vector2(0, side * 57), Color("#c1cbc8"), 6)
	for x: float in [105.0, 2359.0]:
		var rail := Rect2(x - 18, 0, 36, LIFT_SIZE.y)
		draw_texture_rect(Surface.metal(Color("#34454f")), rail, false)
		for y in range(130, int(LIFT_SIZE.y), 145):
			draw_rect(Rect2(x - 14, y, 28, 5), Color("#6a7d81"))
	for y: float in [77.0, 1659.0]:
		var lip := Rect2(104, y, 2256, 52)
		_wall_face(lip, Color("#43515b"), AMBER)
		var hatch := Rect2(909, y - 35, 646, 76)
		_wall_face(hatch, Color("#63747d"), AMBER)
		draw_line(Vector2(1232, hatch.position.y + 4), Vector2(1232, hatch.end.y - 4), INK, 4)

func _draw_pallet_bay(rect: Rect2) -> void:
	draw_rect(rect, Color("#35434c"))
	draw_rect(rect, Color(AMBER, 0.73), false, 2)
	for x in range(int(rect.position.x) + 14, int(rect.end.x) - 12, 25):
		draw_line(Vector2(x, rect.position.y + 7), Vector2(x - 13, rect.position.y + 19), Color(AMBER, 0.75), 3)

func _wall_face(rect: Rect2, tint: Color, accent: Color) -> void:
	draw_rect(rect.grow(4), INK)
	draw_texture_rect(Surface.metal(tint), rect, false)
	for x in range(int(rect.position.x) + 18, int(rect.end.x) - 8, 94):
		draw_rect(Rect2(x, rect.end.y - 12, 28, 4), Color(accent, 0.74))

func _threshold(rect: Rect2, accent: Color) -> void:
	draw_rect(rect, Color("#3e5b63"))
	for y in [rect.position.y + 5, rect.end.y - 5]:
		draw_line(Vector2(rect.position.x, y), Vector2(rect.end.x, y), Color(accent, 0.62), 2)

func _arrow(center: Vector2, color: Color, width: float) -> void:
	var u := width * 0.5
	draw_polyline(PackedVector2Array([center + Vector2(-u, 4), center + Vector2(0, -u), center + Vector2(u, 4)]), color, 5.0, true)
	draw_line(center + Vector2(0, -u + 2), center + Vector2(0, u), color, 5.0, true)

