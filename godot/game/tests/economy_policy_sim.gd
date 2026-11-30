extends SceneTree
## Seeded shopping-budget experiment, not a combat or win-rate test.
## Run with --samples 250 [--income-file absolute.json]. Income file accepts {waves:[20 budgets],source:"..."}.
## Reports are written beside the project in .local/shop-overhaul/economy-policy.{json,csv}.
const POLICIES := ["prudent", "aggressive", "saver"]
const PROFILES := {"low": 0.65, "base": 1.0, "high": 1.35}
const SEED_BASE := 291126
var run: Node
var samples := 250
var wave_budgets: Array = []
var income_source := "Illustrative exogenous budget: 36 + 4*(wave-1) scrap per cleared wave, before seeded +/-15% variation. Not a combat observation."
var income_calibration: Dictionary = {}
var output_dir: String
var problems: Array = []

func _initialize() -> void: call_deferred("_run")

func _run() -> void:
	run = root.get_node("Run")
	if not run.has_method("current_reroll_cost"):
		push_error("Economy simulation requires Run.current_reroll_cost()"); quit(1); return
	var args := OS.get_cmdline_user_args()
	for w in range(1, 21): wave_budgets.append(36 + 4 * (w - 1))
	for index in args.size():
		if args[index] == "--samples" and index + 1 < args.size(): samples = maxi(1, int(args[index + 1]))
		if args[index] == "--income-file" and index + 1 < args.size():
			var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(args[index + 1]))
			if data is Dictionary and data.get("waves") is Array and data.waves.size() == 20:
				wave_budgets = data.waves; income_source = String(data.get("source", "User supplied exogenous income profile"))
				income_calibration = data.get("calibration", {})
			else: push_error("Income file must contain a waves array of 20 nonnegative budgets"); quit(1); return
	for budget in wave_budgets:
		if typeof(budget) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(budget)) or float(budget) < 0:
			push_error("Income budgets must be finite and nonnegative"); quit(1); return
	output_dir = ProjectSettings.globalize_path("res://../.local/shop-overhaul")
	DirAccess.make_dir_recursive_absolute(output_dir)
	var balance_snapshot := {"shop": run.RULES.shop.duplicate(true), "item_count": run.ITEMS.size(), "items_sha256": JSON.stringify(run.ITEMS).sha256_text(), "parts": run.RULES.parts.duplicate(true)}
	var scenarios: Array = []
	var csv := "discount,profile,policy,wave,visits,mean_income,mean_purchases,mean_item_spend,mean_reroll_spend,mean_paid_rerolls,mean_free_rerolls,mean_free_restocks,mean_cash_carried,common_buys,rare_buys,epic_buys,legendary_buys\n"
	var original_discount: Variant = run.RULES.shop.get("purchase_reroll_discount", true)
	for discount in [false, true]:
		run.RULES.shop.purchase_reroll_discount = discount
		for profile in PROFILES:
			for policy in POLICIES:
				var scenario := _scenario(profile, policy, discount)
				scenarios.append(scenario)
				for row in scenario.by_wave:
					csv += "%s,%s,%s,%d,%d,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%d,%d,%d,%d\n" % [str(discount), profile, policy, row.wave, row.visits, row.income / float(samples), row.purchases / float(samples), row.item_spend / float(samples), row.reroll_spend / float(samples), row.paid_rerolls / float(samples), row.free_rerolls / float(samples), row.free_restocks / float(samples), row.cash_carried / float(samples), row.rarity[1], row.rarity[2], row.rarity[3], row.rarity[4]]
				print("ECONOMY discount=%s %s/%s: buys=%.2f item_spend=%.1f reroll_spend=%.1f cash=%.1f" % [str(discount), profile, policy, scenario.mean.purchases, scenario.mean.item_spend, scenario.mean.reroll_spend, scenario.mean.final_cash])
				await process_frame
	run.RULES.shop.purchase_reroll_discount = original_discount
	var earnings_by_profile := {}
	for scenario in scenarios:
		if earnings_by_profile.has(scenario.profile) and earnings_by_profile[scenario.profile] != scenario.mean.income:
			problems.append("policy comparisons received different incoming scrap: " + String(scenario.profile))
		earnings_by_profile[scenario.profile] = scenario.mean.income
	var report := {
		"seed_base": SEED_BASE, "samples_per_scenario": samples, "scenarios": scenarios,
		"balance_config": balance_snapshot,
		"income_source": income_source, "base_wave_budgets": wave_budgets, "profile_multipliers": PROFILES,
		"income_calibration": income_calibration,
		"assumptions": [
			"Synthetic all-wave-cleared shopping experiment: 20 income waves, 19 shops, no shop after terminal wave 20.",
			"Income budgets are injected as earned scrap and are held equal across policies and discount modes. They are not combat measurements.",
			"Combat survival, weapon performance, loot collection and income modifiers from purchases are not simulated. No win-rate conclusion follows.",
			"Each run starts Laser/Ray Pistol with fresh milestone progress, no Intel, no collected physical blueprints. Wave and boss milestones are awarded on schedule.",
			"Income noise uses a private RNG shared across policy comparisons. Shop RNG is independently reseeded per run/wave. Policy decisions use no RNG.",
			"A deterministic, approximate stat-utility heuristic ranks offers; utility scores are policy preferences, not measured damage or balance values.",
			"Policies use real shop opening, availability, buy, discounted/free reroll, auto-restock and lock methods. No selling. Item spend records net part trade-ins.",
			"Discount false retains all other new mechanics, including Insider Hotline; it isolates the purchase discount rather than recreating the old entire shop."
		],
		"policies": {
			"prudent": "Buy useful value-ranked offers, at most 5 per shop, keep 10% of current income, at most 2 rerolls within 16% of current income, lock one reachable desired offer.",
			"aggressive": "Require higher utility, at most 5 purchases, seek alternatives with up to 6 rerolls within 45% of current income; no locks.",
			"saver": "Keep a 38-base-scrap reserve, buy at most 2 useful offers, use only free rerolls (at most 2), lock one desired offer."
		},
		"conservation_failures": problems
	}
	var json_file := FileAccess.open(output_dir.path_join("economy-policy.json"), FileAccess.WRITE)
	json_file.store_string(JSON.stringify(report, "  ")); json_file.close()
	var csv_file := FileAccess.open(output_dir.path_join("economy-policy.csv"), FileAccess.WRITE)
	csv_file.store_string(csv); csv_file.close()
	print("ECONOMY POLICY SIM: %d runs, %d wave budgets, %d conservation failures" % [samples * scenarios.size(), samples * scenarios.size() * 20, problems.size()])
	quit(0 if problems.is_empty() else 1)

