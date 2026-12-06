extends Node2D
## Draws structural footprints above the floor and sorts their height with actors.

const DARK := Color("#131c23")
const STEEL := Color("#597177")
const STEEL_LIGHT := Color("#9db3ab")
const TEAL := Color("#8fedd3")
const AMBER := Color("#eac279")
const FONT := preload("res://ui/fonts/JetBrainsMono-Bold.ttf")
const SURFACE := preload("res://levels/fixture_surface.gd")
const STREET_FURNITURE := preload("res://levels/street_furniture.gd")

var kind := ""
var footprint := Rect2()
var height := 0.0
var caption := ""
var record: Dictionary = {}

func setup(wall: Dictionary, visual: String, visual_height: float, label: String) -> void:
	record = wall
	kind = visual
	height = visual_height
	caption = label
	var rect: Rect2 = record.rect
	position = Vector2(rect.get_center().x, rect.end.y)
	footprint = Rect2(Vector2(-rect.size.x * 0.5, -rect.size.y), rect.size)

func glows() -> Array:
	match kind:
		"floodlight":
			return [{"pos": global_position + Vector2(0, -height + 5), "col": Color("#ffd99a"), "e": 0.53, "r": 192.0, "height": height, "glow": 12.0}]
		"terminal":
			return [{"pos": global_position + Vector2(0, -height - 8), "col": TEAL, "e": 0.62, "r": 100.0, "height": 38.0, "glow": 12.0}]
		"jamb":
			return [{"pos": global_position + Vector2(0, -height + 12), "col": AMBER, "e": 0.78, "r": 144.0, "height": 58.0, "glow": 9.0}]
		"ceiling_light":
			return [{"pos": global_position, "col": Color("#c1e1d6"), "e": 0.27, "r": 155.0, "height": 65.0, "glow": 0.0}]
	return []

func _draw() -> void:
	match kind:
		"masonry": _masonry()
		"barred_gate", "cell_gate": _bars()
		"fence": _fence()
		"jamb": _jamb()
		"bunk": _bunk()
		"toilet": _toilet()
		"bench": _bench()
		"communal_table": _communal_table()
		"yard_bench": _street_piece("bench", Color("#adbbb6"))
		"recycling_bin": _street_piece("dumpster", Color("#9cb3b2"))
		"hoop": _hoop()
		"pullup_rig": _pullup_rig()
		"weight_bench": _weight_bench()
		"terminal": _terminal()
		"floodlight": _floodlight()
		"barrier", "cabinet": _cover()

func _body(top: Color, face_color: Color, concrete := false) -> Rect2:
	var roof := Rect2(footprint.position - Vector2(0, height), footprint.size)
	var front := Rect2(Vector2(roof.position.x, roof.end.y), Vector2(roof.size.x, height))
	draw_rect(footprint.grow(5), Color(0.02, 0.03, 0.04, 0.33))
	_surface(roof, top, concrete)
	_surface(front, face_color, concrete)
	_gradient(roof, Color(1, 1, 1, 0.05), Color(0.02, 0.04, 0.06, 0.09))
	_gradient(front, Color(1, 1, 1, 0.04), Color(0.01, 0.03, 0.04, 0.24))
	draw_rect(front, DARK, false, 2)
	draw_line(roof.position, Vector2(roof.end.x, roof.position.y), top.lightened(0.25), 2)
	draw_line(front.position, Vector2(front.end.x, front.position.y), top.lightened(0.15), 2)
	return front

func _surface(rect: Rect2, ink: Color, concrete := false) -> void:
	var texture: CanvasTexture = SURFACE.concrete(ink) if concrete else SURFACE.metal(ink)
	draw_texture_rect(texture, rect, concrete)

