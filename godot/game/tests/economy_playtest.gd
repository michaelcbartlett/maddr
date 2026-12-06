extends SceneTree
## Seeded, accelerated real-combat reporter. No HP, scrap, damage or invulnerability grants.
## Godot --headless --path godot --script res://game/tests/economy_playtest.gd
## Optional -- --seeds 77,178,902 --profiles offense,defense,economy --waves 20 --tag economy-combat
## Fixed 0.15s target acquisition and 0.08s tracking lag are bot settings, not human calibration.
const View = preload("res://enemies/enemy_view.gd")
const DT := 1.0 / 30.0
const ACTIONS := ["move_right", "move_left", "move_up", "move_down", "fire", "fire_off", "dash", "shove", "consume", "boss_action", "detonate"]
var run: Node
var scene: Node
var arena: Node
var target = null
var prioritize_boss := OS.get_cmdline_user_args().has("--prioritize-boss")
var acquire := 0.0
var acquisition_total := 0.0
var switches := 0
var movement := Vector2.ZERO
var decision_t := 0.0
var dodge_t := 0.0
var ability_t := 0.0
var bot_time := 0.0
var rows: Array = []
var trials: Array = []
var output_dir := ""
var tag := "economy-combat"

func _initialize() -> void: call_deferred("_run")

func arg(name: String, fallback: String) -> String:
	var args := OS.get_cmdline_user_args(); var index := args.find(name)
	return args[index + 1] if index >= 0 and index + 1 < args.size() else fallback

func release() -> void:
	for action in ACTIONS: Input.action_release(action)

func _run() -> void:
	run = root.get_node("Run")
	run.save_slots = preload("res://game/save_slots.gd").new(true)
	scene = load("res://game/main.tscn").instantiate(); root.add_child(scene); current_scene = scene
	scene.set_process(false); arena = scene.arena; arena.set_process(false)
	scene.character_studio = true; arena.character_studio = true; arena.studio_waves = true
	arena.studio_outdoors = true; arena.arena_run = true; arena.campaign_entry = false; arena._studio_allow = true
	root.get_node("Controls").aim_src = "pad"
	output_dir = ProjectSettings.globalize_path("res://../.local/shop-overhaul")
	DirAccess.make_dir_recursive_absolute(output_dir); tag = arg("--tag", "economy-combat")
	var seeds := arg("--seeds", "77,178,902").split(",")
	var profiles := arg("--profiles", "offense,defense,economy").split(",")
	for profile in profiles:
		for sd in seeds:
			var result: Dictionary = await trial(int(sd), profile, int(arg("--waves", "20")))
			trials.append(result); write_report()
			print("ECONOMY RUN ", JSON.stringify(result))
	release(); scene.free(); print("ECONOMY PLAYTEST COMPLETE: ", trials.size(), " runs, ", rows.size(), " wave samples")
	quit()

