extends SceneTree
## Capture the actual illustrated shove, grip, normals and timed force wave.
var scene:Node3D
func _initialize() -> void:call_deferred("run")
func run() -> void:
	var args:=OS.get_cmdline_user_args();var index:=args.find("--capture-dir")
	assert(index>=0);var folder:String=args[index+1];DirAccess.make_dir_recursive_absolute(folder)
	index=args.find("--sector");var sector:=int(args[index+1]) if index>=0 else 1
	root.size=Vector2i(1280,720)
	scene=load("res://noir/ready_street.gd").new();root.add_child(scene);scene.set_physics_process(false)
	await physics_frame
	var angle:float=sector*PI/4.0
	scene.facing=Vector3(cos(angle),0,sin(angle));scene._set_sector(sector);scene.step(.3,Vector3.ZERO,false,false,false)
	scene._push()
	assert(scene.rig.push_t>0)
	for i in 10:
		scene.step(0 if i==0 else 1.0/15.0,Vector3.RIGHT*.5 if args.has("--moving") else Vector3.ZERO,false,false,false)
		await process_frame;await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(folder+"/%02d.png"%i)
	print("Captured illustrated shove: ",folder)
	scene.queue_free();await process_frame;quit()
