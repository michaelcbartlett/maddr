extends SceneTree
## Lighting demo for the clay pilot: the staged clay Doctor and cop on the night street, one warm light orbiting
## them so the MoGe normal maps show, plus a projected-shadow prototype (silhouette laid on the floor away from
## the light). Writes frames and an orbit.gif-ready sequence to .local/clay-pilot/orbit/.
##   Godot --path . --script res://game/tests/clay_light_orbit.gd
const OUT="res://../.local/clay-pilot/orbit/"
const FRAMES:=36
var a
var scene
var figures: Array=[]   # {node, sprite, shadow, meta}
var light: PointLight2D
var bulb: Node2D

## Soft dark patch where the soles meet the floor: grounds the figure whatever direction the cast shadow takes.
class Contact extends Node2D:
	var half_width:=20.0
	func _draw() -> void:
		for i in 16:
			var k:=1.0-i/16.0
			draw_set_transform(Vector2.ZERO,0.0,Vector2(half_width*(0.35+0.65*k),half_width*0.3*(0.35+0.65*k)))
			draw_circle(Vector2.ZERO,1.0,Color(0,0,0,0.07))
		draw_set_transform(Vector2.ZERO)

class Bulb extends Node2D:
	func _draw() -> void:
		draw_circle(Vector2.ZERO,7.0,Color(1.0,0.86,0.55,0.35));draw_circle(Vector2.ZERO,3.5,Color(1.0,0.95,0.8))

func _initialize() -> void:call_deferred("_run")

func clay(kind: String,at: Vector2) -> void:
	var meta: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://art/enemies/%s/%s_idle.json"%[kind,kind]))
	var path:="res://art/enemies/%s/%s_idle"%[kind,kind]
	var tex:=CanvasTexture.new()
	tex.diffuse_texture=ImageTexture.create_from_image(Image.load_from_file(ProjectSettings.globalize_path(path+".png")))
	tex.normal_texture=ImageTexture.create_from_image(Image.load_from_file(ProjectSettings.globalize_path(path+"_n.png")))
	var d: float=float(meta.get("density",1))
	# Grounding, matched to the H3 lighting references (725): each boot gets its own tight dark sliver on the
	# side away from the light, and the long cast shadow starts from the middle of the stance, between the boots.
	var img:=Image.load_from_file(ProjectSettings.globalize_path(path+".png"))
	var oy:=int(meta.origin[1]);var lows: Array=[]
	for x in int(meta.frame_width):
		for y in range(oy,maxi(0,oy-int(40*d)),-1):
			if img.get_pixel(x,y).a>0.5:lows.append(Vector2(x,y));break
	lows.sort_custom(func(p,q):return p.x<q.x)
	# Split the sole line into two boots at the widest gap (or the middle when the boots touch).
	var cut:=lows.size()/2;var gap:=0.0
	for k in range(1,lows.size()):
		if lows[k].x-lows[k-1].x>gap:gap=lows[k].x-lows[k-1].x;cut=k
	if gap<3.0*d:cut=lows.size()/2
	var boots: Array=[]
	for part in [lows.slice(0,cut),lows.slice(cut)]:
		var xs: Array=part.map(func(p):return p.x);var ys: Array=part.map(func(p):return p.y)
		boots.append({"at":Vector2((xs.min()+xs.max())/2.0,ys.max()),"half":(xs.max()-xs.min())/2.0})
	var contacts: Array=[]
	for b in boots:
		var c:=Contact.new();c.z_index=-1;a.actors.add_child(c);c.half_width=maxf(4.0,b.half/d*1.05)
		var rest: Vector2=at+(b.at-Vector2(meta.origin[0],oy))/d
		c.position=rest;c.set_meta("rest",rest);contacts.append(c)
	var stance: Vector2=(boots[0].at+boots[1].at)/2.0   # texels: middle of the stance, between the soles
	var shadow:=Sprite2D.new();shadow.texture=tex.diffuse_texture;shadow.centered=false;shadow.region_enabled=true
	shadow.offset=-stance;shadow.set_meta("pivot",at+(stance-Vector2(meta.origin[0],oy))/d)
	shadow.modulate=Color(1,1,1,0.55);shadow.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	var soft:=ShaderMaterial.new();soft.shader=preload("res://fx/soft_shadow.gdshader")
	var size:=Vector2(img.get_width(),img.get_height());soft.set_shader_parameter("texel",Vector2.ONE/size)
	soft.set_shader_parameter("pivot_v",stance.y/size.y)
	var top_row:=img.get_region(Rect2i(0,0,int(meta.frame_width),int(meta.frame_height))).get_used_rect().position.y
	soft.set_shader_parameter("span_v",(stance.y-top_row)/size.y);soft.set_shader_parameter("max_blur",16.0*d)
	shadow.material=soft
	shadow.position=at;shadow.z_index=-1;a.actors.add_child(shadow)
	var node:=Node2D.new();node.position=at;a.actors.add_child(node)
	var sprite:=Sprite2D.new();sprite.texture=tex;sprite.centered=false;sprite.region_enabled=true
	sprite.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR;sprite.scale=Vector2.ONE/d;sprite.offset=-Vector2(meta.origin[0],meta.origin[1])
	node.add_child(sprite)
	figures.append({"node":node,"sprite":sprite,"shadow":shadow,"meta":meta,"density":d,"contacts":contacts})

