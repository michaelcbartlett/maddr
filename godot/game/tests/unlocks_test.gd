extends SceneTree
## Meta-progression: Dead Cells-style blueprint drops (rules.json "unlocks" drops, game/unlocks.gd, Run.blueprint_drops),
## carried blueprints that only count once their wave is cleared, Science funding, and the design screen's locked cards.
## Uses its own save file under user://; the player's user://unlocks.json is never touched.
const MAIN = "res://game/main.tscn"
const UnlocksT = preload("res://game/unlocks.gd")
const TEST_SAVE := "user://unlocks_selftest.json"
var failures := 0
var checks := 0
var run: Node

func _initialize() -> void: call_deferred("_run")

func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok: failures += 1; print("FAIL: ", what)

func _run() -> void:
	seed(4242)
	run = root.get_node("Run")
	run.save_slots = load("res://game/save_slots.gd").new(true)
	var rules: Array = run.RULES.unlocks
	# ---- the game's own instance never persists in a test process ----
	_check(run.is_test_process() and not run.unlocks.persist, "test runs keep unlock progress in memory only")
	_check(run.unlocks.path == UnlocksT.SAVE_PATH, "real save path is user://unlocks.json")
	# ---- rules ----
	var ids: Array = rules.map(func(r): return r.part + ":" + r.id)
	var start_rules := rules.filter(func(r): return r.part in ["ammo", "frame"] and not r.id in ["knife", "katana", "whip"]).size()
	var ranged_count: int = run.AMMO.filter(func(def): return not def.has("melee")).size()
	_check(start_rules == ranged_count + run.FRAMES.size() - 2, "every alternative ranged part has an unlock rule")
	for k in ["ammo:bullet", "ammo:razor", "frame:blunder", "frame:rifle", "frame:repeater", "item:lens"]:
		_check(ids.has(k), "unlock rule exists for " + k)
	_check(not ids.has("ammo:laser") and not ids.has("frame:pistol"), "Laser and Ray Pistol are always available")
	_drop_table_config(rules)
	_drop_rates()
	await _drop_lifecycle(rules)
	await _drop_budget()
	# ---- requirement text ----
	var u = UnlocksT.new(rules, true)
	u.difficulty_names = run.DIFFICULTY
	_check(u.requirement("ammo", "pulse") == "Blueprint drops from Cops (1.5%)", "requirement text names the enemy and chance")
	var moon_hint: String = u.requirement("item", "moon")
	_check(moon_hint.contains("Police Captains (0.003%)") and moon_hint.contains("museum research cases") and moon_hint.contains("From wave 14 on MENACE"), "rarest entries show the source, difficulty and wave")
	_check(u.requirement("item", "lens").contains("Detectives (0.3%) from wave 3"), "per-drop wave gates are explained")
	_check(u.requirement("item", "vault_plating").begins_with("Open the bank vault"), "event rewards keep their own requirement text")
	# ---- save / load round trip ----
	if FileAccess.file_exists(TEST_SAVE): DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	u = UnlocksT.new(rules, true); u.path = TEST_SAVE; u.persist = true
	_check(u.is_unlocked("ammo", "laser") and not u.is_unlocked("ammo", "bullet"), "fresh profile: only the defaults")
	_check(u.collect_blueprint("bullet", "ammo") and u.is_pending("ammo", "bullet") and not u.is_unlocked("ammo", "bullet"), "a grabbed blueprint is only carried")
	_check(not u.collect_blueprint("bullet", "ammo"), "the same blueprint can't be carried twice")
	_check(not FileAccess.file_exists(TEST_SAVE), "carried blueprints are never saved")
	_check(u.bank_pending() == ["ammo:bullet"] and u.is_unlocked("ammo", "bullet") and u.pending.is_empty(), "clearing the wave discovers it")
	_check(not u.collect_blueprint("bullet", "ammo"), "a discovered blueprint can't be grabbed again")
	u.collect_blueprint("blunder", "frame"); u.discard_pending()
	_check(not u.is_unlocked("frame", "blunder") and u.pending.is_empty(), "dying loses the carried blueprint")
	_check(not u.collect_blueprint("vault_plating") and not u.collect_blueprint("nonsense"), "event rewards and unknown ids have no blueprint")
	u.note_wave(4); u.note_boss(5)
	_check(not u.is_unlocked("frame", "blunder") and not u.is_unlocked("item", "lens"), "reaching waves or beating bosses no longer unlocks anything by itself")
	_check(FileAccess.file_exists(TEST_SAVE), "progress is written to the save file")
	var v = UnlocksT.new(rules, true); v.path = TEST_SAVE; v.persist = true; v.load_save()
	_check(v.best_wave == 4 and v.bosses == [5], "best wave and bosses load back")
	_check(v.is_unlocked("ammo", "bullet") and not v.is_unlocked("frame", "blunder") and v.prefunded.is_empty(), "discoveries load back without free funding")
	_check(v.fresh.is_empty(), "fresh list isn't saved")
	u.begin_run(); _check(u.fresh.is_empty() and u.pending.is_empty(), "a new run clears the fresh and carried lists")
	# version-1 saves keep everything they had already unlocked without paying Science again
	var f := FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version":1, "best_wave":8, "bosses":[5], "unlocked":["ammo:bullet", "item:lens", "item:reinforced_clone"]})); f.close()
	var old = UnlocksT.new(rules, true); old.path = TEST_SAVE; old.persist = true; old.load_save()
	_check(old.prefunded.has("ammo:bullet") and old.prefunded.has("item:lens") and not old.prefunded.has("item:reinforced_clone"), "v1 unlocks are grandfathered; already-funded projects stay as they were")
	old.save(); var again = UnlocksT.new(rules, true); again.path = TEST_SAVE; again.load_save()
	_check(again.prefunded.has("ammo:bullet") and again.prefunded.has("item:lens") and again.prefunded.size() == 2, "the grandfathered list survives a v2 save")
	f = FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version":2, "best_wave":10, "bosses":[5, 10], "unlocked":["ammo:bullet"]})); f.close()
	again.load_save()
	_check(again.unlocked.has("ammo:microwave") and again.unlocked.has("ammo:bullet") and again.unlocked.has("item:reinforced_clone"), "existing progress grants the new milestone rewards without deleting old discoveries")
	# corrupt and missing files are survivable
	f = FileAccess.open(TEST_SAVE, FileAccess.WRITE); f.store_string("{not json"); f.close()
	var w = UnlocksT.new(rules, true); w.path = TEST_SAVE; w.persist = true; w.load_save()
	_check(w.best_wave == 0 and w.unlocked.is_empty(), "an unreadable save starts a fresh profile")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	w.load_save(); _check(w.unlocked.is_empty(), "a missing save starts a fresh profile")
	# shop-only ammo (no_start) has a blueprint for the shop swap, but never a starting card
	var start_cards: int = rules.filter(func(r):
		if r.part == "frame": return true
		if r.part != "ammo": return false
		var definition: Dictionary = run.AMMO[run.AMMO.find_custom(func(d): return d.id == r.id)]
		return not definition.has("melee") and not definition.get("no_start", false)
	).size()
	await _design_screen(start_cards)
	run.unlocks.reset(); run.intel.reset()
	print("UNLOCK TESTS: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

## Every unlock has a valid source and ordinary enemy rolls are capped at 1.5%.
func _drop_table_config(rules: Array) -> void:
	var sources: Array = run.ET.keys()
	for b in run.BOSSES.values(): sources.append(String(b.id))
	sources.append("witch")
	sources.append("psychic")
	var covered := {}
	var bosses_with_rewards := {}
	for r in rules:
		var event: bool = r.get("need", {}).has("heist") or r.get("need", {}).has("bank")
		if event:
			_check(not r.has("drops") and int(r.get("science_cost", 0)) == 0, "%s stays an event reward" % r.id)
			continue
		_check(not r.get("drops", []).is_empty() or r.has("boss_reward") or r.has("reach_wave"), "%s:%s has a blueprint source" % [r.part, r.id])
		_check(run.unlock_cost(r.id, r.part) > 0 or r.has("boss_win_wave"), "%s:%s costs Science or is a direct boss unlock" % [r.part, r.id])
		if r.has("boss_reward"):
			_check(sources.has(r.boss_reward), "%s has a real signature boss" % r.id)
			if not r.has("rematch_chance"): bosses_with_rewards[r.boss_reward] = true
		for d in r.get("drops", []):
			_check(sources.has(String(d.from)), "%s drops from a real enemy (%s)" % [r.id, d.from])
			_check(float(d.chance) > 0.0 and float(d.chance) <= 0.015 + 1e-9, "%s from %s is at most 1.5%%" % [r.id, d.from])
			covered[String(d.from)] = true
	for s in ["cop", "k9", "det", "riot", "swat", "swat_shield", "fbi", "police_captain", "ironclad", "viper", "glacia", "vex", "paragon", "surge"]:
		_check(covered.has(s), "%s carries at least one blueprint" % s)
	var pulse: float = run.unlocks.drops_from("cop").filter(func(d): return d.id == "pulse")[0].chance
	var moon: float = run.unlocks.drops_from("police_captain").filter(func(d): return d.id == "moon")[0].chance
	_check(pulse == 0.015 and moon == 0.00003, "common early unlocks sit at 1.5% and the rarest at 0.003%")
	for boss in ["ironclad", "surge", "viper", "glacia", "vex", "paragon", "witch", "psychic"]:
		_check(bosses_with_rewards.has(boss), "%s has a guaranteed signature blueprint" % boss)

## Seeded check: every drop entry rolls at its configured rate, Luck raises it, and min_wave gates hold.
func _drop_rates() -> void:
	run.unlocks.reset(); run.intel.reset(); run.new_run()
	run.unlocks.highest_difficulty = 5
	run.set_difficulty(5)
	var rng := RandomNumberGenerator.new()
	var tested := {}
	for r in run.RULES.unlocks:
		for d in r.get("drops", []):
			var source := String(d.from)
			if tested.has(source): continue
			tested[source] = true
			rng.seed = hash(source)
			var entries: Array = run.unlocks.drops_from(source).filter(func(entry): return entry.pool == 0)
			if entries.is_empty(): continue
			var rarest: float = entries.reduce(func(m, e): return minf(m, e.chance), 1.0)
			var n := clampi(int(30.0 / rarest), 20000, 300000)
			var hits := {}
			for i in n:
				for k in run.blueprint_drops(source, rng, 20): hits[k] = int(hits.get(k, 0)) + 1
			for e in entries:
				var k: String = e.part + ":" + e.id
				var expected: float = e.chance * n
				var got := int(hits.get(k, 0))
				# 5 standard deviations, plus a floor for the rarest entries (0.01% -> ~20 hits)
				var tolerance := 5.0 * sqrt(expected * (1.0 - e.chance)) + 3.0
				_check(absf(got - expected) <= tolerance, "%s from %s rolls at %.4f%% (got %d / expected %.1f)" % [k, source, e.chance * 100.0, got, expected])
	rng.seed = 99
	var base := 0; var lucky := 0
	for i in 40000: base += run.blueprint_drops("cop", rng, 20).filter(func(k): return k == "ammo:pulse").size()
	run.build.items = ["pocket_clover", "pocket_clover", "pocket_clover"]; run.recompute()
	rng.seed = 99
	for i in 40000: lucky += run.blueprint_drops("cop", rng, 20).filter(func(k): return k == "ammo:pulse").size()
	_check(lucky > base * 1.15 and lucky < base * 2.0, "Luck raises blueprint odds with diminishing returns (%d -> %d)" % [base, lucky])
	run.build.items = []; run.recompute()
	rng.seed = 5
	var early := 0
	for i in 50000: early += run.blueprint_drops("det", rng, 2).filter(func(k): return k == "item:lens").size()
	_check(early == 0, "the Focusing Lens never drops from detectives before wave 3")
	var moon: Dictionary = run.unlocks.rule_for("item", "moon").drops.back()
	var original_chance: float = moon.chance
	moon.chance = 1.0
	run.set_difficulty(2)
	_check(not run.blueprint_drops("police_captain", rng, 14).has("item:moon"), "a guaranteed roll cannot bypass the active difficulty gate")
	run.set_difficulty(3)
	_check(not run.blueprint_drops("police_captain", rng, 13).has("item:moon"), "a guaranteed roll cannot bypass the blueprint-wide wave gate")
	_check(run.blueprint_drops("police_captain", rng, 14).has("item:moon") and not run.blueprint_drops("cop", rng, 14).has("item:moon"), "the correct source can drop a blueprint after both gates are met")
	moon.chance = original_chance
	var pool_drop: Dictionary = run.RULES.blueprint_pools["1"].drops[0]
	original_chance = pool_drop.chance
	pool_drop.chance = 1.0
	_check(run.blueprint_drops("cop", rng, 1).all(func(k): return k == "ammo:pulse"), "only Pulse can drop on wave 1")
	_check(run.blueprint_drops("cop", rng, 2).any(func(k): return k not in ["ammo:pulse", "ammo:bullet"]), "wave 2 opens the common pool")
	pool_drop.chance = original_chance
	run.unlocks.collect_blueprint("pulse", "ammo")
	rng.seed = 6
	var carried := 0
	for i in 5000: carried += run.blueprint_drops("cop", rng, 20).filter(func(k): return k == "ammo:pulse").size()
	_check(carried == 0, "a carried blueprint never drops again")
	run.unlocks.reset()

## Real arena flow: a kill drops the blueprint, walking over it carries it, clearing the wave discovers it,
## Science funds it, and only then is it a usable starting part / shop module.
func _drop_lifecycle(rules: Array) -> void:
	var scene = load(MAIN).instantiate(); root.add_child(scene); current_scene = scene
	scene.set_process(false); var a = scene.arena; a.set_process(false)
	run.unlocks.reset(); run.intel.reset(); run.new_run(); run.wave = 1; a.start_wave()
	a.spawn_t = 1000; a.civ_t = 1000; a.crate_t = 1000; a.P.inv = 1000
	var pulse_drop: Dictionary = run.RULES.unlocks.filter(func(r): return r.id == "pulse")[0].drops[0]
	var base_chance: float = pulse_drop.chance
	pulse_drop.chance = 1.0
	var cop = a.make_enemy("cop", a.P.x + 160, a.P.y); a.kill(cop)
	pulse_drop.chance = base_chance
	var bp: Array = a.pickups.filter(func(p): return p.get("blueprint", "") == "pulse")
	_check(bp.size() == 1 and bp[0].part == "ammo", "a cop kill drops the Pulse Blaster blueprint")
	_check(not run.unlocks.is_unlocked("ammo", "pulse"), "the kill itself unlocks nothing")
	a.P.x = bp[0].x; a.P.y = bp[0].y; a._update_play(0.01)
	_check(run.unlocks.is_pending("ammo", "pulse") and not run.unlocks.is_unlocked("ammo", "pulse"), "grabbing the blueprint carries it at risk")
	_check(a.banner_txt.contains("BLUEPRINT") and not a.banner_txt.contains("CLEAR"), "the pickup banner just names the blueprint")
	a.kill(a.make_enemy("cop", a.P.x + 160, a.P.y))
	_check(not a.pickups.any(func(p): return p.get("blueprint", "") == "pulse"), "a carried blueprint never drops a duplicate")
	scene._game_over(false)
	_check(run.unlocks.pending.is_empty() and not run.unlocks.is_unlocked("ammo", "pulse"), "dying before the wave clears loses the blueprint")
	run.new_run(); run.wave = 1; a.start_wave(); a.spawn_t = 1000; a.civ_t = 1000; a.crate_t = 1000; a.P.inv = 1000
	a.drop_blueprint("ammo:pulse", Vector2(a.P.x, a.P.y)); a._update_play(0.01)
	_check(run.unlocks.is_pending("ammo", "pulse"), "a fresh run can grab the blueprint again")
	a.end_wave()
	while a.state == "clear": a._process(1.0 / 30.0)
	_check(run.unlocks.is_unlocked("ammo", "pulse") and run.unlocks.fresh.has("ammo:pulse"), "clearing the wave secures the blueprint")
	_check(not run.part_ready("ammo", "pulse") and not run.set_start("ammo", run.AMMO.find_custom(func(d): return d.id == "pulse")), "a secured blueprint still needs Science")
	var cost: int = run.unlock_cost("pulse", "ammo")
	_check(cost == 5 * int(rules.filter(func(r): return r.id == "pulse")[0].science_cost), "Science development costs five times the previous rate")
	run.intel.collect(cost + 2); var bank: int = run.intel.unspent
	_check(run.invest_unlock("pulse", 1, "ammo") and run.science_invested("pulse", "ammo") == 1 and not run.part_ready("ammo", "pulse"), "partial Science funding keeps the part locked")
	_check(run.invest_unlock("pulse", 99, "ammo") and run.part_ready("ammo", "pulse") and run.intel.unspent == bank - cost, "full funding unlocks it, charging only the cost")
	_check(not run.invest_unlock("pulse", 1, "ammo"), "a funded blueprint takes no more Science")
	_check(run.set_start("ammo", run.AMMO.find_custom(func(d): return d.id == "pulse")), "the funded Pulse Blaster is a starting pick")
	# a module blueprint: discovered via the kill path, listed in the Science menu, funded there
	run.new_run(); run.wave = 5; a.start_wave(); a.spawn_t = 1000; a.civ_t = 1000; a.crate_t = 1000; a.P.inv = 1000
	a.drop_blueprint("boots", Vector2(a.P.x, a.P.y)); a._update_play(0.01)
	a.end_wave()
	while a.state == "clear": a._process(1.0 / 30.0)
	_check(run.unlocks.is_unlocked("item", "boots") and not run.item_available(run.ITEM.boots), "a secured module blueprint stays out of the shop until funded")
	var screen = load("res://ui/intel_screen.gd").new(); root.add_child(screen)
	screen.catalog_filter.select(3); screen.open()
	await process_frame
	_check(screen.catalog_ids()[0] == "boots" or screen.catalog_ids().has("boots"), "the Science menu lists the found blueprint")
	_check(screen._row_text("boots").contains("Science"), "its row shows the Science progress")
	screen._show_info("boots")
	_check(screen.invest_one.visible, "the Science menu offers funding for it")
	run.intel.collect(run.unlock_cost("boots")); screen._show_info("boots"); screen.invest_rest.pressed.emit()
	_check(run.module_unlocked("boots") and run.item_available(run.ITEM.boots), "funding it in the Science menu opens the shop stock")
	screen._show_info("ammo:pulse")
	_check(screen.odds_l.text == "Unlocked", "funded starting parts show as unlocked")
	run.unlocks.collect_blueprint("rifle", "frame"); run.unlocks.bank_pending(); screen._build(); screen._show_info("frame:rifle")
	_check(screen.catalog_ids()[0] == "frame:rifle" and screen.invest_one.visible and screen.odds_l.text.contains("Science"), "starting-part blueprints are funded in the same menu, unfunded first")
	run.intel.collect(run.unlock_cost("rifle", "frame")); screen._invest(2147483647)
	_check(run.part_ready("frame", "rifle"), "the menu's Fund remaining unlocks a starting part")
	screen.queue_free(); scene.queue_free(); await process_frame; await process_frame
	run.unlocks.reset(); run.intel.reset(); run.new_run()

func _drop_budget() -> void:
	var scene = load(MAIN).instantiate(); root.add_child(scene); current_scene = scene
	scene.set_process(false)
	var arena = scene.arena; arena.set_process(false); arena.start_wave()
	var pool: Dictionary = run.RULES.blueprint_pools["1"].drops[0]
	var chance: float = pool.chance; pool.chance = 1.0
	var cop = arena.make_enemy("cop", arena.P.x + 160.0, arena.P.y)
	for w in range(2, 7):
		run.wave = w
		for i in 5:
			arena.drop_kill_blueprints(cop)
			arena.pickups.clear()
	pool.chance = chance
	_check(run.random_blueprint_waves==[2, 6], "an ordinary enemy blueprint fills the chapter budget until the next five-wave chapter")
	var saved: Dictionary = run.run_snapshot()
	_check(run.restore_snapshot(saved) and not run.random_blueprint_slot_open(), "resuming preserves the current chapter's blueprint budget")
	saved.wave = 4; saved.random_blueprint_waves = [2, 3]
	_check(run.restore_snapshot(saved) and not run.random_blueprint_slot_open(), "checkpoints from the old two-drop limit still load and use the new limit")
	run.new_run()
	_check(run.random_blueprint_slot_open(), "starting a new run resets the blueprint budget")
	scene.queue_free(); await process_frame

func _design_screen(start_rules: int) -> void:
	var scene = load(MAIN).instantiate(); root.add_child(scene); current_scene = scene
	scene.arena.set_process(false)
	run.unlocks.reset(); run.intel.reset()
	scene._enter_lab();scene.lab_s.weapon_bench.emit(); await process_frame
	_check(run.build.ammo == 0 and run.build.frame == 0 and run.ammo_id() == "laser" and run.FRAMES[run.build.frame].id == "pistol", "every run starts with a Laser Ray Pistol")
	var locked := _locked_cards(scene.design_s)
	_check(locked == start_rules, "design screen shows every locked starting part (%d)" % locked)
	run.build.items = []; run.recompute()
	_check(not run.item_available(run.ITEM.lens), "Focusing Lens isn't sold before it's unlocked")
	_check(not run.set_start("ammo", 1) and run.build.ammo == 0, "a locked starting ammo can't be picked")
	(scene.design_s.ammo_box.get_child(1) as Button).pressed.emit()
	_check(run.build.ammo == 0, "pressing a locked card changes nothing")
	_check((scene.design_s.ammo_box.get_child(1) as Button).tooltip_text.begins_with("Blueprint drops from"), "locked cards say which enemies drop them")
	# secure and fund Bullets + Blunderbuss through the real flow, then they're selectable
	for pi in [["ammo", "bullet"], ["frame", "blunder"]]: run.unlocks.collect_blueprint(pi[1], pi[0])
	run.unlocks.bank_pending()
	scene.design_s.refresh(); await process_frame
	_check(_locked_cards(scene.design_s) == start_rules, "discovered but unfunded parts stay locked")
	_check((scene.design_s.ammo_box.get_child(1) as Button).tooltip_text.contains("Science"), "the locked card says how much Science it needs")
	run.intel.collect(50)
	for pi in [["ammo", "bullet"], ["frame", "blunder"]]: run.invest_unlock(pi[1], 99, pi[0])
	scene._game_over(false)
	_check(scene.over_text.text.contains("Bullets") and scene.over_text.text.contains("Blunderbuss"), "game over lists blueprints secured this run")
	scene._enter_lab();scene.lab_s.weapon_bench.emit(); await process_frame
	_check(run.ammo_id() == "laser" and run.build.frame == 0, "unlocks don't change the default start")
	_check(_locked_cards(scene.design_s) == start_rules - 2, "funded blueprints unlock two alternative starting parts")
	# shop-only ammo: the depot's ammo swap also waits for the blueprint
	var mirror: Dictionary = run.PARTS.filter(func(it): return it.swap == "ammo" and run.AMMO[int(it.idx)].id == "mirror")[0]
	_check(not run.part_available(mirror), "Mirror Shards aren't sold as a swap before their blueprint is funded")
	run.unlocks.collect_blueprint("mirror", "ammo"); run.unlocks.bank_pending(); run.intel.collect(run.unlock_cost("mirror", "ammo")); run.invest_unlock("mirror", 99, "ammo")
	_check(run.part_available(mirror), "a funded Mirror Shards blueprint opens the ammo swap")
	var bullet_card: Button = scene.design_s.ammo_box.get_child(1)
	_check(not bullet_card.disabled, "unlocked card is selectable")
	bullet_card.pressed.emit()
	(scene.design_s.frame_box.get_child(1) as Button).pressed.emit()
	_check(run.ammo_id() == "bullet" and run.FRAMES[run.build.frame].id == "blunder", "unlocked parts can be picked as the starting loadout")
	_check(run.build.start.ammo == 1 and run.build.start.frame == 1 and not run.build.swapped.ammo, "starting parts are recorded as the run's start")
	_check(scene.design_s.name_edit.text == "The Diabolical Slug Blunderbuss", "auto name follows the picked parts")
	scene.design_s._on_begin()
	_check(scene.state == "difficulty" and run.build.name == "The Diabolical Slug Blunderbuss", "begin keeps the name and moves on")
	run.new_run()
	_check(run.ammo_id() == "laser" and run.build.frame == 0, "the next run starts with a Laser Ray Pistol again")
	scene.queue_free(); await process_frame; await process_frame

func _locked_cards(ds) -> int:
	var n := 0
	for box in [ds.ammo_box, ds.frame_box]:
		for c in box.get_children():
			if c.is_queued_for_deletion(): continue
			if c.has_meta("locked") and c.disabled: n += 1
	return n
