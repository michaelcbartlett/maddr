extends SceneTree
## Depot bans (Science-funded slots, one banned module per slot per run) and Science-screen controller focus.
var checks := 0
var failures := 0
var run: Node

func _initialize() -> void: call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok: failures += 1; push_error("FAIL: " + label)

func _press(action: String) -> void:
	for down in [true, false]:
		var e := InputEventAction.new(); e.action = action; e.pressed = down; root.push_input(e)
	await process_frame; await process_frame

func _run() -> void:
	run = root.get_node("Run"); run.new_run(); run.unlocks.reset(); run.intel.reset()
	check(run.ban_slots() == 0 and not run.can_ban_offer(0), "no ban slots before Science funds one")
	var total := 0
	for n in range(1, run.MAX_BAN_SLOTS + 1): total += run.ban_slot_cost(n)
	run.intel.collect(total + 5)
	check(run.invest_ban_slot(run.ban_slot_cost(1)) and run.ban_slots() == 1, "Science funds the first ban slot")
	while run.next_ban_slot() > 0: run.invest_ban_slot(999)
	check(run.ban_slots() == run.MAX_BAN_SLOTS and not run.invest_ban_slot(1) and run.intel.unspent == 5, "ban slots stop at six and cost exactly their price")

	run.new_run(); run.scrap = 0; run.open_shop_for_next_wave()
	var others: Array = run.offers.map(func(o): return o.it.id)
	var banned: String = run.offers[1].it.id
	check(run.ban_offer(1), "a funded slot bans an offer")
	check(run.banned_items == [banned] and run.offers[1].it.id != banned and run.bans_left() == 5, "the banned module is replaced in its slot")
	check(run.offers[0].it.id == others[0] and run.offers[2].it.id == others[2], "banning leaves the other cards in place")
	for w in 12:
		run.open_shop_for_next_wave(); run.reroll_cost = 0; run.scrap = 999
		check(not run.offers.any(func(o): return o.it.id == banned), "banned module never restocks (shop %d)" % w)
		run.reroll()
		check(not run.offers.any(func(o): return o.it.id == banned), "banned module never comes back on reroll (shop %d)" % w)
	var snap: Dictionary = run.run_snapshot()
	check(run.restore_snapshot(snap) and run.banned_items == [banned], "Continue keeps this run's bans")
	for i in 5: run.ban_offer(0)
	check(run.bans_left() == 0 and not run.can_ban_offer(0) and run.banned_items.size() == 6, "no more than six bans per run")
	run.new_run()
	check(run.banned_items.is_empty() and run.ban_slots() == 6, "bans clear for the next game; funded slots stay")

	# Science screen: funding from the long Locked Modules list must leave Done reachable by controller.
	run.new_run(); run.unlocks.reset(); run.intel.reset()
	run.unlocks.collect_blueprint("lens"); run.unlocks.discover_blueprints(run.unlocks.bank_pending())
	run.intel.collect(500)
	var host := Control.new(); host.theme = load("res://ui/ui_kit.gd").theme()
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); root.add_child(host)
	var screen = load("res://ui/intel_screen.gd").new(); host.add_child(screen)
	screen.open(screen.Section.LOCKED_MODULES); await process_frame; await process_frame
	screen._rows["lens"].grab_focus(); await process_frame
	await _press("ui_right"); await _press("ui_right"); await _press("ui_accept")
	check(run.module_unlocked("lens"), "the module was funded with the controller")
	check(root.gui_get_focus_owner() == screen.done_btn, "funding a module that leaves the list lands on Done")
	await _press("ui_up")
	check(root.gui_get_focus_owner() != null and screen.list.is_ancestor_of(root.gui_get_focus_owner()), "Up from Done returns to the list where the module was")
	screen.open(screen.Section.BLUEPRINTS); await process_frame; await process_frame
	check(screen._rows.has(screen.BAN_ID) and screen._row_text(screen.BAN_ID).contains("Depot Ban slot 1"), "the Blueprints list shows the depot-ban project")
	host.free()
	print("DEPOT BAN TESTS: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
