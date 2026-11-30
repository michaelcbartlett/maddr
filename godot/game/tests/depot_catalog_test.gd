extends SceneTree
## Direct depot overlay checks keep progression saves in memory and avoid loading combat art.
var checks := 0
var failures := 0
var run: Node
var catalog: Control

func _initialize() -> void: call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok: failures += 1; push_error("FAIL: " + label)

func _run() -> void:
	run = root.get_node("Run"); run.new_run(); run.unlocks.reset(); run.intel.reset()
	var host := Control.new(); host.theme = load("res://ui/ui_kit.gd").theme()
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); root.add_child(host)
	catalog = load("res://ui/intel_screen.gd").new(); host.add_child(catalog); catalog.open()
	await process_frame; await process_frame
	check(catalog.catalog_filter.selected == 0 and catalog.rig_ids().has("magnet"), "default view preserves unlocked Intel rigging")
	check(not catalog.rig_ids().has("lens"), "locked modules stay out of default rigging")
	check(catalog.catalog_l.text.contains("locked"), "catalog displays progression counts")
	check(root.gui_get_focus_owner() is Button and catalog.list.is_ancestor_of(root.gui_get_focus_owner()), "opening focuses a live module row")
	run.intel.collect(3); catalog._adjust("magnet", 1)
	check(run.intel.points("magnet") == 1, "unlocked modules can still receive Intel")
	for id in catalog.rig_ids():
		catalog._show_info(id); await process_frame; await process_frame
		check(catalog.done_btn.get_global_rect().end.y <= host.size.y + 1.0, "module details fit vertically for " + String(id))

	catalog.catalog_filter.select(1); catalog._on_catalog_filter(1); await process_frame
	check(catalog._rows.has("lens") and not catalog._rows.lens.disabled, "locked entries remain focusable for inspection")
	catalog._show_info("lens")
	check(catalog.info_l.text.contains("Reach wave 5") and catalog.info_l.text.contains("Base"), "locked module shows its goal, rarity and price")
	catalog._adjust("lens", 1)
	check(run.intel.points("lens") == 0 and run.intel.unspent == 2, "locked module cannot consume Intel")
	run.intel.assign("lens", 1); catalog._adjust("lens", -1)
	check(run.intel.points("lens") == 0 and run.intel.unspent == 2, "legacy Intel on locked modules can be refunded")
	catalog._show_info("iron_slam")
	check(catalog.info_l.text.contains("Captain Ironclad") and catalog.info_l.text.contains("rare blueprint"), "boss blueprint collection requirements are discoverable")
	for id in catalog.catalog_ids():
		catalog._show_info(id); await process_frame; await process_frame
		check(catalog.done_btn.get_global_rect().end.y <= host.size.y + 1.0, "catalog content fits vertically for " + String(id))

	catalog.catalog_filter.select(2); catalog._on_catalog_filter(2); await process_frame
	check(catalog._rows.has("ammo:bullet") and catalog._rows.has("frame:rifle"), "starting ammo and frame unlocks have their own category")
	check(not catalog._rows.has("ammo:knife") and not catalog._rows.has("ammo:whip"), "disabled melee starts stay out of the catalog")
	catalog._show_info("ammo:bullet")
	check(catalog.odds_l.text.contains("Reach wave 4") and catalog.odds_l.text.contains("do not use Intel"), "starting parts explain unlock goal and Intel exclusion")
	catalog._adjust("ammo:bullet", 1)
	check(run.intel.points("ammo:bullet") == 0, "part browsing never assigns module Intel")
	run.unlocks.note_wave(4); catalog._show_info("ammo:bullet")
	check(catalog.odds_l.text.contains("Weapon Bench"), "earned starting unlock points to the loadout selection")

	catalog.catalog_filter.select(0); catalog._on_catalog_filter(0)
	check(catalog._tier_pool("magnet").all(func(it): return run.item_enabled(it) and run.item_available(it)), "conditional pools exclude hidden, locked and incompatible modules")
	catalog._show_info("magnet")
	check(catalog.odds_l.text.contains("eligible same-tier") and catalog.odds_l.text.contains("Locks"), "odds identify their condition and slot exclusions")
	catalog._show_info("napalm")
	check(catalog.info_l.text.contains("Add fire"), "incompatible module explains its prerequisite")
	catalog._show_info("venom_refinery")
	check(catalog.info_l.text.contains("Shop 8"), "stage-gated module explains its first shop")
	run.wave = 9; catalog._show_info("venom_refinery")
	check(catalog.info_l.text.contains("Add poison"), "late poison module explains its required effect")
	catalog._show_info("hemorrhage_engine")
	check(catalog.info_l.text.contains("Add bleeding"), "late bleed module explains its required effect")
	run.build.items = ["poison", "venom_refinery"]; run.recompute(); catalog._show_info("venom_refinery")
	check(catalog.info_l.text.contains("Installed limit"), "unique module explains its installed cap")
	run.new_run()
	run.unlocks.note_wave(5); catalog.catalog_filter.select(1); catalog._on_catalog_filter(1)
	check(not catalog._rows.has("lens"), "newly earned module leaves locked view without resetting progress")
	if OS.get_cmdline_user_args().has("--render-check"):
		catalog.catalog_filter.select(1); catalog._on_catalog_filter(1)
		await process_frame; await process_frame; catalog._show_info("iron_slam")
		await process_frame; await process_frame; await RenderingServer.frame_post_draw
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://test-results"))
		root.get_texture().get_image().save_png("res://test-results/depot-catalog.png")
	check(run.unlocks.persist == false and run.intel.persist == false, "catalog tests never touch player progression")
	print("DEPOT CATALOG TESTS: %d checks, %d failures" % [checks, failures]); quit(1 if failures else 0)
