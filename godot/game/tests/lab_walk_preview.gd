extends SceneTree
## Captures the lab hub's floor guide, chamber beacon, Doctor scale and camera pan.
func _initialize():call_deferred("_run")
func capture(name: String):
	await process_frame;await process_frame;await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://../.local/"+name+".png")
func _run():
	root.get_node("Run").new_run()
	var lab=load("res://ui/clone_lab.gd").new();root.add_child(lab);lab.set_process(false);lab.theme=load("res://ui/ui_kit.gd").theme()
	for spot in [["ready",lab.READY],["left",Vector2(330,345)],["right",Vector2(690,420)],["front",Vector2(470,505)],["chamber",Vector2(620,400)]]:
		lab.begin();lab.feet=spot[1]
		for i in 40:lab.tick(1.0/30.0)
		lab._pose(Vector2.RIGHT);await capture("lab-walk-"+spot[0])
	lab.guide_chamber=false;lab.begin();lab.guide_chamber=false;lab.tick(0.05);await capture("lab-walk-returning-player")
	lab.free();quit()
