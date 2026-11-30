extends SceneTree
const OUT := "res://../.local/ui-pass/"
var scene
var run
func _initialize(): call_deferred("_run")
func capture(name: String):
	print("HUD CAPTURE ", name)
	if DisplayServer.get_name() == "headless":
		await process_frame; return
	await process_frame; await process_frame; await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OUT + name + ".png")
func _run():
	print("HUD PREVIEW START")
	run = root.get_node("Run"); run.save_slots = load("res://game/save_slots.gd").new(true); run.new_run()
	scene = load("res://game/main.tscn").instantiate(); root.add_child(scene); current_scene = scene
	print("HUD SCENE READY"); scene._auto = 999; scene.set_process(false); var a = scene.arena; a.set_process(false)
	a.character_studio = true; a.studio_waves = true; a.studio_outdoors = true; a.arena_run = true; a._studio_allow = true
	run.wave = 1; run.scrap = 148; run.consumables_owned = {"grenade":true,"tesla_coil":true,"disguise":true}; run.ability_slots = {"x":"grenade","y":"tesla_coil","x_t":1,"y_t":2}; run.build.items = ["capacitor"]
	run.recompute(); a.start_wave(); a.spawn_t = 9999; a.banner_t = 0; a.time = 12
	a.P.x = 1600; a.P.y = 1210; a.P.inv = 0; a.P.hp = run.D.maxHp * 0.8
	a.consumables.cooldowns["tesla_coil"] = 8.4; a.dash.cd = 0.3
	for i in 5:
		var e = a.make_enemy(["cop","k9","det","brute","medic"][i], 1350 + i * 95, 1085 + (i % 2) * 60)
		e.face = -1; e.px = e.x; e.py = e.y; e.position = Vector2(e.x,e.y); e.arrival_t = 0; e.set_process(false)
	a._sync_villain(); a._sync(1.0/60.0); a.cam.position = Vector2(1600,1110); a.cam.reset_smoothing(); a.cam.force_update_scroll()
	scene._show("play"); await capture("hud-keyboard")
	root.get_node("Controls").aim_src = "pad"; await capture("hud-controller")
	scene.ability_s.refresh(); scene._show("abilities"); await capture("ability-loadout")
	scene._show("play"); a.P.hp = 5; a.P.poison_t = 3; a.P.burn_t = 2; a.P.disguise_t = 1.4; a.P.size_t = 4; a.P.size_effect = "shrink_pill"
	await capture("hud-critical-status")
	a.studio_waves = false; scene.hud.show(); a.P.size_t = 0; a.consumables.coils.clear()
	await capture("hud-sandbox")
	scene.free(); print("HUD UI PASS PREVIEW COMPLETE"); quit()
