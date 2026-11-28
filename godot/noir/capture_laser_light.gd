extends SceneTree
func _initialize() -> void:call_deferred("run")
func run() -> void:
	var args:=OS.get_cmdline_user_args();var index:=args.find("--capture-dir")
	assert(index>=0);var folder:String=args[index+1];DirAccess.make_dir_recursive_absolute(folder)
	root.size=Vector2i(1280,720)
	var scene:Node3D=load("res://noir/ready_street.gd").new();root.add_child(scene);scene.set_physics_process(false)
	await physics_frame
	scene.facing=Vector3.RIGHT;scene._set_sector(0)
	for material in scene.materials:material.set_shader_parameter("lamp_energy",0.0)
	scene.step(.3,Vector3.ZERO,false,false,false)
	await process_frame;await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder+"/00-dark.png")
	scene._fire();scene.flash_t=0.0
	for i in 3:
		scene.step(.04,Vector3.ZERO,false,false,false)
		await process_frame;await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(folder+"/0"+str(i+1)+"-laser.png")
	print("Captured moving laser illumination with muzzle flash disabled: ",folder)
	scene.queue_free();await process_frame;quit()
