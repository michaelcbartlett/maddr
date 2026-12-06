extends SceneTree
## Deflector Palm (push parry), Guard Bracer (block on X/Y), Mirror Shards (reflecting ammo)
## and Repulsor Rounds (shove-on-hit ammo).
const Reflect=preload("res://game/reflect.gd")
const Guard=preload("res://game/guard.gd")
const DT:=1.0/60.0
var checks:=0
var failures:=0
var scene
var a
var run
func _initialize() -> void:call_deferred("_run")
func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok:failures+=1;push_error("FAIL: "+label)

func clear_field() -> void:
	for e in a.enemies:e.gfx.skip_corpse=true;e.queue_free()
	a.enemies.clear();a.ebul.clear();a.projs.clear();a.markers.clear();a.walls=[];a.nav.configure([],Vector2(a.AW,a.AH))
	a.shove.reset();a.guard.reset();a.dash.reset();a.boss_move.clear()
	a.P.x=800;a.P.y=550;a.P.aim=0;a.P.inv=0;a.P.hp=run.D.maxHp;a.P.disguise_t=0.0;a.state="play"
	a.spawn_t=10000;a.civ_t=10000;a.crate_t=10000;a.wave_t=999

func foe(kind: String,offset: Vector2):
	var e=a.make_enemy(kind,a.P.x+offset.x,a.P.y+offset.y)
	e.arrival_t=0;e.hp=500;e.max_hp=500;e.stun_t=100.0;return e

func shot(offset: Vector2,velocity: Vector2,extra:={}) -> Dictionary:
	var b:={"x":a.P.x+offset.x,"y":a.P.y+offset.y,"vx":velocity.x,"vy":velocity.y,"r":4.0,"dmg":6.0,"t":3.0}
	b.merge(extra,true);a.ebul.append(b);return b

func buy(id: String) -> bool:
	run.scrap=1000;run.offers=[{"it":run.ITEM[id],"price":10,"sold":false,"locked":false}]
	return run.buy(0)

## The new parts are blueprint drops; this test exercises them as if their blueprint were found and funded.
func grant(part: String,id: String) -> void:
	var k: String=run.unlocks.key(part,id)
	if not run.unlocks.unlocked.has(k):run.unlocks.unlocked.append(k)
	if run.unlocks.get("prefunded") is Dictionary:run.unlocks.prefunded[k]=true
	elif run.unlocks.get("prefunded") is Array and not run.unlocks.prefunded.has(k):run.unlocks.prefunded.append(k)

func use_ammo(id: String) -> void:
	for i in run.AMMO.size():
		if run.AMMO[i].id==id:run.build.ammo=i
	run.recompute()

func slide_for(e) -> Dictionary:
	for motion in a.shove.sliding:
		if motion.e==e:return motion
	return {}

func gone(b: Dictionary) -> bool:return b.t<=0.0 or not a.ebul.has(b)

func _run() -> void:
	seed(20261130);run=root.get_node("Run")
	scene=load("res://game/main.tscn").instantiate();root.add_child(scene);current_scene=scene
	scene.set_process(false);a=scene.arena;a.set_process(false);run.new_run();scene._start_wave()
	run.wave=2
	for pair in [["item","deflector_palm"],["item","guard_bracer"],["ammo","mirror"],["ammo","repulsor"]]:grant(pair[0],pair[1])
	_parry()
	await _guard()
	_mirror()
	_repulsor()
	await process_frame;scene.free();await process_frame
	print("PARRY / GUARD / AMMO: %d checks; %d failures" % [checks,failures]);quit(1 if failures else 0)

