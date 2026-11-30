extends Control
## Existing lab artwork, framed as a live laboratory observation feed.
var clock := 0.0
var room: Texture2D = preload("res://art/lab/gothic-lab-scientist-v1.png")

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(dt: float) -> void:
	if not is_visible_in_tree(): return
	clock += dt
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), UiKit.BG)
	var source := room.get_size()
	var cover := maxf(size.x / source.x, size.y / source.y)
	var crop := size / cover
	draw_texture_rect_region(room, Rect2(Vector2.ZERO, size), Rect2((source - crop) * .5, crop), Color(.45,.57,.57))
	draw_rect(Rect2(Vector2.ZERO,size), Color(.015,.035,.045,.72))
	for x in range(0, int(size.x), 48):
		draw_line(Vector2(x,0),Vector2(x,size.y),Color(.5,.8,.6,.035))
	for y in range(0, int(size.y), 48):
		draw_line(Vector2(0,y),Vector2(size.x,y),Color(.5,.8,.6,.035))
	draw_line(Vector2(28,26),Vector2(size.x-28,26),UiKit.LINE)
	draw_line(Vector2(28,size.y-27),Vector2(size.x-28,size.y-27),UiKit.LINE)
	var center := Vector2(size.x*.77,size.y*.49)
	for radius in [110.0,150.0,190.0]:
		draw_arc(center,radius,0,TAU,80,Color(.6,.85,.5,.09),1,true)
	draw_arc(center,190,clock*.12,clock*.12+.8,30,Color(UiKit.NEON,.26),2,true)
	for point in [Vector2(28,26),Vector2(size.x-28,26),Vector2(28,size.y-27),Vector2(size.x-28,size.y-27)]:
		draw_circle(point,2,UiKit.NEON)
