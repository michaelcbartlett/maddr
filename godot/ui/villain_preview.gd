extends Control
class_name VillainPreview
## The villain against the current gothic lab, idling and firing occasional bursts.
## Fits the current procedural build, including long and stacked weapons, into the preview.

var view: VillainView
var holder: Node2D
var t := 0.0
var zoom := 3.0
var aim_base := -0.06
static var room_texture: Texture2D

func _init(z := 3.0, sz := Vector2(330, 230)) -> void:
	zoom = z; custom_minimum_size = sz; clip_contents = true

func _ready() -> void:
	visibility_changed.connect(_ensure_preview)
	resized.connect(_place)
	_ensure_preview()

func _ensure_preview() -> void:
	if not is_visible_in_tree() or holder!=null:return
	holder = Node2D.new(); add_child(holder)
	view = VillainView.new(); holder.add_child(view)
	holder.scale = Vector2(zoom, zoom)
	_place()

func _place() -> void:
	if view == null or view.rig == null: return
	var bounds = view.visual_bounds()
	var available = Vector2(maxf(1,size.x-24),maxf(1,size.y-48))
	var scale_factor = minf(zoom,minf(available.x/maxf(1,bounds.size.x),available.y/maxf(1,bounds.size.y)))
	holder.scale = Vector2.ONE*scale_factor
	holder.position = Vector2((size.x-bounds.size.x*scale_factor)/2.0-bounds.position.x*scale_factor,size.y-30-bounds.end.y*scale_factor)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#0f1616"))
	if room_texture==null:room_texture=load("res://art/lab/gothic-lab-scientist-v1.png")
	var source_size:=room_texture.get_size()
	var cover:=maxf(size.x/source_size.x,size.y/source_size.y)
	var crop:=size/maxf(cover,0.001)
	var origin: Vector2=(source_size*Vector2(0.5,0.59)-crop*0.5).clamp(Vector2.ZERO,source_size-crop)
	draw_texture_rect_region(room_texture,Rect2(Vector2.ZERO,size),Rect2(origin,crop),Color(0.6,0.7,0.75))
	draw_rect(Rect2(Vector2.ZERO,size),Color(0.02,0.05,0.07,0.43))
	draw_set_transform(Vector2(holder.position.x,size.y-29),0,Vector2(1,0.2))
	draw_circle(Vector2.ZERO,22*holder.scale.x,Color(0,0,0,0.4),true,-1,true)
	draw_set_transform(Vector2.ZERO)
	draw_rect(Rect2(Vector2.ZERO, size), UiKit.LINE, false, 2)

func _process(dt: float) -> void:
	if not is_visible_in_tree(): return
	t += dt
	var fire := fmod(t, 3.5) > 2.7; var ph := fmod(t * 12, 1.0)
	view.set_state({"aim": aim_base + sin(t * 0.9) * 0.05, "moving": false, "recoil": (1.0 - ph) if fire else 0.0,
		"flash": 0.05 if fire and ph < 0.35 else 0.0, "firing": fire, "armed": Run.build.off != null})
	_place()
	queue_redraw()
