extends SceneTree
func _initialize() -> void:call_deferred("run")
func capture(name:String,folder:String) -> void:
	await process_frame;await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder+"/"+name+".png")
func run() -> void:
	var args:=OS.get_cmdline_user_args();var index:=args.find("--capture-dir")
	assert(index>=0);var folder:String=args[index+1];DirAccess.make_dir_recursive_absolute(folder)
	root.size=Vector2i(1280,720)
	var app=load("res://noir/game_app.gd").new();root.add_child(app)
	await create_timer(.3).timeout
	await capture("menu",folder)
	app._resume();app.world.set_physics_process(true);app.state="lab"
	await create_timer(1.3).timeout
	app.world.set_physics_process(false);await capture("lab",folder)
	app._show_street();app.world.set_physics_process(false)
	app.world.player.position=Vector3(-3,0,1);app.world.cop.position=Vector3(2,0,0)
	app.world.step(.016,Vector3.ZERO,false,false,false)
	await capture("street",folder)
	app.world.player_health=0;await app.transition("lab")
	await create_timer(.3).timeout;app.world.set_physics_process(false)
	await capture("respawn",folder)
	print("ILLUSTRATED GAME LOOP captured ",folder)
	app.queue_free();await process_frame;quit()
