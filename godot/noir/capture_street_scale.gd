extends SceneTree
func _initialize() -> void:call_deferred("run")
func run() -> void:
	var args:=OS.get_cmdline_user_args();var index:=args.find("--capture-dir")
	assert(index>=0);var folder:String=args[index+1];DirAccess.make_dir_recursive_absolute(folder)
	root.size=Vector2i(1280,720)
	var scene=load("res://noir/ready_street.gd").new();root.add_child(scene);scene.set_physics_process(false)
	for location in [{"name":"car-scale","point":scene.CAR_POSITION+Vector3(-3.8,.01,3.0)},
		{"name":"forward-room","point":Vector3(0,0,-14)}]:
		scene.player.position=location.point;scene.facing=Vector3.BACK;scene._set_sector(2)
		scene._update_camera(10.0);scene.step(.02,Vector3.ZERO,false,false,false)
		await process_frame;await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(folder+"/"+location.name+".png")
	scene.queue_free();await process_frame;quit()
