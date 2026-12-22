extends Node2D
## The rooftop, police HQ and spy HQ heists: rooms, one locked room, and a reach-take-escape objective.
## Same 3200x2200 footprint as the street. Every room except the locked one has at least two ways out.
const Prop = preload("res://levels/scenery_prop.gd")
const FloorShader = preload("res://levels/finale_floor.gdshader")
const Surface = preload("res://levels/fixture_surface.gd")
const SIZE := Vector2(3200, 2200)
const EDGE := [Rect2(0, 0, 3200, 32), Rect2(0, 2168, 3200, 32), Rect2(0, 32, 32, 2136), Rect2(3168, 32, 32, 2136)]
const JITTER := 16   # seeded furniture shift; doors and lanes have more spare room than this
const SITES := {
	"rooftop": {
		"floor": "gravel", "style": 0, "ambient": Color("#8492b4"), "wall": Color("#525e6d"), "accent": Color("#ffb66c"), "color": Color("#ffc27d"),
		"spawn": Vector2(560, 1500), "control": Vector2(380, 462), "target": Vector2(1600, 402), "exit": Vector2(2680, 1236),
		"rooms": [["SERVICE ROOF", Rect2(32, 32, 968, 2136), Color("#3d4655")], ["PENTHOUSE TERRACE", Rect2(1140, 32, 920, 668), Color("#564c48")],
			["MACHINE DECK", Rect2(1140, 728, 920, 1440), Color("#414b58")], ["HELIPAD", Rect2(2200, 32, 968, 2136), Color("#394352")]],
		"walls": [Rect2(1140, 700, 340, 28), Rect2(1720, 700, 340, 28)],
		"voids": [Rect2(1000, 32, 140, 868), Rect2(1000, 1120, 140, 520), Rect2(1000, 1860, 140, 308),
			Rect2(2060, 32, 140, 868), Rect2(2060, 1120, 140, 520), Rect2(2060, 1860, 140, 308)],
		"gate": Rect2(1480, 700, 240, 28), "doors": [],
		"text": ["Cut the terrace alarm", "Take the strongbox", "Carry the strongbox to the helicopter", "Strongbox secured", "Lockdown · strongbox left behind"],
		"calls": ["TERRACE OPEN", "STRONGBOX TAKEN"],
		"item": ["strongbox", Vector2(1600, 346)], "console": ["spy_console", Vector2(380, 408)],
		"props": [["stairwell", 760, 480], ["water_tower", 250, 900], ["ducts", 700, 860], ["skylight", 300, 1240], ["skylight", 760, 1980], ["ducts", 270, 1930], ["ducts", 780, 1240],
			["skylight", 1290, 420], ["skylight", 1910, 420],
			["ducts", 1330, 1010], ["water_tower", 1880, 1090], ["skylight", 1380, 1450], ["skylight", 1830, 1530], ["ducts", 1600, 1880], ["ducts", 1900, 2060], ["ducts", 1300, 2080],
			["helicopter", 2680, 1130], ["stairwell", 2960, 480], ["water_tower", 2420, 460], ["ducts", 2720, 760], ["skylight", 2460, 1960], ["ducts", 2960, 1740], ["skylight", 2920, 2070]]},
	"police": {
		"floor": "tile", "style": 1, "ambient": Color("#ccd3dc"), "wall": Color("#50617c"), "accent": Color("#8db4ff"), "color": Color("#8db4ff"),
		"spawn": Vector2(1600, 1960), "control": Vector2(1600, 580), "target": Vector2(2640, 420), "exit": Vector2(2640, 1960),
		"rooms": [["HOLDING CELLS", Rect2(32, 32, 1068, 868), Color("#5f6a70")], ["INCIDENT ROOM", Rect2(1128, 32, 944, 868), Color("#5c6b86")], ["EVIDENCE ROOM", Rect2(2100, 32, 1068, 868), Color("#6b6557")],
			["BULLPEN", Rect2(32, 928, 3136, 632), Color("#66758e")], ["LOCKER ROOM", Rect2(32, 1588, 868, 580), Color("#56707a")], ["RECEPTION", Rect2(928, 1588, 1172, 580), Color("#707d90")], ["MOTOR POOL", Rect2(2128, 1588, 1040, 580), Color("#474d57")]],
		"walls": [Rect2(32, 900, 448, 28), Rect2(720, 900, 760, 28), Rect2(1720, 900, 800, 28), Rect2(2760, 900, 408, 28),
			Rect2(1100, 32, 28, 348), Rect2(1100, 600, 28, 300), Rect2(2072, 32, 28, 868),
			Rect2(32, 1560, 328, 28), Rect2(600, 1560, 780, 28), Rect2(1820, 1560, 700, 28), Rect2(2760, 1560, 408, 28),
			Rect2(900, 1588, 28, 212), Rect2(900, 2020, 28, 148), Rect2(2100, 1588, 28, 212), Rect2(2100, 2020, 28, 148)],
		"voids": [], "gate": Rect2(2520, 900, 240, 28),
		"doors": [Rect2(480, 900, 240, 28), Rect2(1480, 900, 240, 28), Rect2(1100, 380, 28, 220), Rect2(360, 1560, 240, 28), Rect2(1380, 1560, 440, 28), Rect2(2520, 1560, 240, 28), Rect2(900, 1800, 28, 220), Rect2(2100, 1800, 28, 220)],
		"text": ["Reach the duty computer", "Take the evidence crate", "Carry the evidence to the motor pool", "Evidence secured", "Lockdown · evidence left behind"],
		"calls": ["EVIDENCE ROOM UNLOCKED", "EVIDENCE TAKEN"],
		"item": ["strongbox", Vector2(2640, 364)], "console": ["detective_desk", Vector2(1600, 524)],
		"props": [["cell", 200, 250], ["cell", 510, 250], ["cell", 820, 250], ["cell", 200, 640], ["lockers", 960, 800],
			["filing", 1210, 200], ["filing", 1990, 200], ["filing", 1350, 200], ["evidence_shelf", 1640, 200], ["detective_desk", 1270, 800], ["detective_desk", 1950, 800], ["detective_desk", 1950, 480],
			["evidence_shelf", 2270, 260], ["evidence_shelf", 2270, 520], ["evidence_shelf", 2270, 780], ["evidence_shelf", 3010, 260], ["evidence_shelf", 3010, 520], ["evidence_shelf", 3010, 780],
			["detective_desk", 330, 1220], ["detective_desk", 330, 1440], ["detective_desk", 860, 1220], ["detective_desk", 860, 1440], ["detective_desk", 1200, 1220], ["detective_desk", 1200, 1440],
			["detective_desk", 2000, 1220], ["detective_desk", 2000, 1440], ["detective_desk", 2340, 1220], ["detective_desk", 2340, 1440], ["detective_desk", 2900, 1220], ["detective_desk", 2900, 1440],
			["filing", 1030, 1010], ["filing", 2180, 1010],
			["lockers", 170, 1680], ["lockers", 170, 1900], ["lockers", 690, 1690], ["lockers", 420, 2110], ["lockers", 690, 2110],
			["reception", 1180, 1800], ["reception", 1930, 1800], ["filing", 1010, 2120], ["filing", 2030, 2120]],
		"cars": [["police-sedan", "left", Vector2(2330, 1700)], ["police-sedan", "left", Vector2(2990, 1700)], ["police-sedan", "right", Vector2(2330, 2090)], ["cargo-van", "right", Vector2(3000, 2080)]]},
	"spyhq": {
		"floor": "grid", "style": 2, "ambient": Color("#a3b1c8"), "wall": Color("#35465c"), "accent": Color("#62e8e3"), "color": Color("#7deee8"),
		"spawn": Vector2(1600, 1950), "control": Vector2(700, 1396), "target": Vector2(1600, 424), "exit": Vector2(2700, 1960),
		"rooms": [["SERVER HALL", Rect2(32, 32, 1140, 968), Color("#202f40")], ["CORE VAULT", Rect2(1200, 32, 800, 728), Color("#352f52")], ["ANTECHAMBER", Rect2(1200, 788, 800, 240), Color("#2a3a4e")], ["GADGET LAB", Rect2(2028, 32, 1140, 968), Color("#2c3d4b")],
			["OPERATIONS", Rect2(32, 1028, 3136, 652), Color("#26384c")], ["BRIEFING", Rect2(32, 1708, 968, 460), Color("#303a52")], ["ENTRY", Rect2(1028, 1708, 1172, 460), Color("#2a3a4c")], ["EXTRACTION LIFT", Rect2(2228, 1708, 940, 460), Color("#34404a")]],
		"walls": [Rect2(1172, 32, 28, 788), Rect2(2000, 32, 28, 788), Rect2(1200, 760, 280, 28), Rect2(1720, 760, 280, 28),
			Rect2(32, 1000, 448, 28), Rect2(720, 1000, 480, 28), Rect2(2000, 1000, 480, 28), Rect2(2720, 1000, 448, 28),
			Rect2(32, 1680, 348, 28), Rect2(620, 1680, 820, 28), Rect2(1760, 1680, 820, 28), Rect2(2820, 1680, 348, 28),
			Rect2(1000, 1708, 28, 132), Rect2(1000, 2040, 28, 128), Rect2(2200, 1708, 28, 132), Rect2(2200, 2040, 28, 128)],
		"voids": [], "gate": Rect2(1480, 760, 240, 28),
		"doors": [Rect2(1172, 820, 28, 180), Rect2(2000, 820, 28, 180), Rect2(480, 1000, 240, 28), Rect2(2480, 1000, 240, 28), Rect2(380, 1680, 240, 28), Rect2(1440, 1680, 320, 28), Rect2(2580, 1680, 240, 28), Rect2(1000, 1840, 28, 200), Rect2(2200, 1840, 28, 200)],
		"text": ["Shut down the vault lasers", "Take the data core", "Carry the data core to the lift", "Data core secured", "Lockdown · data core left behind"],
		"calls": ["LASERS DOWN", "DATA CORE TAKEN"], "lasers": true,
		"item": ["data_core", Vector2(1600, 366)], "console": ["spy_console", Vector2(700, 1340)],
		"props": [["server_rack", 180, 300], ["server_rack", 400, 300], ["server_rack", 800, 300], ["server_rack", 1020, 300], ["server_rack", 180, 560], ["server_rack", 400, 560], ["server_rack", 800, 560], ["server_rack", 1020, 560], ["server_rack", 180, 820], ["server_rack", 840, 820],
			["server_rack", 1310, 280], ["server_rack", 1890, 280], ["gadget_case", 1330, 600], ["gadget_case", 1870, 600],
			["gadget_case", 2220, 280], ["gadget_case", 2500, 280], ["gadget_case", 2960, 280], ["spy_console", 2280, 560], ["holo_table", 2840, 600], ["gadget_case", 2230, 820], ["gadget_case", 2980, 840],
			["holo_table", 1600, 1400], ["spy_console", 1130, 1340], ["spy_console", 2070, 1340], ["spy_console", 2500, 1340], ["server_rack", 2960, 1420], ["server_rack", 300, 1420],
			["holo_table", 420, 1980], ["gadget_case", 780, 1810], ["spy_console", 780, 2120], ["gadget_case", 1200, 1830], ["gadget_case", 2000, 1830], ["server_rack", 2350, 1840], ["server_rack", 3050, 1840]]},
}

