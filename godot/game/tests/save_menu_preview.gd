extends SceneTree
var prepared:=false
func _initialize():call_deferred("_run")
func prepare(scene):
	await scene._preload_enemy_art(true);prepared=true
func capture(path: String):
	await process_frame;await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)
func _run():
	root.get_node("Run").save_slots=load("res://game/save_slots.gd").new(true)
	var scene=load("res://game/main.tscn").instantiate();root.add_child(scene);current_scene=scene
	scene.set_process(false);scene.arena.set_process(false);scene._show("loading")
	prepare.call_deferred(scene)
	await create_timer(0.2).timeout
	await capture("res://../.local/loading-animated-a.png")
	var before: float=scene.loading_s.elapsed
	await create_timer(0.5).timeout
	await capture("res://../.local/loading-animated-b.png")
	assert(scene.loading_s.elapsed>before+0.3,"loading animation must advance while art preparation runs")
	while not prepared:await process_frame
	scene._show("title")
	await scene._select_game(1);scene._return_to_title();await scene._open_game_select()
	await capture("res://../.local/select-game-menu.png")
	scene.game_select_s.request_delete();await process_frame
	await capture("res://../.local/delete-game-confirmation.png")
	scene.game_select_s.delete_dialog.hide();scene.free();print("ANIMATED LOADING / SAVE MENU PREVIEW PASSED");quit()
