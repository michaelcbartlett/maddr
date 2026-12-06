extends SceneTree
## Live captures of Sandra Sinclair's imported animation set (walk, windup, blast, recover, death).
##   Godot --path . --audio-driver Dummy --script res://game/tests/sandra_capture.gd
## Writes .local/sandra-import/live-NN.png.
var scene
var a
var run
const OUT="res://../.local/sandra-import/"
func _initialize():call_deferred("_run")
func capture(name: String):
	await process_frame;await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OUT+name+".png")
func _run():
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	seed(7);run=root.get_node("Run");run.save_slots=load("res://game/save_slots.gd").new(true);run.new_run()
	scene=load("res://game/main.tscn").instantiate();root.add_child(scene);current_scene=scene
	scene.set_process(false);a=scene.arena;a.set_process(false);scene.lab_s.set_process(false);scene.relay_s.set_process(false)
	scene._show("title");await scene._select_game(1);a.set_process(false)
	run.wave=20;run.difficulty=1;run.recompute()
	a.character_studio=true;a.studio_waves=true;a.studio_outdoors=true;a.arena_run=true;a._studio_allow=true
	a.start_wave();a.spawn_t=9999;a.banner_t=0;a.siren_t=0;a.time=12.0;a.P.x=1600;a.P.y=1210;a.P.inv=0
	a.teleport_arrival.reset(a);scene._show("play")
	run.D.maxHp=9999;a.P.hp=9999
	var e=a.make_enemy("boss",1300,1210);e.arrival_t=0
	var shot:=0;var states:={}
	for frame in 560:
		a.P.hp=9999;a.P.inv=1.0
		if frame==420 and is_instance_valid(e):e.hp=1.0;a.hit(e,99999.0,{"element":"radiation","death_cause":"radiation"})
		a._process(1.0/60.0)
		if is_instance_valid(e) and e.gfx.has("state"):states[e.gfx.state]=states.get(e.gfx.state,0)+1
		if is_instance_valid(e) and frame%20==0:print("F",frame," phase=",e.action_phase," st=",e.gfx.get("state")," sp=",e.gfx.get("speed")," t=",e.action_t)
		if frame in [236,244,252,260,270,282,346,352,358,366,376,390]:
			shot+=1;await capture("live-%02d"%shot)
		else:
			await process_frame
	print("SANDRA STATES ",states)
	print("SANDRA CAPTURE DONE");quit(0)