func trial(sd: int, profile: String, last_wave: int) -> Dictionary:
	release(); seed(sd); arena._cop_variant_rng.seed = sd + 9000
	run.unlocks.reset(); run.intel.reset(); prepare_trial_profile(); run.new_run(); run.set_difficulty(1)
	run.site_layout_seed = 1 + posmod(sd - 1, run.SITE_LAYOUT_SEED_MAX)
	var start_row := rows.size(); var shopping_total := 0; var rolling_total := 0; var purchased := 0
	var outcome := "wave_limit"; var cleared := 0
	for wave in range(1, last_wave + 1):
		target = null; acquire = 0.0; acquisition_total = 0.0; switches = 0; decision_t = 0.0; dodge_t = 0.0; ability_t = 0.0; bot_time = 0.0
		scene._start_wave()
		var income_start: int = run.total_scrap; var fractional_start: float = run.scrap_f
		var kill_start: int = run.kills; var elapsed := 0.0; var taken := 0.0
		var peak := 0; var seized := 0.0; var clear_income := 0; var collected := 0
		var cash_collected := 0; var crates_collected := 0; var spent_before: int = run.scrap
		var max_hp: float = run.D.maxHp
		while arena.state == "play" and elapsed < wave_time_limit():
			bot_step(profile)
			var hp: float = arena.P.hp
			var before_pickups: Array = arena.pickups.duplicate()
			var before_crates: Array = arena.crates.duplicate()
			var ground_before := ground_value() if arena.wave_t <= DT + 0.00001 else 0.0
			arena._process(DT); sample_playtest_frame(); elapsed += DT; bot_time += DT
			taken += maxf(0.0, hp - float(arena.P.hp))
			for pickup in before_pickups:
				if not pickup.has("intel") and not pickup.has("blueprint") and pickup.v <= 0:
					collected += 1
					if pickup.has("cash"): cash_collected += 1
			for crate in before_crates:
				if crate.get("got", false): crates_collected += 1
			peak = maxi(peak, arena.live_foes().size())
			if arena.state == "clear": seized = ground_before * (1.0 - run.leftover_rate())
			if int(elapsed / DT) % 90 == 0: await process_frame
		var income_before_clear: int = run.total_scrap
		var play_earned_exact: float = income_before_clear - income_start + float(run.scrap_f) - fractional_start
		var alive: bool = arena.P.hp > 0.0
		var finished: bool = arena.state == "clear"
		var hp_end: float = arena.P.hp
		var unclaimed := 0.0 if finished else ground_value()
		release()
		while arena.state == "clear":
			arena._process(DT)
			if int(arena.clear_t / DT) % 15 == 0: await process_frame
		clear_income = run.total_scrap - income_before_clear
		var earned: int = run.total_scrap - income_start
		var earned_exact: float = earned + float(run.scrap_f) - fractional_start
		var shopping := {"purchases": [], "spent": 0, "reroll_spent": 0, "rerolls": 0, "free_rerolls": 0, "locked": ""}
		if finished:
			cleared += 1
			if wave < last_wave: shopping = shop(profile, wave)
		shopping_total += int(shopping.spent); rolling_total += int(shopping.reroll_spent); purchased += shopping.purchases.size()
		var row := {"seed": sd, "profile": profile, "wave": wave, "seconds": snappedf(elapsed, 0.01), "completed": finished,
			"alive": alive, "hp_end": snappedf(hp_end, 0.1), "max_hp": max_hp, "damage_taken": snappedf(taken, 0.1),
			"kills": run.kills - kill_start, "peak_enemies": peak, "earned": earned, "earned_exact": snappedf(earned_exact, 0.01),
			"play_earned": income_before_clear - income_start, "wave_end_earned": clear_income, "seized_value": snappedf(seized, 0.01),
			"unclaimed_on_death": snappedf(unclaimed, 0.01), "play_earned_exact": snappedf(play_earned_exact, 0.01), "collection_fraction": snappedf(clampf(play_earned_exact / maxf(0.01, earned_exact + seized + unclaimed), 0.0, 1.0), 0.001),
			"pickups_collected": collected, "cash_collected": cash_collected, "crates_collected": crates_collected,
			"bank_before_wave": spent_before, "bank_after_shop": run.scrap, "shop": shopping, "build": run.build.items.duplicate(),
			"dps_after_shop": snappedf(run.main_gun_dps(), 0.1), "aim_switches": switches, "aim_wait": snappedf(acquisition_total, 0.1)}
		rows.append(row)
		print("ECONOMY WAVE %s seed%d w%d clear=%s earned=%d buys=%d reroll=%d bank=%d hp=%.1f/%d" % [profile, sd, wave, finished, earned, shopping.purchases.size(), shopping.reroll_spent, run.scrap, hp_end, max_hp])
		write_report()
		await process_frame
		if not alive: outcome = "death"; break
		if not finished: outcome = "boss_timeout"; break
		if wave == 20: outcome = "completed"
	return {"seed": sd, "profile": profile, "waves_cleared": cleared, "outcome": outcome, "total_earned": run.total_scrap,
		"purchase_spend": shopping_total, "reroll_spend": rolling_total, "purchases": purchased, "ending_scrap": run.scrap,
		"wave_samples": rows.size() - start_row, "build": run.build.items.duplicate()}

## Optional experiment profile, prepared before the next run starts.
func prepare_trial_profile() -> void: pass

## Called after each explicitly simulated combat frame; observers must not change gameplay.
func sample_playtest_frame() -> void: pass

func wave_time_limit() -> float: return float(arena.wave_dur) + 120.0

func ground_value() -> float:
	var value := 0.0
	for pickup in arena.pickups:
		if not pickup.has("intel") and not pickup.has("blueprint"): value += run.scrap_value(float(pickup.v))
	for crate in arena.crates: value += run.scrap_value(float(crate.v))
	return value