var site_id: String
var site_size := SIZE
var site_spawn: Vector2
var site_theme: Dictionary
var data: Dictionary
var layout_seed := 1
var item: Node2D
var _gate := {}
var _floor_material := ShaderMaterial.new()
var _clock := 0.0

func _init(id: String, title: String, seed_value: int) -> void:
	site_id = id; data = SITES[id]; site_spawn = data.spawn; layout_seed = seed_value
	site_theme = {"name": title, "ambient": data.ambient, "wall": data.wall, "trim": data.accent, "lamp": Color("#eaf2ff"), "floor": data.floor, "prop": ""}

func _ready() -> void:
	_floor_material.shader = FloorShader
	_floor_material.set_shader_parameter("style", data.style)
	var bounds := PackedVector4Array(); var tints := PackedVector3Array()
	for i in 8:
		var room: Rect2 = data.rooms[i][1] if i < data.rooms.size() else Rect2(-9, -9, 1, 1)
		var tint: Color = data.rooms[i][2] if i < data.rooms.size() else Color.BLACK
		bounds.append(Vector4(room.position.x, room.position.y, room.end.x, room.end.y)); tints.append(Vector3(tint.r, tint.g, tint.b))
	_floor_material.set_shader_parameter("rooms", bounds); _floor_material.set_shader_parameter("tints", tints)
	var floor_layer := Node2D.new(); floor_layer.show_behind_parent = true; floor_layer.material = _floor_material
	floor_layer.draw.connect(func(): floor_layer.draw_rect(Rect2(Vector2.ZERO, SIZE), Color.WHITE))
	add_child(floor_layer)

