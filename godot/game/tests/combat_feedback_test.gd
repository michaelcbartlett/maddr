extends SceneTree
var checks:=0
var failures:=0
func _initialize():call_deferred("_run")
func check(ok: bool,label: String):
	checks+=1
	if not ok:failures+=1;push_error(label)
func _run():
	ProjectSettings.set_setting("game/demo_enabled",false)   # exercise both full-run Ironclad encounters
	var run=root.get_node("Run");run.save_slots=load("res://game/save_slots.gd").new(true);run._slot_memory.clear()
	var scene=load("res://game/main.tscn").instantiate();root.add_child(scene);current_scene=scene
	scene.set_process(false);var a=scene.arena;a.set_process(false);scene.character_studio=true;a.character_studio=true
	await scene._select_game(1)
	# Both Ironclad fights are optional. Overdrive guards wave 20 from the second difficulty up.
	run.unlocks.highest_difficulty=5
	for fight in [[5,1,2.2],[20,2,2.0]]:
		var wave: int=fight[0];run.set_difficulty(fight[1])
		run.wave=wave;scene._start_wave();a.teleport_arrival.reset(a)
		check(a.boss_spec().id=="ironclad" and is_equal_approx(a.wave_dur,maxf(run.wave_len(wave,false)*float(fight[2]),a.SiteHeist.MIN_DURATION if a.site_heist.in_progress() else 0.0)),"Ironclad wave %d extends the time"%wave)
		var iron=a.make_enemy("boss",1000,550);a.P.boss_spawned=true;a.wave_t=0.01;a.pickups.clear();a._update_play(0.02)
		check(a.state=="clear" and iron.hp>0,"Ironclad wave %d moves on when the clock runs out"%wave)
		# Wave 20 also ends a site heist, whose missed objective takes over the banner.
		if wave==5:check(a.banner_txt.contains("ESCAPED"),"the escaping boss is announced")
		check(not run.unlocks.bosses.has(wave),"timeout grants no boss-defeat unlock")
		check(not a.pickups.any(func(p):return p.has("blueprint")),"an escaped boss drops no blueprint")
	run.set_difficulty(1)
	run.wave=5;scene._start_wave();a.teleport_arrival.reset(a);a.wave_t=20
	var iron=a.make_enemy("boss",1000,550);iron.arrival_t=0;a.hit(iron,1e9)
	check(run.unlocks.bosses.has(5) and run.save_slots.summary(1).story_flags.get("ironclad_defeated",false),"timed defeat records its persistent achievement")
	check(run.unlocks.is_unlocked("item","iron_slam"),"timed defeat secures the signature ability blueprint")
	check(a.banner_txt.contains("ACHIEVEMENT"),"achievement is announced")
	run.wave=10;scene._start_wave();a.teleport_arrival.reset(a);var surge=a.make_enemy("boss",1000,550);a.P.boss_spawned=true;a.P.inv=10;a.wave_t=0.01;a._update_play(0.02)
	check(a.state=="play" and not surge.dead,"Surge holds the wave open when the clock runs out")
	surge.arrival_t=0;a.hit(surge,1e9);a._update_play(0.02)
	check(surge.dead and a.state=="clear","defeating Surge clears the overtime wave")
	# Area shrink affects nearby foes, with cover and friendly exclusions.
	run.new_run();scene._start_wave();a.walls=[];a.nav.configure([],Vector2(a.AW,a.AH))
	var front=a.make_enemy("cop",800,550);var near=a.make_enemy("cop",850,550);var far=a.make_enemy("cop",1100,550)
	var ally=a.make_enemy("cop",820,550);ally.ally=true
	var vehicle=a.make_enemy("interceptor",830,550)
	for i in 3:a._shrink_burst(Vector2(800,525))
	check(front.shrunk_t>0 and near.shrunk_t>0 and far.shrunk_t==0,"one impact area builds shrink on the surrounding horde")
	check(ally.shrunk_t==0 and vehicle.shrunk_t==0,"shrink pulse skips allies and vehicles")
	check(front.hp==front.max_hp and near.hp==near.max_hp,"area shrink remains effect-only")
	near.unshrink();near.shrink_meter=0
	a.walls=[{"rect":Rect2(825,450,10,150),"open":false}];a.nav.configure(a.walls,Vector2(a.AW,a.AH))
	a._shrink_burst(Vector2(800,525));check(near.shrink_meter==0,"shrink pulse cannot pass through cover")
	# The upper car body blocks rays as well as its ground footprint.
	a.walls=[{"rect":Rect2(900,520,120,60),"shot_rect":Rect2(900,475,120,105),"open":false},
		{"rect":Rect2(1080,520,120,60),"shot_rect":Rect2(1080,475,120,105),"open":false}]
	a.nav.configure(a.walls,Vector2(a.AW,a.AH));run.build.items=["lens"];run.recompute();a.projs.clear();a.beams.clear()
	var behind=a.make_enemy("cop",1250,530);behind.hp=1000
	a.fire_gun("laser",0,1,800,500,null,780,500)
	check(is_equal_approx(a.ray_len(800,500,1,0,600),100),"laser ray stops at the first car's visible upper body")
	check(a.beams.size()==1 and is_equal_approx(a.beams[0].x2,900) and behind.hp==1000,"beam art and damage cannot pass through two cars")
	check(not a._projectile_wall_hit(Vector2(800,500),Vector2(1250,500),0).is_empty(),"laser bolts use the same visible-car collision")
	check(a.nav.clear_segment(Vector2(800,500),Vector2(1250,500),0),"walking still uses the car's ground footprint")
	# Ironclad clears intervening cars and lands exactly where damage is emitted.
	run.wave=5;scene._start_wave();a.teleport_arrival.reset(a);a.P.inv=100;a.P.hp=1000;a.P.x=1100;a.P.y=550;a.spawn_t=999
	a.walls=[{"rect":Rect2(900,470,90,160),"open":false}];a.nav.configure(a.walls,Vector2(a.AW,a.AH))
	iron=a.make_enemy("boss",800,550);iron.arrival_t=0;iron.slam={"sx":800.,"sy":550.,"x":1100.,"y":550.,"t":1.,"T":1.,"radius":100.}
	var sounds = root.get_node("Sfx")
	sounds._last_variant.erase("ironclad_landing")
	a._update_enemies(0.5)
	check(iron.x>900 and iron.air>0,"airborne Ironclad crosses the car rather than being dragged back")
	check(not sounds._last_variant.has("ironclad_landing"),"Ironclad's ground impact stays quiet while he is airborne")
	a.booms.clear();a._update_enemies(0.6)
	check(iron.slam==null and is_equal_approx(iron.x,1100) and a.booms.any(func(b):return is_equal_approx(b.x,iron.x) and is_equal_approx(b.y,iron.y)),"landing body and area damage share the actual landing point")
	var landing_take: int = sounds._last_variant.get("ironclad_landing", -1)
	check(landing_take >= 0 and sounds._variants("ironclad_landing").size() == 3,"touchdown plays one of three real landing recordings")
	if landing_take >= 0:
		var landing_path: String = sounds._variants("ironclad_landing")[landing_take]
		check(sounds._streams.get(landing_path) is AudioStreamWAV,"touchdown loads the selected WAV")
	var safe: Vector2=a.safe_landing(Vector2(940,550),iron.r,Vector2(800,550))
	check(not a.in_wall(safe.x,safe.y,iron.r),"landing selection avoids an occupied car footprint")
	# Damage-over-time can cross a research milestone without a direct follow-up shot or victory.
	run.unlocks.reset();run.new_run();run.wave=5;scene._start_wave();a.teleport_arrival.reset(a);a.P.inv=100
	iron=a.make_enemy("boss",a.P.x+400,a.P.y);iron.arrival_t=0
	a.hit(iron,iron.max_hp*0.18,{"silent":true})
	check(not run.unlocks.is_pending("item","focused_emitter"),"damage below the 20% milestone leaves the emitter undiscovered")
	iron.burn_t=2.0;iron.burn_dps=iron.max_hp*0.08;a._update_enemies(0.5)
	check(not iron.dead and run.unlocks.is_pending("item","focused_emitter"),"damage-over-time crosses the milestone before defeating Ironclad")
	run.unlocks.bank_pending()
	check(run.unlocks.is_unlocked("item","focused_emitter"),"clearing the wave secures the emitter")
	for e in a.enemies:e.gfx.skip_corpse=true
	await process_frame;scene.free();await process_frame
	print("COMBAT FEEDBACK: %d checks, %d failures"%[checks,failures]);quit(1 if failures else 0)
