extends SceneTree
## Off-screen smoke test of the normal combat scene, with its real AI ticking.
func _initialize() -> void:call_deferred("run")
func run() -> void:
	var args:=OS.get_cmdline_user_args();var index:=args.find("--capture-dir")
	assert(index>=0);var folder:String=args[index+1];DirAccess.make_dir_recursive_absolute(folder)
	root.size=Vector2i(1280,720)
	var scene=load("res://noir/base_cop_street.gd").new();root.add_child(scene)
	assert(scene.combat_enabled,"Full reviewed cop set must enable combat")
	await create_timer(6.0).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder+"/combat.png")
	assert(scene.enemies.size()==3,"Separated reinforcements must spawn")
	assert(scene.player_health<30,"Live cop AI must close in and land a baton hit")
	scene.set_physics_process(false);scene.rig.hurt_time=0.0
	scene.rig.update(.3,scene.facing,scene.sector_vector(scene.sector))
	await process_frame;await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder+"/crowd-rest.png")
	print("COP BATTLE RENDER: three active cops, player HP ",scene.player_health)
	scene.queue_free();await process_frame;quit()
