extends SceneTree
## Screenshots of each difficulty's finale heist (waves 16–20) into .local/finale-chapter/.
const OUT="res://../.local/finale-chapter/"
func _initialize() -> void:call_deferred("_run")
func capture(name: String) -> void:
	await process_frame;await process_frame;await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OUT+name+".png");print("CAPTURE ",name)
func _run() -> void:
	root.size=Vector2i(960,540);DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var run=root.get_node("Run");run.save_slots=load("res://game/save_slots.gd").new(true);run.new_run();seed(77)
	var scene=load("res://game/main.tscn").instantiate();root.add_child(scene);current_scene=scene
	scene.set_process(false);var a=scene.arena;a.set_process(false);scene.lab_s.set_process(false);scene.relay_s.set_process(false)
	a.character_studio=true;a.studio_outdoors=true;a.studio_waves=true;a.arena_run=true
	for stars in range(1,6):
		run.difficulty=stars;run.wave=16;scene._start_wave();a.spawn_t=9999;a.banner_t=0;a.siren_t=0;a.time=12.0;scene._show("play")
		if a.teleport_arrival!=null:a.teleport_arrival.reset(a)
		a.P.x=1600;a.P.y=1100
		for i in 4:
			var e=a.make_enemy(["cop","det","medic","swat_shield"][i],1340+i*150,1250+(i%2)*80)
			e.face=-1;e.arrival_t=0;e.set_process(false)
		await process_frame;a.lights.begin();a._sync(0.016)
		a.cam.position=Vector2(a.P.x,a.P.y-80);a.cam.reset_smoothing();a.cam.force_update_scroll()
		await capture("heist-%d-%s"%[stars,run.finale_theme()])
		a.cam.zoom=Vector2.ONE*0.245;a.cam.limit_left=-100000;a.cam.limit_top=-100000;a.cam.limit_right=100000;a.cam.limit_bottom=100000;a.cam.position=Vector2(1600,1100);a.cam.reset_smoothing();a.cam.force_update_scroll()
		await capture("overview-%d-%s"%[stars,run.finale_theme()])
		a.cam.zoom=Vector2.ONE;a.cam.limit_left=0;a.cam.limit_top=0;a.cam.limit_right=a.AW;a.cam.limit_bottom=a.AH
		for e in a.enemies:e.queue_free()
		a.enemies.clear()
	scene.free();quit()
