extends SceneTree
var scene
var a
var run
var checks:=0
var failures:=0
func _initialize() -> void:call_deferred("_run")
func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok:failures+=1;push_error(label)
func enemy(kind: String,at: Vector2):
	var e=a.make_enemy(kind,at.x,at.y);e.arrival_t=0.0
	return e
func afflict(e) -> void:
	e.burn_t=3;e.burn_dps=4;e.burn_gen=1;e.acid_t=3
	e.poison_t=5;e.poison_s=3;e.poison_gen=1;e.ability_poison_dps=3
	e.bleed_t=4;e.bleed_s=3;e.rad_t=6;e.rad_s=2;e.ability_radiation_dps=2
	e.sick_t=4;e.ebola_t=5;e.ebola_dps=2;e.dot_by_cause={"fire":1.0,"poison":1.0}
	e.chill=0.5;e.slow_t=2;e.frozen_t=2;e.stun_t=1;e.time_lock=1
	e.shrink(4);e.shrink_meter=0.5;e.slide=Vector2(200,0)
func _run() -> void:
	run=root.get_node("Run");run.save_slots=load("res://game/save_slots.gd").new(true);run.new_run()
	scene=load("res://game/main.tscn").instantiate();root.add_child(scene);current_scene=scene
	scene.set_process(false);a=scene.arena;a.set_process(false)
	# Abilities carry across waves on X and Y; no refills, no charges, nothing to pay for between waves.
	run.consumables_owned={"grenade":true,"shrink_pill":true,"tesla_coil":true};run.recompute()
	run.assign_ability("tesla_coil","y");run.scrap=0
	a.consumables.cooldowns={"grenade":3.0}
	scene.state="play"   # only a wave in progress can be cleared
	scene._on_cleared()
	check(scene.state=="shop" and run.wave==2,"real wave completion opens the next shop")
	check(run.scrap==0,"finishing a wave costs no scrap")
	check(run.ability_slot("x")=="grenade" and run.ability_slot("y")=="tesla_coil","wave end keeps X and Y assignments")
	check(not run.owns_consumable("disguise") and not run.owns_consumable("enlarge_pill"),"waves never unlock abilities")
	var assign_buttons: Array=scene.shop_s.consumables_box.get_children().filter(func(c):return c is Button)
	check(assign_buttons.size()==6,"each owned ability offers X and Y assign buttons")
	check(assign_buttons.all(func(b):return not b.text.contains("⚙")),"abilities never advertise paid refills")
	var saved: Dictionary=run.run_snapshot();run.ability_slots.y=""
	check(run.restore_snapshot(saved) and run.ability_slot("y")=="tesla_coil","saved ability assignments restore")
	var legacy: Dictionary=saved.duplicate(true);legacy.erase("ability_slots")
	check(run.restore_snapshot(legacy) and run.ability_slot("x")!="","saves from before abilities still load and equip owned kits")
	# Medic fixtures run through Enemy.tick so crowd control can interrupt treatment.
	run.wave=7;scene._start_wave();a.spawn_t=9999;a.civ_t=9999;a.P.x=1200;a.P.y=1000
	for e in a.enemies:e.gfx.skip_corpse=true;e.queue_free()
	a.enemies.clear();a.walls=[];a.nav.configure([],Vector2(a.AW,a.AH))
	var medic=enemy("medic",Vector2(800,550));medic.action_cd=0
	var patient=enemy("cop",Vector2(830,550));patient.hp=patient.max_hp-4
	var radius: float=patient.r;var damage: float=patient.dmg
	afflict(patient);patient.buff_t=3;patient.bomb_t=2;patient.bomb_dmg=9
	var second=enemy("cop",Vector2(840,550));afflict(second);second.ally=true;second.ally_t=5
	var distant=enemy("cop",Vector2(920,550));afflict(distant)
	var blocked=enemy("cop",Vector2(800,590));afflict(blocked)
	var civilian=enemy("civ",Vector2(780,550));civilian.poison_t=5;civilian.poison_s=2
	var vehicle=enemy("interceptor",Vector2(770,550));vehicle.burn_t=3
	var dead=enemy("cop",Vector2(810,550));dead.dead=true;dead.burn_t=3
	a.walls=[{"rect":Rect2(790,565,20,10),"open":false}];a.nav.configure(a.walls,Vector2(a.AW,a.AH))
	medic.tick(0.016)
	check(medic.action_phase=="heal" and patient.hp==patient.max_hp,"medic retains its targeted heal")
	check(not patient.needs_cleanse() and not second.needs_cleanse(),"one pulse cures multiple nearby teammates, including a full-health patient")
	check(patient.dot_by_cause.is_empty() and patient.burn_dps==0 and patient.ability_poison_dps==0 and patient.ability_radiation_dps==0,"cure discards pending status damage and ability damage sources")
	check(patient.r==radius and patient.dmg==damage and patient.slide==Vector2.ZERO,"cure restores shrink size/damage and stops thawed ice sliding")
	check(patient.buff_t>0 and patient.bomb_t>0 and patient.bomb_dmg==9,"cure preserves beneficial buffs and attached explosives")
	check(not second.ally and second.ally_t==0,"medic breaks nearby hypnosis")
	check(distant.needs_cleanse() and blocked.needs_cleanse(),"range and walls prevent remote cures")
	check(civilian.poison_t>0 and vehicle.burn_t>0 and dead.burn_t>0,"medics do not treat civilians, vehicles or corpses")
	second.poison_t=3;second.poison_s=2;medic.tick(0.1)
	check(second.poison_t==3,"treatment has a cooldown rather than permanent status immunity")
	medic.action_cd=0;medic.frozen_t=2;medic.tick(0.1)
	check(second.poison_t==3,"freezing the medic interrupts treatment")
	medic.frozen_t=0;patient.hp=patient.max_hp;second.hp=second.max_hp;medic.tick(0.016)
	check(not second.needs_cleanse(),"status-only patients trigger treatment at full health")
	# Different damage-over-time sources coexist and continue under ordinary freeze.
	patient.hp=1000;patient.max_hp=1000;patient.buff_t=0;patient.bomb_t=0
	patient.burn_t=3;patient.burn_dps=3;patient.acid_t=3;patient.poison_t=5;patient.poison_s=2
	patient.bleed_t=4;patient.bleed_s=2;patient.rad_t=6;patient.rad_s=1;patient.frozen_t=2
	run.S.acid=2;run.S.poison=2;run.S.bleed=1;run.S.rad=1
	patient.tick(0.1)
	for cause in ["fire","acid","poison","bleed","radiation"]:check(patient.dot_by_cause.has(cause),"coexisting effect accumulates while frozen: "+cause)
	patient.tick(0.5);check(patient.hp<1000 and patient.frozen_t>0,"combined statuses deal damage while frozen")
	var remaining: float=patient.burn_t;patient.time_lock=1;patient.tick(0.1)
	check(patient.burn_t==remaining,"time lock pauses status clocks along with the target")
	scene.free();print("WAVE SUPPLIES / MEDIC: %d checks, %d failures"%[checks,failures]);quit(1 if failures else 0)
