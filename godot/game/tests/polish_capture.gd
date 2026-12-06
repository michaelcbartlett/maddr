extends SceneTree
## Live combat captures for the visual polish pass: real _process frames with the trigger held.
##   Godot --path . --audio-driver Dummy --script res://game/tests/polish_capture.gd -- --character-studio [--tag name]
## Writes .local/polish/<tag>-NN.png.
var scene
var a
var run
const OUT="res://../.local/polish/"
func _initialize():call_deferred("_run")
func capture(name: String):
	await process_frame;await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OUT+name+".png")
func _run():
	var tag:="base"
	var args:=OS.get_cmdline_user_args()
	if args.has("--tag"):tag=args[args.find("--tag")+1]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	seed(77);run=root.get_node("Run");run.save_slots=load("res://game/save_slots.gd").new(true);run.new_run()
	scene=load("res://game/main.tscn").instantiate();root.add_child(scene);current_scene=scene
	scene.set_process(false);a=scene.arena;a.set_process(false);scene.lab_s.set_process(false);scene.relay_s.set_process(false)
	scene._show("title");await scene._select_game(1);a.set_process(false)
	run.wave=4;run.difficulty=1;run.build.items=["flare","flare"];run.recompute()
	a.character_studio=true;a.studio_waves=true;a.studio_outdoors=true;a.arena_run=true;a._studio_allow=true
	a.start_wave();a.spawn_t=9999;a.banner_t=0;a.siren_t=0;a.time=12.0;a.P.x=1600;a.P.y=1210;a.P.inv=0
	a.teleport_arrival.reset(a);scene._show("play")
	run.D.maxHp=9999;a.P.hp=9999
	for i in 8:
		var e=a.make_enemy(["cop","det","cop","brute"][i%4],1380+(i%4)*40,1050+(i/4)*260)
		e.arrival_t=0
	var shot:=0
	for frame in 150:
		a.P.hp=9999
		Input.action_press("fire")
		var foe=a.nearest_foe(a.P.x,a.P.y)
		if foe!=null:a.P.aim=atan2(foe.y-a.P.y,foe.x-a.P.x)
		Input.action_press("move_left",0.4 if frame<60 else 0.0)
		a._process(1.0/60.0)
		scene.hud._process(1.0/60.0) if scene.hud.has_method("_process") else null
		if frame in [10,24,40,62,80,100,125,149]:
			shot+=1;await capture("%s-%02d"%[tag,shot])
		else:
			await process_frame
	Input.action_release("fire");Input.action_release("move_left")
	print("POLISH CAPTURE DONE");quit(0)
