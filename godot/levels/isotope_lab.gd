extends Node2D
## Research annex with fixed circulation and seeded equipment bays.

const SIZE := Vector2(3200, 2200)
const SPAWN := Vector2(800, 1672)
const CONTROL := Vector2(1256, 1410)
const ISOTOPE := Vector2(2448, 720)
const EXIT := Vector2(2608, 1692)
const THEME := {
	"name": "CDC RESEARCH ANNEX", "ambient": Color("#a5bbce"),
	"wall": Color("#506573"), "trim": Color("#93e9e6"), "lamp": Color("#b3fdff"),
	"floor": "isotope_lab", "prop": "",
}
const Fixture = preload("res://levels/isotope_fixture.gd")
const Layout = preload("res://levels/isotope_layout.gd")
const FloorShader = preload("res://levels/isotope_floor.gdshader")
const Surface = preload("res://levels/fixture_surface.gd")
const DARK := Color("#18242d")
const CYAN := Color("#80eee4")
const AMBER := Color("#e8b66c")
const ANALYSIS := Rect2(32, 32, 1120, 1040)
const PREP := Rect2(1152, 32, 640, 1040)
const CONTAINMENT := Rect2(1792, 32, 1376, 1068)
const CORRIDOR := Rect2(32, 1100, 3136, 376)
const SERVICE := Rect2(32, 1504, 3136, 664)
const SUPPLY := Rect2(32, 1504, 520, 664)
const DECON := Rect2(1118, 1296, 276, 208)
const ANALYSIS_DOOR := Rect2(490, 1072, 256, 28)
const PREP_DOOR := Rect2(1354, 1072, 232, 28)
const SUPPLY_DOOR := Rect2(552, 1792, 28, 216)
const GATE := Rect2(2320, 1072, 256, 28)
const DECON_DOOR := Rect2(1146, 1476, 220, 28)
const EGRESS := Rect2(2472, 1476, 272, 28)
const RESEARCH_AISLE := Rect2(32, 1116, 3136, 180)
const SERVICE_AISLE := Rect2(580, 1520, 2588, 285)
const COLD_BANKS := [Rect2(1876, 157, 402, 535), Rect2(2602, 157, 466, 535)]
const PEDESTAL := Rect2(2392, 632, 112, 60)
const CONSOLE := Rect2(1146, 1329, 65, 42)
const INBOUND_ROUTE := [Vector2(930, 1672), Vector2(1256, 1672), Vector2(1256, 1521)]
const ACCESS_ROUTE := [Vector2(1256, 1308), Vector2(1256, 1188), Vector2(2448, 1188), Vector2(2448, 1124)]
const OUTBOUND_ROUTE := [Vector2(2490, 1124), Vector2(2490, 1240), Vector2(2608, 1240), Vector2(2608, 1607)]
const WALLS := [
	Rect2(0, 0, 3200, 32), Rect2(0, 2168, 3200, 32),
	Rect2(0, 32, 32, 2136), Rect2(3168, 32, 32, 2136),
	Rect2(32, 1072, 458, 28), Rect2(746, 1072, 608, 28), Rect2(1586, 1072, 734, 28), Rect2(2576, 1072, 592, 28),
	Rect2(1764, 32, 28, 1040),
	Rect2(1118, 1296, 28, 180), Rect2(1366, 1296, 28, 180),
	Rect2(32, 1476, 1114, 28), Rect2(1366, 1476, 1106, 28), Rect2(2744, 1476, 424, 28),
	Rect2(552, 1504, 28, 288), Rect2(552, 2008, 28, 160),
]

var site_id := "isotope_lab"
var site_size := SIZE
var site_spawn := SPAWN
var site_theme := THEME
var layout_seed := 1
var _walls: Array = []
var _pass_through: Rect2
var _pods: Array[Vector2] = []
var _gate_wall: Dictionary = {}
var _sample: Fixture
var _console: Fixture
var _floor_material := ShaderMaterial.new()
var _scanner: PointLight2D
var _clock := 0.0
var _light := GradientTexture2D.new()

