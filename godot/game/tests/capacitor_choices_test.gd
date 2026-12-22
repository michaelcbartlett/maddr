extends SceneTree
const Art=preload("res://character/art_renderer.gd")
const Pixels=preload("res://character/pixel_canvas.gd")
const Pen=preload("res://character/pixel_pen.gd")
var run
var scene
var a
var checks:=0
var failures:=0
func _initialize() -> void:call_deferred("_run")
func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok:failures+=1;push_error("FAIL: "+label)
func start(items: Array,ammo:=0,off=null) -> void:
	run.new_run();run.build.items=items.duplicate();run.build.ammo=ammo;run.build.off=off;scene._start_wave()
	a.walls=[];a.gun_cd.fill(0.0);a.P.off_cd=0.0;run.S.crit=0.0;a.P.aim=0.0;a._sync(0)
func shot() -> Dictionary:
	a.projs.clear();a._fire_weapons(0.001,true,false)
	return a.projs[0] if not a.projs.is_empty() else {}
func target(hp:=100.0):
	var e=a.make_enemy("cop",a.P.x+300,a.P.y);e.max_hp=100;e.hp=hp;return e
func _run() -> void:
	run=root.get_node("Run"); preload("res://game/tests/support/funding.gd").fund_all(run);scene=load("res://game/main.tscn").instantiate();root.add_child(scene);current_scene=scene
	scene.set_process(false);a=scene.arena;a.set_process(false)
	# Every alternate capacitor is available, charged once, and replaces all other types.
	for old in run.CAPACITORS:
		for replacement in run.CAPACITORS:
			if old==replacement:continue
			start([old]);run.scrap=100;run.offers=[{"it":run.ITEM[replacement],"price":32,"sold":false}]
			check(run.buy(0) and run.scrap==68 and run.capacitor_id()==replacement and run.build.items.filter(func(id):return id in run.CAPACITORS).size()==1,"buying %s replaces %s"%[replacement,old])
	start(run.CAPACITORS);check(run.build.items.size()==1,"imported multi-capacitor builds normalize to one slot")
	start(["charge_capacitor"])
	a._fire_weapons(1.5,true,false);check(a.projs.is_empty(),"holding Charge Capacitor does not autofire")
	check(a.laser_charge_display()==1.0,"held charge fills gun windows")
	a._fire_weapons(0.01,false,false)
	check(a.projs.size()==1 and is_equal_approx(a.projs[0].dmg,run.D.dmg*3.0),"release fires one 3x charged shot")
	check(is_equal_approx(a.projs[0].r,run.shot_radius("laser")*3.0),"full charge has three times the hit width")
	check(a.laser_charge_ratio()==0.0,"release spends stored charge")
	a.projs.clear();a._fire_weapons(2.0,false,false);check(a.projs.is_empty(),"released trigger neither recharges nor fires")
	start(["charge_capacitor"]);a._fire_weapons(0.75,true,false);a._fire_weapons(0.01,false,false)
	check(is_equal_approx(a.projs[0].dmg,run.D.dmg*2.0),"partial hold gives proportional damage")
	start(["charge_capacitor"]);a._fire_weapons(1.5,true,false);a._fire_weapons(0.01,false,false,true)
	check(a.projs.is_empty() and a.laser_charge_ratio()==0.0,"dash or shove cancels charge without shooting")
	start(["charge_capacitor"],0,{"ammo":0,"frame":0,"items":[]})
	a._fire_weapons(1.5,true,true);a._fire_weapons(0.01,false,true)
	check(a.projs.size()==1 and a.laser_charge_ratio(a.OFF_HAND)==1.0,"main release cannot drain held rear charge")
	a._fire_weapons(0.01,false,false)
	check(a.projs.size()==2 and is_equal_approx(a.projs[1].dmg,run.D.dmg*0.7*3.0),"rear release uses independent charge")
	start(["rhythm_capacitor"]);var first=shot();check(not first.crit,"initial rhythm shot is normal")
	var audio=root.get_node("Sfx");audio._last.erase("capclick");var next_player: int=audio._next
	a._fire_weapons(a.RHYTHM_BEAT,false,false);check(a.rhythm_ready(0) and a.laser_charge_display()==1.0,"gun LED lights at the click")
	check(audio._last.has("capclick") and audio._next==(next_player+1)%audio._players.size(),"the beat plays one click through the audio system")
	var perfect=shot();check(perfect.crit,"a fresh trigger press on the beat guarantees critical damage")
	var e=target();a.hit(e,perfect.dmg,{"proc":true,"crit":perfect.crit,"laser":true})
	check(is_equal_approx(100.0-e.hp,run.D.dmg*2.0),"timed shot deals an actual critical at zero random crit chance")
	start(["rhythm_capacitor"]);shot();a.projs.clear();a._fire_weapons(a.RHYTHM_BEAT,true,false)
	check(a.projs.size()==1 and not a.projs[0].crit,"holding automatic fire cannot earn the timing critical")
	start(["rhythm_capacitor"]);shot();a._fire_weapons(1.0,false,false)
	check(not a.rhythm_ready(0) and a.laser_charge_display()==0.0 and not shot().crit,"missed beat closes the LED and bonus window")
	var art=Art.new();art.configure(["rhythm_capacitor"],"laser","pistol")
	var effect: Dictionary=art.weapon_frame(0).anims.filter(func(fx):return fx.k=="capacitor")[0]
	var dark=Pixels.new(230,96);var lit=Pixels.new(230,96)
	art.draw_effect(Pen.new(dark,35,59),effect,{"capacitor_charge":0.0},0)
	art.draw_effect(Pen.new(lit,35,59),effect,{"capacitor_charge":1.0},0)
	check(dark.image.get_data()!=lit.image.get_data(),"timing window changes the gun-mounted LED pixels")
	start(["rhythm_capacitor"]);run.build.frame=2;scene._start_wave();a.gun_cd.fill(0.0)
	shot();a._fire_weapons(a.rhythm_beat(0),false,false)
	check(shot().crit,"slow rifle recovery cannot make its timing window impossible")
	start(["charge_capacitor","lens"]);a._fire_weapons(1.5,true,false);a._fire_weapons(0.01,false,false)
	check(a.beams.size()==1 and is_equal_approx(a.beams[0].w,run.D.width*3.0),"Focusing Lens keeps the charged beam wide")
	start(["strong_capacitor","lens"])
	var muzzle: Vector2=a.villain.muzzle_global();var beam_target=a.make_enemy("cop",muzzle.x+90,muzzle.y);beam_target.hp=100;beam_target.max_hp=100
	shot();check(is_equal_approx(100.0-beam_target.hp,run.D.dmg*2.0),"Strong bonus reaches actual piercing-beam enemy hits")
	start(["strong_capacitor"]);e=target();a.hit(e,10,{"laser":true});check(e.hp==80,"Strong doubles a full-health opening laser")
	a.hit(e,10,{"laser":true});check(e.hp==70,"Strong loses its bonus once an enemy is wounded")
	start(["weak_capacitor"]);e=target();a.hit(e,10,{"laser":true});check(e.hp==90,"Weak has no bonus against untouched enemies")
	e.hp=50;a.hit(e,10,{"laser":true});check(e.hp==35,"Weak scales with missing health")
	e.hp=50;a.hit(e,10,{"proc":false});check(e.hp==40,"capacitors do not strengthen unrelated damage sources")
	start(["blood_power","adrenaline_power","kinetic_power","isolated_power"])
	check(is_equal_approx(run.blaster_power_mult(90,100,true),1.6),"Blood includes exactly 90% and combines additively with Kinetic")
	check(is_equal_approx(run.blaster_power_mult(89.9,100,true),1.3),"Blood ends below 90%")
	check(is_equal_approx(run.blaster_power_mult(50,100,false),1.6),"Adrenaline includes exactly 50% and combines with Isolated")
	check(is_equal_approx(run.blaster_power_mult(50.1,100,false),1.3),"Adrenaline ends above 50%")
	start(["kinetic_power"]);a.P.moving=true;check(is_equal_approx(shot().dmg,run.D.dmg*1.3),"moving blaster shot receives Kinetic damage")
	start(["isolated_power"]);a.P.moving=true;check(is_equal_approx(shot().dmg,run.D.dmg),"Isolated does not boost moving shots")
	start(["blood_power"]);a.P.hp=run.D.maxHp*0.9;check(is_equal_approx(shot().dmg,run.D.dmg*1.3),"Blood modifies the fired blaster damage")
	start(["adrenaline_power"]);a.P.hp=run.D.maxHp*0.5;check(is_equal_approx(shot().dmg,run.D.dmg*1.3),"Adrenaline modifies the fired blaster damage")
	start(["strong_capacitor"],1);check(not run.item_available(run.ITEM.weak_capacitor),"non-laser guns cannot buy a capacitor")
	scene.queue_free();await process_frame;await process_frame
	print("CAPACITOR CHOICES: %d checks, %d failures"%[checks,failures]);quit(1 if failures else 0)