func pose(step: int) -> void:
	var lp: Vector2=light.global_position
	for f in figures:
		var meta: Dictionary=f.meta;var i:=step%int(meta.frame_count)
		var rect:=Rect2(i*meta.frame_width,0,meta.frame_width,meta.frame_height)
		f.sprite.region_rect=rect;f.shadow.region_rect=rect
		var size: Vector2=f.shadow.texture.get_size()
		f.shadow.material.set_shader_parameter("region",Vector4(rect.position.x/size.x,0,rect.size.x/size.x,1))
		f.shadow.material.set_shader_parameter("pivot_v",float(f.shadow.offset.y*-1)/size.y)
		# Projected shadow: the silhouette's "up" is laid along the floor, pointing away from the light.
		var foot: Vector2=f.shadow.get_meta("pivot");var away:=(foot-lp)
		var reach:=clampf(110.0/maxf(away.length(),40.0),0.3,0.75)   # closer light = longer shadow, capped so it stays a floor shadow
		var v:=away.normalized()*Vector2(1.0,0.55)                    # the floor is foreshortened in the 3/4 view
		var s: float=1.0/f.density
		f.shadow.transform=Transform2D(Vector2(s,0),-v*reach*s,foot)
		f.shadow.modulate.a=clampf(0.8-away.length()/900.0,0.25,0.6)   # the blur thins it, so start a little stronger
		# Each boot's sliver leans a little away from the light, so the dark edge sits on the shadow side.
		for c in f.contacts:c.position=c.get_meta("rest")+away.normalized()*Vector2(2.5,1.2)

func _run() -> void:
	root.size=Vector2i(1920,1080);DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var run=root.get_node("Run");run.save_slots=load("res://game/save_slots.gd").new(true);run.new_run()
	scene=load("res://game/main.tscn").instantiate();root.add_child(scene);current_scene=scene
	scene.set_process(false);scene._auto=0;a=scene.arena;a.set_process(false);scene.lab_s.set_process(false);scene.relay_s.set_process(false)
	a.character_studio=true;a.studio_outdoors=true;a.studio_waves=true;a.arena_run=true
	run.wave=11;scene._start_wave();a.spawn_t=9999;a.banner_t=0;a.siren_t=0;scene._show("play")
	if a.teleport_arrival!=null:a.teleport_arrival.reset(a)
	await process_frame
	var center:=Vector2(1600,1180);a.P.x=center.x;a.P.y=center.y+400
	a._sync(0.016);a.villain.visible=false;a.lights.begin()   # street lamps off: this light is the only one
	a.ambient.color=Color(0.30,0.33,0.42)                       # a darker night so the moving light reads
	clay("doctor_clay",center+Vector2(-40,40));clay("cop_clay",center+Vector2(70,40))
	light=PointLight2D.new();light.texture=preload("res://fx/light_pool.gd").light_tex();light.texture_scale=3.2
	light.energy=2.4;light.color=Color(1.0,0.84,0.6);light.height=55.0;a.add_child(light)
	bulb=Bulb.new();var unlit:=CanvasItemMaterial.new();unlit.light_mode=CanvasItemMaterial.LIGHT_MODE_UNSHADED;bulb.material=unlit;a.add_child(bulb)
	bulb.z_index=10
	a.cam.zoom=Vector2.ONE*2.4;a.cam.position=center+Vector2(15,-10);a.cam.reset_smoothing();a.cam.force_update_scroll()
	var debug:=OS.get_cmdline_user_args().has("--debug")
	if debug:
		for f in figures:
			var mark:=Bulb.new();mark.material=unlit;mark.z_index=20;mark.modulate=Color(1,0,0);mark.scale=Vector2.ONE*0.5;a.add_child(mark);mark.global_position=f.node.position
	for step in (range(1) if debug else range(FRAMES)):
		paused=false
		var ang: float=-PI/2 if debug else TAU*step/FRAMES
		light.global_position=center+Vector2(cos(ang)*150.0,sin(ang)*85.0-20.0);bulb.global_position=light.global_position
		pose(step*2);bulb.queue_redraw()
		await process_frame;await process_frame;await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OUT+"frame_%02d.png"%step)
	print("ORBIT FRAMES ",FRAMES)
	scene.free();quit()
