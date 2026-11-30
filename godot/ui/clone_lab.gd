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
var intel_btn: Button
var intel_s: Control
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
var floor_guide: Node2D
var chamber_glow: Node2D
var guide_chamber:=true
var chamber_light: PointLight2D
var lamp_light: PointLight2D
var candle_light: PointLight2D
const DOCTOR_LIGHT_MASK:=2
## Follow camera: the stage is drawn slightly oversized so a small pan never
## shows its edges. The painted room is one flat plate (its foreground mask is
## too rough to slide without tearing the desks), so parallax lives in the
## distant storm sky behind the window instead.
const OVERSCAN:=1.04
const CAMERA_PAN:=Vector2(11,4)
const SKY_PARALLAX:=0.7
var world: Node2D
var camera:=Vector2.ZERO
var tube_clock:=0.0
var floor_shade: ColorRect
## Depth scale for the Doctor: matched to the vat clones near the back wall and
## the worktables at the front, so he stands in the room instead of on top of it.
const DEPTH_NEAR:=Vector2(515,1.32)
const DEPTH_FAR:=Vector2(320,0.98)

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
	world=Node2D.new();add_child(world)
	room_back=_stage_plate(LabRoom.plate());world.add_child(room_back)
	# Walkable floor reads as a lit work area with a painted safety line.
	floor_shade=ColorRect.new();floor_shade.mouse_filter=Control.MOUSE_FILTER_IGNORE;floor_shade.size=UiKit.DESIGN
	var shade:=ShaderMaterial.new();shade.shader=preload("res://ui/lab_floor_guide.gdshader");floor_shade.material=shade
	shade.set_shader_parameter("poly",PackedVector2Array(WALK_POLYGON));shade.set_shader_parameter("count",WALK_POLYGON.size())
	world.add_child(floor_shade)
	floor_guide=Node2D.new();floor_guide.material=_additive();world.add_child(floor_guide);floor_guide.draw.connect(_draw_floor_guide)
	reflection_view=SubViewport.new();reflection_view.size=Vector2i(128,160);reflection_view.transparent_bg=true
	reflection_view.render_target_update_mode=SubViewport.UPDATE_ALWAYS;add_child(reflection_view)
	reflected_doctor=VillainView.new();reflection_view.add_child(reflected_doctor);reflected_doctor.position=Vector2(64,128)
	reflection=Sprite2D.new();reflection.texture=reflection_view.get_texture();reflection.centered=false;reflection.flip_v=true
	reflection.material=_reflection_material();world.add_child(reflection)
	clone_reflection=Sprite2D.new();clone_reflection.material=_reflection_material();world.add_child(clone_reflection)
	shadows=Node2D.new();world.add_child(shadows);shadows.draw.connect(_draw_shadows)
	doctor=VillainView.new();world.add_child(doctor)
	chamber_light=_room_light(Color(0.35,0.95,1.0),1.15,3.2)
	lamp_light=_room_light(Color(1.0,0.66,0.32),0.8,2.6)
	candle_light=_room_light(Color(1.0,0.72,0.4),0.55,2.0)
	chamber_light.position=Vector2(676,300);lamp_light.position=Vector2(110,330);candle_light.position=Vector2(890,400)
	clone=Sprite2D.new();world.add_child(clone)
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
	room_front=_stage_plate(LabRoom.plate(true));world.add_child(room_front)
	clone_beam=_make_beam();teleport_beam=_make_beam()
	chamber_glow=Node2D.new();chamber_glow.material=_additive();world.add_child(chamber_glow);chamber_glow.draw.connect(_draw_chamber_glow)
	hud=Control.new();hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);hud.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(hud);hud.draw.connect(_draw_hud)
	arrival_fade=ColorRect.new();arrival_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	arrival_fade.color=Color.BLACK;arrival_fade.mouse_filter=Control.MOUSE_FILTER_IGNORE;arrival_fade.visible=false;add_child(arrival_fade)
	_glass=StyleBoxFlat.new();_glass.bg_color=Color(0.23,0.75,0.84,0.08);_glass.border_color=Color(0.38,0.9,1,0.5)
	_glass.set_border_width_all(1);_glass.set_corner_radius_all(8)
	mouse_filter=Control.MOUSE_FILTER_STOP;focus_mode=Control.FOCUS_ALL
	storm=preload("res://ui/lab_storm.gd").new()
	storm.room=self;storm.plates.assign([room_back,room_front]);add_child(storm)
	intel_btn=UiKit.button("Intel · 0",_open_intel,true);intel_btn.position=Vector2(772,14);intel_btn.custom_minimum_size=Vector2(164,34);add_child(intel_btn)
	intel_s=preload("res://ui/intel_screen.gd").new();add_child(intel_s)
	intel_s.closed.connect(func():intel_btn.text="Intel · %d" % Run.intel.unspent;grab_focus();hud.queue_redraw())

