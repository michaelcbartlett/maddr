extends Node2D
## Scenery for the three open finales. Fixture light and particles share an origin;
## the additive ground layer sits under actors and combat markers.

const LOOKS := {
	"rooftop": {"ambient": Color("#7d8bad"), "edge": Color("#252e3b"), "trim": Color("#566271")},
	"police": {"ambient": Color("#a4adba"), "edge": Color("#2c3b52"), "trim": Color("#637995")},
	"spyhq": {"ambient": Color("#8596aa"), "edge": Color("#131f2e"), "trim": Color("#36485d")},
}
const ICE := Color("#9edbff")
const AMBER := Color("#ffb66c")
const BLUE := Color("#658eff")
const RED := Color("#ff6c79")
const CYAN := Color("#62e8e3")
const VIOLET := Color("#ab78ff")

var ambient: Color
var _theme: String
var _size: Vector2
var _fixtures: Array[Dictionary] = []
var _effects := Node2D.new()
var _clock := 0.0
var _view := Rect2()

func _init(theme: String, size: Vector2) -> void:
	_theme = theme
	_size = size
	ambient = LOOKS[theme].ambient
	z_index = -9
	var material := CanvasItemMaterial.new()
	material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_effects.material = material
	_effects.draw.connect(_draw_effects)
	add_child(_effects)
	_place_fixtures(size * 0.5)

func _place_fixtures(center: Vector2) -> void:
	match _theme:
		"rooftop":
			_fixture(center + Vector2(-334, -160), ICE, 212, 0.97, "searchlight", 0.0)
			_fixture(center + Vector2(334, -153), ICE, 212, 0.97, "searchlight", PI)
			for direction in [-1, 1]:
				for x in [-164, 0, 164]:
					_fixture(center + Vector2(x, direction * 152), AMBER, 72, 0.75, "beacon", x * 0.014)
			for x in [320, 900, _size.x - 900, _size.x - 320]:
				_fixture(Vector2(x, 68), AMBER, 156, 0.63, "beacon", x * 0.012)
				_fixture(Vector2(x, _size.y - 68), AMBER, 156, 0.57, "beacon", x * 0.009)
			for side in [-1, 1]:
				for offset_y in [-340, 340]:
					_fixture(center + Vector2(side * 480, offset_y), ICE, 166, 0.46, "skylight", 0.0)
		"police":
			for x in [-925, -350, 350, 925]:
				_fixture(center + Vector2(x, -42), ICE, 248, 0.58, "ceiling", x * 0.002)
			_fixture(center + Vector2(-390, -227), BLUE, 200, 0.63, "alarm", 0.0)
			_fixture(center + Vector2(390, -227), RED, 200, 0.63, "alarm", PI)
			for x in [400, 950, _size.x - 950, _size.x - 400]:
				_fixture(Vector2(x, 75), ICE, 225, 0.51, "ceiling", x * 0.003)
				_fixture(Vector2(x, _size.y - 75), ICE, 225, 0.51, "ceiling", x * 0.003)
			for side in [-1, 1]:
				_fixture(center + Vector2(side * 1090, -420), BLUE if side < 0 else RED, 240, 0.55, "alarm", side * PI / 2.0)
				_fixture(center + Vector2(side * 1090, 420), RED if side < 0 else BLUE, 240, 0.55, "alarm", side * PI / 2.0)
		"spyhq":
			_fixture(center + Vector2(-328, -124), CYAN, 232, 0.76, "scanner", 0.0)
			_fixture(center + Vector2(328, -124), CYAN, 232, 0.76, "scanner", PI)
			_fixture(center + Vector2(-354, 151), VIOLET, 150, 0.66, "vent", 0.0)
			_fixture(center + Vector2(354, 151), VIOLET, 150, 0.66, "vent", PI)
			for x in [400, 920, _size.x - 920, _size.x - 400]:
				_fixture(Vector2(x, 67), CYAN, 180, 0.78, "vent", x * 0.009)
				_fixture(Vector2(x, _size.y - 67), CYAN, 180, 0.78, "vent", x * 0.006)
			for side in [-1, 1]:
				for offset_y in [-330, 410]:
					_fixture(center + Vector2(side * 880, offset_y), VIOLET, 176, 0.54, "vent", side * PI / 2.0)

func _fixture(at: Vector2, color: Color, radius: float, energy: float, kind: String, phase: float) -> void:
	_fixtures.append({"at": at, "color": color, "radius": radius, "energy": energy, "kind": kind, "phase": phase})

func update_lighting(lights: LightPool, clock: float, view: Rect2) -> void:
	_clock = clock
	_view = view
	for fixture in _fixtures:
		var target := _light_target(fixture)
		if view.grow(fixture.radius + 32.0).has_point(target):
			lights.add(target, fixture.color, _level(fixture), fixture.radius, 85.0)
	_effects.queue_redraw()

