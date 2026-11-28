extends Control
## Walkable gothic hub, with a staged clone return and live wet-floor reflections.
signal launch
signal weapon_bench
signal leave
const TANK:=Vector2(373,300)
const PORTAL:=Vector2(676,317)
const PORTAL_ENTRY:=Vector2(650,398)
const BENCH:=Vector2(426,430)
const READY:=Vector2(465,410)
const WALK_AREA:=Rect2(265,320,455,195)
const WALK_POLYGON:=[Vector2(315,332),Vector2(485,322),Vector2(533,350),Vector2(620,387),Vector2(709,403),Vector2(692,452),Vector2(612,492),Vector2(466,515),Vector2(432,488),Vector2(420,430),Vector2(405,400),Vector2(355,370)]
const RETURN_TIME:=6.4
const GREEN:=Color("#77ffb0")
const LabRoom=preload("res://ui/lab_environment.gd")
var doctor: VillainView
var feet:=READY
var clock:=0.0
var phase:="idle"
var phase_time:=0.0
var last_result:=""
var _launch_sent:=false
var teleport_beam: ColorRect
var clone_beam: ColorRect
var arrival_fade: ColorRect
var room_back: TextureRect
var room_front: TextureRect
var clone: Sprite2D
var clone_reflection: Sprite2D
var reflection: Sprite2D
var reflected_doctor: VillainView
var reflection_view: SubViewport
var hud: Control
var shadows: Node2D
var _glass: StyleBoxFlat
var storm: Node

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visibility_changed.connect(_on_visibility_changed)
	_on_visibility_changed()

func _on_visibility_changed() -> void:
	if is_visible_in_tree():_build_room()
	if reflection_view!=null:
		reflection_view.render_target_update_mode=SubViewport.UPDATE_WHEN_PARENT_VISIBLE if is_visible_in_tree() else SubViewport.UPDATE_DISABLED

func _build_room() -> void:
	if room_back!=null:return
	room_back=LabRoom.plate();add_child(room_back)
	reflection_view=SubViewport.new();reflection_view.size=Vector2i(128,160);reflection_view.transparent_bg=true
	reflection_view.render_target_update_mode=SubViewport.UPDATE_ALWAYS;add_child(reflection_view)
	reflected_doctor=VillainView.new();reflection_view.add_child(reflected_doctor);reflected_doctor.position=Vector2(64,128)
	reflection=Sprite2D.new();reflection.texture=reflection_view.get_texture();reflection.centered=false;reflection.flip_v=true
	reflection.material=_reflection_material();add_child(reflection)
	clone_reflection=Sprite2D.new();clone_reflection.material=_reflection_material();add_child(clone_reflection)
	shadows=Node2D.new();add_child(shadows);shadows.draw.connect(_draw_shadows)
	doctor=VillainView.new();add_child(doctor)
	clone=Sprite2D.new();add_child(clone)
	var clone_path:="res://art/lab/scientist-clone-v1.png"
	if ResourceLoader.exists(clone_path):
		var source: Texture2D=load(clone_path)
		var bounds: Rect2i
		var metadata=JSON.parse_string(FileAccess.get_file_as_string(clone_path.trim_suffix(".png")+".json"))
		if metadata is Dictionary and metadata.has("opaque_bounds"):
			var b: Array=metadata.opaque_bounds;bounds=Rect2i(b[0],b[1],b[2],b[3])
		else:bounds=source.get_image().get_used_rect()
		var region:=AtlasTexture.new();region.atlas=source;region.region=bounds
		var lit:=CanvasTexture.new();lit.diffuse_texture=region
		var normal_path:=clone_path.trim_suffix(".png")+"_n.png"
		if ResourceLoader.exists(normal_path):
			var normal_region:=AtlasTexture.new();normal_region.atlas=load(normal_path);normal_region.region=bounds;lit.normal_texture=normal_region
		clone.texture=lit;clone_reflection.texture=region
		clone.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
		clone.offset=Vector2(0,-bounds.size.y*0.5)
		clone_reflection.offset=clone.offset
		clone.scale=Vector2.ONE*(69.0/maxf(1.0,bounds.size.y))
	room_front=LabRoom.plate(true);add_child(room_front)
	clone_beam=_make_beam();teleport_beam=_make_beam()
	hud=Control.new();hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);hud.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(hud);hud.draw.connect(_draw_hud)
	arrival_fade=ColorRect.new();arrival_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	arrival_fade.color=Color.BLACK;arrival_fade.mouse_filter=Control.MOUSE_FILTER_IGNORE;arrival_fade.visible=false;add_child(arrival_fade)
	_glass=StyleBoxFlat.new();_glass.bg_color=Color(0.23,0.75,0.84,0.08);_glass.border_color=Color(0.38,0.9,1,0.5)
	_glass.set_border_width_all(1);_glass.set_corner_radius_all(8)
	mouse_filter=Control.MOUSE_FILTER_STOP;focus_mode=Control.FOCUS_ALL
	storm=preload("res://ui/lab_storm.gd").new()
	storm.room=self;storm.plates.assign([room_back,room_front]);add_child(storm)

