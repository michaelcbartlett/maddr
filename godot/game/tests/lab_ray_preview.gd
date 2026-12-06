extends SceneTree
var failures:=0
func _initialize():call_deferred("_run")
func capture(name: String):
	await process_frame;await process_frame;await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://../.local/"+name+".png")
func _run():
	root.size = Vector2i(960, 540)
	await process_frame
	root.get_node("Run").new_run()
	var lab=load("res://ui/clone_lab.gd").new();root.add_child(lab);lab.set_process(false);lab.theme=load("res://ui/ui_kit.gd").theme()
	lab.begin();lab.clock=2.1;lab.queue_redraw();await capture("lab-room-revised")
	lab.begin(true);lab.tick(1.4);await capture("lab-clone-ray-revised")
	for moment in [2.7,3.8,4.4,5.25,5.9,6.5]:
		lab.begin(true);lab.tick(moment);await capture("lab-clone-return-%.2f"%moment)
	lab.begin();lab.feet=Vector2(500,440);lab._pose(Vector2.RIGHT);await capture("lab-walking-reflection")
	var reflected_picture:=root.get_texture().get_image()
	lab.reflection.visible=false;await capture("lab-walking-no-reflection")
	var plain_picture:=root.get_texture().get_image();var changed:=0
	for y in range(441,478):
		for x in range(472,528):
			var difference:=reflected_picture.get_pixel(x,y)-plain_picture.get_pixel(x,y)
			if absf(difference.r)+absf(difference.g)+absf(difference.b)>0.002:changed+=1
	if changed<20:push_error("The live scientist reflection must affect the tiles below his feet");failures+=1
	print("LIVE REFLECTION: %d floor pixels affected"%changed)
	lab.reflection.visible=true
	lab.begin();lab.enter_chamber();lab.tick(0.6);await capture("lab-teleport-ray-revised")
	lab.visible=false
	var relay=load("res://ui/neural_relay.gd").new();root.add_child(relay);relay.set_process(false)
	for time in [0.9,1.65,2.4,3.9,4.95]:
		relay.begin(Vector2(480,300));relay.tick(time);await capture("lab-relay-%.2f"%time)
	relay.visible=false
	# The rounded tip must emit beyond its endpoint; far corners stay unaffected.
	var base:=ColorRect.new();base.color=Color("#16202c");base.size=Vector2(960,540);root.add_child(base)
	var ray:=ColorRect.new();ray.size=Vector2(960,540);var material:=ShaderMaterial.new();material.shader=load("res://ui/neural_beam.gdshader");ray.material=material;root.add_child(ray)
	material.set_shader_parameter("beam_from",Vector2(480,400));material.set_shader_parameter("beam_to",Vector2(480,140));material.set_shader_parameter("clock",1.0)
	await capture("lab-beam-rounded-caps")
	var picture:=root.get_texture().get_image()
	if picture.get_pixel(480,130).g<0.3:push_error("Beam tip must glow past the terminal point rather than cut flat");failures+=1
	if picture.get_pixel(10,10).g>0.16:push_error("Beam must not tint the whole rectangular quad");failures+=1
	ray.free();base.free();relay.free();lab.free()
	print("LAB RAY VISUAL CHECK: %d failures"%failures);quit(1 if failures else 0)