func _light_target(fixture: Dictionary) -> Vector2:
	var at: Vector2 = fixture.at
	var phase: float = fixture.phase
	match fixture.kind:
		"searchlight":
			var angle := 0.68 + sin(_clock * 0.47 + phase) * 0.37
			return at + Vector2(cos(angle) * cos(phase), sin(angle)) * 300.0
		"scanner":
			return at + Vector2(230.0 * cos(phase), 72.0 + sin(_clock * 0.71 + phase) * 105.0)
	return at

func _level(fixture: Dictionary) -> float:
	var amount: float = fixture.energy
	match fixture.kind:
		"alarm": return amount * (0.4 + 0.6 * smoothstep(-0.35, 1.0, sin(_clock * 1.6 + fixture.phase)))
		"beacon", "vent": return amount * (0.76 + 0.24 * sin(_clock * 1.9 + fixture.phase))
	return amount

func _draw() -> void:
	_draw_perimeter()
	var center := _size * 0.5
	match _theme:
		"rooftop": _draw_landing_pad(center)
		"police": _draw_precinct_inlay(center)
		"spyhq": _draw_relay_floor(center)
	for fixture in _fixtures:
		var at: Vector2 = fixture.at
		var surface := Rect2(at - Vector2(15, 6), Vector2(30, 12))
		if fixture.kind == "ceiling":
			# A reflected overhead strip gives the wide pool a visible source.
			draw_rect(Rect2(at - Vector2(42, 2), Vector2(84, 4)), Color(ICE, 0.2))
			continue
		if fixture.kind == "skylight":
			draw_rect(Rect2(at - Vector2(68, 38), Vector2(136, 76)), Color(ICE, 0.24), false, 2.0)
			for x in [-34.0, 0.0, 34.0]:
				draw_line(at + Vector2(x, -38), at + Vector2(x, 38), Color("#18283e", 0.85), 4.0)
			continue
		if fixture.kind == "searchlight": surface = Rect2(at - Vector2(22, 9), Vector2(44, 18))
		draw_rect(surface.grow(3.0), Color("#111a24"))
		draw_rect(surface, LOOKS[_theme].trim)
		draw_rect(surface.grow(-4.0), fixture.color.darkened(0.34))

func _draw_perimeter() -> void:
	var edge: Color = LOOKS[_theme].edge
	var trim: Color = LOOKS[_theme].trim
	draw_rect(Rect2(0, 0, _size.x, 25), edge)
	draw_rect(Rect2(0, _size.y - 24, _size.x, 24), edge)
	for x in [0.0, _size.x - 20.0]:
		draw_rect(Rect2(x, 0, 20, _size.y), edge)
	for y in [18.0, _size.y - 19.0]:
		draw_line(Vector2(20, y), Vector2(_size.x - 20, y), trim, 3.0)
	for x in range(44, int(_size.x) - 44, 158):
		draw_rect(Rect2(x, 4, 3, 15), edge.darkened(0.34))
		draw_rect(Rect2(x + 5, 8, 11, 3), trim)
	for y in range(55, int(_size.y) - 24, 158):
		draw_rect(Rect2(5, y, 10, 3), trim)
		draw_rect(Rect2(_size.x - 15, y, 10, 3), trim)

func _draw_landing_pad(at: Vector2) -> void:
	var shape := PackedVector2Array([Vector2(-160, -146), Vector2(160, -146), Vector2(207, -99),
		Vector2(207, 99), Vector2(160, 146), Vector2(-160, 146), Vector2(-207, 99), Vector2(-207, -99)])
	for i in shape.size(): shape[i] += at
	draw_colored_polygon(shape, Color("#1a2534", 0.51))
	shape.append(shape[0])
	var paint := Color("#c6c4ab", 0.65)
	draw_polyline(shape, paint, 5.0)
	for x in [-29.0, 29.0]:
		draw_rect(Rect2(at + Vector2(x - 5.0, -37), Vector2(10, 74)), paint)
	draw_rect(Rect2(at + Vector2(-28, -5), Vector2(56, 10)), paint)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1526
	for i in 65:
		var scratch := at + Vector2(rng.randf_range(-151.0, 151.0), rng.randf_range(-141.0, 141.0))
		draw_line(scratch, scratch + Vector2(rng.randf_range(3.0, 21.0), 1.0), Color("#8f9cab", 0.14), 1.0)

func _draw_precinct_inlay(at: Vector2) -> void:
	for y in [-169.0, 169.0]:
		var line_y: float = at.y + y
		draw_rect(Rect2(24, line_y - 13, _size.x - 48, 26), Color("#374e66", 0.53))
		draw_line(Vector2(24, line_y - 9), Vector2(_size.x - 24, line_y - 9), Color("#b4a37a", 0.63), 2.0)
		draw_line(Vector2(24, line_y + 9), Vector2(_size.x - 24, line_y + 9), Color("#b4a37a", 0.63), 2.0)
	draw_circle(at, 122, Color("#344c67", 0.75), true, -1.0, true)
	draw_arc(at, 107, 0, TAU, 72, Color("#beac84", 0.72), 3.0, true)
	var shield := PackedVector2Array([at + Vector2(-54, -45), at + Vector2(54, -45), at + Vector2(47, 24),
		at + Vector2(30, 47), at + Vector2(0, 66), at + Vector2(-30, 47), at + Vector2(-47, 24)])
	draw_colored_polygon(shield, Color("#a28e61", 0.86))
	var star := PackedVector2Array()
	for i in 10:
		star.append(at + Vector2(0, -4) + Vector2.from_angle(-PI / 2.0 + i * TAU / 10.0) * (33.0 if i % 2 == 0 else 15.0))
	draw_colored_polygon(star, Color("#e7d1a0", 0.83))

