extends SceneTree
## Real depot controls for buying/consuming Luck; optional screenshot at minimum viewport.
var failures := 0
var checks := 0
func _initialize() -> void: call_deferred("_run")
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok: failures += 1; push_error(label)
func settle() -> void:
	for frame in 4: await process_frame
func capture(name: String) -> void:
	if not OS.get_cmdline_user_args().has("--render-check"): return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://../.local/first-run-balance/" + name + ".png")
func _run() -> void:
	root.size = Vector2i(960, 540)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://../.local/first-run-balance"))
	var run = root.get_node("Run"); preload("res://game/tests/support/funding.gd").fund_all(run); run.new_run(); run.wave = 2; run.scrap = 40
	var kit = load("res://ui/ui_kit.gd")
	var fit := Control.new(); fit.size = Vector2(960, 540); fit.theme = kit.theme(); root.add_child(fit)
	var shop = load("res://ui/shop_screen.gd").new(); fit.add_child(shop)
	for id in ["fortune_tonic", "pocket_clover", "fortune_tonic", "coat"]:
		run.offers.append({"it":run.ITEM[id], "price":int(run.ITEM[id].c), "sold":false, "locked":false})
	shop.refresh(); await settle()
	check(shop._offer_buy_buttons[0].text == "Drink · ⚙ 8", "Tonic buy button explains immediate consumption")
	check(not shop._offer_buy_buttons[0].disabled, "Affordable tonic is purchasable")
	for card in shop.offers_box.get_children():
		check(Rect2(Vector2.ZERO, Vector2(960, 540)).encloses(card.get_global_rect()), "Luck cards fit the minimum viewport")
	await capture("luck-shop-before")
	shop._on_buy(0); await settle()
	check(run.effective_luck() == 30.0 and run.scrap == 32, "Real depot click consumes tonic at quoted price")
	check(shop._offer_buy_buttons[2].disabled, "Second tonic button disables while dose is active")
	check(shop._offer_buy_buttons[2].tooltip_text.contains("already active"), "Disabled duplicate tonic explains why")
	var grid = shop.stats_box.get_child(0)
	var index: int = grid.get_children().find_custom(func(child): return child.text == "Luck")
	check(index >= 0 and grid.get_child(index + 1).text.contains("30"), "Visible Luck stat updates after consuming tonic")
	check(grid.get_child(index).tooltip_text.contains("Progression requirements"), "Luck tooltip explains reward scope")
	await capture("luck-shop-after")
	fit.free()
	print("LUCK UI: %d checks; %d failures" % [checks, failures]); quit(1 if failures else 0)
