extends SceneTree
## The Doctor's research modules drop as blueprints (rules.json unlocks drops), are kept by clearing the wave,
## funded with Science, and expand future depot stock; every upgrade must still be bought each run.
const Unlocks=preload("res://game/unlocks.gd")
const TEST_SAVE="user://doctor_research_selftest.json"
const MODULES=["reinforced_clone","focused_emitter","stabilized_clone"]
var checks:=0
var failures:=0
var run: Node
func _initialize() -> void:call_deferred("_run")
func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok:failures+=1;push_error("FAIL: "+label)
func secure(id: String) -> void:
	if id == "reinforced_clone": run.note_wave_reached(5)
	else: run.unlocks.collect_blueprint(id);run.unlocks.bank_pending()
func offer(id: String) -> void:
	run.offers=[{"it":run.ITEM[id],"price":run.wave_price(run.ITEM[id].c),"sold":false,"locked":false}]
func _run() -> void:
	run=root.get_node("Run");run.save_slots=load("res://game/save_slots.gd").new(true)
	run.unlocks.reset();run.intel.reset();run.new_run()
	var base_hp: float=run.D.maxHp;var base_damage: float=run.D.dmg;var base_cd: float=run.D.cd
	check(base_hp==30.0 and base_damage==8.0,"fresh Doctor retains unmodified starting stats")
	for id in MODULES:check(not run.item_available(run.ITEM[id]),"fresh profile cannot buy locked milestone module: "+id)
	check(run.note_wave_reached(4).is_empty() and run.note_ironclad_progress(1.0).is_empty(),"early waves never grant Ironclad research")
	for id in ["focused_emitter", "stabilized_clone"]:
		var sources: Array=run.unlocks.rule_for("item",id).drops.map(func(d):return d.from)
		check(not sources.is_empty() and run.unlock_cost(id)>0,"research module %s drops from %s and costs Science" % [id,sources])
	check(run.unlocks.drops_from("ironclad").any(func(d):return d.id=="focused_emitter") and run.unlock_cost("reinforced_clone")==4,"Ironclad drops deeper research and the first project costs four Science")
	run.wave=5
	run.unlocks.collect_blueprint("stabilized_clone");run.recompute()
	check(not run.item_available(run.ITEM.stabilized_clone) and run.D.maxHp==base_hp,"a carried blueprint changes no stats and isn't stock")
	run.new_run()
	check(not run.unlocks.is_unlocked("item","stabilized_clone"),"a carried blueprint is lost with the Doctor")
	for id in MODULES:secure(id)
	run.wave=5;run.recompute()
	check(run.D.maxHp==base_hp and run.D.dmg==base_damage and run.build.items.is_empty(),"securing blueprints grants no free health, damage or inventory")
	run.new_run();run.wave=2
	for id in MODULES:check(not run.item_available(run.ITEM[id]),"discovery alone does not fund the module: "+id)
	run.intel.collect(MODULES.reduce(func(total, id): return total + run.unlock_cost(id), 0))
	for id in MODULES:check(run.invest_unlock(id,run.unlock_cost(id)),"banked Intel funds the discovered module: "+id)
	for id in MODULES:check(run.CNT.get(id,0)==1,"funding installs the module free on this run: "+id)
	run.new_run();run.wave=2
	for id in MODULES:check(run.item_available(run.ITEM[id]),"earned module stays in depot stock on later runs: "+id)
	check(run.shop_tier_chances(1)[2]==0.0 and run.shop_tier_chances(2)[2]>0.0,"new modules still obey the ordinary common/rare shop schedule")
	check(run.depot_unlock_summary().contains("Focused Emitter") and not run.run_snapshot().has("active_research"),"unlock summary lists depot stock with no permanent-stat snapshot field")
	run.scrap=100;offer("reinforced_clone")
	check(run.buy(0) and run.scrap==80 and run.D.maxHp==base_hp+10.0 and run.S.armor==2.0,"Reinforced Clone costs twenty scrap and installs its health/armor")
	offer("reinforced_clone");check(not run.buy(0) and run.scrap==80,"unique module cannot be bought twice or charge on refusal")
	offer("focused_emitter")
	check(run.buy(0) and run.scrap==56 and run.D.dmg==base_damage+3.0 and run.D.cd<base_cd,"Focused Emitter costs twenty-four scrap and improves damage/fire rate")
	offer("stabilized_clone")
	check(run.buy(0) and run.scrap==34 and run.S.regen==0.5 and run.D.hitProtection==1.25,"Stabilized Clone costs twenty-two scrap and improves regen/hit protection")
	var equipped: Dictionary=run.run_snapshot()
	check(run.restore_snapshot(equipped) and run.D.maxHp==40 and run.D.dmg==11 and run.S.regen==0.5,"checkpoint restores actually purchased modules")
	run.new_run()
	check(run.D.maxHp==base_hp and run.D.dmg==base_damage and run.S.regen==0.0 and run.S.armor==0.0,"replacement body loses purchased upgrades and starts at baseline")
	check(MODULES.all(func(id):return run.unlocks.is_unlocked("item",id)),"death preserves catalog unlocks without preserving purchases")
	check(run.part_name("item:focused_emitter")=="Focused Emitter","normal item naming supports unlock announcements")
	var saved=Unlocks.new(run.RULES.unlocks,true);saved.path=TEST_SAVE;saved.persist=true
	saved.note_wave(5)
	for id in ["focused_emitter", "stabilized_clone"]:saved.collect_blueprint(id)
	saved.bank_pending()
	var loaded=Unlocks.new(run.RULES.unlocks,true);loaded.path=TEST_SAVE;loaded.persist=true;loaded.load_save()
	check(MODULES.all(func(id):return loaded.is_unlocked("item",id)),"milestone depot unlocks survive isolated profile save/load")
	var other=Unlocks.new(run.RULES.unlocks,true)
	check(not other.is_unlocked("item","reinforced_clone"),"unlock from one profile does not leak into a fresh slot")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	run.unlocks.reset();run.intel.reset();run.new_run()
	var scene=load("res://game/main.tscn").instantiate();root.add_child(scene);current_scene=scene
	scene.set_process(false);var arena=scene.arena;arena.set_process(false)
	scene.character_studio=true;arena.character_studio=true;arena.studio_waves=true;arena.arena_run=true;arena._studio_allow=true
	run.wave=5;scene._start_wave()
	check(run.unlocks.is_unlocked("item","reinforced_clone") and not run.module_unlocked("reinforced_clone") and run.D.maxHp==base_hp,"reaching the first Ironclad fight secures an unfunded Reinforced Clone project")
	check(run.note_wave_reached(5).is_empty(),"repeated attempts do not discover the same project again")
	var boss=arena.make_enemy("boss",arena.P.x+300,arena.P.y);arena.boss=boss;boss.arrival_t=0.0
	arena.hit(boss,boss.max_hp*0.19,{"silent":true})
	check(not run.unlocks.is_pending("item","focused_emitter"),"damage below the milestone does not discover the emitter")
	arena.hit(boss,boss.max_hp*0.02,{"silent":true})
	check(not boss.dead and run.unlocks.is_pending("item","focused_emitter") and not run.unlocks.is_unlocked("item","focused_emitter"),"crossing 20% carries the emitter until the wave is cleared")
	run.unlocks.bank_pending()
	check(run.unlocks.is_unlocked("item","focused_emitter"),"surviving the fight secures the emitter even if Ironclad escapes")
	run.unlocks.reset()
	var emitter: Dictionary=run.RULES.unlocks.filter(func(r):return r.id=="focused_emitter")[0].drops.filter(func(d):return d.from=="ironclad")[0]
	var emitter_chance: float=emitter.chance;emitter.chance=1.0
	arena.drop_kill_blueprints(boss)   # the kill path's blueprint roll (full kills are covered by unlocks_test)
	emitter.chance=emitter_chance
	check(arena.pickups.any(func(p):return p.get("blueprint","")=="focused_emitter") and run.D.dmg==base_damage,"a lucky Ironclad kill drops the emitter blueprint without granting it")
	secure("reinforced_clone");run.intel.collect(run.unlock_cost("reinforced_clone"));run.invest_unlock("reinforced_clone",99)
	run.new_run();scene.lab_s.begin()
	check(run.depot_unlock_summary().contains("Reinforced Clone") and scene.lab_s.intel_s.rig_ids().has("reinforced_clone"),"clone lab identifies funded depot stock before launch")
	check(run.D.maxHp==base_hp and run.D.dmg==base_damage,"replacement Doctor stays at baseline until spending scrap")
	scene.queue_free();for i in 4:await process_frame
	run.unlocks.reset();run.new_run();check(not run.item_available(run.ITEM.reinforced_clone),"resetting profile restores locked first-run catalog")
	print("DOCTOR DEPOT UNLOCKS: %d checks; %d failures" % [checks,failures]);quit(1 if failures else 0)