func _stage_plate(plate: TextureRect) -> TextureRect:
	# Inside the camera node, plates use the fixed design size instead of anchors.
	plate.set_anchors_preset(Control.PRESET_TOP_LEFT);plate.position=Vector2.ZERO;plate.size=UiKit.DESIGN
	return plate

func _update_camera(dt: float) -> void:
	var half:=UiKit.DESIGN*0.5
	var target:=Vector2(clampf((feet.x-half.x)/240.0,-1.0,1.0)*CAMERA_PAN.x,clampf((feet.y-420.0)/100.0,-1.0,1.0)*CAMERA_PAN.y)
	if phase=="receiving":target=Vector2.ZERO
	camera=camera.lerp(target,1.0-exp(-3.0*dt)) if dt>0.0 else target
	world.transform=Transform2D(0.0,Vector2.ONE*OVERSCAN,0.0,half-half*OVERSCAN-camera)
	# The sky is far away: shift its clouds and rain back against the pan.
	for plate in [room_back,room_front]:
		(plate.material as ShaderMaterial).set_shader_parameter("sky_shift",camera*SKY_PARALLAX/UiKit.DESIGN)

func _additive() -> CanvasItemMaterial:
	var material:=CanvasItemMaterial.new();material.blend_mode=CanvasItemMaterial.BLEND_MODE_ADD;return material

func _room_light(color: Color,energy: float,reach: float) -> PointLight2D:
	# The room plates are unshaded paintings; these lights only touch the
	# Doctor's normal-mapped art so he takes the room's cyan and candle colour.
	var light:=PointLight2D.new();light.texture=_light_texture();light.texture_scale=reach
	light.color=color;light.energy=energy;light.height=60.0
	light.range_item_cull_mask=DOCTOR_LIGHT_MASK;world.add_child(light);return light

static var _soft_light: GradientTexture2D
static func _light_texture() -> GradientTexture2D:
	if _soft_light==null:
		_soft_light=GradientTexture2D.new();_soft_light.width=256;_soft_light.height=256
		_soft_light.fill=GradientTexture2D.FILL_RADIAL;_soft_light.fill_from=Vector2(0.5,0.5);_soft_light.fill_to=Vector2(1.0,0.5)
		var gradient:=Gradient.new();gradient.set_color(0,Color.WHITE);gradient.set_color(1,Color(1,1,1,0))
		gradient.add_point(0.45,Color(0.45,0.45,0.45,1));_soft_light.gradient=gradient
	return _soft_light

static func _set_light_mask(node: Node,mask: int) -> void:
	if node is CanvasItem:(node as CanvasItem).light_mask=mask
	for child in node.get_children():_set_light_mask(child,mask)

func _reflection_material() -> ShaderMaterial:
	var material:=ShaderMaterial.new();material.shader=preload("res://ui/lab_reflection.gdshader");return material

func _make_beam() -> ColorRect:
	var effect:=ColorRect.new();effect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);effect.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var shader:=ShaderMaterial.new();shader.shader=preload("res://ui/neural_beam.gdshader");effect.material=shader;effect.visible=false;world.add_child(effect)
	effect.set_anchors_preset(Control.PRESET_TOP_LEFT);effect.position=Vector2.ZERO;effect.size=UiKit.DESIGN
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
	tooltip_text="\n".join(Run.depot_unlock_rows().map(func(row):return "%s: %s · %s" % [row.name,row.effect,"Unlocked for purchase in the depot" if row.earned else row.requirement]))
	intel_btn.text="Intel · %d" % Run.intel.unspent
	intel_btn.disabled=phase!="idle"
	intel_s.hide()
	feet=TANK if receiving else READY
	doctor.set_items();reflected_doctor.set_items()
	_set_light_mask(doctor,DOCTOR_LIGHT_MASK)
	camera=Vector2.ZERO;_update_camera(0.0)
	var slots=Run.save_slots
	guide_chamber=slots==null or slots.active_slot==0 or int(slots.summary(slots.active_slot).get("runs_started",0))<2
	_pose(Vector2.ZERO)

