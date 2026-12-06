extends RefCounted
## Procedural albedo and normal maps shared by heist scenery. Draw metal stretched
## across a single panel and concrete tiled across larger surfaces.

const METAL_SIZE := Vector2i(48, 32)
const CONCRETE_SIZE := Vector2i(64, 64)
static var _metal: Dictionary = {}
static var _concrete: Dictionary = {}
static var _profiles: Dictionary = {}

static func metal(color: Color) -> CanvasTexture:
	if not _metal.has(color):
		_metal[color] = _make_surface(color, true)
	return _metal[color]

static func concrete(color: Color) -> CanvasTexture:
	if not _concrete.has(color):
		_concrete[color] = _make_surface(color, false)
	return _concrete[color]

static func _make_surface(color: Color, beveled: bool) -> CanvasTexture:
	var dimensions := METAL_SIZE if beveled else CONCRETE_SIZE
	if not _profiles.has(beveled):
		_profiles[beveled] = _make_profile(dimensions, beveled)
	var profile: Dictionary = _profiles[beveled]
	var shades: PackedFloat32Array = profile.shades
	var diffuse := Image.create(dimensions.x, dimensions.y, true, Image.FORMAT_RGBA8)
	for y in dimensions.y:
		for x in dimensions.x:
			var tone := shades[y * dimensions.x + x]
			diffuse.set_pixel(x, y, Color(color.r * tone, color.g * tone, color.b * tone, color.a))
	diffuse.generate_mipmaps()
	var surface := CanvasTexture.new()
	surface.diffuse_texture = ImageTexture.create_from_image(diffuse)
	surface.normal_texture = profile.normal
	surface.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	surface.texture_repeat = CanvasItem.TEXTURE_REPEAT_DISABLED if beveled else CanvasItem.TEXTURE_REPEAT_ENABLED
	if beveled:
		surface.specular_texture = profile.specular
		surface.specular_color = Color("#d4e5e8")
		surface.specular_shininess = 0.56
	return surface

static func _make_profile(dimensions: Vector2i, beveled: bool) -> Dictionary:
	var heights := PackedFloat32Array()
	var shades := PackedFloat32Array()
	heights.resize(dimensions.x * dimensions.y)
	shades.resize(heights.size())
	for y in dimensions.y:
		for x in dimensions.x:
			var i := y * dimensions.x + x
			var grain := _grain(x, y)
			if beveled:
				var edge := minf(mini(x, dimensions.x - 1 - x), mini(y, dimensions.y - 1 - y))
				var lip := 1.0 - smoothstep(0.0, 3.5, edge)
				var stroke := sin(float(y) * 2.8 + sin(float(x) * 0.38)) * 0.045 + grain * 0.04
				var upper_edge := minf(x, y) < minf(dimensions.x - 1 - x, dimensions.y - 1 - y)
				heights[i] = (1.0 - lip) * 3.2 + stroke
				shades[i] = 1.0 + (0.16 if upper_edge else -0.24) * lip + stroke
			else:
				var uv := Vector2(x, y) / Vector2(dimensions)
				var relief := (
					0.78 * _tile_noise(uv, 4)
					+ 0.50 * _tile_noise(uv, 8)
					+ 0.28 * _tile_noise(uv, 16)
					+ 0.14 * grain
				)
				heights[i] = relief
				shades[i] = 1.0 + relief * 0.24 + grain * 0.07
	var normal := Image.create(dimensions.x, dimensions.y, true, Image.FORMAT_RGBA8)
	var specular := Image.create(dimensions.x, dimensions.y, true, Image.FORMAT_RGBA8) if beveled else null
	for y in dimensions.y:
		for x in dimensions.x:
			var dx := _sample(heights, dimensions, x - 1, y, beveled) - _sample(heights, dimensions, x + 1, y, beveled)
			var dy := _sample(heights, dimensions, x, y + 1, beveled) - _sample(heights, dimensions, x, y - 1, beveled)
			# Image coordinates run downward while tangent-space Y runs upward.
			var direction := Vector3(dx, dy, 2.0).normalized() * 0.5 + Vector3.ONE * 0.5
			normal.set_pixel(x, y, Color(direction.x, direction.y, direction.z))
			if beveled:
				var shine := 0.14 + 0.14 * minf(Vector2(dx, dy).length(), 1.0)
				specular.set_pixel(x, y, Color(shine, shine, shine))
	normal.generate_mipmaps(true)
	var profile := {"shades": shades, "normal": ImageTexture.create_from_image(normal)}
	if beveled:
		specular.generate_mipmaps()
		profile.specular = ImageTexture.create_from_image(specular)
	return profile

static func _sample(heights: PackedFloat32Array, dimensions: Vector2i, x: int, y: int, clamped: bool) -> float:
	var column := clampi(x, 0, dimensions.x - 1) if clamped else posmod(x, dimensions.x)
	var row := clampi(y, 0, dimensions.y - 1) if clamped else posmod(y, dimensions.y)
	return heights[row * dimensions.x + column]

static func _grain(x: int, y: int) -> float:
	var mixed := (x + y * 64) * 104729 + 47629
	mixed = (mixed ^ (mixed >> 7)) * 2654435761
	return float((mixed ^ (mixed >> 16)) & 65535) / 65535.0 - 0.5

static func _tile_noise(uv: Vector2, cells: int) -> float:
	var point := uv * float(cells)
	var cell := Vector2i(point.floor())
	var next := (cell + Vector2i.ONE) % Vector2i(cells, cells)
	var weight := point - Vector2(cell)
	var blend_x := smoothstep(0.0, 1.0, weight.x)
	var upper := lerpf(_grain(cell.x, cell.y), _grain(next.x, cell.y), blend_x)
	var lower := lerpf(_grain(cell.x, next.y), _grain(next.x, next.y), blend_x)
	return lerpf(upper, lower, smoothstep(0.0, 1.0, weight.y))
