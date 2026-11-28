extends SceneTree
## Renders the staged clay cop (sprite "cop_clay": 2x soft clay, drawn at half scale with linear filtering)
## through the game's own enemy drawing, beside the current pixel cop, at real 1920x1080.
##   Godot --path . --script res://game/tests/clay_pilot_preview.gd   -> .local/clay-pilot/
const OUT="res://../.local/clay-pilot/"
var a
var run
var scene

func _initialize() -> void:call_deferred("_run")

func capture(name: String) -> void:
	await process_frame;await process_frame;await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OUT+name+".png");print("CAPTURE ",name)

func enemy(sprite: String,at: Vector2,face: int,flash:=false) -> void:
	var e=a.make_enemy("cop",at.x,at.y);e.spr=sprite;e.face=face;e.arrival_t=0;e.set_process(false)
	if flash:e.flash=0.12

func _run() -> void:
	root.size=Vector2i(1920,1080);DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	run=root.get_node("Run");run.save_slots=load("res://game/save_slots.gd").new(true);run.new_run();seed(9)
	scene=load("res://game/main.tscn").instantiate();root.add_child(scene);current_scene=scene
	scene.set_process(false);a=scene.arena;a.set_process(false);scene.lab_s.set_process(false);scene.relay_s.set_process(false)
	a.character_studio=true;a.studio_outdoors=true;a.studio_waves=true;a.arena_run=true
	var sheet:=EnemyArt.sheet("cop_clay")
	print("cop_clay sheet soft=",sheet.get("soft")," idle density=",EnemySheets.frame_density(sheet,"idle"))
	for setup in [[6,Vector2(1600,1250),"bank"],[11,Vector2(1600,1180),"street"]]:
		run.wave=setup[0];scene._start_wave();a.spawn_t=9999;a.banner_t=0;a.siren_t=0;a.time=12.0;scene._show("play")
		get_root().get_tree().paused=false
		if a.teleport_arrival!=null:a.teleport_arrival.reset(a)
		await process_frame
		var at: Vector2=setup[1];a.P.x=at.x-160;a.P.y=at.y
		# Left to right: pixel cop, clay facing right, clay facing left, clay mid hit-flash.
		enemy("cop",at+Vector2(-40,30),1);enemy("cop_clay",at+Vector2(50,30),1)
		enemy("cop_clay",at+Vector2(140,30),-1)
		var d=a.make_enemy("det",at.x+230,at.y+30);d.spr="det_clay";d.face=-1;d.arrival_t=0;d.set_process(false)
		for e in a.enemies:e.queue_redraw()
		a.lights.begin();a._sync(0.016)
		a.cam.zoom=Vector2.ONE*2.0;a.cam.position=at+Vector2(95,0);a.cam.reset_smoothing();a.cam.force_update_scroll()
		await capture(setup[2]+"-engine")
		a.cam.zoom=Vector2.ONE
		for e in a.enemies:e.queue_free()
		a.enemies.clear()
	scene.free();quit()
