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
	var inlays := {}
	var teller_rows := {}
	var arrivals := {}
	for wave in [1,5,6,7,8,9,10,11]:
		run.wave=wave;scene._start_wave()
		check((a.level=="bank_hall")==Bank.active(wave),"only waves 6–10 use the furnished interior")
		check(a.arena_level.prop_nodes.any(func(n):return n.get("record")!=null and n.record.get("bank_asset","")=="facade")==bool(wave==5),"bank facade appears on wave five")
		check(not a.in_wall(a.P.x,a.P.y,28),"player spawns on clear floor")
		if wave == 5:
			var bank: Rect2 = Bank.FACADE_BOUNDS
			check(a.walls.any(func(w): return not w.open and w.rect == bank), "the exterior uses the bank footprint for collision")
			var rear_y := bank.position.y + 200.0
			check(a.in_wall(bank.position.x + 8.0, rear_y) and a.in_wall(bank.end.x - 8.0, rear_y), "the bank blocks entry at both rear side walls")
			check(not a.in_wall(bank.position.x - 52.0, rear_y, 20.0) and not a.in_wall(bank.end.x + 52.0, rear_y, 20.0), "both alleys outside the bank remain walkable")
		if Bank.active(wave):
			arrivals[a.arena_level.spawn] = true
			check(a.AW==int(Bank.SIZE.x) and a.AH==int(Bank.SIZE.y) and Bank.SIZE==Vector2(3200,2200) and a.ambient_fx.floor_kind=="marble","bank uses indoor bounds and atmosphere")
			check(not a.ambient_fx.street_weather.outdoors,"rain and thunder remain outdoors")
			var floor_material: ShaderMaterial = a.arena_level._floor_sprite.material
			inlays[floor_material.get_shader_parameter("inlay_layout")] = true
			check(floor_material.get_shader_parameter("ceiling_lamp_count") == Bank.LAMPS.size(), "bank ceiling lights appear in the floor shader")
			var row: Array = a.arena_level.props.filter(func(p): return p.bank_asset == "teller")
			teller_rows[str(row.map(func(p): return p.rect))] = true
			check(row.size() == 3 and row.all(func(p): return not (p.rect as Rect2).grow(180).has_point(Bank.SPAWN)), "teller rows leave the combat floor open")
			for kind in ["vault","teller","couch","coffee_table","water_cooler","oak_panel","column"]:
				check(a.arena_level.props.any(func(p):return p.get("bank_asset","")==kind),"bank contains "+kind)
			for prop in a.arena_level.props:
				check(a.walls.any(func(w):return w.get("prop_index",-1)==a.arena_level.props.find(prop) and w.rect==prop.rect),"furniture art and navigation share a footprint")
			var coolers: Array = a.arena_level.prop_nodes.filter(func(n): return n.kind == "bank_water_cooler")
			for cooler in coolers:
				var edge_distance := minf(cooler.position.x, Bank.SIZE.x - cooler.position.x)
				check(edge_distance - cooler.sprite.texture.get_width() * 0.5 > 91.0, "cooler art sits inside the marble border")
				var aisle := Vector2(92 if cooler.position.x < Bank.SIZE.x / 2 else Bank.SIZE.x - 92, cooler.position.y - 14)
				check(not a.in_wall(aisle.x, aisle.y, 28), "the wall-side lane behind the cooler stays walkable")
				check(cooler.floor_shadow.z_index < cooler.z_index and cooler.floor_shadow.visible, "cooler shadow renders below the sorted actor layer")
			for i in 8:a.spawn_group()
			for marker in a.markers:
				check(not a.in_wall(marker.x,marker.y,20),"reinforcements spawn clear of bank furniture")
				check(marker.y>Bank.NORTH_WALL+10,"reinforcements never spawn hidden behind the north wainscot")
			a._sync(0.016)
			check(a.water_reflections.enabled and a.water_reflections.polished,"live actor reflections cover polished marble")
			var reflection: ShaderMaterial = a.water_reflections.entries[a.villain.get_instance_id()].material
			check(reflection.get_shader_parameter("polish_size") == Bank.SIZE, "polished reflections cover the full bank footprint")
		if wave == 10:
			check(a.boss_spec().id == "surge", "wave ten retains Static Surge")
			a.markers.clear(); a.P.inv = 10.0; a.wave_t = 0.0; a.crate_t = 0.0
			a._update_play(0.01)
			check(a.state == "play" and a.markers.any(func(m): return m.type == "boss") and a.crates.is_empty(), "overtime waits for Surge's arrival without spawning fresh crates")
			for marker in a.markers: marker.t = 0.0
			a._update_play(0.01)
			var surge = a.boss
			check(surge != null and surge.hero == "surge" and a.state == "play", "Surge remains required after the clock runs out")
			if surge != null:
				surge.arrival_t = 0.0; a.hit(surge, 1.0e9)
				a._update_play(0.01)
				check(a.state == "clear" and run.unlocks.bosses.has(10), "defeating Surge in overtime clears the wave and records the win")
				check(run.part_ready("ammo", "microwave") and run.science_invested("microwave", "ammo") == 0, "Surge unlocks the Microwave Gun for the bench without research")
	check(inlays.size() == 5 and teller_rows.size() == 5 and arrivals.size() == 5, "all five bank waves vary the inlays, teller formations and arrival areas")
	check(not run.melee_enabled(),"primary melee is disabled in the current game")
	for it in run.ITEMS:
		if it.has("melee") or it.has("needs_arm"):check(not run.item_available(it),"melee items and dedicated upgrades cannot be offered")
	for part in run.PARTS:
		if part.swap=="ammo" and run.AMMO[int(part.idx)].has("melee"):check(not run.part_available(part),"melee primary cannot be offered")
	run.build.items=["bionic_arm"];run.recompute()
	check(run.melee_spec().is_empty(),"an empty Bionic Arm only shoves")
	run.build.items=["bionic_arm","katana","servos"];run.build.off={"kind":"katana"};run.build.ammo=6;run.build.start.ammo=6;run.build.swapped.ammo=true
	var before: int=run.scrap;run.recompute();var reimbursed: int=run.scrap
	check(run.ammo_id()=="laser" and run.build.start.ammo==0 and run.build.items.has("katana") and run.build.off.kind=="katana","old primary melee migrates to ranged while keeping the mounted blade")
	check(reimbursed>before,"retired starting melee ammo reimburses its cost")
	run.recompute();check(run.scrap==reimbursed,"migration never refunds a retired module twice")
	check(run.ITEM.overkill.c==16 and run.ITEM.overkill.add.dmg==4 and run.ITEM.overkill.add.dropPct==-0.15,"Overkill stays with reduced price and unchanged tradeoff")
	await process_frame;await process_frame;scene.free();await process_frame
	print("BANK CHAPTER: %d checks, %d failures"%[checks,failures]);quit(1 if failures else 0)
