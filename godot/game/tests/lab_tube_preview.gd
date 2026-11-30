extends SceneTree
## Captures a strip of the teleport tube through one ring cycle.
func _initialize():call_deferred("_run")
func _run():
	root.get_node("Run").new_run()
	var lab=load("res://ui/clone_lab.gd").new();root.add_child(lab);lab.set_process(false);lab.theme=load("res://ui/ui_kit.gd").theme()
	lab.begin();lab.guide_chamber=false
	var strip:=Image.create(8*130,170,false,Image.FORMAT_RGBA8)
	for i in 8:
		lab.tube_clock=i*2.7/8.0;lab._pose(Vector2.ZERO)
		await process_frame;await process_frame;await RenderingServer.frame_post_draw
		var frame:=root.get_texture().get_image();frame.convert(Image.FORMAT_RGBA8)
		strip.blit_rect(frame,Rect2i(612,170,130,170),Vector2i(i*130,0))
	strip.resize(strip.get_width()*2,strip.get_height()*2,Image.INTERPOLATE_NEAREST)
	strip.save_png("res://../.local/lab-tube-cycle.png")
	lab.free();quit()