func _empty_row(wave: int) -> Dictionary:
	return {"wave": wave, "visits": 0, "income": 0, "purchases": 0, "item_spend": 0, "reroll_spend": 0, "paid_rerolls": 0, "free_rerolls": 0, "free_restocks": 0, "cash_carried": 0, "locks": 0, "rarity": [0, 0, 0, 0, 0]}

func _scenario(profile: String, policy: String, discount: bool) -> Dictionary:
	var by_wave: Array = []
	for wave in range(1, 21): by_wave.append(_empty_row(wave))
	var results: Array = []
	var sum := {"income": 0, "purchases": 0, "item_spend": 0, "reroll_spend": 0, "paid_rerolls": 0, "free_rerolls": 0, "free_restocks": 0, "final_cash": 0, "mean_shop_cash_carried": 0.0, "locks": 0, "voucher_runs": 0, "rarity": [0, 0, 0, 0, 0]}
	for trial in samples:
		run.unlocks.reset(); run.intel.reset(); seed(SEED_BASE + trial); run.new_run()
		var income_rng := RandomNumberGenerator.new(); income_rng.seed = SEED_BASE + trial * 173
		var result := {"income": 0, "purchases": 0, "item_spend": 0, "reroll_spend": 0, "paid_rerolls": 0, "free_rerolls": 0, "free_restocks": 0, "final_cash": 0, "mean_shop_cash_carried": 0.0, "locks": 0, "voucher_runs": 0, "rarity": [0, 0, 0, 0, 0]}
		for wave in range(1, 21):
			run.note_wave_reached(wave)
			if run.BOSSES.has(wave): run.note_boss_defeated(wave)
			var income := maxi(0, roundi(float(wave_budgets[wave - 1]) * float(PROFILES[profile]) * income_rng.randf_range(0.85, 1.15)))
			run.scrap += income; run.total_scrap += income; result.income += income
			var row: Dictionary = by_wave[wave - 1]; row.visits += 1; row.income += income
			if wave < 20:
				seed(SEED_BASE + trial * 1009 + wave * 7919)
				run.open_shop_for_next_wave()
				var purchases := _shop(policy, wave, income)
				for field in ["purchases", "item_spend", "reroll_spend", "paid_rerolls", "free_rerolls", "free_restocks", "locks"]:
					row[field] += purchases[field]; result[field] += purchases[field]
				for tier in range(1, 5): row.rarity[tier] += purchases.rarity[tier]; result.rarity[tier] += purchases.rarity[tier]
				result.mean_shop_cash_carried += run.scrap / 19.0
			row.cash_carried += run.scrap
			if run.scrap < 0: problems.append("negative scrap %s/%s/%s trial %d wave %d" % [str(discount), profile, policy, trial, wave])
		result.final_cash = run.scrap; result.voucher_runs = 1 if run.CNT.get("reroll_voucher", 0) > 0 else 0
		if result.income != result.item_spend + result.reroll_spend + result.final_cash:
			problems.append("cash mismatch %s/%s/%s trial %d" % [str(discount), profile, policy, trial])
		for field in sum:
			if field == "rarity":
				for tier in range(1, 5): sum.rarity[tier] += result.rarity[tier]
			else: sum[field] += result[field]
		results.append(result)
	var mean := {}
	for field in sum:
		if field != "rarity": mean[field] = float(sum[field]) / samples
	var rarity_mix := {}
	for tier in range(1, 5): rarity_mix[run.RULES.shop.tier_names[tier]] = float(sum.rarity[tier]) / maxi(1, int(sum.purchases))
	mean.reroll_share_of_income = float(sum.reroll_spend) / maxi(1, int(sum.income))
	mean.purchase_share_of_income = float(sum.item_spend) / maxi(1, int(sum.income))
	var quantiles := {}
	for field in ["purchases", "item_spend", "reroll_spend", "final_cash"]:
		var values: Array = results.map(func(result): return result[field]); values.sort()
		quantiles[field] = {"p10": values[floori((samples - 1) * 0.1)], "median": values[floori((samples - 1) * 0.5)], "p90": values[floori((samples - 1) * 0.9)]}
	return {"discount": discount, "profile": profile, "policy": policy, "mean": mean, "quantiles": quantiles, "purchased_rarity_mix": rarity_mix, "purchased_rarity_counts": sum.rarity, "by_wave": by_wave}