func bot_step(profile: String) -> void:
	var pos := Vector2(arena.P.x, arena.P.y)
	var foes: Array = arena.live_foes()
	decision_t -= DT; dodge_t -= DT; ability_t -= DT
	if decision_t <= 0.0:
		decision_t = movement_decision_interval()
		movement = choose_move(pos, foes, profile)
	for pair in [["move_right", movement.x], ["move_left", -movement.x], ["move_down", movement.y], ["move_up", -movement.y]]:
		Input.action_release(pair[0])
		if pair[1] > 0.05: Input.action_press(pair[0], pair[1])
	var threat_distance := INF
	for foe in foes: threat_distance = minf(threat_distance, pos.distance_to(Vector2(foe.x, foe.y)))
	var boss = arena.boss
	if prioritize_boss and is_instance_valid(boss) and boss != target and boss.targetable() and pos.distance_to(Vector2(boss.x, boss.y)) <= float(run.D.range) + 30.0 and visible_target(boss):
		target = boss; acquire = 0.15; switches += 1
	if not is_instance_valid(target) or target.dead or pos.distance_to(Vector2(target.x, target.y)) > float(run.D.range) + 30.0 or not visible_target(target):
		target = null
		var nearest := float(run.D.range) + 30.0
		for foe in foes:
			var distance := pos.distance_to(Vector2(foe.x, foe.y))
			if distance < nearest and visible_target(foe): target = foe; nearest = distance
		if target != null:
			acquire = 0.15; switches += 1
	Input.action_release("fire")
	if is_instance_valid(target) and not target.dead:
		var shape: Dictionary = View.hurt_shape(target)
		var desired: float = ((shape.high + shape.low) * 0.5 - arena.villain.muzzle_global(0)).angle()
		arena.P.aim = lerp_angle(arena.P.aim, desired, 1.0 - exp(-DT / 0.08))
		acquire = maxf(0.0, acquire - DT)
		if acquire <= 0.0: Input.action_press("fire")
		else: acquisition_total += DT
	var defense_ready := defensive_decision_ready()
	if defense_ready and threat_distance < 100.0 and dodge_t <= 0.0 and arena.dash.cd <= 0.01:
		arena.dash.press(); dodge_t = 0.25
	elif defense_ready and threat_distance < 110.0 and arena.shove.cd <= 0.01 and not arena.dash.active(): arena.shove.press()
	if defense_ready and ability_t <= 0.0:
		ability_t = 0.3
		for slot in ["x", "y"]:
			var id: String = run.ability_slot(slot)
			if id != "" and id != "disguise" and not id in ["teleport", "zigzag", "iron_slam", "reload"] and threat_distance < 280.0: arena.use_ability_slot(slot)
	if defense_ready and not arena.mines.is_empty() and threat_distance < 220.0: arena.detonate()

func movement_decision_interval() -> float: return 0.13
func defensive_decision_ready() -> bool: return true

func visible_target(foe) -> bool:
	var origin: Vector2 = arena.villain.muzzle_global(0)
	var shape: Dictionary = View.hurt_shape(foe)
	var delta: Vector2 = (shape.high + shape.low) * 0.5 - origin
	var direction := delta.normalized()
	return arena.ray_len(origin.x, origin.y, direction.x, direction.y, delta.length()) >= delta.length() - 1.0

func choose_move(pos: Vector2, foes: Array, profile: String) -> Vector2:
	var goal := Vector2(arena.AW, arena.AH) * 0.5
	var nearest := INF
	for pickup in arena.pickups + arena.crates:
		if pickup.get("collected", false): continue
		var point := Vector2(pickup.x, pickup.y)
		var distance := pos.distance_to(point)
		var score := distance - 45.0 if pickup.get("v", 0.0) >= 4.0 else distance
		if score < nearest and arena.nav.clear_segment(pos, point, float(arena.P.r)):
			goal = point; nearest = score
	if nearest == INF and is_instance_valid(target) and not target.dead:
		var enemy_pos := Vector2(target.x, target.y)
		if pos.distance_to(enemy_pos) > float(run.D.range) * 0.8: goal = enemy_pos
	var best := Vector2.ZERO; var best_score := -INF
	for index in 17:
		var direction := Vector2.ZERO if index == 16 else Vector2.from_angle(TAU * index / 16.0)
		var future: Vector2 = pos + direction * float(run.D.speed) * 0.45
		if future.x < 40.0 or future.y < 40.0 or future.x > arena.AW - 40.0 or future.y > arena.AH - 40.0: continue
		if not arena.nav.clear_segment(pos, future, float(arena.P.r)): continue
		var score: float = -future.distance_to(goal) * (0.016 if profile == "economy" else 0.013)
		for foe in foes:
			var point := Vector2(foe.x, foe.y)
			if point.distance_to(pos) > 420.0: continue
			var predict: Vector2 = point + (pos - point).normalized() * minf(float(foe.spd) * 0.22, point.distance_to(pos))
			var distance := maxf(1.0, future.distance_to(predict) - float(foe.r))
			if distance < 185.0: score -= pow((185.0 - distance) / 45.0, 2.0)
			if distance < 45.0: score -= 50.0
		for bullet in arena.ebul:
			var future_bullet := Vector2(bullet.x + bullet.vx * 0.2, bullet.y + bullet.vy * 0.2)
			var distance := future.distance_to(future_bullet)
			if distance < 80.0: score -= (80.0 - distance) * 0.15
		# Avoid indecisive direction changes while loot is near the current path.
		score += direction.dot(movement) * 0.6
		if score > best_score: best_score = score; best = direction
	return best

