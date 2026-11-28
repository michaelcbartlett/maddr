extends SceneTree
func _initialize() -> void:call_deferred("run")
func run() -> void:
	var args:=OS.get_cmdline_user_args();var index:=args.find("--capture-dir")
	assert(index>=0);var folder:String=args[index+1];DirAccess.make_dir_recursive_absolute(folder)
	root.size=Vector2i(1280,720)
	var scene=load("res://noir/base_cop_street.gd").new();root.add_child(scene);scene.set_physics_process(false)
	await physics_frame
	scene.player.position=Vector3(-3,0,1);scene.facing=Vector3.RIGHT;scene._set_sector(0)
	scene.step(.02,Vector3.ZERO,false,false,false)
	scene.cop.position=Vector3(2,0,scene.rig.muzzle().z);scene.cop.set_view(4)
	scene.cop.damage_enabled=true;scene.cop.health=1.0
	await physics_frame
	for tick in 65:
		scene.step(1.0/60.0,Vector3.ZERO,tick==0,false,false)
		if scene.cop.dead:scene.cop.tick(1.0/60.0,scene.player.position)
		await process_frame;await RenderingServer.frame_post_draw
		if tick in [0,10,16,22,30,40,55,64]:root.get_texture().get_image().save_png(folder+"/%02d.png"%tick)
	assert(scene.cop.dead,"Real shot must hit the cop")
	assert(scene.cop.position.y<.02,"Launched cop must land")
	scene.queue_free();await process_frame;quit()