func _ready() -> void:
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0.26))
	ramp.set_color(1, Color(1, 1, 1, 0))
	ramp.add_point(0.5, Color(1, 1, 1, 0.09))
	_light.gradient = ramp
	_light.fill = GradientTexture2D.FILL_RADIAL
	_light.fill_from = Vector2(0.5, 0.5)
	_light.fill_to = Vector2(1.0, 0.5)
	_light.width = 128
	_light.height = 128
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	for point in [Vector2(412, 361), Vector2(846, 749), Vector2(1468, 401), Vector2(1475, 808)]:
		_fixture_light(point, Color("#c6eee8"), 295, 0.36)
	for point in [Vector2(2080, 466), Vector2(2822, 505), ISOTOPE + Vector2(-38, -90), Vector2(2448, 1170), CONTROL]:
		_fixture_light(point, CYAN, 284, 0.40)
	for point in [SPAWN, Vector2(220, 1847), Vector2(1610, 2010), EXIT]:
		_fixture_light(point, AMBER, 266, 0.40)

	_floor_material.shader = FloorShader
	var floor_layer := Node2D.new()
	floor_layer.show_behind_parent = true
	floor_layer.material = _floor_material
	floor_layer.draw.connect(func(): floor_layer.draw_rect(Rect2(Vector2.ZERO, SIZE), Color.WHITE))
	add_child(floor_layer)
	for pair in [["analysis_bounds", ANALYSIS], ["prep_bounds", PREP], ["containment_bounds", CONTAINMENT],
		["corridor_bounds", CORRIDOR], ["service_bounds", SERVICE], ["stores_bounds", SUPPLY], ["decon_bounds", DECON]]:
		var bounds: Rect2 = pair[1]
		_floor_material.set_shader_parameter(pair[0], Vector4(bounds.position.x, bounds.position.y, bounds.end.x, bounds.end.y))
	_floor_material.set_shader_parameter("sample_at", ISOTOPE)
	_floor_material.set_shader_parameter("cargo_exit", EXIT)
	_scanner = _fixture_light(CONTROL, CYAN, 145, 0.22)

func _process(dt: float) -> void:
	_clock += dt
	var sweep := lerpf(DECON.position.y + 14, DECON.end.y - 14, 0.5 + 0.5 * sin(_clock * 1.05))
	var strength := 0.62 if _gate_wall.get("open", false) else 1.0
	_scanner.position.y = sweep
	_scanner.energy = 0.28 * strength
	_floor_material.set_shader_parameter("clock", _clock)
	_floor_material.set_shader_parameter("scanner_y", sweep)
	_floor_material.set_shader_parameter("scanner_intensity", strength)

func furnish(level) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = layout_seed
	var door_y: int = [432, 544, 656][rng.randi_range(0, 2)]
	_pass_through = Rect2(1124, door_y, 28, 216)
	_walls = WALLS.duplicate()
	_walls.append(Rect2(1124, 32, 28, _pass_through.position.y - 32))
	_walls.append(Rect2(1124, _pass_through.end.y, 28, 1072 - _pass_through.end.y))
	for footprint in _walls:
		level.walls.append({"rect": footprint, "open": false})
	for data in Layout.furnish(rng):
		_place(level, data[0], data[1])
		if data[0] == "pod": _pods.append(data[1].get_center())
	_floor_material.set_shader_parameter("pod_sites", PackedVector2Array(_pods))
	_floor_material.set_shader_parameter("sample_online", true)
	_sample = _place(level, "sample", PEDESTAL)
	_console = _place(level, "console", CONSOLE)
	_gate_wall = {"rect": GATE, "open": false}
	level.walls.append(_gate_wall)
	queue_redraw()

func _place(level, kind: String, footprint: Rect2) -> Fixture:
	var fixture := Fixture.new()
	fixture.setup(kind, footprint)
	var layer: Node = level.prop_parent if level.prop_parent != null else level
	layer.add_child(fixture)
	level.prop_nodes.append(fixture)
	level.walls.append({"rect": footprint, "open": false})
	return fixture

func _fixture_light(at: Vector2, color: Color, radius: float, energy: float) -> PointLight2D:
	var light := PointLight2D.new()
	light.texture = LightPool.light_tex()
	light.texture_scale = radius / 128.0
	light.position = at
	light.color = color
	light.energy = energy
	light.height = 90.0
	add_child(light)
	return light

func open_containment(level) -> void:
	if _gate_wall.is_empty() or _gate_wall.open: return
	_gate_wall.open = true
	_floor_material.set_shader_parameter("containment_open", true)
	level.navigation.configure(level.walls, SIZE)
	_console.deactivate()
	queue_redraw()

func take_isotope() -> void:
	_sample.deactivate()
	_floor_material.set_shader_parameter("sample_online", false)
	queue_redraw()

static func zone_label(point: Vector2) -> String:
	if CONTAINMENT.has_point(point): return "Isotope Containment"
	if ANALYSIS.has_point(point): return "Instrumentation"
	if PREP.has_point(point): return "Specimen Prep"
	if DECON.has_point(point): return "Decontamination"
	if SUPPLY.has_point(point): return "Equipment Stores"
	if SERVICE.has_point(point): return "Freight Elevator" if point.x >= 2360.0 else "Service Loading"
	return "Clean Corridor"