func item_value(it: Dictionary, profile: String, wave: int) -> float:
	if it.has("swap"): return maxf(0.0, run.part_dps_change(it)) * 0.8
	var add: Dictionary = it.get("add", {})
	var offense := float(add.get("dmg", 0)) / maxf(8.0, float(run.S.dmg))
	offense += float(add.get("dmgPct", 0)) / maxf(0.3, 1.0 + float(run.S.dmgPct))
	offense += float(add.get("atkSpd", 0)) / (1.0 + float(run.S.atkSpd))
	offense += float(add.get("crit", 0)) / (1.0 + float(run.S.crit))
	offense += float(add.get("shots", 0)) / maxf(1.0, run.D.shots) * 0.8
	offense += float(add.get("chain", 0)) * 0.18 + float(add.get("burn", 0)) * 0.035 + float(add.get("poison", 0)) * 0.08
	offense += float(add.get("bleed", 0)) * 0.10 + float(add.get("freeze", 0)) * 0.5 + float(add.get("explode", 0)) * 2.0
	offense += float(add.get("orbs", 0)) * 0.25 + float(add.get("moon", 0)) * 0.8 + float(add.get("sustain", 0)) * 0.15
	offense += float(add.get("widthPct", 0)) * 0.06 + float(add.get("rangeAdd", 0)) / 1500.0
	var defense := float(add.get("maxHp", 0)) / maxf(30.0, float(run.D.maxHp))
	defense += float(add.get("regen", 0)) * 5.0 / maxf(30.0, float(run.D.maxHp))
	defense += float(add.get("armor", 0)) / (15.0 + maxf(0.0, float(run.S.armor)))
	defense += float(add.get("speedPct", 0)) * 0.8 + float(add.get("hitProtection", 0)) * 0.25
	defense += float(add.get("lifesuck", 0)) * 6.0
	var economy := float(add.get("scrapPct", 0)) + float(add.get("dropPct", 0)) / 0.65 * 0.6
	economy += float(add.get("pickupPct", 0)) * 0.18
	if it.has("gun") or it.id == "offhand": offense += 0.5
	if it.id == "bionic_arm": offense += 0.08
	if it.has("arm"): defense += 0.2; offense += 0.12
	if it.id in run.CAPACITORS: offense += 0.12 if it.id == "strong_capacitor" else 0.03
	if it.id in run.POWER_ITEMS: offense += 0.22 if it.id == "kinetic_power" else 0.10
	if it.id == "kit_grenade": offense += 0.3
	if it.id == "kit_tesla_coil": offense += 0.18
	if it.id == "kit_disguise": defense += 0.03
	if it.has("shop_rerolls"): economy += 0.25 * float(it.shop_rerolls)
	if it.id == "ebola": offense += 0.2
	var weights := Vector3(1.3, 0.65, 0.55)
	if profile == "defense": weights = Vector3(0.85, 1.4, 0.5)
	if profile == "economy": weights = Vector3(0.85, 0.7, 2.2)
	return maxf(0.0, offense * weights.x + defense * weights.y + economy * weights.z * maxf(0.1, (21.0 - wave) / 20.0))

func effective_reroll() -> int:
	return int(run.current_reroll_cost()) if run.has_method("current_reroll_cost") else int(run.reroll_cost)

