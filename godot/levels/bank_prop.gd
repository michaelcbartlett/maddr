extends Node2D
const Art=preload("res://levels/bank_art.gd")
var record: Dictionary
var kind: String
var sprite: Sprite2D
var time:=0.0
func setup(data: Dictionary) -> void:
	record=data;kind=data.kind;position=Vector2(data.rect.get_center().x,data.rect.end.y)
	sprite=Sprite2D.new();sprite.texture=Art.texture(data.bank_asset);sprite.centered=false
	sprite.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.position=Vector2(-sprite.texture.get_width()/2.0,-sprite.texture.get_height());add_child(sprite)
	set_meta("reflection_foot_offset",Vector2.ZERO)
func _process(dt: float) -> void:
	time+=dt;sprite.visible=not record.broken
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
	draw_set_transform(Vector2(4,-size.y*0.4),0,Vector2(size.x*0.53,maxf(5.0,size.y*0.38)))
	draw_circle(Vector2.ZERO,1.0,Color(0.06,0.04,0.03,0.19));draw_set_transform(Vector2.ZERO)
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
