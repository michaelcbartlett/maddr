extends Node2D
const Art=preload("res://levels/bank_art.gd")
const FLOOR_SHADOW = preload("res://levels/furniture_shadow.gdshader")
var record: Dictionary
var kind: String
var sprite: Sprite2D
var facade_roof: Node2D
var floor_shadow: ColorRect
func setup(data: Dictionary, lamps: Array) -> void:
	record=data;kind=data.kind;position=Vector2(data.rect.get_center().x,data.rect.end.y)
	sprite=Sprite2D.new();sprite.texture=Art.texture(data.bank_asset);sprite.centered=false
	sprite.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	if kind == "bank_facade":
		facade_roof = Node2D.new()
		facade_roof.draw.connect(_draw_facade_roof)
		add_child(facade_roof)
	sprite.position=Vector2(-sprite.texture.get_width()/2.0,-sprite.texture.get_height());add_child(sprite)
	set_meta("reflection_foot_offset",Vector2.ZERO)
	if kind not in ["bank_facade", "bank_oak_panel"]: _add_floor_shadow(lamps)

func _add_floor_shadow(lamps: Array) -> void:
	var footprint: Vector2 = record.rect.size
	var contact := Vector2(0, -footprint.y * 0.3)
	var center := position + contact
	var direction := Vector2(0.8, 0.6)
	var closest := INF
	for lamp: Vector2 in lamps:
		var away := center - lamp
		if away.length_squared() < closest:
			closest = away.length_squared()
			direction = away.normalized()
	var cast := direction * minf(float(record.h) * 0.24, 42.0)
	var half_size := footprint * Vector2(0.47, 0.28)
	var margin := half_size + Vector2(18, 18)
	floor_shadow = ColorRect.new()
	floor_shadow.name = "FloorShadow"
	floor_shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	floor_shadow.z_index = -4
	floor_shadow.position = contact + cast.min(Vector2.ZERO) - margin
	floor_shadow.size = cast.abs() + margin * 2.0
	floor_shadow.visible = not record.broken
	var material := ShaderMaterial.new()
	material.shader = FLOOR_SHADOW
	material.set_shader_parameter("quad_size", floor_shadow.size)
	material.set_shader_parameter("contact_center", contact - floor_shadow.position)
	material.set_shader_parameter("half_footprint", half_size)
	material.set_shader_parameter("cast_offset", cast)
	floor_shadow.material = material
	add_child(floor_shadow)

## The robbed vault: the door stands open on its hinges.
func open_vault() -> void:
	sprite.texture = Art.texture("vault_open")

func _process(_dt: float) -> void:
	sprite.visible=not record.broken
	if floor_shadow != null: floor_shadow.visible = sprite.visible
	if facade_roof != null: facade_roof.visible = sprite.visible
	var wear:=1.0-float(record.hp)/maxf(1.0,float(record.max_hp))
	sprite.modulate=Color.WHITE.lerp(Color("#5c4437"),wear*0.2+float(record.char)*0.6)
	if record.flash>0.0:sprite.modulate=sprite.modulate.lightened(0.5)
	queue_redraw()
func _draw() -> void:
	var size: Vector2=record.rect.size
	if record.broken:
		for i in 9:
			var x:=sin(i*17.3)*size.x*0.48;var y:=cos(i*8.7)*size.y*0.5-size.y*0.4
			draw_line(Vector2(x,y),Vector2(x+12+(i%3)*6,y+4),Color("#755336"),3,true)
		return

## The front elevation leaves room for the roof behind it. Extend to the exact
## sides and rear of the ground collider so the alleys have a visible edge.
func _draw_facade_roof() -> void:
	var size: Vector2 = record.rect.size
	var roof := Rect2(-size.x * 0.5, -size.y, size.x, size.y - sprite.texture.get_height() + 30.0)
	var stone := Color("#a99b86")
	var joint := Color("#655d53")
	var slate := [Color("#535958"), Color("#4a5152"), Color("#5a5e5c")]
	facade_roof.draw_rect(roof, Color("#373e42"))
	var paving := Rect2(roof.position + Vector2(22, 24), roof.size - Vector2(44, 24))
	for row in ceili(paving.size.y / 42.0):
		var start_x := paving.position.x - (54.0 if row % 2 else 0.0)
		for column in ceili((paving.end.x - start_x) / 108.0):
			var slab := Rect2(start_x + column * 108.0, paving.position.y + row * 42.0, 106.0, 40.0).intersection(paving)
			facade_roof.draw_rect(slab, slate[(row * 7 + column * 5) % slate.size()])
			facade_roof.draw_line(slab.position, Vector2(slab.end.x, slab.position.y), Color("#717473"))
	# Limestone parapets with capstones at the two alley edges and the rear.
	for x in [roof.position.x, roof.end.x - 18.0]:
		facade_roof.draw_rect(Rect2(x, roof.position.y, 18.0, roof.size.y), stone)
		facade_roof.draw_rect(Rect2(x + 2.0, roof.position.y, 3.0, roof.size.y), stone.lightened(0.25))
		facade_roof.draw_rect(Rect2(x + 15.0, roof.position.y, 3.0, roof.size.y), joint)
		for y in range(int(roof.position.y) + 24, int(roof.end.y), 48):
			facade_roof.draw_rect(Rect2(x, y, 18, 2), joint)
	facade_roof.draw_rect(Rect2(roof.position.x, roof.position.y, roof.size.x, 18.0), stone)
	facade_roof.draw_rect(Rect2(roof.position.x, roof.position.y, roof.size.x, 3.0), stone.lightened(0.25))
	facade_roof.draw_rect(Rect2(roof.position.x, roof.position.y + 15.0, roof.size.x, 3.0), joint)
	for x in range(int(roof.position.x) + 48, int(roof.end.x), 56):
		facade_roof.draw_rect(Rect2(x, roof.position.y, 2, 18), joint)

func glows() -> Array:
	if record.broken:return []
	var at:=Vector2.ZERO;var color:=Color("#ffdc9a");var energy:=0.32
	match record.bank_asset:
		"teller":at=Vector2(-70,-139);color=Color("#a4e3a0")
		"oak_panel":at=Vector2(0,-65);energy=0.35
		"facade":
			return [{"pos":position+Vector2(-105,-170),"col":color,"e":0.65,"r":180.0,"glow":16.0},{"pos":position+Vector2(105,-170),"col":color,"e":0.65,"r":180.0,"glow":16.0}]
		_:return []
	return [{"pos":position+at,"col":color,"e":energy,"r":110.0,"glow":10.0}]
func wet_emissions() -> Array:
	var result: Array=[]
	for glow in glows():result.append({"pos":glow.pos+Vector2(0,85),"col":glow.col,"e":glow.e})
	return result
