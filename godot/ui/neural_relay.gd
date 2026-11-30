extends Control
## First-pass death transition: head upload -> orbit relay -> lab downlink.
signal completed
const DURATION:=5.0
const GREEN:=Color("#83ffb0")
const NUB:=Vector2(477,290) ## bottom port of the satellite sprite drawn at (480,210)
const SATELLITE=preload("res://art/relay/satellite.png")
var satellite_region:=Rect2i()
var satellite_size:=Vector2.ZERO
var elapsed:=0.0
var head:=Vector2(480,300)
var battlefield: Texture2D
var done:=false
var beam: ColorRect
var beam_material: ShaderMaterial
var transition: ColorRect

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	satellite_region=SATELLITE.get_image().get_used_rect()
	satellite_size=Vector2(satellite_region.size)*280.0/maxf(1.0,satellite_region.size.x)
	beam=ColorRect.new();beam.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);beam.mouse_filter=Control.MOUSE_FILTER_IGNORE
	beam_material=ShaderMaterial.new();beam_material.shader=preload("res://ui/neural_beam.gdshader")
	beam.material=beam_material;beam.visible=false;add_child(beam)
	transition=ColorRect.new();transition.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	transition.mouse_filter=Control.MOUSE_FILTER_IGNORE;transition.color=Color.TRANSPARENT;add_child(transition)

func begin(origin: Vector2,frame: Texture2D=null) -> void:
	elapsed=0.0;done=false;head=origin.clamp(Vector2(30,90),Vector2(930,490));battlefield=frame
	if beam!=null:beam.visible=false
	if transition!=null:transition.color=Color.TRANSPARENT
	Sfx.play("mind");queue_redraw()

func _process(dt: float) -> void:
	if is_visible_in_tree():tick(dt)

func tick(dt: float) -> void:
	if done:return
	elapsed=minf(DURATION,elapsed+maxf(0.0,dt));queue_redraw()
	_update_ray()
	if elapsed>=DURATION:
		done=true;battlefield=null
		if beam!=null:beam.visible=false
		completed.emit()

func _satellite(at: Vector2,opacity:=1.0) -> void:
	draw_texture_rect_region(SATELLITE,Rect2(at-satellite_size*0.5,satellite_size),Rect2(satellite_region),Color(1,1,1,opacity))

func _wave(from: Vector2,to: Vector2,progress: float,power:=1.0) -> void:
	if beam==null:return
	beam.visible=not done and progress>0.001
	beam_material.set_shader_parameter("beam_from",from)
	beam_material.set_shader_parameter("canvas_size",size)
	beam_material.set_shader_parameter("beam_to",to)
	beam_material.set_shader_parameter("progress",progress)
	beam_material.set_shader_parameter("clock",elapsed)
	beam_material.set_shader_parameter("energy",smoothstep(0.0,0.08,progress)*power)

func _update_ray() -> void:
	var orbit_mix:=smoothstep(1.4,1.9,elapsed)
	if elapsed<1.65:_wave(head,Vector2(head.x,-30),smoothstep(0.55,1.05,elapsed),1.0-orbit_mix)
	elif elapsed<3.1:_wave(Vector2(477,580),NUB,smoothstep(1.65,2.8,elapsed))
	else:_wave(NUB,Vector2(680,580),smoothstep(3.1,4.6,elapsed))
	transition.color=Color(0,0,0,smoothstep(4.6,5.0,elapsed))

func _battlefield(opacity: float) -> void:
	if opacity<=0.0:return
	if battlefield!=null:draw_texture_rect(battlefield,Rect2(0,0,960,540),false,Color(1,1,1,opacity))
	else:
		draw_rect(Rect2(0,0,960,540),Color("#15212d",opacity))
		for i in 12:
			var h:=80.0+float((i*67)%140)
			draw_rect(Rect2(i*84,540-h,80,h),Color("#0b1521",opacity))
			for y in range(0,int(h)-15,24):draw_rect(Rect2(i*84+14,540-h+y+10,5,8),Color("#42676f",opacity*0.5))
	draw_rect(Rect2(0,0,960,540),Color(0.02,0.03,0.08,0.3*opacity))
	for i in 3:draw_arc(head,8+fmod(elapsed*35+i*12,36),PI,TAU,24,Color(GREEN,0.7*opacity),2)

func _orbit(opacity: float) -> void:
	if opacity<=0.0:return
	draw_rect(Rect2(0,0,960,540),Color("#080f22",opacity))
	for i in 70:
		var light:=0.4+0.35*sin(elapsed*0.5+i)
		draw_circle(Vector2((i*137+29)%960,(i*83+17)%400),0.7+float(i%3)*0.35,Color(0.6,0.72,0.9,opacity*light))
	for i in range(5,0,-1):draw_circle(Vector2(480,1010),650+i*3,Color(0.25,0.55,0.8,opacity*0.035))
	draw_circle(Vector2(480,1010),650,Color("#263c64",opacity))
	draw_arc(Vector2(480,1010),650,PI,TAU,96,Color("#6bacc0",opacity*0.7),3,true)
	for i in 4:draw_arc(Vector2(430+i*75,1015+i*8),650,PI*1.25,PI*1.75,48,Color(0.5,0.7,0.85,opacity*0.11),5,true)
	_satellite(Vector2(480,210),opacity)
	var pulse:=0.5+0.5*sin(elapsed*9)
	draw_arc(NUB,15+pulse*5,0,TAU,32,Color(GREEN,opacity*0.3),1.5,true)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("#080f22"))
	var orbit_mix:=smoothstep(1.4,1.9,elapsed)
	_battlefield(1.0-orbit_mix);_orbit(orbit_mix)
	var caption:="NEURAL UPLOAD" if elapsed<1.65 else ("MEMORY RECEIVED" if elapsed<3.1 else "TRANSMITTING TO LAB")
	draw_string(UiKit.mono(),Vector2(30,510),caption,HORIZONTAL_ALIGNMENT_LEFT,-1,18,GREEN)