func _process(dt: float) -> void:
	_clock += dt
	if data.has("lasers") and not _gate.get("open", true): queue_redraw()

func furnish(level) -> void:
	for wall in EDGE + data.walls + data.voids: level.walls.append({"rect": wall, "open": false})
	var rng := RandomNumberGenerator.new(); rng.seed = layout_seed
	for row in data.props:
		Prop.place(level, row[0], Vector2(row[1], row[2]) + (Vector2(rng.randi_range(-JITTER, JITTER), rng.randi_range(-JITTER, JITTER)) if row[0] != "helicopter" else Vector2.ZERO))
	for car in data.get("cars", []):
		var body: Vector2 = level.ParkedVehicle.footprint(car[0], car[1])
		level.place_vehicle({"vehicle_id": car[0], "view": car[1], "rect": Rect2(car[2] - body / 2.0, body), "siren_phase": 0.0})
	Prop.place(level, data.console[0], data.console[1])
	item = Prop.place(level, data.item[0], data.item[1])
	_gate = {"rect": data.gate, "open": false}; level.walls.append(_gate)
	queue_redraw()

func gate_open() -> bool: return _gate.get("open", false)

## The room behind the closed gate; nothing may spawn or land in there.
func locked_room() -> Rect2:
	if gate_open(): return Rect2()
	for room in data.rooms:
		if (room[1] as Rect2).has_point(data.target): return room[1]
	return Rect2()