func _street_piece(id: String, tint: Color) -> void:
	var fixture := STREET_FURNITURE.texture(id)
	var size := fixture.get_size() * footprint.size.x / fixture.get_width()
	draw_rect(footprint.grow(5), Color(0.02, 0.03, 0.04, 0.29))
	draw_texture_rect(fixture, Rect2(Vector2(-size.x * 0.5, -size.y), size), false, tint)

func _gradient(rect: Rect2, upper: Color, lower: Color) -> void:
	draw_polygon(PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]),
		PackedColorArray([upper, upper, lower, lower]))

func _masonry() -> void:
	var face := _body(Color("#667270"), Color("#3a4948"), true)
	var stripe := Rect2(Vector2(face.position.x + 1.0, face.end.y - minf(16.0, height * 0.25)), Vector2(face.size.x - 2.0, minf(16.0, height * 0.25)))
	_surface(stripe, Color("#263537"), true)
	for row in range(1, ceili(height / 22.0)):
		var y := face.position.y + row * 22.0
		draw_line(Vector2(face.position.x + 2.0, y), Vector2(face.end.x - 2.0, y), Color("#303d3c"), 1)
		var start := int(face.position.x + 36.0 + (row % 2) * 25.0)
		for x in range(start, int(face.end.x - 4.0), 54):
			draw_line(Vector2(x, y - 21.0), Vector2(x, y), Color("#303d3c"), 1)
			if (x + row) % 7 < 4:
				draw_rect(Rect2(x + 2, y - 19.0, minf(48, face.end.x - x - 4), 16), Color(0.49, 0.61, 0.56, 0.07))
	_sign(Vector2(0, face.position.y + height * 0.52), caption, 14, Color("#c3d5c4"))

func _bars() -> void:
	var top := -height
	var left := footprint.position.x
	var right := footprint.end.x
	var opened: bool = record.open
	var col := TEAL if kind == "cell_gate" and opened else (AMBER if kind == "cell_gate" else STEEL_LIGHT)
	if opened:
		_gate_section(left + 7.0, left + 36.0, top, STEEL_LIGHT)
		_gate_section(right - 36.0, right - 7.0, top, STEEL_LIGHT)
	else:
		draw_rect(Rect2(left + 7, top, right - left - 14, height), Color(0.05, 0.08, 0.11, 0.20))
		_gate_section(left + 7.0, right - 7.0, top, STEEL_LIGHT)
	_surface(Rect2(left - 5, top - 2, 10, height + 2), STEEL.darkened(0.22))
	_surface(Rect2(right - 5, top - 2, 10, height + 2), STEEL.darkened(0.22))
	_surface(Rect2(left - 6, top - 6, right - left + 12, 12), STEEL)
	draw_line(Vector2(left - 4, top - 4), Vector2(right + 4, top - 4), STEEL_LIGHT, 2)
	for x in [left, right]:
		for y in [top + 9.0, -8.0]:
			draw_circle(Vector2(x, y), 2, Color("#1a282b"))
	_sign(Vector2(0, top - 12), caption, 14, col)

func _gate_section(left: float, right: float, top: float, col: Color) -> void:
	var bars := PackedVector2Array()
	for x in range(int(left), int(right) + 1, 12):
		bars.append(Vector2(x, top + 3)); bars.append(Vector2(x, -2))
	if not bars.is_empty():
		draw_multiline(bars, DARK, 6)
		draw_multiline(bars, col.darkened(0.17), 2)
	for y in [top + 13.0, -15.0]:
		_surface(Rect2(left, y - 2, right - left, 5), STEEL)

