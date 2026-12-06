extends RefCounted
## Mirage's illustrated pose, mirrored with the tangent-space normal corrected.

const DIFFUSE = preload("res://art/enemies/psychic/mirage.png")
const NORMAL = preload("res://art/enemies/psychic/mirage_n.png")
const HEIGHT := 136.0
const FOOT := 18.0
static var _faces: Dictionary = {}

static func draw_sprite(canvas: Node2D, foot: Vector2, face: int, tint := Color.WHITE, pose := Vector2.ONE) -> void:
	var texture := _texture(face > 0)
	var size := Vector2(texture.get_width() * HEIGHT / texture.get_height(), HEIGHT) * pose
	canvas.draw_texture_rect(texture, Rect2(foot - Vector2(size.x * 0.5, size.y), size), false, tint)

static func _texture(facing_right: bool) -> CanvasTexture:
	if not _faces.has(facing_right):
		var texture := CanvasTexture.new()
		texture.diffuse_texture = DIFFUSE
		texture.normal_texture = NORMAL
		texture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if not facing_right:
			var color := DIFFUSE.get_image()
			var normal := NORMAL.get_image()
			color.flip_x()
			normal.flip_x()
			for y in normal.get_height():
				for x in normal.get_width():
					var px := normal.get_pixel(x, y)
					normal.set_pixel(x, y, Color(1.0 - px.r, px.g, px.b, px.a))
			texture.diffuse_texture = ImageTexture.create_from_image(color)
			texture.normal_texture = ImageTexture.create_from_image(normal)
		_faces[facing_right] = texture
	return _faces[facing_right]