func _shop(policy: String, wave: int, income: int) -> Dictionary:
	var result := {"purchases": 0, "item_spend": 0, "reroll_spend": 0, "paid_rerolls": 0, "free_rerolls": 0, "free_restocks": 0, "locks": 0, "rarity": [0, 0, 0, 0, 0]}
	var roll_limit := 6 if policy == "aggressive" else 2
	var buy_limit := 2 if policy == "saver" else 5
	var minimum_utility := 1.1 if policy in ["saver", "aggressive"] else 0.7
	var reserve: int = run.wave_price(38) if policy == "saver" else (floori(income * 0.1) if policy == "prudent" else 0)
	var roll_budget := floori(income * (0.45 if policy == "aggressive" else 0.16))
	for action in 32:
		var best := -1; var best_value := 0.0
		if result.purchases < buy_limit:
			for index in run.offers.size():
				var offer: Dictionary = run.offers[index]
				if offer.sold or not run.item_available(offer.it): continue
				var cost: int = offer.price - (run.part_trade_in(offer.it.swap) if offer.it.has("swap") else 0)
				if cost > run.scrap - reserve: continue
				var utility := _utility(offer.it, wave)
				var value: float = utility / maxi(1, cost)
				if utility >= minimum_utility and value > best_value: best = index; best_value = value
		if best >= 0:
			var offer: Dictionary = run.offers[best]; var cash: int = run.scrap
			if not run.buy(best): problems.append("selected buy unexpectedly refused"); break
			result.purchases += 1; result.item_spend += cash - run.scrap; result.rarity[int(offer.it.t)] += 1
			if not run.offers.has(offer): result.free_restocks += 1
			continue
		var cost: int = run.current_reroll_cost()
		var rolls: int = result.paid_rerolls + result.free_rerolls
		if rolls >= roll_limit or result.purchases >= buy_limit: break
		if policy == "saver" and cost > 0: break
		if result.reroll_spend + cost > roll_budget or run.scrap - cost < reserve + run.wave_price(8): break
		var cash: int = run.scrap
		if not run.reroll(): break
		result.reroll_spend += cash - run.scrap
		if cost == 0: result.free_rerolls += 1
		else: result.paid_rerolls += 1
	if policy != "aggressive": result.locks = _hold_offer(wave, income)
	return result

