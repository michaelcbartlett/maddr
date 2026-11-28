extends SceneTree
const OUT="res://../.local/lab-storm-refined/"
func _initialize() -> void:call_deferred("_run")
func _run() -> void:
	root.size=Vector2i(960,540)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var lab=load("res://ui/clone_lab.gd").new();root.add_child(lab);current_scene=lab
	lab.begin();lab.set_process(false);lab.storm.set_process(false)
	lab.storm.clock=2.0;lab.storm.next_flash=999.0;lab.storm.rng.seed=42
	for frame in 120:
		lab.clock=2.0+frame/30.0;lab._pose(Vector2.ZERO)
		if frame==60:lab.storm.flash();lab.storm.next_flash=999.0
		lab.storm.tick(1.0/30.0)
		await process_frame;await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OUT+"%03d.png"%frame)
	print("STORM PREVIEW: 120 frames")
	lab.queue_free();await process_frame;current_scene=null
	await process_frame;call_deferred("quit")