func open_gate(level) -> void:
	if _gate.is_empty() or _gate.open: return
	_gate.open = true
	level.navigation.configure(level.walls, SIZE); queue_redraw()

func take_item(level) -> void:
	item.deactivate()
	for wall in level.walls:
		if wall.rect == Prop.footprint(data.item[0], data.item[1]): wall.open = true
	level.navigation.configure(level.walls, SIZE)

func zone_label(point: Vector2) -> String:
	for room in data.rooms:
		if (room[1] as Rect2).grow(15).has_point(point): return room[0]
	return "SKY BRIDGE" if site_id == "rooftop" else site_theme.name

func _draw() -> void:
	for void_rect in data.voids: _draw_void(void_rect)
	if site_id == "rooftop": _draw_helipad(); _draw_bridges()
	for door in data.doors: _draw_threshold(door)
	_draw_exit()
	for wall in EDGE + data.walls: _draw_wall(wall)
	_draw_gate()

func _draw_wall(r: Rect2) -> void:
	var base: Color = data.wall
	draw_rect(Rect2(r.position + Vector2(6, 9), r.size), Color(0.02, 0.03, 0.04, 0.32))
	draw_rect(r.grow(3), base.darkened(0.72))
	draw_texture_rect(Surface.metal(base), r, false)
	draw_rect(Rect2(r.position, Vector2(r.size.x, 4)), base.lightened(0.42))
	draw_rect(Rect2(r.position.x, r.end.y - 6, r.size.x, 6), base.darkened(0.45))
	var long: bool = r.size.x > r.size.y
	var from := (r.position.x if long else r.position.y) + 18.0
	while from < (r.end.x if long else r.end.y) - 26.0:
		draw_rect(Rect2(from, r.get_center().y - 2, 22, 3) if long else Rect2(r.get_center().x - 2, from, 3, 22), Color(data.accent, 0.55))
		from += 96.0

