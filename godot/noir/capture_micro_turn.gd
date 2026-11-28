extends SceneTree
## Render the installed pilot turn with the real modular gun and lighting.
var scene:Node3D
var folder:String
func _initialize() -> void:call_deferred("run")
func capture(name:String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder+"/"+name+".png")
func run() -> void:
	var args:=OS.get_cmdline_user_args();var index:=args.find("--capture-dir")
	assert(index>=0);folder=args[index+1];DirAccess.make_dir_recursive_absolute(folder)
	var turn_index:=args.find("--turn-index")
	var from_sector:=int(args[turn_index+1]) if turn_index>=0 else 0
	var to_sector:=(from_sector+1)%8
	var movement:=Vector3.RIGHT*.5 if args.has("--moving") else Vector3.ZERO
	root.size=Vector2i(1280,720)
	scene=load("res://noir/ready_street.gd").new();root.add_child(scene);scene.set_physics_process(false)
	await physics_frame
	scene.facing=scene.sector_vector(from_sector);scene._set_sector(from_sector);scene.step(.3,movement,false,false,false)
	await capture("00-start")
	scene.facing=scene.sector_vector(to_sector);scene._set_sector(to_sector)
	for i in 3:
		scene.step(.01 if i==0 else 1.0/15.0,movement,false,false,false)
		assert(scene.rig.turn.active());await capture("0"+str(i+1)+"-turn")
	scene.step(.1,Vector3.ZERO,false,false,false);assert(not scene.rig.turn.active())
	await capture("04-end")
	print("Rendered installed micro-turn with modular weapon: ",folder)
	scene.queue_free();await process_frame;quit()