func _process(dt: float) -> void:
	if is_visible_in_tree():tick(dt)

func tick(dt: float) -> void:
	if intel_s!=null and intel_s.visible:return
	clock+=dt;phase_time+=dt
	# Rings in the teleport tube race once the Doctor steps in.
	tube_clock+=dt*(1.0+3.0*smoothstep(0.0,0.5,phase_time) if phase=="teleport" else 1.0)
	var movement:=Vector2.ZERO
	if phase=="receiving":
		if phase_time>=RETURN_TIME:phase="idle";phase_time=0.0;feet=READY;Sfx.play("mind")
	elif phase=="teleport":
		if phase_time>=1.2 and not _launch_sent:_launch_sent=true;launch.emit()
	else:
		movement=Input.get_vector("move_left","move_right","move_up","move_down")
		feet=_walk(feet,movement*190.0*dt)
		if feet.distance_to(PORTAL_ENTRY)<26.0:enter_chamber()
	_update_camera(dt)
	intel_btn.disabled=phase!="idle"
	_pose(movement)

func _walk(from: Vector2,step: Vector2) -> Vector2:
	var result:=from
	for delta in [Vector2(step.x,0),Vector2(0,step.y)]:
		if Geometry2D.is_point_in_polygon(result+delta,PackedVector2Array(WALK_POLYGON)):result+=delta
	return result

func enter_chamber() -> void:
	if phase!="idle" or (intel_s!=null and intel_s.visible):return
	phase="teleport";phase_time=0.0;feet=PORTAL;Sfx.play("arrival")

func return_stage() -> String:
	if phase!="receiving":return phase
	if phase_time<1.1:return "memory"
	if phase_time<2.5:return "draining"
	if phase_time<3.1:return "doors"
	if phase_time<4.4:return "fall"
	if phase_time<4.7:return "floor"
	return "dressing"

func _open_intel() -> void:
	if phase!="idle":return
	var projects: Array=Run.depot_unlock_rows()
	if projects.any(func(row):return not row.earned and Run.unlocks.is_unlocked("item",row.id)):intel_s.catalog_filter.select(1)
	intel_s.open()

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event.is_action_pressed("ability_menu"):return
	if intel_s!=null and intel_s.visible:intel_s.close()
	else:_open_intel()
	get_viewport().set_input_as_handled()

func _pose(movement: Vector2) -> void:
	var returning:=phase=="receiving"
	var drain:=smoothstep(1.1,2.5,phase_time) if returning else 1.0
	for plate in [room_back,room_front]:
		var material:=plate.material as ShaderMaterial
		material.set_shader_parameter("clock",clock);material.set_shader_parameter("drain",drain)
		material.set_shader_parameter("tube_clock",tube_clock)
		material.set_shader_parameter("vat_active",ResourceLoader.exists(LabRoom.EMPTY))
	doctor.visible=not returning or phase_time>=5.35
	doctor.position=READY if returning else feet
	doctor.scale=Vector2.ONE*depth_scale(doctor.position.y)
	# Ambient is the room's dim stone; the coloured lights supply the rest.
	doctor.modulate=Color(0.74,0.78,0.86)
	var chamber_near:=1.0-smoothstep(60.0,260.0,doctor.position.distance_to(PORTAL_ENTRY))
	chamber_light.energy=(0.75+0.25*sin(clock*2.1))*(1.0+chamber_near*0.4)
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
	var shade:=floor_shade.material as ShaderMaterial
	floor_shade.visible=not (phase=="receiving" and phase_time<5.35)
	shade.set_shader_parameter("feet",feet);shade.set_shader_parameter("clock",clock)
	hud.queue_redraw();shadows.queue_redraw();floor_guide.queue_redraw();chamber_glow.queue_redraw()

static func depth_scale(y: float) -> float:
	return lerpf(DEPTH_FAR.y,DEPTH_NEAR.y,clampf((y-DEPTH_FAR.x)/(DEPTH_NEAR.x-DEPTH_FAR.x),0.0,1.0))

func _set_reflection(sprite: Sprite2D,ground_y: float) -> void:
	var shader:=sprite.material as ShaderMaterial
	shader.set_shader_parameter("ground_y",ground_y);shader.set_shader_parameter("clock",clock)