func _hold_offer(wave: int, income: int) -> int:
	var best := -1; var best_value := 0.0
	for index in run.offers.size():
		var offer: Dictionary = run.offers[index]
		if offer.sold or not run.item_available(offer.it): continue
		var utility := _utility(offer.it, wave)
		if utility < 1.1 or offer.price > run.scrap + income * 2: continue
		var value: float = utility / maxi(1, int(offer.price))
		if value > best_value: best = index; best_value = value
	for index in run.offers.size():
		var offer: Dictionary = run.offers[index]
		if bool(offer.get("locked", false)) != (index == best): run.toggle_offer_lock(index)
	return 1 if best >= 0 else 0

func _utility(it: Dictionary, wave: int) -> float:
	if it.id == "reroll_voucher": return 2.4 if 19 - wave >= 4 else 0.2
	if it.has("swap"): return maxf(0.0, float(run.part_dps_change(it))) * 6.0
	var utility := 0.0
	var weights := {"dmg": 8.0 / maxf(8.0, run.D.dmg), "dmgPct": 8.0 / maxf(1.0, 1.0 + run.S.dmgPct), "atkSpd": 8.0 / maxf(1.0, 1.0 + run.S.atkSpd), "maxHp": 8.0 / maxf(30.0, run.S.maxHp), "regen": 2.0, "armor": 6.0 / (15.0 + run.S.armor), "crit": 8.0, "speedPct": 6.0, "pickupPct": 0.4, "rangeAdd": 0.007, "widthPct": 0.25, "pierce": 0.8, "drill": 0.4, "shots": 2.8, "burn": 0.4, "acid": 0.6, "poison": 1.2, "bleed": 1.5, "chain": 1.2, "freeze": 5.0, "explode": 10.0, "bomb": 12.0, "remote": 10.0, "lifesuck": 30.0, "mind": 20.0, "sick": 10.0, "orbs": 1.4, "rad": 2.0, "ebola": 1.5, "beam": 2.8, "sustain": 1.2, "execute": 12.0, "dashCooldownPct": -4.0, "dashDistancePct": 3.0, "shoveDamage": 0.15, "shovePushPct": 1.4, "shoveAreaPct": 1.5, "hitProtection": 3.0, "shoveBurn": 0.3, "dashBurn": 0.3, "shovePoison": 0.5, "dashPoison": 0.5, "shoveFrost": 2.0, "dashFrost": 2.0, "shoveShock": 0.5, "dashShock": 0.5, "shoveRadiation": 1.0, "dashRadiation": 1.0, "burnSpread": 3.0, "poisonSpread": 3.0, "burnMul": 3.0, "poisonMul": 3.0, "lightningMul": 3.0, "radMul": 3.0, "minionMul": 3.0, "boomMul": 3.0, "chainMul": 3.0, "mindDur": 0.2}
	for stat in it.get("add", {}): utility += float(it.add[stat]) * float(weights.get(stat, 0.0))
	for stat in it.get("mul", {}): utility += (float(it.mul[stat]) - 1.0) * float(weights.get(stat, 0.0))
	if it.id in run.CAPACITORS: utility += 2.0 if run.capacitor_id() == "" else 0.1
	if it.id in run.POWER_ITEMS: utility += 1.8
	if it.id == "tesla_helmet": utility += 2.0
	if it.id == "bionic_arm": utility += 1.4
	if it.id == "offhand" or it.has("gun"): utility += 2.5
	if it.has("arm"): utility += 2.0
	if it.has("consumable"): utility += 1.5
	if it.has("action"): utility += 2.0
	if it.get("set", {}).has("aimGuide"): utility += 0.8 if run.aim_guide_level() == 0 else 0.3
	return utility / (1.0 + float(run.CNT.get(it.id, 0)) * 0.12)