func _parry() -> void:
	clear_field()
	var plain:=shot(Vector2(60,0),Vector2(-300,0))
	a.shove._strike(a)
	check(not plain.get("reflected",false),"a push without the Deflector Palm does not parry")
	check(run.item_available(run.ITEM.deflector_palm),"Deflector Palm is a shop module")
	check(buy("deflector_palm") and run.S.shoveParry==1.0,"buying the Deflector Palm grants the parry stat")
	check(not run.item_available(run.ITEM.deflector_palm),"the parry module is unique")
	var cfg: Dictionary=Reflect.settings("parry")
	check(cfg.has("window") and cfg.has("damage_mult") and cfg.has("seek_range"),"parry tunables live in rules.json")
	clear_field()
	var target=foe("cop",Vector2(320,40))
	var front:=shot(Vector2(70,0),Vector2(-300,0))
	var rear:=shot(Vector2(-70,0),Vector2(300,0))
	var seeker:=shot(Vector2(50,10),Vector2(-200,0),{"seeker":true})
	var distant:=shot(Vector2(260,-80),Vector2(-300,0))
	a.shove._strike(a)
	check(front.get("reflected",false),"a shot inside the push's arc is parried")
	check(is_equal_approx(front.dmg,6.0*float(cfg.damage_mult)),"a parried shot carries the parry damage multiplier")
	var heading:=Vector2(front.vx,front.vy).normalized()
	check(heading.dot((a.body_middle(target)-Vector2(front.x,front.y)).normalized())>0.99,"a parried shot flies at the nearest enemy")
	check(Vector2(front.vx,front.vy).length()>=300.0*float(cfg.speed_mult)-0.01,"a parried shot speeds up")
	check(not rear.get("reflected",false),"shots behind a narrow push are not parried")
	check(not seeker.get("reflected",false),"seeking missiles are never parried")
	check(not distant.get("reflected",false),"shots beyond the push's reach are not parried")
	check(a.shove.parry_t>0.0 and a.shove.parried==1,"the parry window opens when the palm lands")
	# A shot that arrives during the window is still caught; after the window it is not.
	var late:=shot(Vector2(80,5),Vector2(-300,0))
	a.shove.update(a,float(cfg.window)*0.5,run,false)
	check(late.get("reflected",false),"a shot entering the arc during the parry window is parried")
	a.shove.update(a,float(cfg.window),run,false)
	var after:=shot(Vector2(80,-5),Vector2(-300,0))
	a.shove.update(a,DT,run,false)
	check(a.shove.parry_t==0.0 and not after.get("reflected",false),"the parry window closes")
	# The reflected shot hits the cop it was sent at.
	var hp_before: float=target.hp
	for frame in 120:
		if front.t<=0.0:break
		Reflect.travel(a,front,DT)
	check(front.t<=0.0 and target.hp<hp_before,"a parried shot damages the enemy it hits")
	# In the live loop a reflected shot never hurts the Doctor.
	clear_field()
	var friendly:=shot(Vector2(40,0),Vector2(-300,0),{"reflected":true})
	var hp: float=a.P.hp
	for frame in 30:a._update_play(DT)
	check(a.P.hp==hp and not gone(friendly) and friendly.x<a.P.x-60.0,"reflected shots pass the Doctor harmlessly")

func _guard() -> void:
	for action in ["consume","boss_action"]:
		check(InputMap.action_get_events(action).any(func(ev):return ev is InputEventJoypadButton),"the %s ability button has a gamepad binding" % action)
	run.new_run();run.wave=2
	check(run.item_available(run.ITEM.guard_bracer),"Guard Bracer is offered in the shop")
	check(buy("guard_bracer") and run.owned_abilities().has("guard"),"buying the Guard Bracer grants the guard ability")
	var slot:="x" if run.ability_slot("x")=="guard" else "y"
	check(run.ability_slot(slot)=="guard","the guard is equipped on an ability button")
	check(run.ability_name("guard")=="Guard Bracer","the guard is named after its item")
	clear_field()
	var action:="consume" if slot=="x" else "boss_action"
	await process_frame   # a fresh input frame, so the press reads as just pressed
	Input.action_press(action);a._update_play(DT);Input.action_release(action)
	check(a.guard.active(),"pressing the ability button raises the guard")
	check(is_equal_approx(a.ability_cooldown("guard"),Guard.cooldown_seconds()-DT) or a.ability_cooldown("guard")>Guard.cooldown_seconds()-0.05,"raising the guard starts its cooldown")
	var hp: float=a.P.hp
	check(not a.hurt_player(10.0) and a.P.hp==hp,"the guard blocks direct damage")
	check(a.guard.blocked==1 and a.guard.flash>0.0,"a blocked hit gives feedback")
	var incoming:=shot(Vector2(36,0),Vector2(-300,0),{"zap":true,"slow":true})
	for frame in 6:a._update_play(DT)
	check(gone(incoming) and a.P.hp==hp and a.P.zap_t<=0.0 and a.P.slow_t<=0.0,"the guard shatters shots and their side effects")
	check(a.guard.blocked>=2,"blocked shots count as blocks")
	check(not a.use_ability_slot(slot),"the guard cannot be raised again while it is up or cooling down")
	for frame in int(ceil(Guard.duration()/DT))+2:a._update_play(DT)
	check(not a.guard.active(),"the guard window is brief")
	a.P.inv=0.0
	check(a.hurt_player(5.0) and a.P.hp<hp,"damage lands again once the guard drops")
	check(not a.use_ability_slot(slot) and a.ability_cooldown("guard")>0.0,"the cooldown outlasts the guard window")
	a.guard.update(Guard.cooldown_seconds())
	check(a.use_ability_slot(slot) and a.guard.active(),"the guard is ready again after its cooldown")
	a.guard.reset()

