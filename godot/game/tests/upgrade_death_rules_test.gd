extends SceneTree
var View
var checks:=0
var failures:=0
var a
var run
func _initialize() -> void:call_deferred("_run")
func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok:failures+=1;push_error(label)
func foe():
	var e=a.make_enemy("cop",860,550);e.hp=100;e.max_hp=100;e.spd=0;e.atk_cd=1000;e.gfx.skip_corpse=true;return e
func items(ids: Array) -> void:
	run.build.items=ids;run.recompute();run.S.crit=0.0
func _run() -> void:
	View=load("res://enemies/enemy_view.gd")
	run=root.get_node("Run");run.new_run()
	var scene=load("res://game/main.tscn").instantiate();root.add_child(scene);current_scene=scene
	scene.set_process(false);a=scene.arena;a.set_process(false);a._studio_allow=true;a.state="play";a.walls=[];a.nav.configure([],Vector2(a.AW,a.AH));a.P.x=800;a.P.y=550
	items([]);var speed: float=run.D.speed
	check(is_equal_approx(run.D.dashDistance,170.0),"base dash distance is unchanged")
	items(["phase_extender"]);check(is_equal_approx(run.D.dashDistance,212.5),"Phase Extender increases dash distance")
	a.dash.reset();a.dash.press();a.P.x=800;a.P.y=550
	for i in 20:a.dash.update(a,1.0/60.0,Vector2.RIGHT,0,false,false)
	check(absf(a.P.x-1012.5)<0.1 and not a.dash.active(),"purchased distance changes real travel without longer phasing")
	items(["phase_governor"]);check(is_equal_approx(run.D.dashDistance,136.0) and is_equal_approx(run.D.dashCooldown,0.6),"short dash trades reach for faster recharge")
	items(["phase_extender","phase_governor"]);check(is_equal_approx(run.D.dashDistance,178.5),"positive and negative dash distance add together")
	items([]);a.P.x=800;a.P.y=550
	items(["boots"]);check(is_equal_approx(run.D.speed,speed*1.12),"Rejuvenation Pills increase actual movement speed")
	check(run.ITEM.boots.name=="Rejuvenation Pills" and run.ITEM.bionic_arm.desc.begins_with("Shoves enemies when empty"),"shop names and arm description match what they do")
	items(["phase_stimulant"]);check(is_equal_approx(run.D.dashCooldown,0.6375) and run.D.speed<speed,"phase stimulant trades speed for shorter dash cooldown")
	a.dash.reset();a.dash.press();a.dash.update(a,0.01,Vector2.RIGHT,0,true,false)
	check(is_equal_approx(a.dash.cd,0.6375),"dash uses the purchased cooldown in actual movement")
	items(["adrenal_booster"]);check(is_equal_approx(run.D.speed,speed*1.2) and is_equal_approx(run.D.dashCooldown,0.8625),"adrenal booster trades longer dash cooldown for speed")
	items(["phase_stimulant","phase_stimulant","phase_stimulant","phase_stimulant","phase_stimulant","phase_stimulant","phase_stimulant","phase_stimulant"])
	check(run.D.dashCooldown>=0.3 and run.D.speed>0,"stacking cannot produce instant dashes or negative movement")
	items([]);a.dash.reset();a.P.x=800;a.P.y=550;a.shove.reset();var base=foe();a.shove.aim=0;a.shove._strike(a)
	var distance: float=a.shove.sliding[0].total
	check(base.hp==100,"base shove still causes no direct damage")
	base.dead=true;a.shove.reset();items(["palm_driver","repulsor_brace","pressure_fan"])
	var target=foe();a.shove.aim=0;a.shove._strike(a)
	check(target.hp==94,"Palm Driver applies direct push damage")
	check(a.shove.sliding[0].total>distance*1.3,"Repulsor Brace increases displacement")
	target.dead=true;a.shove.reset();var wide=foe();wide.x=800+cos(1.0)*140;wide.y=550+sin(1.0)*140;a.shove._strike(a)
	check(wide.hp==94 and a.shove.sliding.any(func(s):return s.e==wide),"Pressure Fan reaches farther and catches a wider angle")
	check(a.shove.waves[0].reach>118 and a.shove.waves[0].arc>0.87,"visible push wave matches upgraded reach and arc")
	wide.dead=true;items([])
	var shot=foe();shot.hp=1;shot.burn_t=5;shot.poison_t=5;shot.rad_t=5;shot.rad_s=11;shot.ebola_t=5
	run.S.rad=5;run.S.poison=5;run.S.burn=5;a.hit(shot,2,{"proc":true})
	check(shot.dead and shot.death_cause=="physical" and View.corpse_mode(shot)=="","lethal blaster impact stays normal despite coatings and active statuses")
	for pair in [["fire","burnt"],["poison","poison"],["radiation","melt"]]:
		items([]);var direct=foe();direct.hp=1;a.hit(direct,2,{"element":pair[0]})
		check(direct.dead and View.corpse_mode(direct)==pair[1],"actual fatal "+pair[0]+" damage selects its special death")
	for cause in ["fire","poison","radiation","ebola"]:
		items([]);var dot=foe();dot.hp=1
		match cause:
			"fire":dot.burn_t=5;dot.burn_dps=10
			"poison":dot.poison_t=5;dot.poison_s=1;run.S.poison=10
			"radiation":dot.rad_t=5;dot.rad_s=1;run.S.rad=10
			"ebola":dot.ebola_t=5;dot.ebola_dps=10
		dot.tick(0.6);check(dot.dead and dot.death_cause==cause,"fatal "+cause+" tick retains its own cause")
	items([]);var meltdown=foe();meltdown.hp=1;a.irradiate(meltdown,12)
	check(meltdown.dead and View.corpse_mode(meltdown)=="melt","full-dose meltdown keeps radiation cause after clearing its stacks")
	items([]);var weak=foe();weak.hp=1;a.hit(weak,8,{"laser":true,"kx":1.0})
	check(not weak.gfx.has("death_launch"),"ordinary laser retains ordinary death")
	var strong=foe();strong.hp=1;a.hit(strong,24,{"laser":true,"kx":1.0})
	check(strong.gfx.get("death_launch",Vector2.ZERO).x>=360,"strong fatal laser launches away from the shot")
	var light = foe()
	light.hp = 1.0; a.hit(light, 8.0, {"laser":true,"beam":true})
	check(light.gfx.get("beam_hole", false) and not weak.gfx.get("beam_hole", false), "a lethal beam burns a hole through light enemies as well")
	var heavy=foe();heavy.hp=1;heavy.heavy=true;a.hit(heavy,24,{"laser":true,"beam":true,"kx":1.0})
	check(heavy.gfx.death_launch.length()<strong.gfx.death_launch.length() and heavy.gfx.get("beam_hole",false),"heavy bodies travel less and a lethal beam burns through them")
	var burning=foe();burning.hp=1;a.hit(burning,24,{"laser":true,"beam":true,"element":"fire","kx":1.0})
	check(not burning.gfx.has("death_launch") and not burning.gfx.has("beam_hole") and View.corpse_mode(burning)=="burnt","fatal elemental deaths retain their special animation")
	var corpse=load("res://enemies/enemy_corpse.gd").new();corpse.position=Vector2(800,550);corpse.arena=a;corpse.launch(Vector2(500,0))
	corpse._update_launch(0.2);check(corpse.position.x>860 and corpse.launch_height>0,"death body travels through an airborne arc")
	a.walls=[{"rect":Rect2(860,450,40,200),"open":false}];corpse.position=Vector2(800,550);corpse.launch(Vector2(600,0));corpse._update_launch(0.3)
	check(corpse.position.x<854,"flying corpse stops at walls")
	corpse.burn_hole(5.0);check(corpse.material is ShaderMaterial and corpse.material.shader!=null,"beam hole uses an alpha-cutout shader")
	corpse.free();a.walls=[]
	_dismemberment_checks()
	var entrance=load("res://game/surge_arrival.gd");run.wave=10;var boss=a.make_enemy("boss",1200,650);entrance.begin(boss)
	var origin: float=boss.x;var hp: float=boss.hp;a.hit(boss,100)
	check(boss.hp==hp and a.surge_title_t==0,"Surge is protected and name stays hidden during entrance")
	boss.tick(0.25);check(boss.x>origin+900 and not boss.arrival_landed,"Surge runs on screen in a fast blur before stopping")
	boss.tick(0.36);check(boss.arrival_landed and is_equal_approx(boss.x,boss.arrival_to.x) and a.surge_title_t==1.6,"skid completes before Surge name appears")
	a.surge_title_t=0.5;boss.tick(0.1);check(a.surge_title_t==0.5,"arrival name only triggers once")
	boss.tick(1);check(boss.arrival_t==0,"Surge combat starts after entrance hold")
	for enemy in a.enemies:enemy.gfx.skip_corpse=true
	scene.free();print("UPGRADE / DEATH / ARRIVAL: %d checks, %d failures"%[checks,failures]);quit(1 if failures else 0)

func _dismemberment_checks() -> void:
	a.gore.reset()
	a.gore.rng.seed = 12
	for i in 18:
		var target = foe()
		target.sync()
		a.hit(target, 110.0, {"microwave_burst":true, "gib":true})
	var heads: int = a.gore.dismemberments.size()
	check(heads > 0 and heads < 18 and a.gore.dismemberments.all(func(effect): return effect.head), "Microwave kills mix head pops with the usual burst")
	a.gore.reset()
	for i in 18:
		var target = foe()
		target.sync()
		a.hit(target, 110.0, {"razor":true})
	check(not a.gore.dismemberments.is_empty() and a.gore.dismemberments.all(func(effect): return not effect.head and effect.cut.has_area()), "Razor kills can throw a separated arm")
	for i in 24: a.gore.update(0.05)
	check(a.gore.dismemberments.is_empty(), "severed sprites fade out on schedule")
