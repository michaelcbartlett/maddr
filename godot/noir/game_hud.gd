extends Control
var scene:Node3D
var lab:=false
const WHITE:=Color("eeeadd")
const RED:=Color("ee262e")
var font:Font=preload("res://fonts/bangers/Bangers-Regular.ttf")
func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);mouse_filter=Control.MOUSE_FILTER_IGNORE
func _process(_dt:float) -> void:queue_redraw()
func _draw() -> void:
	if not is_instance_valid(scene):return
	var scale_factor:=size.x/1280.0
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE*scale_factor)
	if lab:
		draw_string(font,Vector2(28,46),"THE LABORATORY",HORIZONTAL_ALIGNMENT_LEFT,-1,34,WHITE)
		draw_string(font,Vector2(28,77),"A NEW BODY. THE SAME BAD IDEA.",HORIZONTAL_ALIGNMENT_LEFT,-1,20,Color(.65,.65,.65))
		draw_string(font,Vector2(390,size.y/scale_factor-38),"WALK THROUGH THE ARCH TO RETURN TO THE CITY",HORIZONTAL_ALIGNMENT_LEFT,-1,23,WHITE)
		return
	draw_rect(Rect2(18,16,270,114),Color(0,0,0,.8))
	draw_string(font,Vector2(30,48),"HP %d / 30"%scene.player_health,HORIZONTAL_ALIGNMENT_LEFT,-1,30,WHITE)
	draw_rect(Rect2(30,60,240,17),Color(.12,.12,.12))
	draw_rect(Rect2(30,60,240*clampf(scene.player_health/30.0,0,1),17),RED)
	draw_rect(Rect2(30,60,240,17),WHITE,false,2)
	draw_string(font,Vector2(30,111),"SCRAP %d"%scene.scrap,HORIZONTAL_ALIGNMENT_LEFT,-1,26,WHITE)
	draw_string(font,Vector2(550,43),"WAVE %d"%scene.wave,HORIZONTAL_ALIGNMENT_CENTER,180,30,WHITE)
	draw_string(font,Vector2(595,84),str(ceili(scene.wave_left)),HORIZONTAL_ALIGNMENT_CENTER,90,42,WHITE)
	var bottom:=size.y/scale_factor-65
	for i in 2:
		var x:=28+i*96;var cooldown:float=scene.dash_cd if i==0 else scene.push_cd
		draw_rect(Rect2(x,bottom,82,47),Color(0,0,0,.85))
		draw_rect(Rect2(x,bottom,82,47),WHITE if cooldown<=0 else Color(.35,.35,.35),false,2)
		draw_string(font,Vector2(x+10,bottom+30),"DASH" if i==0 else "PUSH",HORIZONTAL_ALIGNMENT_LEFT,-1,23,WHITE)
		if cooldown>0:draw_rect(Rect2(x,bottom,82*clampf(cooldown/(.8 if i==0 else 1.0),0,1),47),Color(.05,.05,.05,.7))
	draw_string(font,Vector2(1020,40),"ESC / START  PAUSE",HORIZONTAL_ALIGNMENT_LEFT,-1,20,Color(.65,.65,.65))
