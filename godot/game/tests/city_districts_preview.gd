extends SceneTree
## Render the commercial and service-lane scenery in the actual rainy arena.
func _initialize():call_deferred("_run")
func _run():
	var run=root.get_node("Run");run.save_slots=load("res://game/save_slots.gd").new(true);run.new_run()
	var scene=load("res://game/main.tscn").instantiate();root.add_child(scene);current_scene=scene
	scene.set_process(false);var a=scene.arena;a.set_process(false)
	a.character_studio=true;a.studio_outdoors=true;a.studio_waves=true;a.arena_run=true;a.campaign_entry=false;a.studio_time=1
	scene._show("play")
	for wave in [1,3,4]:
		run.wave=wave;a.start_wave();a.spawn_t=1000;a.P.x=1450;a.P.y=1270;a._sync_villain();a.banner_t=0.0;a._sync(0.0)
		a.cam.position=Vector2(1340,1270);a.cam.reset_smoothing();a.cam.force_update_scroll()
		if wave==4:
			a.P.x=1470;a.P.y=700;a._sync_villain();a.cam.position=Vector2(1370,690);a.cam.reset_smoothing();a.cam.force_update_scroll()
		a.ambient_fx.street_weather.set_process(false);a.ambient_fx.street_weather.view=Rect2(Vector2(860,1000),Vector2(960,540))
		print("City props wave ",wave,": ",a.arena_level.props.filter(func(p):return p.has("city_asset")).size())
		for i in 180:a.ambient_fx.street_weather._process(1.0/60.0)
		await process_frame;await process_frame;await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://../.local/city-district-wave-%d.png"%wave)
	print("CITY DISTRICT GPU PREVIEWS SAVED");scene.free();quit()