func _fence() -> void:
	var left := footprint.position.x
	var right := footprint.end.x
	var top := -height
	draw_rect(Rect2(left, top, right - left, height), Color(0.04, 0.07, 0.10, 0.24))
	var wires := PackedVector2Array()
	for x in range(int(left - height), int(right), 16):
		var first := maxf(left, x)
		var last := minf(right, x + height)
		wires.append(Vector2(first, top + first - x)); wires.append(Vector2(last, top + last - x))
		wires.append(Vector2(first, x - first)); wires.append(Vector2(last, x - last))
	draw_multiline(wires, Color("#70818a78"), 1)
	for y in [top, -3.0]:
		_surface(Rect2(left, y - 2, right - left, 5), STEEL)
	for x in range(int(left), int(right) + 1, 80):
		_surface(Rect2(x - 4, top - 4, 8, height + 8), Color("#4d6369"))
		draw_rect(Rect2(x - 6, -4, 12, 8), Color("#2a3a3d"))
		draw_circle(Vector2(x, 0), 1, Color("#859797"))
	_sign(Vector2(0, top + height * 0.62), caption, 12, Color("#cfddce"))

func _jamb() -> void:
	var face := _body(Color("#778783"), Color("#425354"), true)
	var x := face.get_center().x
	var y := face.position.y
	draw_rect(Rect2(x - 12, y + 7, 24, 14), DARK)
	draw_rect(Rect2(x - 8, y + 10, 16, 6), AMBER)
	for offset in range(0, 48, 12):
		draw_rect(Rect2(x - 12, face.end.y - 52 + offset, 24, 5), Color(AMBER, 0.45))

func _bunk() -> void:
	var face := _body(Color("#7e8976"), Color("#4d5d54"))
	var mattress := Rect2(footprint.position - Vector2(-4, height - 3), footprint.size - Vector2(8, 5))
	draw_rect(mattress, Color("#586f70"))
	draw_rect(Rect2(mattress.position + Vector2(3, 3), Vector2(24, mattress.size.y - 6)), Color("#b9c5ab"))
	draw_rect(Rect2(face.position + Vector2(4, 6), Vector2(face.size.x - 8, 4)), STEEL)
	draw_line(Vector2(face.position.x + 6, -10), Vector2(face.position.x + 6, 0), DARK, 5)
	draw_line(Vector2(face.end.x - 6, -10), Vector2(face.end.x - 6, 0), DARK, 5)

func _toilet() -> void:
	var tank := Rect2(-18, -height - 43, 36, 33)
	var bowl := Vector2(0, -28)
	draw_ellipse(Vector2(2, -12), 22, 14, Color(0.02, 0.03, 0.04, 0.40))
	draw_rect(tank.grow(2), DARK)
	_surface(tank, Color("#a9beb9"))
	_surface(Rect2(tank.position, Vector2(tank.size.x, 8)), Color("#ced8c6"))
	draw_rect(Rect2(tank.end.x - 10, tank.position.y + 9, 6, 3), STEEL)
	draw_ellipse(bowl + Vector2(0, 9), 19, 15, DARK)
	draw_ellipse(bowl + Vector2(0, 7), 17, 14, Color("#728886"))
	draw_ellipse(bowl, 19, 15, Color("#becdbe"))
	draw_ellipse(bowl, 13, 10, Color("#415a5c"))
	draw_ellipse(bowl + Vector2(0, 4), 9, 5, Color("#6d9699"))
	draw_arc(bowl, 16, PI * 0.9, PI * 1.75, 14, Color("#e3e7d4"), 2, true)

func _bench() -> void:
	var seat := Rect2(footprint.position - Vector2(0, height), footprint.size)
	draw_rect(footprint.grow(5), Color(0.02, 0.03, 0.04, 0.30))
	for x in [seat.position.x + 13.0, seat.end.x - 13.0]:
		draw_line(Vector2(x, seat.end.y), Vector2(x, -1), DARK, 7)
		draw_line(Vector2(x - 1, seat.end.y), Vector2(x - 1, -1), STEEL, 2)
	_gradient(seat, Color("#8f8b74"), Color("#5c5c4e"))
	draw_rect(Rect2(seat.end - Vector2(seat.size.x, 0), Vector2(seat.size.x, 7)), Color("#454942"))
	for y in range(int(seat.position.y + 3), int(seat.end.y), 6):
		draw_line(Vector2(seat.position.x + 2, y), Vector2(seat.end.x - 2, y), DARK, 1)

