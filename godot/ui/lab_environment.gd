extends RefCounted
## The supplied room is a layered stage; effects and actors remain independent.
const ROOM="res://art/lab/gothic-lab-scientist-v1.png"
const EMPTY="res://art/lab/gothic-lab-empty-v1.png"
static func plate(foreground:=false) -> TextureRect:
	var node:=TextureRect.new()
	node.texture=load(ROOM)
	node.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	node.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	node.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var material:=ShaderMaterial.new();material.shader=preload("res://ui/lab_room.gdshader")
	var normal_path:=ROOM.trim_suffix(".png")+"_n.png"
	material.set_shader_parameter("normal_strength",1.0 if ResourceLoader.exists(normal_path) else 0.0)
	if ResourceLoader.exists(normal_path):material.set_shader_parameter("room_normal",load(normal_path))
	material.set_shader_parameter("foreground_only",foreground)
	if ResourceLoader.exists(EMPTY):material.set_shader_parameter("empty_room",load(EMPTY))
	if ResourceLoader.exists(EMPTY.trim_suffix(".png")+"_n.png"):material.set_shader_parameter("empty_normal",load(EMPTY.trim_suffix(".png")+"_n.png"))
	node.material=material
	return node

static func ellipse(canvas: CanvasItem,center: Vector2,radius: Vector2,color: Color,width:=2.0) -> void:
	var points:=PackedVector2Array()
	for i in 65:points.append(center+Vector2(cos(i*TAU/64.0)*radius.x,sin(i*TAU/64.0)*radius.y))
	canvas.draw_polyline(points,color,width,true)