func shop(profile: String, wave: int) -> Dictionary:
	var result := {"purchases": [], "spent": 0, "reroll_spent": 0, "rerolls": 0, "free_rerolls": 0, "locked": ""}
	var decisions := 0
	while decisions < 16:
		decisions += 1
		var best := -1; var best_score := 0.0025
		for i in run.offers.size():
			var offer: Dictionary = run.offers[i]
			if offer.sold or not run.item_available(offer.it): continue
			var price: int = offer.price - (run.part_trade_in(offer.it.swap) if offer.it.has("swap") else 0)
			if price > run.scrap: continue
			var value := item_value(offer.it, profile, wave) / maxf(1.0, price)
			if value > best_score: best_score = value; best = i
		if best >= 0:
			var offer: Dictionary = run.offers[best]
			var id: String = offer.it.id; var before: int = run.scrap
			if run.buy(best):
				result.spent += before - run.scrap; result.purchases.append({"id": id, "cost": before - run.scrap})
				continue
		var fee := effective_reroll()
		var allow: bool = fee == 0 or (result.rerolls < 2 and fee <= maxi(2, floori(run.scrap * 0.15)) and run.scrap >= 10 + fee)
		if not allow: break
		var before: int = run.scrap
		if not run.reroll(): break
		result.rerolls += 1; result.reroll_spent += before - run.scrap
		if before == run.scrap: result.free_rerolls += 1
	# Save one attractive unaffordable purchase; its real quote survives to the next shop.
	var wish := -1; var wish_score := 0.007
	for i in run.offers.size():
		var offer: Dictionary = run.offers[i]
		if offer.sold or not run.item_available(offer.it) or offer.price <= run.scrap: continue
		var score := item_value(offer.it, profile, wave) / maxf(1.0, offer.price)
		if score > wish_score: wish_score = score; wish = i
	for i in run.offers.size():
		if run.offers[i].get("locked", false) and i != wish: run.toggle_offer_lock(i)
	if wish >= 0:
		if not run.offers[wish].get("locked", false): run.toggle_offer_lock(wish)
		result.locked = run.offers[wish].it.id
	return result

func write_report() -> void:
	var report := {"loaded_catalog_count": run.ITEMS.size(), "loaded_catalog_hash": JSON.stringify(run.ITEMS).sha256_text(), "economy_rules": run.RULES.economy, "shop_rules": run.RULES.shop, "assumptions": {"dt": DT, "difficulty": 1, "arena": "Current rainy street waves1-5/11-20 and bank6-10; real current roster and boss gates",
		"profile": "Fresh unlock and Intel state per run; starter laser/pistol; real shop purchases; no grants, healing overrides or invulnerability",
		"aim": "Fixed0.15s target acquisition; follow lag0.08s; actual enemy hurt-capsule center and normal weapon firing. Bot parameters, not human calibration or a Fitts model",
		"movement": "16 collision-checked candidate headings, predicted near-threat avoidance, deliberate pickup/crate collection; reaction0.13s; normal dash/shove/ability cooldowns",
		"shopping": "Offense/defense/economy value-per-cost heuristics; up to2 paid refreshes when affordable; free rerolls used; one unaffordable wish locked; no recycling",
		"limitations": "Small deterministic bot sample, not human win rates. Exact tracking after acquisition, no aim error; heuristics do not solve boss mechanics. Initial seeds paired; later RNG diverges with actions",
		"income": "Actual Run.gain_scrap totals include every available source. Wave-end seizure valued using actual ground loot and build payout multipliers; collection_fraction is value collected during combat/generated value",
		"reroll_policy": "Uses current_reroll_cost/free tokens when available; no policy override"}, "runs": trials, "waves": rows}
	var file := FileAccess.open(output_dir.path_join(tag + ".json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "  ")); file.close()
	file = FileAccess.open(output_dir.path_join(tag + ".csv"), FileAccess.WRITE)
	file.store_csv_line(PackedStringArray(["profile", "seed", "wave", "completed", "alive", "seconds", "kills", "earned", "play_earned", "wave_end_earned", "seized_value", "collection_fraction", "purchase_spend", "reroll_spend", "purchases", "ending_scrap", "hp_end", "max_hp", "damage_taken", "aim_wait"]))
	for row in rows:
		file.store_csv_line(PackedStringArray([row.profile, str(row.seed), str(row.wave), str(row.completed), str(row.alive), str(row.seconds), str(row.kills), str(row.earned), str(row.play_earned), str(row.wave_end_earned), str(row.seized_value), str(row.collection_fraction), str(row.shop.spent), str(row.shop.reroll_spent), str(row.shop.purchases.size()), str(row.bank_after_shop), str(row.hp_end), str(row.max_hp), str(row.damage_taken), str(row.aim_wait)]))
	file.close()
