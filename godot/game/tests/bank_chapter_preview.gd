extends SceneTree
const OUT="res://../.local/bank-chapter/"
var scene
var a
var run
func _initialize() -> void:call_deferred("_run")
func capture(name: String) -> void:
	await process_frame;await process_frame;await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OUT+name+".png");print("CAPTURE ",name)
func _run() -> void:
	root.size=Vector2i(960,540);DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	run=root.get_node("Run");run.save_slots=load("res://game/save_slots.gd").new(true);run.new_run();seed(77)
	scene=load("res://game/main.tscn").instantiate();root.add_child(scene);current_scene=scene
	scene.set_process(false);a=scene.arena;a.set_process(false);scene.lab_s.set_process(false);scene.relay_s.set_process(false)
	a.character_studio=true;a.studio_outdoors=true;a.studio_waves=true;a.arena_run=true
	for wave in [5,6,10,11]:
		run.wave=wave;scene._start_wave();a.spawn_t=9999;a.banner_t=0;a.siren_t=0;a.time=12.0;scene._show("play")
		if a.teleport_arrival!=null:a.teleport_arrival.reset(a)
		if wave in [6,10]:
			a.P.x=1600;a.P.y=1250
			for i in 4:
				var e=a.make_enemy(["cop","det","medic","swat_shield"][i],1340+i*120,1205+(i%2)*80)
				e.face=-1;e.arrival_t=0;e.set_process(false)
		else:a.P.x=1600;a.P.y=940 if wave==5 else 1160
		await process_frame;a.lights.begin();a._sync(0.016)   # let the previous wave's freed props leave the tree first
		a.cam.position=Vector2(1600,600) if wave==5 else Vector2(a.P.x,a.P.y-80)
		a.cam.reset_smoothing();a.cam.force_update_scroll()
		await capture("wave-%d"%wave)
		if wave==6:
			a.cam.zoom=Vector2.ONE*0.245;a.cam.limit_left=-100000;a.cam.limit_top=-100000;a.cam.limit_right=100000;a.cam.limit_bottom=100000;a.cam.position=Vector2(1600,1100);a.cam.reset_smoothing();a.cam.force_update_scroll()
			await capture("bank-overview");a.cam.zoom=Vector2.ONE;a.cam.limit_left=0;a.cam.limit_top=0;a.cam.limit_right=a.AW;a.cam.limit_bottom=a.AH
			a.cam.position=Vector2(1600,330);a.cam.reset_smoothing();a.cam.force_update_scroll();await capture("bank-vault-row")
	scene.free();quit()
