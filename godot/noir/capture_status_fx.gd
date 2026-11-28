extends SceneTree
func _initialize() -> void:call_deferred("run")
func run() -> void:
	var args:=OS.get_cmdline_user_args();var index:=args.find("--capture-dir")
	assert(index>=0);var folder:String=args[index+1];DirAccess.make_dir_recursive_absolute(folder)
	root.size=Vector2i(1280,720)
	var scene=load("res://noir/base_cop_street.gd").new();root.add_child(scene);scene.set_physics_process(false)
	await physics_frame
	scene.player.position=Vector3(-3,0,1);scene.cop.position=Vector3(2,0,0);scene.cop.set_view(2)
	scene.cop.damage_enabled=true
	for kind in ["fire","poison","radiation","electric"]:
		scene.cop.statuses.clear();scene.cop.apply_status(kind,.01,10);scene.cop._refresh_status_tint()
		for frame in 55:
			scene.step(1.0/60.0,Vector3.ZERO,false,false,false)
			await process_frame;await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(folder+"/"+kind+".png")
	scene.queue_free();await process_frame;quit()