## The drop between two roofs: the lit windows of the block below, sinking into the dark.
func _draw_void(r: Rect2) -> void:
	draw_rect(r, Color("#070b13"))
	var row := 0
	for y in range(int(r.position.y) + 26, int(r.end.y) - 30, 46):
		for column in 3:
			var lit := posmod(int(r.position.x) * 3 + row * 7 + column * 5, 11)
			var tint := Color("#c99a55") if lit < 3 else Color("#1a2638")
			draw_rect(Rect2(r.position.x + 24 + column * 34, y, 18, 24), Color(tint, 0.34 if lit < 3 else 0.9))
		row += 1
	for side in [r.position.x, r.end.x - 12.0]:   # raised parapets either side
		draw_rect(Rect2(side, r.position.y, 12, r.size.y), data.wall)
		draw_rect(Rect2(side, r.position.y, 3, r.size.y), (data.wall as Color).lightened(0.35))
	for y in [r.position.y, r.end.y - 10.0]: draw_rect(Rect2(r.position.x, y, r.size.x, 10), (data.wall as Color).darkened(0.15))

func _draw_bridges() -> void:
	for x in [1000, 2060]:
		for y in [900, 1640]:
			var deck := Rect2(x - 14, y, 168, 220)
			draw_rect(deck, Color("#3c4653"))
			for i in range(0, 168, 14): draw_line(Vector2(deck.position.x + i, y), Vector2(deck.position.x + i, y + 220), Color("#2b333e"), 2)
			for rail in [y, y + 214]: draw_rect(Rect2(deck.position.x, rail, 168, 6), Color("#d79c4e"))

func _draw_helipad() -> void:
	var at := Vector2(2680, 1110)
	draw_circle(at, 236, Color("#2d3644")); draw_arc(at, 228, 0, TAU, 72, Color("#c9d2da", 0.75), 7); draw_arc(at, 200, 0, TAU, 72, Color(data.accent, 0.55), 3)
	for bar in [Rect2(-74, -84, 22, 168), Rect2(52, -84, 22, 168), Rect2(-52, -11, 104, 22)]: draw_rect(Rect2(at + bar.position, bar.size), Color("#c9d2da", 0.6))
	for i in 12: draw_circle(at + Vector2.from_angle(i * TAU / 12.0) * 246.0, 5, data.accent)

func _draw_threshold(door: Rect2) -> void:
	draw_rect(door, (data.wall as Color).darkened(0.5))
	var across: bool = door.size.x > door.size.y
	for at in ([door.position, Vector2(door.end.x - 9, door.position.y)] if across else [door.position, Vector2(door.position.x, door.end.y - 9)]):
		draw_rect(Rect2(at, Vector2(9, door.size.y) if across else Vector2(door.size.x, 9)), Color(data.accent, 0.75))

func _draw_exit() -> void:
	var pad := Rect2(data.exit - Vector2(110, 62), Vector2(220, 124))
	if site_id != "rooftop":
		draw_rect(pad, (data.wall as Color).darkened(0.35)); draw_rect(pad, Color(data.accent, 0.7), false, 3)
	for x in range(int(pad.position.x) + 6, int(pad.end.x) - 20, 25):
		draw_colored_polygon(PackedVector2Array([Vector2(x, pad.end.y), Vector2(x + 8, pad.end.y), Vector2(x + 20, pad.end.y - 14), Vector2(x + 12, pad.end.y - 14)]), Color("#f0b552", 0.85))

func _draw_gate() -> void:
	var r: Rect2 = data.gate
	if gate_open(): _draw_threshold(r); return
	if data.has("lasers"):
		_draw_threshold(r)
		for i in 5:
			var y := r.position.y + 3 + i * 5.5; var power := 0.65 + 0.35 * sin(_clock * 9.0 + i)
			draw_line(Vector2(r.position.x + 9, y), Vector2(r.end.x - 9, y), Color("#ff3b52", 0.35 * power), 5)
			draw_line(Vector2(r.position.x + 9, y), Vector2(r.end.x - 9, y), Color("#ffd3d8", power), 1.5)
		return
	_draw_wall(r)
	for x in range(int(r.position.x) + 10, int(r.end.x) - 6, 16): draw_rect(Rect2(x, r.position.y + 3, 6, r.size.y - 6), Color("#1c232d"))
	draw_rect(Rect2(r.get_center() - Vector2(18, 10), Vector2(36, 20)), Color("#1c232d")); draw_rect(Rect2(r.get_center() - Vector2(10, 4), Vector2(20, 8)), Color("#ff5a52"))