func _reflection_material() -> ShaderMaterial:
	var material:=ShaderMaterial.new();material.shader=preload("res://ui/lab_reflection.gdshader");return material

func _make_beam() -> ColorRect:
	var effect:=ColorRect.new();effect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);effect.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var shader:=ShaderMaterial.new();shader.shader=preload("res://ui/neural_beam.gdshader");effect.material=shader;effect.visible=false;add_child(effect)
	return effect

func _set_ray(effect: ColorRect,from: Vector2,to: Vector2,width: float,power: float) -> void:
	effect.visible=power>0.001
	var shader:=effect.material as ShaderMaterial
	shader.set_shader_parameter("canvas_size",size);shader.set_shader_parameter("beam_from",from);shader.set_shader_parameter("beam_to",to)
	shader.set_shader_parameter("beam_width",width);shader.set_shader_parameter("energy",power)
	shader.set_shader_parameter("progress",1.0);shader.set_shader_parameter("clock",clock)

func begin(receiving:=false,result:="") -> void:
	_build_room()
	last_result=result;phase="receiving" if receiving else "idle";phase_time=0.0;_launch_sent=false
	feet=TANK if receiving else READY
	doctor.set_items();reflected_doctor.set_items()
	_pose(Vector2.ZERO)

func _process(dt: float) -> void:
	if is_visible_in_tree():tick(dt)

func tick(dt: float) -> void:
	clock+=dt;phase_time+=dt
	var movement:=Vector2.ZERO
	if phase=="receiving":
		if phase_time>=RETURN_TIME:phase="idle";phase_time=0.0;feet=READY;Sfx.play("mind")
	elif phase=="teleport":
		if phase_time>=1.2 and not _launch_sent:_launch_sent=true;launch.emit()
	else:
		movement=Input.get_vector("move_left","move_right","move_up","move_down")
		feet=_walk(feet,movement*190.0*dt)
		if feet.distance_to(PORTAL_ENTRY)<26.0:enter_chamber()
	_pose(movement)

func _walk(from: Vector2,step: Vector2) -> Vector2:
	var result:=from
	for delta in [Vector2(step.x,0),Vector2(0,step.y)]:
		if Geometry2D.is_point_in_polygon(result+delta,PackedVector2Array(WALK_POLYGON)):result+=delta
	return result

func enter_chamber() -> void:
	if phase!="idle":return
	phase="teleport";phase_time=0.0;feet=PORTAL;Sfx.play("arrival")

func return_stage() -> String:
	if phase!="receiving":return phase
	if phase_time<1.1:return "memory"
	if phase_time<2.5:return "draining"
	if phase_time<3.1:return "doors"
	if phase_time<4.4:return "fall"
	if phase_time<4.7:return "floor"
	return "dressing"

