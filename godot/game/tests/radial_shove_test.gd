extends SceneTree
## Paid arc upgrades grow the natural push to a radial 360-degree repulsor without changing its cooldown.
var checks:=0
var failures:=0
var run: Node
var arena: Node
func _initialize() -> void:call_deferred("_run")
func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok:failures+=1;push_error("FAIL: "+label)
func fresh(copies: int,extra: Array=[]) -> void:
	for e in arena.enemies:e.gfx.skip_corpse=true;e.queue_free()
	arena.enemies.clear();arena.walls=[];arena.nav.configure([],Vector2(arena.AW,arena.AH));arena.shove.reset()
	arena.P.x=800;arena.P.y=550;arena.P.aim=0;arena.state="play"
	run.new_run();run.build.items=extra.duplicate()
	for copy in copies:run.build.items.append("repulsor_rings")
	run.recompute()
func foe(kind: String,offset: Vector2):
	var e=arena.make_enemy(kind,arena.P.x+offset.x,arena.P.y+offset.y)
	e.arrival_t=0;e.hp=500;e.max_hp=500;return e
func slide_for(e) -> Dictionary:
	for motion in arena.shove.sliding:
		if motion.e==e:return motion
	return {}
func _run() -> void:
	run=root.get_node("Run"); preload("res://game/tests/support/funding.gd").fund_all(run);run.new_run();run.save_slots=load("res://game/save_slots.gd").new(true)
	var scene=load("res://game/main.tscn").instantiate();root.add_child(scene);current_scene=scene
	scene.set_process(false);arena=scene.arena;arena.set_process(false);arena._studio_allow=true
	fresh(0)
	check(is_equal_approx(run.shove_arc(),rad_to_deg(arena.shove.HALF_ANGLE)*2.0),"fresh push retains its original arc")
	run.wave=2;run.scrap=1000
	for copy in range(1,6):
		run.offers=[{"it":run.ITEM.repulsor_rings,"price":12,"sold":false,"locked":false}]
		check(run.buy(0) and run.scrap==1000-12*copy,"arc upgrade requires an actual scrap purchase %d" % copy)
		check(is_equal_approx(run.shove_arc(),minf(360.0,rad_to_deg(arena.shove.HALF_ANGLE)*2.0+60.0*copy)),"each bought ring adds sixty degrees up to full coverage")
	check(not run.item_available(run.ITEM.repulsor_rings),"five installed rings reach their normal shop stack limit")
	check(run.stats_rows().any(func(row):return row[0]=="Push arc" and row[1]=="360°"),"build stats display full push coverage")
	fresh(1)
	var diagonal=foe("cop",Vector2.from_angle(deg_to_rad(60))*75)
	var rear=foe("cop",Vector2(-75,0));arena.shove._strike(arena)
	check(not slide_for(diagonal).is_empty() and slide_for(rear).is_empty(),"one ring widens the cone without prematurely covering the rear")
	check(slide_for(diagonal).dir.dot(Vector2.from_angle(deg_to_rad(60)))>0.999,"expanded cone repels diagonal targets away rather than pulling them toward aim")
	fresh(5)
	var surrounding: Array=[]
	for angle in [0,45,90,135,180,225,270,315]:
		var direction=Vector2.from_angle(deg_to_rad(angle));var e=foe("cop",direction*75);surrounding.append([e,direction])
	var close_rear=foe("cop",Vector2(-20,0));var overlap=foe("cop",Vector2.ZERO)
	arena.shove.press()
	for frame in 7:arena.shove.update(arena,1.0/60.0,run,false)
	check(arena.shove.sliding.size()==10,"one press catches all eight directions plus close rear and exact overlap")
	for pair in surrounding:
		check(not slide_for(pair[0]).is_empty() and slide_for(pair[0]).dir.dot(pair[1])>0.999,"full-circle target is repelled outward at %d degrees" % roundi(rad_to_deg(pair[1].angle())))
	check(not slide_for(close_rear).is_empty() and not slide_for(overlap).is_empty() and slide_for(close_rear).dir.x< -0.99 and slide_for(overlap).dir==Vector2.RIGHT,"close rear pushes backward; exact overlap has a safe aim-direction fallback")
	check(arena.shove.waves.size()==1 and is_equal_approx(arena.shove.waves[0].arc,PI),"full-circle press emits a complete shockwave arc")
	var cooldown: float=arena.shove.cd
	arena.shove.press();arena.shove.update(arena,1.0/60.0,run,false)
	check(arena.shove.waves.size()==1 and cooldown<arena.shove.COOLDOWN and arena.shove.cd>0.0,"full-circle coverage retains the normal one-second cooldown")
	fresh(5,["shove_burn"])
	var ordinary=foe("cop",Vector2(-75,0));var heavy=foe("riot",Vector2(75,0));var ally=foe("cop",Vector2(0,75));ally.ally=true
	var vehicle=foe("interceptor",Vector2(0,-75));var distant=foe("cop",Vector2(-180,0))
	run.wave=5;var boss=foe("boss",Vector2(-65,-30));arena.shove._strike(arena)
	check(ordinary.burn_t>0.0 and heavy.burn_t>0.0,"coating applies to front and rear targets across the circle")
	check(not slide_for(heavy).is_empty() and slide_for(heavy).total<slide_for(ordinary).total,"heavy enemies retain reduced displacement")
	check(slide_for(ally).is_empty() and ally.burn_t==0.0 and slide_for(vehicle).is_empty(),"radial shove preserves ally and vehicle exclusions")
	check(slide_for(distant).is_empty() and distant.burn_t==0.0,"full circle does not increase reach")
	check(slide_for(boss).is_empty() and boss.burn_t>0.0,"boss accepts eligible coating but remains immune to displacement")
	fresh(5)
	var covered=foe("cop",Vector2(-80,0));var exposed=foe("cop",Vector2(80,0))
	arena.walls=[{"rect":Rect2(755,500,10,100),"open":false}];arena.nav.configure(arena.walls,Vector2(arena.AW,arena.AH));arena.shove._strike(arena)
	check(slide_for(covered).is_empty() and not slide_for(exposed).is_empty(),"a full-circle shove still respects solid cover")
	fresh(4,["pressure_fan"])
	check(is_equal_approx(run.shove_arc(),360.0),"existing pressure-area upgrade combines with added arc and caps at360")
	check(not run.item_available(run.ITEM.repulsor_rings),"depot rejects redundant rings when area upgrades already complete the circle")
	run.new_run();check(run.CNT.get("repulsor_rings",0)==0 and run.shove_arc()<101,"new life loses purchased arc upgrades")
	await process_frame;scene.free();await process_frame
	print("RADIAL SHOVE: %d checks; %d failures" % [checks,failures]);quit(1 if failures else 0)
