extends SceneTree
## Native focus, lock buttons, sellout feedback and dense 960x540 shop layouts.
var run: Node
var shop: Control
var checks := 0
var failures := 0

func _initialize() -> void: call_deferred("_run")

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok: failures += 1; push_error("FAIL: " + what)

func settle() -> void:
	for i in 4: await process_frame

func tap(button: JoyButton) -> void:
	for down in [true, false]:
		var event := InputEventJoypadButton.new(); event.button_index = button; event.pressed = down
		Input.parse_input_event(event); await process_frame

func _run() -> void:
	root.size = Vector2i(960, 540)
	run = root.get_node("Run"); run.new_run(); run.wave = 8; run.scrap = 0
	var kit = load("res://ui/ui_kit.gd")
	var fit := Control.new(); fit.size = Vector2(960, 540); fit.theme = kit.theme(); root.add_child(fit)
	shop = load("res://ui/shop_screen.gd").new(); fit.add_child(shop)
	run.offers = []
	for id in ["cell", "coat", "fins", "scope"]:
		run.offers.append({"it": run.ITEM[id], "price": 10000, "sold": false, "locked": false})
	shop.refresh(); await settle(); shop.focus_default()
	check(shop.shop_info_l.text.contains("7") and shop.next_btn.text.contains("8"), "shop identifies completed and upcoming waves")
	check(shop.odds_box.get_child_count() == 4, "all four rarity probabilities are visible")
	check(root.gui_get_focus_owner() == shop._offer_lock_buttons[0], "unaffordable cards still have an actionable default focus")
	check(shop._offer_buy_buttons[0].disabled and shop._offer_buy_buttons[0].focus_mode == Control.FOCUS_NONE, "unaffordable buys do not trap controller focus")
	await tap(JOY_BUTTON_A); await settle()
	check(run.offers[0].locked and run.scrap == 0, "controller A locks an unaffordable card for free")
	check(root.gui_get_focus_owner() == shop._offer_lock_buttons[0] and shop._offer_lock_buttons[0].text.contains("HELD"), "locking keeps focus on the live unlock control")
	for i in range(1, 4): shop._on_lock(i)
	await settle()
	check(shop.reroll_btn.disabled and shop.reroll_btn.tooltip_text.contains("All offers"), "all-locked shop explains why reroll is unavailable")
	run.scrap = 1000; shop._on_reroll()
	check(run.scrap == 1000 and run.offers.all(func(o): return o.locked), "reroll shortcut cannot charge when all cards are locked")
	shop._on_lock(2); await settle()
	check(not run.offers[2].locked and root.gui_get_focus_owner() == shop._offer_lock_buttons[2], "unlocking keeps controller focus on the same card")
	check(not shop.reroll_btn.disabled, "unlocking one offer makes affordable rerolls available")
	run.scrap = 0; run.free_rerolls = 1; shop.refresh(); await settle()
	var nominal_fee: int = run.reroll_cost
	check(shop.reroll_btn.text == "Free reroll (1)" and not shop.reroll_btn.disabled, "free reroll is visibly available with zero scrap")
	shop._on_reroll(); await settle()
	check(run.scrap == 0 and run.free_rerolls == 0 and run.reroll_cost == nominal_fee, "using the displayed free reroll consumes its token without raising the paid fee")
	check(shop.reroll_btn.text == "Reroll ⚙ %d" % run.current_reroll_cost(), "paid fee returns after the last free token")

	# The final buy replaces the whole offer array; UI must retain the purchased item and focus safely.
	run.new_run(); run.wave = 8; run.scrap = 1000; run.offers = []
	run.reroll_cost = 16
	for id in ["cell", "coat", "fins", "scope"]:
		run.offers.append({"it": run.ITEM[id], "price": 1, "sold": false, "locked": false})
	shop.refresh(); await settle()
	var reroll_rect: Rect2 = shop.reroll_btn.get_global_rect()
	var second_buy_rect: Rect2 = shop._offer_buy_buttons[1].get_global_rect()
	shop._on_buy(0); await settle()
	check(shop.reroll_btn.text == "Reroll ⚙ 12", "buying a card shows the 25% reroll discount")
	run.scrap = 12; shop.refresh(); await settle()
	check(not shop.reroll_btn.disabled, "reroll affordability uses the discounted fee")
	check(shop.reroll_btn.get_global_rect() == reroll_rect and shop._offer_buy_buttons[1].get_global_rect() == second_buy_rect, "buy and reroll targets stay fixed after a purchase and affordability change")
	run.scrap = 999
	for i in range(1, 4): shop._on_buy(i)
	await settle()
	check(run.scrap == 996 and run.CNT.get("cell", 0) == 1 and run.CNT.get("scope", 0) == 1, "four UI purchases charge and install each original offer once")
	check(run.offers.size() == 4 and run.offers.all(func(o): return not o.sold), "buying the last offer creates a fresh stock")
	check(not shop.sell_l.text.contains("restock"), "the sellout restock happens without an explanatory banner")
	var owner := root.gui_get_focus_owner()
	check(owner != null and shop.is_ancestor_of(owner) and owner != shop.next_btn, "sellout leaves a live shop action focused")
	run.offers = [{"it": run.ITEM.reroll_voucher, "price": 1, "sold": false, "locked": false}]
	shop.refresh(); shop._on_buy(0); await settle()
	check(run.free_rerolls == 1 and shop.reroll_btn.text == "Free reroll (1)", "buying Insider Hotline immediately displays its free reroll")

	# Stress the fixed-size panel with wide names, abilities, extra stats and mounted equipment.
	run.build.items = ["flare", "scope", "cell", "fins", "coat", "dash_radiation", "shove_frost", "bionic_arm", "offhand", "core_isotope"]
	run.consumables_owned = {"disguise": true, "grenade": true, "tesla_coil": true, "shrink_pill": true, "enlarge_pill": true}
	run.scrap = 0
	run.recompute(); run.offers = []
	for id in ["dash_radiation", "shove_frost", "strong_capacitor", "adrenaline_power"]:
		run.offers.append({"it": run.ITEM[id], "price": 100, "sold": false, "locked": true})
	shop.refresh(); await settle()
	check(shop.next_btn.get_global_rect().position.y >= 0 and shop.next_btn.get_global_rect().end.y <= 540, "next-wave action fits the dense 960x540 layout")
	check(shop.odds_box.get_global_rect().end.y <= 540, "rarity probabilities fit the dense layout")
	check(shop.owned_box.get_parent().get_global_rect().end.y <= 540, "owned modules stay within the viewport (%s)" % shop.owned_box.get_parent().get_global_rect())
	check(shop.offers_box.get_global_rect().end.x <= 960, "all four cards fit within the viewport")
	check(shop._panel.get_child(1).get_child(0).get_global_rect().end.y <= 540, "the full dense unaffordable shop panel fits the viewport (%s)" % shop._panel.get_child(1).get_child(0).get_global_rect())
	check(shop._offer_lock_buttons[0].size.y >= 28, "lock targets provide at least 28 logical pixels of height")
	if OS.get_cmdline_user_args().has("--render-check"):
		await RenderingServer.frame_post_draw
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://../.local/shop-overhaul"))
		root.get_texture().get_image().save_png("res://../.local/shop-overhaul/shop-dense.png")
	print("SHOP UI OVERHAUL TESTS: %d checks, %d failures" % [checks, failures])
	shop.free(); fit.free(); quit(1 if failures else 0)
