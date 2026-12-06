extends SceneTree
## In-game lineup of the redrawn officers beside existing roster art (needs a GPU window, not --headless).
## Saves .local/officer-lineup.png
func _initialize():call_deferred("_run")
func _run():
	var run=root.get_node("Run");run.save_slots=load("res://game/save_slots.gd").new(true)
	var scene=load("res://game/main.tscn").instantiate();root.add_child(scene);current_scene=scene
	scene.set_process(false);scene.character_studio=true;scene.arena.character_studio=true
	await scene._select_game(1)
	var a=scene.arena;a.set_process(false);a.teleport_arrival.reset(a);run.wave=15;a.start_wave();a.state="play";a.banner_t=0;a.spawn_t=9999
	a.P.x=1600;a.P.y=1300;a._sync_villain()
	# [type, sprite]: new cop, female cop, detective, new medic, male medic, new captain
	var lineup=[["cop","cop"],["cop","cop_female"],["det","det"],["medic","medic_female"],["medic","medic"],["police_captain","police_captain"]]
	for i in lineup.size():
		var e=a.make_enemy(lineup[i][0],1300+i*120,1080);e.spr=lineup[i][1];e.face=1;e.px=e.x;e.py=e.y;e.position=Vector2(e.x,e.y);e.set_process(false);EnemyView.update(e);e.queue_redraw()
	a._sync(0.0);a.cam.position=Vector2(1600,1080);a.cam.reset_smoothing();a.cam.force_update_scroll()
	await process_frame;await process_frame;await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://../.local/officer-lineup.png")
	scene.free();quit()
