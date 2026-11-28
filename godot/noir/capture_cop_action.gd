extends SceneTree
func _initialize() -> void:call_deferred("run")
func run() -> void:
	var args:=OS.get_cmdline_user_args();var index:=args.find("--capture-dir")
	assert(index>=0);var folder:String=args[index+1];DirAccess.make_dir_recursive_absolute(folder)
	index=args.find("--action");var action:String=args[index+1] if index>=0 else "baton-hit"
	index=args.find("--view");var view:String=args[index+1] if index>=0 else "south"
	index=args.find("--variant");var variant:String=args[index+1] if index>=0 else "male"
	root.size=Vector2i(1280,720)
	var scene=load("res://noir/female_cop_preview.gd" if variant=="female" else "res://noir/base_cop_street.gd").new();root.add_child(scene);scene.set_physics_process(false)
	await physics_frame
	scene.cop.position=Vector3(2,0,0);scene.player.position=Vector3(-3,0,1)
	scene.cop.set_view(scene.DIRECTIONS.find(view));assert(scene.cop.begin_action(action))
	for i in 14:
		scene.step(1.0/15.0,Vector3.ZERO,false,false,false)
		scene.cop.animate(0 if i==0 else 1.0/15.0,Vector3.ZERO,false)
		await process_frame;await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(folder+"/%02d.png"%i)
	scene.queue_free();await process_frame;quit()