func _mirror() -> void:
	run.new_run();run.wave=6
	check(run.PARTS.any(func(p):return p.id=="part_ammo_mirror"),"Mirror Shards are sold as a part swap")
	var index:=-1
	for i in run.AMMO.size():
		if run.AMMO[i].id=="mirror":index=i
	check(index>=0 and run.AMMO[index].get("no_start",false),"Mirror Shards are a shop-only ammo")
	use_ammo("mirror")
	check(run.ammo_id()=="mirror","the main gun can carry Mirror Shards")
	clear_field()
	var target=foe("cop",Vector2(420,30))
	var incoming:=shot(Vector2(160,0),Vector2(-300,0))
	a.fire_gun("mirror",0.0,1.0,a.P.x+20,a.P.y,null,a.P.x,a.P.y)
	check(a.projs.size()>=1 and a.projs[0].type=="mirror","firing Mirror Shards launches a mirror projectile")
	var mirror: Dictionary=a.projs[0]
	for frame in 30:
		a._update_projs(DT)
		if incoming.get("reflected",false):break
	check(incoming.get("reflected",false),"a mirror projectile reflects the enemy shot it touches")
	check(Vector2(incoming.vx,incoming.vy).x>0.0,"the reflected shot flies back toward the police")
	check(mirror.life>0.0,"the mirror keeps flying after a reflection")
	var hp_before: float=target.hp
	for frame in 90:
		if incoming.t<=0.0:break
		Reflect.travel(a,incoming,DT)
	check(target.hp<hp_before,"the mirrored shot damages a cop")
	# Ordinary ammo does not reflect.
	use_ammo("bullet");clear_field()
	var plain:=shot(Vector2(160,0),Vector2(-300,0))
	a.fire_gun("bullet",0.0,1.0,a.P.x+20,a.P.y,null,a.P.x,a.P.y)
	for frame in 30:a._update_projs(DT)
	check(not plain.get("reflected",false),"ordinary bullets do not reflect enemy shots")

func _repulsor() -> void:
	run.new_run();run.wave=6
	check(run.PARTS.any(func(p):return p.id=="part_ammo_repulsor"),"Repulsor Rounds are sold as a part swap")
	use_ammo("repulsor")
	clear_field()
	var cop=foe("cop",Vector2(140,0));cop.stun_t=0.0
	var start_x: float=cop.x
	a.fire_gun("repulsor",0.0,1.0,a.P.x+20,a.P.y,null,a.P.x,a.P.y)
	for frame in 30:
		a._update_projs(DT)
		if not slide_for(cop).is_empty():break
	var push: float=float(run.RULES.repulsor_ammo.push)
	var motion:=slide_for(cop)
	check(not motion.is_empty() and motion.dir.x>0.99 and is_equal_approx(motion.total,push),"a repulsor hit shoves the cop back along the shot")
	check(cop.hp<cop.max_hp and cop.stun_t>0.0,"a repulsor hit damages and staggers")
	for frame in 30:a.shove.update(a,DT,run,false)
	check(cop.x>start_x+push*0.9,"the shoved cop slides the full push distance")
	clear_field()
	var heavy=foe("riot",Vector2(100,0))
	a.repulse(heavy,Vector2.RIGHT)
	check(is_equal_approx(slide_for(heavy).get("total",0.0),push*float(run.RULES.repulsor_ammo.heavy_share)),"heavy enemies are pushed less")
	run.wave=5
	var boss=foe("boss",Vector2(-120,0))
	a.repulse(boss,Vector2.LEFT)
	check(slide_for(boss).is_empty(),"bosses are not pushed by repulsor rounds")
	clear_field()
	use_ammo("bullet")
	var steady=foe("cop",Vector2(140,0))
	a.fire_gun("bullet",0.0,1.0,a.P.x+20,a.P.y,null,a.P.x,a.P.y)
	for frame in 30:a._update_projs(DT)
	check(slide_for(steady).is_empty(),"ordinary bullets do not shove")