func _draw() -> void:
	_draw_floor()
	for footprint in _walls:
		_bulkhead(footprint, CYAN if footprint.position.y < 1476.0 else AMBER)
	for doorway in [ANALYSIS_DOOR, PREP_DOOR, _pass_through, DECON_DOOR]: _threshold(doorway, CYAN)
	for doorway in [EGRESS, SUPPLY_DOOR]: _threshold(doorway, AMBER)
	_draw_containment_entry()
	if _sample != null and _sample.active: _pool(ISOTOPE - Vector2(0, 52), Vector2(400, 300), CYAN)
	_decon_station()
	_draw_exit()

func _draw_floor() -> void:
	_draw_cold_banks()
	_draw_service_yard()
	_draw_instrument_bays()
	for x in [260.0, 578.0, 1470.0, 2020.0, 2470.0, 2960.0]:
		_pool(Vector2(x, 1160), Vector2(410, 245), CYAN)
		_grate(Rect2(x - 46, 1263, 92, 14), Color("#48616c"))
	draw_rect(RESEARCH_AISLE.grow(-4), Color(CYAN, 0.11), false, 2)
	_route(PackedVector2Array(INBOUND_ROUTE), AMBER)
	_route(PackedVector2Array(ACCESS_ROUTE), CYAN)
	_route(PackedVector2Array(OUTBOUND_ROUTE), AMBER)

func _draw_instrument_bays() -> void:
	for at in Layout.INSTRUMENT_BAYS + Layout.PREP_BAYS:
		var bay := Rect2(at - Vector2(138, 224), Vector2(276, 246))
		draw_rect(bay, Color("#29434e31"))
		draw_rect(bay, Color("#79a0973a"), false, 2)
		draw_line(bay.position, Vector2(bay.end.x, bay.position.y), Color("#739d9d6c"), 3)
		draw_line(Vector2(at.x, bay.end.y), Vector2(at.x, bay.end.y + 16), Color("#739d9d6c"), 2)

func _draw_cold_banks() -> void:
	for bay: Rect2 in COLD_BANKS:
		draw_rect(bay, Color("#122f3a29"))
		draw_rect(bay, Color(CYAN, 0.23), false, 2)
		var header := Rect2(bay.position + Vector2(16, 18), Vector2(bay.size.x - 32, 22))
		draw_rect(header, Color("#17343d"))
		draw_line(header.position, Vector2(header.end.x, header.position.y), Color("#649893"), 2)
		_pool(bay.get_center(), Vector2(512, 560), CYAN)
	for at in _pods:
		draw_line(Vector2(at.x - 48, at.y - 20), at, Color("#142e36"), 7)
		draw_line(Vector2(at.x - 48, at.y - 20), at, Color("#44888d"), 2)
		draw_circle(at + Vector2(-42, -16), 3, Color("#6da4a1"))
	for center in [Vector2(2108, 827), Vector2(2795, 853)]:
		var apron := Rect2(center - Vector2(154, 155), Vector2(308, 194))
		draw_rect(apron, Color("#19394055"))
		draw_rect(apron, Color("#647f8171"), false, 2)
	draw_rect(Rect2(2336, 533, 224, 248), Color(CYAN, 0.14), false, 2)

func _draw_service_yard() -> void:
	draw_line(Vector2(584, 1806), Vector2(3152, 1806), Color(AMBER, 0.48), 2)
	var staging := Rect2(683, 1839, 431, 117)
	draw_rect(staging, Color("#504337"))
	draw_rect(staging, Color(AMBER, 0.39), false, 2)
	_hazard(Rect2(staging.position, Vector2(staging.size.x, 11)), AMBER)
	for x in Layout.LOADING_BAYS:
		var stall := Rect2(x, 1996, 245, 151)
		draw_rect(stall, Color(AMBER, 0.18), false, 2)
		_hazard(Rect2(x, 1996, 245, 13), AMBER)
		_grate(Rect2(x + 51, 1971, 104, 12), Color("#675747"))
		_pool(stall.get_center() - Vector2(0, 30), Vector2(282, 250), AMBER)

func _threshold(gap: Rect2, color: Color) -> void:
	draw_rect(gap, Color("#293c42"))
	var horizontal := gap.size.x > gap.size.y
	var post := Vector2(9, gap.size.y) if horizontal else Vector2(gap.size.x, 9)
	var far := Vector2(gap.end.x - post.x, gap.position.y) if horizontal else Vector2(gap.position.x, gap.end.y - post.y)
	draw_rect(Rect2(gap.position, post), Color(color, 0.70))
	draw_rect(Rect2(far, post), Color(color, 0.70))

func _route(points: PackedVector2Array, color: Color) -> void:
	draw_polyline(points, Color(color, 0.22), 8.0)
	draw_polyline(points, Color(color, 0.64), 2.0)
	var end := points[-1]
	var direction := (end - points[-2]).normalized()
	var side := direction.orthogonal()
	draw_colored_polygon(PackedVector2Array([end + direction * 9, end - direction * 9 + side * 9, end - direction * 9 - side * 9]), Color(color, 0.75))

