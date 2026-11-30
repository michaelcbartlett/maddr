extends SceneTree
## Depot rules: rarity distribution, early support, locked quotes, paid/free refreshes and save migration.
var checks := 0
var failures := 0
var run: Node

func _initialize() -> void: call_deferred("_run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures += 1; push_error("FAIL: " + message)

func shelf(ids: Array, cost := 10) -> Array:
	return ids.map(func(id): return {"it": run.ITEM[id], "price": cost, "sold": false, "locked": false})

func ids() -> Array: return run.offers.map(func(o): return o.it.id)

func _run() -> void:
	seed(291126)
	run = root.get_node("Run"); run.new_run()
	check(run.shop_tier_chances(1) == [0.0, 1.0, 0.0, 0.0, 0.0], "first shop is common only")
	check(is_equal_approx(run.shop_tier_chances(2)[2], 0.06), "rare starts with six percent in shop two")
	check(is_equal_approx(run.shop_tier_chances(4)[3], 0.02), "epic starts with two percent in shop four")
	check(is_equal_approx(run.shop_tier_chances(8)[4], 0.0023), "legendary starts in shop eight")
	var late: Array = run.shop_tier_chances(100)
	check(is_equal_approx(late[1], 0.4) and is_equal_approx(late[2], 0.35) and is_equal_approx(late[3], 0.17) and is_equal_approx(late[4], 0.08), "cumulative caps produce disjoint 40/35/17/8 probabilities")
	for w in range(1, 21):
		var odds: Array = run.shop_tier_chances(w)
		check(is_equal_approx(float(odds.reduce(func(a, b): return a + b, 0.0)), 1.0) and odds.all(func(p): return p >= 0.0), "valid probability distribution for shop %d" % w)
	var hits := [0, 0, 0, 0, 0]
	for sample in 30000: hits[run.roll_shop_tier(20)] += 1
	var expected: Array = run.shop_tier_chances(20)
	for tier in range(1, 5):
		check(absf(hits[tier] / 30000.0 - float(expected[tier])) < 0.012, "seeded tier rolls match published chance, tier %d" % tier)

	run.wave = 2
	check(run.shop_wave() == 1 and run.wave_price(14) == 14, "the first shop uses the wave just cleared and base prices")
	run.wave = 11
	check(run.wave_price(10) == 23 and run.wave_price(0) == 1, "inflation uses completed wave ten and prices have a one-scrap floor")
	check(run.first_reroll_cost(1) == 1 and run.first_reroll_cost(5) == 5 and run.first_reroll_cost(10) == 11 and run.first_reroll_cost(20) == 23, "reroll prices match the reference curve")
	check(run.reroll_step(1) == 1 and run.reroll_step(5) == 2 and run.reroll_step(20) == 8, "repeat rerolls grow with the shop wave")

	var valid := true
	var support := true
	for w in range(1, 21):
		run.new_run(); run.wave = w + 1
		for roll in 60:
			run.gen_offers(false)
			var seen := {}
			var parts := 0
			for offer in run.offers:
				valid = valid and not seen.has(offer.it.id) and run.item_available(offer.it) and offer.price >= 1
				valid = valid and (int(offer.it.t) < 2 or w >= 2) and (int(offer.it.t) < 3 or w >= 4) and (int(offer.it.t) < 4 or w >= 8)
				seen[offer.it.id] = true
				if offer.it.has("swap"): parts += 1
			valid = valid and run.offers.size() == 4 and parts <= 1
			if w <= 3: support = support and run.offers.any(func(o): return run.RULES.shop.early_support_ids.has(o.it.id))
	check(valid, "1,200 shops contain four eligible distinct offers, obey all rarity gates and never contain multiple parts")
	check(support, "every sampled opening shop contains a foundational upgrade")

	run.new_run(); run.wave = 6
	check(not run.item_available(run.ITEM.trauma_rig), "Epic defensive bridge waits until completed wave six")
	run.wave = 7
	check(run.item_available(run.ITEM.trauma_rig), "mid-game defensive bridge enters the eligible pool")
	run.wave = 9
	for pair in [["venom_refinery", "poison"], ["isotope_cyclotron", "uranium"], ["hemorrhage_engine", "bleed"]]:
		check(not run.item_available(run.ITEM[pair[0]]), "late specialist requires its effect: " + pair[0])
		run.build.items = [pair[1]]; run.recompute()
		check(run.item_available(run.ITEM[pair[0]]), "late specialist follows its build path: " + pair[0])
		run.build.items.append(pair[0]); run.recompute()
		check(not run.item_available(run.ITEM[pair[0]]), "late specialist is unique: " + pair[0])
		run.build.items = []; run.recompute()
	run.heist_wave = 8
	check(run.wave_len(8) == 180.0 and run.wave_len(8, false) == 60.0, "arena duration excludes legacy train-heist time while real heists retain it")

	run.new_run(); run.wave = 2; run.scrap = 500
	run.offers = shelf(["cell", "fins", "coat", "scope"])
	check(run.toggle_offer_lock(2) and run.offers[2].locked and run.scrap == 500, "locking an offer is free")
	var held: Dictionary = run.offers[2]
	var old_ids := ids()
	check(run.reroll() and run.scrap == 499 and run.reroll_cost == 2, "paid reroll charges once and increases the next fee")
	check(run.offers[2] == held and run.offers[2].price == 10, "paid reroll preserves the locked quote and slot")
	check(run.offers.all(func(o): return o.it.id == "coat" or not old_ids.has(o.it.id)), "reroll avoids the previous unlocked stock")
	run.open_shop_for_next_wave()
	check(run.wave == 3 and run.reroll_cost == 2 and run.offers[2] == held and run.offers[2].price == 10, "next shop resets reroll cost and preserves the locked item and price")
	for i in 4:
		if not run.offers[i].locked: run.toggle_offer_lock(i)
	var money: int = run.scrap
	check(not run.reroll() and run.scrap == money, "all-locked rerolls never charge")
	check(not run.toggle_offer_lock(-1) and not run.toggle_offer_lock(4) and not run.buy(4), "invalid UI indices are refused")

	var saved: Dictionary = run.run_snapshot()
	saved.offers[2].it = saved.offers[2].it.duplicate(true); saved.offers[2].it.c = 999
	check(run.restore_snapshot(saved) and run.offers[2].locked and run.offers[2].price == 10 and run.offers[2].it.c == run.ITEM.coat.c, "Continue updates definitions without changing locked prices")
	var old_save: Dictionary = run.run_snapshot()
	for offer in old_save.offers: offer.erase("locked")
	check(run.restore_snapshot(old_save) and run.offers.all(func(o): return not o.locked), "pre-lock saves migrate to unlocked offers")
	var malformed: Dictionary = run.run_snapshot(); malformed.offers[0].locked = "yes"
	check(not run.valid_snapshot(malformed), "invalid saved lock types are rejected")
	run.new_run()
	check(run.offers.is_empty() and run.reroll_cost == 1, "a new run clears the prior run's locked shelf")

	run.wave = 5; run.scrap = 100; run.reroll_cost = 9
	run.offers = shelf(["cell", "fins", "coat", "scope"], 1)
	for i in 3: check(run.buy(i), "purchase %d succeeds" % i)
	check(run.offers[0].sold and run.offers[2].sold, "a partially bought shelf is retained")
	check(run.buy(3) and run.scrap == 96 and run.reroll_cost == 9, "buying the fourth card restocks without a reroll charge or fee increase")
	check(run.offers.size() == 4 and run.offers.all(func(o): return not o.sold), "sellout provides four fresh offers")
	check(run.CNT.get("cell", 0) == 1 and run.CNT.get("scope", 0) == 1, "sellout installs each purchased item once")

	run.new_run(); run.wave = 11; run.scrap = 100; run.reroll_cost = 11
	run.offers = shelf(["cell", "fins", "coat", "scope"], 1)
	run.buy(0)
	check(run.current_reroll_cost() == 9, "one purchase discounts the nominal eleven-scrap reroll to nine")
	run.buy(1)
	check(run.current_reroll_cost() == 6, "two purchases halve the reroll price, rounded up")
	run.buy(2)
	check(run.current_reroll_cost() == 3, "three purchases leave one quarter of the reroll price")
	run.buy(3)
	check(run.current_reroll_cost() == 11, "free sellout refresh restores the full shelf price")
	run.buy(0); var before_discount: int = run.scrap
	check(run.reroll() and run.scrap == before_discount - 9 and run.reroll_cost == 15 and run.current_reroll_cost() == 15, "discounted paid reroll charges the quoted fee, escalates its base and clears the shelf discount")

	run.new_run(); run.wave = 8; run.scrap = 100
	run.offers = shelf(["cell", "fins", "coat", "reroll_voucher"], 1)
	check(run.buy(3) and run.free_rerolls == 1 and run.current_reroll_cost() == 0, "Insider Hotline grants its first free reroll on purchase")
	check(not run.item_available(run.ITEM.reroll_voucher), "the per-wave free reroll module is unique")
	var nominal: int = run.reroll_cost; var before_free: int = run.scrap
	check(run.reroll() and run.free_rerolls == 0 and run.scrap == before_free and run.reroll_cost == nominal, "free rerolls consume a token without charging or escalating")
	run.open_shop_for_next_wave()
	check(run.free_rerolls == 1 and run.current_reroll_cost() == 0, "a completed wave renews the Hotline's free reroll")
	run.open_shop_for_next_wave()
	check(run.free_rerolls == 1, "unused Hotline rerolls do not accumulate across waves")
	var hotline_save: Dictionary = run.run_snapshot()
	check(run.restore_snapshot(hotline_save) and run.free_rerolls == 1, "Continue retains remaining free rerolls")
	hotline_save.erase("free_rerolls")
	check(run.restore_snapshot(hotline_save) and run.free_rerolls == 0, "checkpoints from before free rerolls still load")

	# Only the old four candidates remain: a reroll must allow repeats rather than create holes.
	run.new_run(); run.wave = 2; run.scrap = 100
	var all_items: Array = run.ITEMS
	run.ITEMS = [run.ITEM.cell, run.ITEM.fins, run.ITEM.coat, run.ITEM.scope]
	run.offers = shelf(["cell", "fins", "coat", "scope"])
	check(run.reroll() and run.offers.size() == 4 and ids().size() == 4, "a scarce pool permits repeats from the old shelf to fill all four slots")
	run.ITEMS = all_items

	# A held swap consumes the one-part quota, including when the unlocked slots are rerolled.
	run.new_run(); run.wave = 10; run.scrap = 100
	var swap: Dictionary = run.part_def("ammo", 1)
	run.offers = shelf(["cell", "fins", "coat", "scope"])
	run.offers[1] = {"it": swap, "price": 18, "sold": false, "locked": true}
	var chance: float = run.RULES.parts.chance; run.RULES.parts.chance = 1.0
	run.gen_offers()
	check(run.offers[1].it.id == swap.id and run.offers.filter(func(o): return o.it.has("swap")).size() == 1, "a held part reserves its quota and position")
	run.RULES.parts.chance = chance

	# A loadout change must release an obsolete lock so it cannot block the refresh button.
	run.offers = shelf(["gBullet", "fins", "coat", "scope"])
	run.offers[0].locked = true
	run.offers[1] = {"it": swap, "price": 18, "sold": false, "locked": false}
	check(run.buy(1) and not run.offers[0].locked, "buying ammo releases a locked barrel that became ineligible")

	run.new_run(); run.wave = 5; run.scrap = 100
	var part_chance: float = run.RULES.parts.chance; run.RULES.parts.chance = 1.0
	run.gen_offers(false)
	check(not run.offers.any(func(o): return o.it.has("swap")), "the shop before the first boss never offers replacement parts")
	run.wave = 6; run.gen_offers(false)
	check(run.offers.filter(func(o): return o.it.has("swap")).size() == 1, "replacement parts start immediately after the wave-five boss")
	run.RULES.parts.chance = part_chance

	run.new_run(); run.wave = 2; run.build.items = ["coat"]; run.recompute()
	check(run.sell_price("coat") == 3 and run.sell("coat") == 3, "recycling returns 25 percent of the displayed shop price")
	var profitable := false
	for item in run.ITEMS:
		var first_price: int = run.wave_price(item.c, 1)
		run.wave = 20
		profitable = profitable or run.sell_price(item.id) > first_price
	check(not profitable, "holding first-shop quotes cannot create a recycling profit within the campaign")
	print("SHOP BALANCE TESTS: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