func _communal_table() -> void:
	var left := footprint.position.x
	var back := footprint.position.y
	var width := footprint.size.x
	var top := Rect2(left, back + 20 - height, width, 44)
	var far_seat := Rect2(left + 6, back - 26, width - 12, 15)
	var near_seat := Rect2(left + 6, -29, width - 12, 15)
	var frame := Color("#455257")
	draw_rect(footprint.grow(4), Color(0.02, 0.03, 0.04, 0.27))
	draw_rect(far_seat.grow(1), DARK)
	_surface(far_seat, Color("#74817c"))
	for x in [left + 23.0, footprint.end.x - 23.0]:
		draw_line(Vector2(x, far_seat.end.y), Vector2(x, -7), DARK, 9)
		_surface(Rect2(x - 3, top.end.y, 6, -7 - top.end.y), frame)
		draw_rect(Rect2(x - 7, -9, 14, 6), DARK)
	draw_rect(top.grow(2), DARK)
	_surface(top, Color("#a6b3a8"))
	_surface(Rect2(top.position.x, top.end.y - 7, width, 7), Color("#5f7779"))
	draw_line(top.position + Vector2(5, 4), Vector2(top.end.x - 7, top.position.y + 4), Color("#dce3cb"), 1)
	for x in [top.position.x + 8.0, top.end.x - 8.0]:
		for y in [top.position.y + 7.0, top.end.y - 11.0]:
			draw_circle(Vector2(x, y), 1.5, frame)
	draw_rect(near_seat.grow(1), DARK)
	_surface(near_seat, Color("#809088"))
	_surface(Rect2(near_seat.position.x, near_seat.end.y - 4, near_seat.size.x, 4), Color("#4d6367"))

func _hoop() -> void:
	draw_rect(footprint.grow(5), Color(0.02, 0.03, 0.04, 0.30))
	draw_line(Vector2(0, 0), Vector2(0, -height), DARK, 7)
	draw_line(Vector2(-2, -2), Vector2(-2, -height), STEEL, 2)
	var board := Rect2(-26, -height - 12, 52, 23)
	_gradient(board, Color("#aab2ab"), Color("#65736e"))
	draw_rect(board, DARK, false, 2)
	draw_rect(Rect2(-9, -height - 2, 18, 11), Color("#d1cdb4"), false, 1)
	draw_arc(Vector2(0, -height + 15), 12, 0, PI, 15, Color("#d38860"), 3, true)

func _pullup_rig() -> void:
	var left := footprint.position.x + 10
	var right := footprint.end.x - 10
	var top := -height
	var paint := Color("#577c75")
	draw_rect(footprint.grow(4), Color(0.02, 0.03, 0.04, 0.32))
	for x in [left, 0.0, right]:
		draw_rect(Rect2(x - 10, -15, 20, 15), DARK)
		_surface(Rect2(x - 6, top - 6, 12, height + 4), paint)
		draw_line(Vector2(x - 3, top + 19), Vector2(x - 3, -16), Color("#99b3a4"), 1)
		for y in [-8.0, top + 10.0]:
			draw_circle(Vector2(x, y), 2, DARK)
	for y in [top + 5.0, top + 31.0]:
		draw_rect(Rect2(left, y - 3, right - left, 8), DARK)
		_surface(Rect2(left + 2, y - 2, right - left - 4, 5), STEEL_LIGHT)
		for x in [left + 18.0, -14.0, 15.0, right - 35.0]:
			draw_rect(Rect2(x, y - 2, 16, 6), Color("#2d4144"))

