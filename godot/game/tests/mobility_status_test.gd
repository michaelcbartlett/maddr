extends SceneTree
const Status=preload("res://game/mobility_status.gd")
var checks:=0
var failures:=0
func _initialize():call_deferred("_run")
func check(ok: bool,label: String):
	checks+=1
	if not ok:failures+=1;push_error(label)
func _run():
	var run=root.get_node("Run");run.new_run()
	var scene=load("res://game/main.tscn").instantiate();root.add_child(scene);current_scene=scene
	scene.set_process(false);var a=scene.arena;a.set_process(false);a._studio_allow=true;a.state="play";a.walls=[];a.nav.configure([],Vector2(a.AW,a.AH));a.P.x=800;a.P.y=550;a.P.aim=0
	for prefix in ["shove","dash"]:
		for effect in Status.COLORS:
			var id: String=prefix+"_"+String(effect).to_lower()
			check(run.ITEM.has(id),id+" is a purchasable item")
			run.unlocks.unlocked.append("item:" + id); run.unlocks.prefunded.append("item:" + id)
			run.build.items=[id];run.recompute()
			check(float(run.S[prefix+effect])>0.0 and run.item_available(run.ITEM[id]),id+" contributes stats and is available")
	run.build.items=["shove_burn","shove_poison","shove_frost","shove_shock","shove_radiation"];run.recompute()
	var e=a.make_enemy("cop",850,550);e.hp=500;e.max_hp=500
	a.shove._strike(a)
	check(e.burn_t>0 and e.poison_s==1 and e.chill>0 and e.rad_s==1 and e.hp<500,"one shove applies all five bought coatings")
	var hp: float=e.hp;e.tick(0.6)
	check(e.hp<hp and e.ability_poison_dps>0 and e.ability_radiation_dps>0,"ability poison and radiation do damage without matching gun upgrades")
	var drone=a.make_enemy("drone",900,550);drone.hp=500;drone.max_hp=500
	Status.apply(a,drone,Status.coating(run.S,"shove"))
	check(drone.poison_s==0 and drone.rad_s==0 and drone.burn_t>0 and drone.hp<500,"drone resists poison/radiation and remains vulnerable to fire/electric")
	var boss=a.make_enemy("boss",860,550);boss.hp=500;boss.max_hp=500
	a.shove._strike(a)
	check(boss.rad_s>0 and boss.burn_t>0 and not a.shove.sliding.any(func(slide):return slide.e==boss),"bosses receive shove coatings but resist displacement")
	var dead=a.make_enemy("cop",850,550);dead.hp=1
	run.S.shoveDamage=100;a.shove._strike(a)
	check(dead.dead and dead.death_cause=="physical" and dead.burn_t==0 and dead.rad_s==0,"fatal physical shove remains a normal death")
	for old in a.enemies:old.queue_free()
	a.enemies.clear();a.shove.reset();a.dash.reset();a.P.x=800;a.P.y=550
	run.build.items=["dash_poison","dash_radiation"];run.recompute()
	e=a.make_enemy("cop",880,550);e.hp=500;e.max_hp=500
	a.dash.press()
	for i in 20:a.dash.update(a,1.0/60.0,Vector2.RIGHT,0,false,false)
	check(a.dash.trails.size()==1 and e.poison_s==1 and e.rad_s==1,"dash leaves a continuous trail and applies each effect only once per target")
	a.dash.update(a,1.55,Vector2.ZERO,0,false,false)
	var late=a.make_enemy("cop",850,560);late.hp=500;late.max_hp=500
	a.dash.update(a,0.1,Vector2.ZERO,0,false,false)
	check(late.poison_s==1 and late.rad_s==1,"walking into a trail after its old expiry still applies statuses")
	check(a.dash.GHOST_LIFE > 0.28, "phase afterimages fade for longer")
	a.dash.update(a,2.0,Vector2.ZERO,0,false,false)
	check(a.dash.trails.is_empty(),"trail expires")
	a.dash.reset();check(a.dash.trails.is_empty(),"wave reset clears trails")
	await process_frame;await process_frame
	scene.free();await process_frame
	print("MOBILITY STATUS: %d checks, %d failures"%[checks,failures]);quit(1 if failures else 0)
