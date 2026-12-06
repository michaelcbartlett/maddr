extends Control
## The lab panorama is also used behind the debrief, where it sits at a lower exposure.
const ROOM := preload("res://art/lab/gothic-lab-scientist-v1.png")
const SHADE := Color("#080d15")

var showcase := false
var clock := 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	resized.connect(queue_redraw)
	set_process(showcase)

func _process(dt: float) -> void:
	if not is_visible_in_tree(): return
	clock = fmod(clock + dt, 90.0)
	queue_redraw()

func _draw() -> void:
	if size.x <= 0.0 or size.y <= 0.0: return
	var source := ROOM.get_size()
	var cover := maxf(size.x / source.x, size.y / source.y)
	var crop := size / cover
	var bounds := Rect2(Vector2.ZERO, size)
	draw_texture_rect_region(ROOM, bounds, Rect2((source - crop) * 0.5, crop), Color("#b9ccd5"))
	if showcase:
		_shade(Rect2(0, 0, size.x * 0.36, size.y), 0.95, 0.90, true)
		_shade(Rect2(size.x * 0.36, 0, size.x * 0.30, size.y), 0.90, 0.12, true)
		_shade(Rect2(size.x * 0.66, 0, size.x * 0.34, size.y), 0.12, 0.16, true)
		_draw_motes()
	else:
		draw_rect(bounds, Color(SHADE, 0.72))
	_shade(Rect2(0, 0, size.x, size.y * 0.26), 0.50, 0.0)
	_shade(Rect2(0, size.y * 0.72, size.x, size.y * 0.28), 0.0, 0.90)

func _shade(rect: Rect2, from: float, to: float, horizontal := false) -> void:
	var start := Color(SHADE, from)
	var end := Color(SHADE, to)
	var points := PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)])
	var colors := PackedColorArray([start, end, end, start] if horizontal else [start, start, end, end])
	draw_polygon(points, colors)

func _draw_motes() -> void:
	for i in 15:
		var seed := float(i)
		var phase := fposmod(clock / (9.0 if i % 2 == 0 else 10.0) + seed * 0.618, 1.0)
		var spread := fposmod(seed * 0.754, 1.0)
		var point := Vector2(
			size.x * lerpf(0.51, 0.92, spread) + sin(phase * TAU + seed) * 10.0,
			size.y * lerpf(0.88, 0.26, phase)
		)
		var alpha := sin(phase * PI) * 0.47
		draw_circle(point, 1.2 if i % 3 == 0 else 0.7, Color("#9bf8ff", alpha), true, -1.0, true)