func _draw_relay_floor(at: Vector2) -> void:
	var panel := Rect2(at - Vector2(206, 131), Vector2(412, 262))
	draw_rect(panel, Color("#243448", 0.68))
	draw_rect(panel, Color("#5fa4a4", 0.49), false, 3.0)
	for x in [-146.0, 146.0]:
		draw_line(at + Vector2(x, -118), at + Vector2(x, 118), Color("#4c6c7e", 0.62), 2.0)
	draw_arc(at, 81, 0, TAU, 56, Color("#6fa5af", 0.69), 3.0, true)
	for i in 12:
		var direction := Vector2.from_angle(i * TAU / 12.0)
		draw_line(at + direction * 88.0, at + direction * 100.0, Color("#8db5bb", 0.49), 2.0)
	for side in [-1, 1]:
		for y in [-94.0, 94.0]:
			var start := at + Vector2(210 * side, y)
			var elbow := start + Vector2(66 * side, y * 0.52)
			draw_polyline(PackedVector2Array([start, elbow, elbow + Vector2(230 * side, 0)]), Color("#3e737a", 0.64), 3.0)

func _draw_effects() -> void:
	for fixture in _fixtures:
		var at: Vector2 = fixture.at
		var target := _light_target(fixture)
		if not _view.grow(fixture.radius + 32.0).has_point(target) and not _view.grow(110.0).has_point(at): continue
		var light := _level(fixture)
		var color: Color = fixture.color
		_halo(target, Vector2(fixture.radius, fixture.radius * 0.69), Color(color, light * 0.34))
		if fixture.kind not in ["ceiling", "skylight"]:
			_halo(at, Vector2(48, 29), Color(color, light * 0.59))
			_effects.draw_rect(Rect2(at - Vector2(8, 1), Vector2(16, 2)), Color(color, 0.67 * light))
		if fixture.kind in ["searchlight", "scanner"]:
			_draw_shaft(at, target, color, light, 80.0 if fixture.kind == "searchlight" else 38.0)
		_draw_particles(fixture, target, light)

func _halo(at: Vector2, radius: Vector2, tint: Color) -> void:
	_effects.draw_texture_rect(LightPool.light_tex(), Rect2(at - radius, radius * 2.0), false, tint)

func _draw_shaft(at: Vector2, target: Vector2, color: Color, light: float, width: float) -> void:
	var across := (target - at).normalized().orthogonal()
	var tail := target + (target - at) * 0.42
	# Two transparent borders share a lit spine and fade out at the far end.
	for side in [-1.0, 1.0]:
		_effects.draw_polygon(PackedVector2Array([at, at + across * 9.0 * side, target + across * width * side, target]),
			PackedColorArray([Color(color, light * 0.32), Color(color, 0), Color(color, 0), Color(color, light * 0.19)]))
		_effects.draw_polygon(PackedVector2Array([target, target + across * width * side, tail]),
			PackedColorArray([Color(color, light * 0.19), Color(color, 0), Color(color, 0)]))

func _draw_particles(fixture: Dictionary, target: Vector2, light: float) -> void:
	var color: Color = fixture.color
	var wind := _theme == "rooftop"
	var data := _theme == "spyhq"
	var shaft: bool = fixture.kind in ["searchlight", "scanner"]
	var count := 27 if shaft else 11
	for i in count:
		var phase: float = fixture.phase + i * 1.618
		var age := fposmod(_clock * (0.23 if wind else 0.14) + i * 0.618 + fixture.phase, 1.0)
		var drift := Vector2((age - 0.5) * (205.0 if wind else 31.0), -age * (100.0 if data else 38.0))
		var spread := Vector2(sin(phase * 5.3) * 115.0, cos(phase * 3.7) * 69.0)
		var at: Vector2 = (fixture.at.lerp(target, 0.38 + 0.53 * absf(sin(phase))) if shaft else target) + spread + drift
		if not _view.grow(18.0).has_point(at): continue
		var glow := sin(age * PI) * (0.32 + 0.58 * absf(cos(phase * 2.9))) * light
		if wind:
			_effects.draw_line(at, at - Vector2(6.0 + glow * 12.0, -1.5), Color(color, glow * 0.47), 1.25)
		else:
			_effects.draw_rect(Rect2(at, Vector2(2.0, 3.0 if data else 2.0)), Color(color, glow * 0.75))
		if shaft and i % 5 == 0:
			_halo(at, Vector2(29, 11) if wind else Vector2(15, 18), Color(color, glow * 0.21))
