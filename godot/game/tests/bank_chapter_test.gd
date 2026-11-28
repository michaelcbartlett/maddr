extends SceneTree
const Bank=preload("res://levels/bank_hall.gd")
var checks:=0
var failures:=0
func _initialize() -> void:call_deferred("_run")
func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok:failures+=1;push_error(label)
func _run() -> void:
	var run=root.get_node("Run");run.save_slots=load("res://game/save_slots.gd").new(true);run.new_run()
	var scene=load("res://game/main.tscn").instantiate();root.add_child(scene);current_scene=scene
	scene.set_process(false);var a=scene.arena;a.set_process(false);a.character_studio=true;a.studio_outdoors=true;a.studio_waves=true;a.arena_run=true
	for wave in [1,5,6,7,8,9,10,11]:
		run.wave=wave;scene._start_wave()
		check((a.level=="bank_hall")==Bank.active(wave),"only waves 6–10 use the furnished interior")
		check(a.arena_level.prop_nodes.any(func(n):return n.get("record")!=null and n.record.get("bank_asset","")=="facade")==bool(wave==5),"bank facade appears on wave five")
		check(not a.in_wall(a.P.x,a.P.y,28),"player spawns on clear floor")
		if Bank.active(wave):
			check(a.AW==int(Bank.SIZE.x) and a.AH==int(Bank.SIZE.y) and Bank.SIZE==Vector2(3200,2200) and a.ambient_fx.floor_kind=="marble","bank uses indoor bounds and atmosphere")
			check(not a.ambient_fx.street_weather.outdoors,"rain and thunder remain outdoors")
			for kind in ["vault","teller","couch","coffee_table","water_cooler","oak_panel","column"]:
				check(a.arena_level.props.any(func(p):return p.get("bank_asset","")==kind),"bank contains "+kind)
			for prop in a.arena_level.props:
				check(a.walls.any(func(w):return w.get("prop_index",-1)==a.arena_level.props.find(prop) and w.rect==prop.rect),"furniture art and navigation share a footprint")
			for i in 8:a.spawn_group()
			for marker in a.markers:
				check(not a.in_wall(marker.x,marker.y,20),"reinforcements spawn clear of bank furniture")
				check(marker.y>Bank.NORTH_WALL+10,"reinforcements never spawn hidden behind the north wainscot")
			a._sync(0.016)
			check(a.water_reflections.enabled and a.water_reflections.polished,"live actor reflections cover polished marble")
		if wave==10:check(a.boss_spec().id=="surge","wave ten retains Static Surge")
	check(not run.melee_enabled(),"melee is disabled in the current game")
	for it in run.ITEMS:
		if it.has("melee") or it.has("needs_arm"):check(not run.item_available(it),"melee items and dedicated upgrades cannot be offered")
	for part in run.PARTS:
		if part.swap=="ammo" and run.AMMO[int(part.idx)].has("melee"):check(not run.part_available(part),"melee primary cannot be offered")
	run.build.items=["bionic_arm"];run.recompute()
	check(run.melee_spec().is_empty(),"bare bionic arm does not punch")
	run.build.items=["bionic_arm","katana","servos"];run.build.off={"kind":"katana"};run.build.ammo=6;run.build.start.ammo=6
	var before: int=run.scrap;run.recompute();var reimbursed: int=run.scrap
	check(run.ammo_id()=="laser" and run.build.start.ammo==0 and not run.build.items.has("katana") and run.build.off==null,"old melee loadouts migrate to ranged play")
	check(reimbursed>before,"retired melee modules reimburse their cost")
	run.recompute();check(run.scrap==reimbursed,"migration never refunds a retired module twice")
	check(run.ITEM.overkill.c==16 and run.ITEM.overkill.add.dmg==4 and run.ITEM.overkill.add.dropPct==-0.15,"Overkill stays with reduced price and unchanged tradeoff")
	await process_frame;await process_frame;scene.free();await process_frame
	print("BANK CHAPTER: %d checks, %d failures"%[checks,failures]);quit(1 if failures else 0)
