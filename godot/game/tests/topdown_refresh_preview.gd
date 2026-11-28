extends SceneTree
const OUT="res://../.local/topdown-review/"
var scene
var a
var run
func _initialize() -> void:call_deferred("_run")
func capture(name: String) -> void:
	await process_frame;await process_frame;await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OUT+name+".png");print("CAPTURE ",name)
func _run() -> void:
	root.size=Vector2i(960,540)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	run=root.get_node("Run");run.save_slots=load("res://game/save_slots.gd").new(true);run.new_run();seed(77)
	scene=load("res://game/main.tscn").instantiate();root.add_child(scene);current_scene=scene
	scene.set_process(false);a=scene.arena;a.set_process(false);scene.lab_s.set_process(false);scene.relay_s.set_process(false)
	await scene._select_game(1);a.set_process(false)
	for wave in [1,16]:
		run.wave=wave;run.recompute();a.character_studio=true;a.studio_waves=true;a.studio_outdoors=true;a.arena_run=true;a._studio_allow=true
		a.start_wave();a.spawn_t=9999;a.banner_t=0;a.siren_t=0;a.time=12.0;a.P.x=1600;a.P.y=1210;a.P.inv=0
		a.teleport_arrival.reset(a);scene._show("play")
		var kinds: Array=["cop","k9","det","swat_shield","brute","medic"] if wave==1 else ["drone","undercover","fbi","police_captain","brute","medic","cop","det"]
		for i in kinds.size():
			var e=a.make_enemy(kinds[i],1350+(i%4)*135,1030+(i/4)*150)
			e.face=-1;e.px=e.x;e.py=e.y;e.position=Vector2(e.x,e.y);e.arrival_t=0;e.set_process(false)
		a._sync_villain();a._sync(1.0/60.0)
		a.cam.position=Vector2(1600,1110);a.cam.reset_smoothing();a.cam.force_update_scroll()
		await capture("street-color-%d"%wave)
		if wave==1:
			for child in scene.get_children():
				if child.get_script()==load("res://fx/color_grade.gd"):child.hide()
			var noir=load("res://fx/noir_grade.gd").new();scene.add_child(noir)
			a.ambient.color=Color(0.45,0.49,0.61);await capture("street-before")
			noir.free()
			for child in scene.get_children():
				if child.get_script()==load("res://fx/color_grade.gd"):child.show()
	scene.lab_s.begin();scene._show("lab")
	var storm=scene.lab_s.storm;storm.set_process(false);storm.clock=2.0;storm._sync()
	await capture("lab-rain-a")
	storm.tick(0.12);await capture("lab-rain-b")
	storm.flash();storm._sync();await capture("lab-lightning")
	scene.free()
	var review=load("res://topdown_art_review.tscn").instantiate();root.add_child(review);current_scene=review
	for group in ["reference","isolated","legacy"]:
		review.show_group(group);await capture("roster-"+group)
	review.free();quit()
