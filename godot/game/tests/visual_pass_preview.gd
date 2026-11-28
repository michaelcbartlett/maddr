extends SceneTree
## Current game screens and staged combat, rendered through the real game scene.
var scene
var a
var run
var failures:=0
const OUT="res://../.local/visual-pass/"
func _initialize():call_deferred("_run")
func capture(name: String):
	await process_frame;await process_frame;await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OUT+name+".png")
	print("CAPTURE ",name)
func _run():
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	seed(77);run=root.get_node("Run");run.save_slots=load("res://game/save_slots.gd").new(true);run.new_run()
	scene=load("res://game/main.tscn").instantiate();root.add_child(scene);current_scene=scene
	scene.set_process(false);a=scene.arena;a.set_process(false);scene.lab_s.set_process(false);scene.relay_s.set_process(false)
	scene._show("title");await capture("01-title")
	scene._show("loading");scene.loading_s.elapsed=0.7;await capture("02-loading")
	scene._show("title");await scene._select_game(1);a.set_process(false)
	if a.teleport_arrival!=null:a.teleport_arrival.reset(a)
	scene.game_select_s.refresh();scene._show("game_select");await capture("03-select-game")
	scene.design_s.refresh();scene._show("design");await capture("04-weapon-bench")
	if scene.design_s._panel.get_global_rect().position.y<0 or scene.design_s._panel.get_global_rect().end.y>540:
		push_error("Weapon design panel must fit inside the viewport");failures+=1
	run.build.items=["flare","scope","cell","fins","coat","dash_radiation","shove_frost","bionic_arm","offhand","core_isotope"]
	run.recompute();scene.design_s.refresh();await capture("04b-weapon-many-stats")
	if scene.design_s.begin_btn.get_global_rect().end.y>540:push_error("Begin must remain on screen with expanded stats");failures+=1
	run.build.items=[];run.recompute()
	run.wave=8;run.scrap=120;run.gen_offers();scene.shop_s.refresh();scene._show("shop");await capture("05-shop")
	scene._show("paused");await capture("06-pause")
	for wave in [1,4,8]:
		_stage(wave)
		var kinds: Array=["cop","k9","det","swat_shield","brute","medic"] if wave<11 else ["drone","undercover","fbi","police_captain"]
		for i in kinds.size():_enemy(kinds[i],Vector2(1350+i*95,1085+(i%2)*60))
		_sync();await capture("07-street-wave-%d"%wave)
	_stage(16)
	for i in 8:
		var e=_enemy(["drone","undercover","fbi","police_captain","brute","medic","cop","det"][i],Vector2(1350+(i%4)*135,1030+(i/4)*150))
		if i==0:e.burn_t=2
		if i==4:e.frozen_t=2
	_sync();await capture("08-late-roster")
	for light in [1,2]:
		a.ambient.color=a.arena_level.STUDIO_TIMES[light];_sync();await capture("08-lighting-%d"%light)
	for pair in [[5,"ironclad"],[10,"surge"],[15,"witch"],[20,"ironclad"]]:
		_stage(pair[0]);run.difficulty=2 if pair[1]=="witch" else 1
		var boss=_enemy("boss",Vector2(1740,1090));a.boss=boss
		if pair[1]=="ironclad":a.ironclad_title_t=1.2
		if pair[1]=="surge":a.surge_title_t=1.2
		if pair[1]=="witch":boss.action_phase="witch_beam";boss.action_t=2;boss.action_dir=Vector2.LEFT
		_sync();await capture("09-boss-%s-%d"%[pair[1],pair[0]])
	_stage(8)
	run.build.items=["flare","flare","core_isotope","dash_radiation"];run.recompute()
	a.P.hp=run.D.maxHp
	for i in 12:_enemy(["cop","k9","det","brute"][i%4],Vector2(1360+(i%6)*80,1060+(i/6)*120))
	a.dash.trails=[{"a":Vector2(1390,1270),"b":Vector2(1710,1270),"t":1.2,"effects":{"Radiation":1.0},"hit":{}}]
	a.fire_gun("laser",PI,1.0,1600,1160,null,1620,1160)
	# Freeze a wide bolt away from a target so its complete silhouette is visible.
	a.projs.append({"type":"bolt","x":1780.0,"y":1260.0,"vx":-900.0,"vy":0.0,"r":run.shot_radius("laser"),"dmg":run.D.dmg,"mul":1.0,"pierce":0,"life":0.5,"hit":{},"spin":0.0,"bounces":0,"trail":PackedVector2Array(),"color":Color.RED,"source":-1,"shot":0})
	_sync();await capture("10-combat-effects")
	if scene.hud._hurt>0.0:push_error("A maximum-health equipment change must not flash damage at full health");failures+=1
	a.P.hp-=3;_sync();await capture("10b-damage-feedback")
	if scene.hud._hurt<=0.0:push_error("A real health loss must retain its damage flash");failures+=1
	for frame in 180:
		Input.action_press("move_right",0.6);a.P.aim=PI;Input.action_press("fire")
		if frame==30:a.dash.press()
		a._process(1.0/60.0)
		if frame in [30,60,120]:await capture("14-live-%d"%frame)
	Input.action_release("move_right");Input.action_release("fire")
	scene.lab_s.begin();scene._show("lab");await capture("11-lab")
	scene.lab_s.begin(true);scene.lab_s.tick(3.8);await capture("12-clone-return")
	scene.relay_s.begin(Vector2(480,300));scene._show("relay");scene.relay_s.tick(2.4);await capture("13-satellite")
	scene.free();print("VISUAL PASS CAPTURES COMPLETE: %d failures"%failures);quit(1 if failures else 0)
func _stage(wave: int):
	run.wave=wave;run.difficulty=1;run.build.items=[];run.recompute()
	a.character_studio=true;a.studio_waves=true;a.studio_outdoors=true;a.arena_run=true;a._studio_allow=true
	a.start_wave();a.spawn_t=9999;a.banner_t=0;a.siren_t=0;a.time=12.0;a.P.x=1600;a.P.y=1210;a.P.inv=0
	a.teleport_arrival.reset(a);scene._show("play")
func _enemy(kind: String,at: Vector2):
	var e=a.make_enemy(kind,at.x,at.y);e.face=-1;e.px=e.x;e.py=e.y;e.position=at;e.arrival_t=0
	e.set_process(false);return e
func _sync():
	a._sync_villain();a._sync(1.0/60.0)
	a.cam.position=Vector2(1600,1110);a.cam.reset_smoothing();a.cam.force_update_scroll()