func _pool(center: Vector2, extent: Vector2, color: Color) -> void:
	draw_texture_rect(_light, Rect2(center - extent * 0.5, extent), false, color)

func _grate(r: Rect2, frame: Color) -> void:
	draw_rect(r, Color("#232b30"))
	draw_rect(r, frame, false, 2.0)
	for x in range(int(r.position.x + 6), int(r.end.x - 3), 7):
		draw_line(Vector2(x, r.position.y + 4), Vector2(x, r.end.y - 4), frame, 2.0)

func _bulkhead(r: Rect2, accent: Color) -> void:
	draw_rect(r.grow(3.0), DARK)
	draw_rect(Rect2(r.position + Vector2(6, 8), r.size), Color(0.02, 0.03, 0.04, 0.34))
	draw_texture_rect(Surface.metal(Color("#425b64")), r, false)
	draw_rect(Rect2(r.position, Vector2(r.size.x, 4)), Color("#93a9ad"))
	draw_rect(Rect2(r.position + Vector2(0, r.size.y - 5), Vector2(r.size.x, 5)), Color("#263943"))
	if r.size.x > r.size.y:
		for x in range(int(r.position.x + 16), int(r.end.x - 6), 80):
			draw_rect(Rect2(x, r.get_center().y - 2, 22, 3), Color(accent, 0.68))
			draw_line(Vector2(x - 8, r.position.y + 4), Vector2(x - 8, r.end.y - 6), Color("#344a52"), 2)
	else:
		for y in range(int(r.position.y + 18), int(r.end.y - 8), 80):
			draw_rect(Rect2(r.get_center().x - 2, y, 3, 22), Color(accent, 0.66))

func _draw_containment_entry() -> void:
	var open := bool(_gate_wall.get("open", false))
	var center := GATE.get_center()
	var indicator := CYAN if open else AMBER
	_hazard(Rect2(GATE.position.x, GATE.end.y + 3, GATE.size.x, 13), indicator)
	if open:
		draw_rect(GATE, Color("#172931"))
		draw_rect(GATE.grow(-3.0), Color(CYAN, 0.56), false, 2.0)
		for i in 5:
			var x := GATE.position.x + 30 + i * 39
			draw_line(Vector2(x, GATE.position.y + 4), Vector2(x, GATE.end.y - 4), Color("#405a5d"), 2.0)
	else:
		_bulkhead(GATE, AMBER)
		draw_rect(Rect2(center.x - 26, center.y - 10, 52, 20), DARK)
		draw_rect(Rect2(center.x - 15, center.y - 4, 30, 8), AMBER)

func _hazard(r: Rect2, color: Color) -> void:
	draw_rect(r, DARK)
	for x in range(int(r.position.x + 6), int(r.end.x - 21), 25):
		draw_colored_polygon(PackedVector2Array([
			Vector2(x, r.end.y), Vector2(x + 7, r.end.y),
			Vector2(x + 20, r.position.y), Vector2(x + 13, r.position.y),
		]), Color(color, 0.76))

func _decon_station() -> void:
	draw_rect(DECON, Color(CYAN, 0.11))
	draw_rect(DECON, Color(CYAN, 0.39), false, 2.0)
	for y in range(int(DECON.position.y + 12), int(DECON.end.y), 20):
		draw_line(Vector2(DECON.position.x + 6, y), Vector2(DECON.end.x - 6, y), Color(CYAN, 0.16), 1.0)
	for x in [DECON.position.x, DECON.end.x]:
		var beam := Vector2(x, CONTROL.y)
		_pool(beam, Vector2(160, 144), CYAN)
		draw_rect(Rect2(beam - Vector2(5, 41), Vector2(10, 82)), DARK)
		draw_rect(Rect2(beam - Vector2(2, 36), Vector2(4, 72)), CYAN)

func _draw_exit() -> void:
	var pad := Rect2(EXIT - Vector2(116, 76), Vector2(232, 152))
	draw_rect(pad, Color("#5b4a3a"))
	draw_rect(pad, Color("#9b774d"), false, 2.0)
	draw_rect(pad.grow(-12), Color(AMBER, 0.20), false, 1.0)
	_hazard(Rect2(pad.position.x, pad.end.y - 16, pad.size.x, 16), AMBER)
	_grate(Rect2(EXIT + Vector2(-54, 37), Vector2(108, 12)), Color("#92724f"))
	for side in [-1.0, 1.0]:
		var point := EXIT + Vector2(100 * side, -59)
		_pool(point, Vector2(174, 120), AMBER)
		draw_rect(Rect2(point - Vector2(8, 4), Vector2(16, 8)), AMBER)