func _gui_input(event: InputEvent) -> void:
	if phase!="idle" or (intel_s!=null and intel_s.visible):return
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
	if not doctor.visible:return
	var s:=doctor.scale.x
	var fade:=doctor.modulate.a
	# Cast shadow: the chamber is the key light, so he throws a soft shadow away from it.
	var away:=(doctor.position-chamber_light.position).normalized()
	var lean:=away*clampf(160.0/maxf(40.0,doctor.position.distance_to(chamber_light.position)),0.25,0.8)
	for i in 4:
		var t:=float(i)/3.0
		shadows.draw_set_transform(doctor.position+lean*Vector2(30,10)*s*t,lean.angle()*0.25,Vector2(1,0.26))
		shadows.draw_circle(Vector2.ZERO,(20+10*t)*s,Color(0.01,0.02,0.05,0.12*fade),true,-1,true)
	# Contact shadow: a dark core right under the shoes keeps him on the tiles.
	shadows.draw_set_transform(doctor.position,0,Vector2(1,0.24))
	shadows.draw_circle(Vector2.ZERO,24*s,Color(0.01,0.02,0.05,0.22*fade),true,-1,true)
	shadows.draw_circle(Vector2.ZERO,15*s,Color(0.0,0.01,0.03,0.45*fade),true,-1,true)
	shadows.draw_set_transform(Vector2.ZERO)

func _draw_floor_guide() -> void:
	if phase=="receiving" and phase_time<5.35:return
	var pulse:=0.85+0.15*sin(clock*1.6)
	# Dashed safety line, brighter where the Doctor is close to it.
	for i in WALK_POLYGON.size():
		var a: Vector2=WALK_POLYGON[i];var b: Vector2=WALK_POLYGON[(i+1)%WALK_POLYGON.size()]
		var steps:=maxi(1,int(a.distance_to(b)/14.0))
		for j in steps:
			var p0:=a.lerp(b,float(j)/steps);var p1:=a.lerp(b,(j+0.55)/steps)
			var near:=1.0-smoothstep(30.0,120.0,p0.distance_to(feet))
			var open_floor:=1.0-smoothstep(405.0,435.0,p0.y)
			floor_guide.draw_line(p0,p1,Color(0.35,0.95,1.0)*(0.4+0.5*near)*pulse*open_floor,2.4,true)
	# Rings roll outward across the floor from the entry spot. They live on the
	# floor layer so the Doctor stands on top of them, not behind them.
	if guide_chamber and phase=="idle":
		var beat:=fmod(clock,1.6)/1.6
		for k in 3:
			var t:=fmod(beat+k/3.0,1.0)
			LabRoom.ellipse(floor_guide,PORTAL_ENTRY,Vector2(18+46*t,6+15*t),Color(0.3,1.0,0.75,0.9*(1.0-t)),2.5)

func _draw_chamber_glow() -> void:
	if not guide_chamber or phase!="idle":return
	var glow:=0.75+0.25*sin(clock*3.4)
	# Pad and glass breathe in cyan so the chamber is the obvious first stop.
	for r in [1.0,0.75,0.5]:
		LabRoom.ellipse(chamber_glow,Vector2(676,320),Vector2(68,17)*r,Color(0.2,0.85,1.0,0.4*glow),3.0)
	# Bobbing chevrons above the chamber.
	var bob:=sin(clock*4.0)*5.0
	for k in 3:
		var y:=214.0+bob+k*12.0
		var c:=Color(0.35,1.0,0.8,(0.35+0.25*k)*glow)
		chamber_glow.draw_polyline(PackedVector2Array([Vector2(664,y),Vector2(676,y+8),Vector2(688,y)]),c,3.0,true)

func _draw_hud() -> void:
	_text(Vector2(24,29),"THE LAB",Color("#c0dadd"),18)
	if phase=="idle":
		if guide_chamber:
			var label:="TELEPORT CHAMBER"
			var w:=UiKit.mono().get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x
			var at:=world.transform*Vector2(676-w*0.5,200+sin(clock*4.0)*5.0)
			hud.draw_rect(Rect2(at+Vector2(-6,-13),Vector2(w+12,18)),Color(0.0,0.04,0.06,0.7))
			_text(at,label,GREEN.lerp(Color.WHITE,0.3*(0.5+0.5*sin(clock*3.4))),12)
		if feet.distance_to(BENCH)<85:_text(Vector2(330,460),"Enter / A: weapon bench",GREEN)
	if last_result!="":_text(Vector2(24,48),last_result,Color("#b5bccb"),11)
	var depot_unlocks: String=Run.depot_unlock_summary()
	if depot_unlocks!="":_text(Vector2(24,67),"DEPOT UNLOCKED · "+depot_unlocks,GREEN,10)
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
