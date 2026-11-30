extends SceneTree
## Render the real screens with isolated saves, including the wave-15 demo boundary.
var scene
const OUT="res://../.local/ui-pass"
func _initialize() -> void:call_deferred("_run")
func capture(label: String) -> void:
	for i in 4:await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OUT.path_join(label+".png"))
func _run() -> void:
	print("UI PREVIEW START")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	root.size=Vector2i(1280,720)
	root.get_node("Run").save_slots=load("res://game/save_slots.gd").new(true)
	print("Loading main scene")
	scene=load("res://game/main.tscn").instantiate();print("Adding main scene");root.add_child(scene);current_scene=scene
	print("Main scene ready")
	scene.set_process(false);scene.arena.set_process(false);scene._return_to_title()
	await capture("title")
	scene._show("loading");await capture("loading");scene._show("title")
	scene._open_settings();await capture("settings-audio")
	scene.settings_s._show_tab("controls");await capture("settings-controls")
	scene.settings_s._show_tab("audio")
	scene._close_settings()
	await scene._open_game_select();await capture("save-slots")
	await scene._select_game(1)
	scene.arena.set_process(false)
	await capture("hud-wave1")
	scene._show("paused");await capture("pause")
	scene._open_settings();await capture("settings-paused");scene._close_settings()
	scene._show("play");scene._on_cleared();await capture("depot")
	scene._show("play");root.get_node("Run").wave=15;root.get_node("Run").kills=287;root.get_node("Run").total_scrap=1240
	scene._on_cleared();await capture("demo-end")
	scene._show("design");await capture("weapon-lab")
	scene.difficulty_s.refresh();scene._show("difficulty");await capture("difficulty")
	scene.free();print("UI PASS PREVIEW COMPLETE");quit()