func _weight_bench() -> void:
	var pad := Rect2(-25, -height - 31, 50, 54)
	var vinyl := Color("#344e54")
	draw_rect(footprint.grow(4), Color(0.02, 0.03, 0.04, 0.32))
	for y in [-41.0, -9.0]:
		_surface(Rect2(-33, y - 3, 66, 8), STEEL.darkened(0.12))
		draw_rect(Rect2(-33, y - 4, 8, 10), DARK)
		draw_rect(Rect2(26, y - 4, 8, 10), DARK)
	draw_rect(pad.grow(2), DARK)
	_surface(pad, vinyl)
	draw_line(pad.position + Vector2(5, 35), Vector2(pad.end.x - 5, pad.position.y + 35), Color("#819694"), 1)
	for x in [-47.0, 39.0]:
		_surface(Rect2(x, pad.position.y - 1, 9, 49), STEEL)
		draw_rect(Rect2(x - 3, pad.position.y - 2, 15, 6), DARK)
	var bar := Vector2(0, pad.position.y + 9)
	_surface(Rect2(bar.x - 64, bar.y - 2, 128, 4), STEEL_LIGHT)
	for x in [-53.0, 53.0]:
		draw_ellipse(bar + Vector2(x, 0), 8, 15, DARK)
		draw_ellipse(bar + Vector2(x - 2, -1), 6, 12, Color("#566569"))
		draw_ellipse(bar + Vector2(x - 2, 0), 3, 5, Color("#84928a"))

func _terminal() -> void:
	var face := _body(Color("#6d817c"), Color("#233839"))
	_surface(Rect2(Vector2(-22, -height - 20), Vector2(44, 30)), Color("#203137"))
	draw_rect(Rect2(Vector2(-16, -height - 14), Vector2(32, 16)), Color("#4eb9a5"))
	for y in range(int(-height - 12), int(-height + 1), 4):
		draw_line(Vector2(-11, y), Vector2(11, y), TEAL, 1)
	for x in [-12, -7, -2, 3]:
		for y in [12, 16]:
			draw_rect(Rect2(x, face.position.y + y, 3, 2), Color("#85988c"))
	draw_circle(Vector2(11, face.position.y + 14), 2, Color("#d6fbb9"))
	for y in [-20, -16, -12]:
		draw_rect(Rect2(-12, y, 24, 2), DARK)

func _floodlight() -> void:
	draw_rect(Rect2(-12, -7, 24, 9), DARK)
	_surface(Rect2(-5, -height, 10, height), Color("#51646c"))
	draw_rect(Rect2(-3, -height, 2, height), STEEL_LIGHT.darkened(0.25))
	_surface(Rect2(-22, -height - 6, 44, 16), STEEL.darkened(0.45))
	for x in [-18.0, 2.0]:
		draw_rect(Rect2(x, -height - 1, 16, 6), AMBER)
		draw_rect(Rect2(x + 2.0, -height, 12, 3), Color("#fff1c5"))

func _cover() -> void:
	var cabinet := kind == "cabinet"
	var face := _body(Color("#637170") if cabinet else Color("#85847a"), Color("#3c5350") if cabinet else Color("#53564f"), not cabinet)
	if cabinet:
		for x in range(int(face.position.x + 16), int(face.end.x - 4), 26):
			draw_line(Vector2(x, face.position.y + 3), Vector2(x, -3), DARK, 2)
			draw_line(Vector2(x + 7, face.position.y + 8), Vector2(x + 7, face.position.y + 16), STEEL_LIGHT, 2)
	else:
		for x in range(int(face.position.x + 8), int(face.end.x - 12), 18):
			draw_line(Vector2(x, face.position.y + 14), Vector2(x + 10, face.position.y + 5), Color(AMBER, 0.58), 3)

func _sign(at: Vector2, label: String, point: int, ink: Color) -> void:
	if label.is_empty(): return
	var width := FONT.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, point).x
	draw_rect(Rect2(at - Vector2(width * 0.5 + 6, point), Vector2(width + 12, point + 7)), DARK)
	draw_string(FONT, at - Vector2(width * 0.5, 0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, point, ink)