func _pose(movement: Vector2) -> void:
	var returning:=phase=="receiving"
	var drain:=smoothstep(1.1,2.5,phase_time) if returning else 1.0
	for plate in [room_back,room_front]:
		var material:=plate.material as ShaderMaterial
		material.set_shader_parameter("clock",clock);material.set_shader_parameter("drain",drain)
		material.set_shader_parameter("vat_active",ResourceLoader.exists(LabRoom.EMPTY))
	doctor.visible=not returning or phase_time>=5.35
	doctor.position=READY if returning else feet
	doctor.scale=Vector2.ONE*lerpf(0.68,0.87,clampf((doctor.position.y-320.0)/190.0,0.0,1.0))
	doctor.modulate=Color(0.92,0.98,1.0)
	if phase=="teleport":doctor.modulate.a=1.0-smoothstep(0.3,1.1,phase_time)
	var pose={"time":clock,"moving":movement.length()>0.1,"move_velocity":movement*190.0,"move_speed":190.0,"walk_phase":clock*9.0,"aim":PI if movement.x<0 else 0.0,"flash":0.0,"recoil":0.0}
	for view in [doctor,reflected_doctor]:
		view.rig.relaxed_unarmed=true
		view.set_state(pose)
	reflection.visible=doctor.visible
	reflection.position=doctor.position+Vector2(-64*doctor.scale.x,-32*doctor.scale.y*0.38)
	reflection.scale=doctor.scale*Vector2(1,0.38)
	reflection.modulate=doctor.modulate
	_set_reflection(reflection,doctor.position.y)
	var fall:=smoothstep(3.1,4.3,phase_time) if returning else 1.0
	clone.visible=returning and phase_time<5.35 and clone.texture!=null
	clone.position=TANK+Vector2(38*fall,54*fall+sin(fall*PI)*8)
	clone.rotation=fall*PI*0.47
	clone.modulate=Color(0.55,0.89,1.0).lerp(Color.WHITE,drain)
	if returning and phase_time<3.1:clone.position.y+=sin(clock*1.7)*1.5
	clone_reflection.visible=clone.visible and fall>0.05
	clone_reflection.transform=Transform2D(Vector2(1,0),Vector2(0,-0.38),Vector2(0,354*1.38))*clone.transform
	_set_reflection(clone_reflection,354)
	var teleport_power:=sin(clampf(phase_time/1.2,0.0,1.0)*PI) if phase=="teleport" else 0.0
	var receive_power:=smoothstep(0.1,0.4,phase_time)*(1.0-smoothstep(0.8,1.1,phase_time)) if returning else 0.0
	_set_ray(teleport_beam,PORTAL,Vector2(PORTAL.x,183),18.0,teleport_power)
	_set_ray(clone_beam,Vector2(TANK.x,165),Vector2(TANK.x,237),4.0,receive_power*0.65)
	var fade:=0.0
	if returning:
		fade=maxf(1.0-smoothstep(0.0,0.45,phase_time),smoothstep(4.7,5.2,phase_time)*(1.0-smoothstep(5.5,6.3,phase_time)))
	arrival_fade.visible=fade>0.001;arrival_fade.color=Color(0,0,0,fade)
	hud.queue_redraw();shadows.queue_redraw()

func _set_reflection(sprite: Sprite2D,ground_y: float) -> void:
	var shader:=sprite.material as ShaderMaterial
	shader.set_shader_parameter("ground_y",ground_y);shader.set_shader_parameter("clock",clock)

func _gui_input(event: InputEvent) -> void:
	if phase!="idle":return
	if event.is_action_pressed("ui_accept") and feet.distance_to(BENCH)<85:
		weapon_bench.emit();accept_event()
	elif event.is_action_pressed("pause") or event.is_action_pressed("menu_back"):
		leave.emit();accept_event()

func _unhandled_input(event: InputEvent) -> void:
	if is_visible_in_tree():_gui_input(event)

func _text(at: Vector2,text: String,color:=Color("#c4d3dc"),font_size:=13) -> void:
	hud.draw_string(UiKit.mono(),at+Vector2(1,2),text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,Color(0,0,0,0.8))
	hud.draw_string(UiKit.mono(),at,text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,color)

func _draw_shadows() -> void:
	if doctor.visible:
		shadows.draw_set_transform(doctor.position,0,Vector2(1,0.22))
		shadows.draw_circle(Vector2.ZERO,22*doctor.scale.x,Color(0.02,0.03,0.06,0.3),true,-1,true)
		shadows.draw_set_transform(Vector2.ZERO)

func _draw_hud() -> void:
	_text(Vector2(24,29),"THE LAB",Color("#c0dadd"),18)
	if phase=="idle":
		_text(Vector2(25,519),"WASD / Left stick: move     Walk into chamber: next run     Esc: menu",Color("#b6cbd0"),12)
		if feet.distance_to(BENCH)<85:_text(Vector2(330,460),"Enter / A: weapon bench",GREEN)
	if last_result!="":_text(Vector2(24,48),last_result,Color("#b5bccb"),11)
	# Door halves are separate glass panels; water belongs to the vat shader.
	var doors:=smoothstep(2.5,3.1,phase_time) if phase=="receiving" else 1.0
	if doors<1.0:
		for side in [-1,1]:
			var x: float=TANK.x-29+(29 if side>0 else 0)+side*doors*28
			hud.draw_style_box(_glass,Rect2(x,210,29,94))
	if phase=="receiving" and phase_time>=1.1 and phase_time<2.7:
		for i in 6:
			var y:=302+fmod(clock*44+i*9,18)
			hud.draw_line(Vector2(374,y),Vector2(374,y+5),Color(0.2,0.9,1,0.3),1,true)
