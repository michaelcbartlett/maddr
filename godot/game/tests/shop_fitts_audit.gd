extends SceneTree
## Optional geometric mouse-target audit; no human movement times are inferred.
## Godot --headless --path godot --script res://game/tests/shop_fitts_audit.gd
## Optional: -- --baseline=res://test-results/shop_head_baseline.gd
##                 --comparison=res://test-results/shop_pre_fitts.gd --render-check
## Reports are written to ignored .local/shop-overhaul/.
## D = center-to-center distance in logical pixels. W is the central chord of the
## axis-aligned target rectangle along the approach vector: min(w/abs(ux), h/abs(uy)).
## Shannon ID = log2(1+D/W). This directional geometric width is not measured We
## from endpoint variance; IDs compare target acquisition, not decision time or seconds.

const OUT := "res://../.local/shop-overhaul/"
var run: Node
var rows: Array = []
var layouts: Array = []
var fit: Control

func _initialize() -> void: call_deferred("_run")

func settle() -> void:
	for i in 5: await process_frame

func option(prefix: String) -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with(prefix): return arg.trim_prefix(prefix)
	return ""

func _run() -> void:
	root.size = Vector2i(960, 540)
	run = root.get_node("Run")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var kit = load("res://ui/ui_kit.gd")
	fit = Control.new(); fit.size = Vector2(960, 540); fit.theme = kit.theme(); root.add_child(fit)
	var variants := [{"name": "current", "path": "res://ui/shop_screen.gd"}]
	for prefix in ["--comparison=", "--baseline="]:
		var path := option(prefix)
		if path != "": variants.append({"name": "pre_fitts" if prefix == "--comparison=" else "HEAD", "path": path})
	for variant in variants:
		for scenario in ["opening", "typical", "dense"]:
			await audit(variant.name, variant.path, scenario)
	write_reports()
	print("SHOP FITTS AUDIT: %d layouts, %d target transitions; reports at %s" % [layouts.size(), rows.size(), ProjectSettings.globalize_path(OUT)])
	fit.free(); quit()

func configure(scenario: String) -> void:
	run.new_run(); run.wave = 2 if scenario == "opening" else 8; run.scrap = 120
	if scenario != "opening": run.build.items = ["cell", "coat", "fins", "scope"]
	var ids: Array = ["cell", "coat", "fins", "scope"]
	if scenario == "dense":
		run.build.items = ["flare", "scope", "cell", "fins", "coat", "dash_radiation", "shove_frost", "bionic_arm", "offhand", "core_isotope"]
		run.consumables_owned = {"disguise": true, "grenade": true, "tesla_coil": true, "shrink_pill": true, "enlarge_pill": true}
		ids = ["dash_radiation", "shove_frost", "strong_capacitor", "adrenaline_power"]
	run.recompute(); run.offers = []
	for id in ids: run.offers.append({"it": run.ITEM[id], "price": run.wave_price(run.ITEM[id].c), "sold": false, "locked": false})
	run.reroll_cost = run.first_reroll_cost()

func audit(variant: String, script_path: String, scenario: String) -> void:
	configure(scenario)
	var script = load(script_path)
	if script == null: push_error("Cannot load audit variant: " + script_path); return
	var shop: Control = script.new(); fit.add_child(shop); shop.refresh(); await settle()
	var before := measure(shop)
	append_layout(variant, scenario, "before_buy", before)
	append_paths(variant, scenario, "before_buy", before)
	# Exercise the actual purchase/recompute, then rebuild the same visible UI state.
	if run.buy(0):
		shop.refresh(); await settle()
		var after := measure(shop)
		append_layout(variant, scenario, "after_buy", after)
		append_paths(variant, scenario, "after_buy", after)
		for target in before:
			if after.has(target):
				rows.append({"variant": variant, "scenario": scenario, "state": "after_buy", "action": "position_drift", "from": target, "to": target,
					"distance_px": rect_of(before[target]).get_center().distance_to(rect_of(after[target]).get_center()), "width_px": after[target].w, "id_bits": null})
	if variant == "current" and scenario == "dense" and OS.get_cmdline_user_args().has("--render-check"):
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OUT + "shop-fitts-dense.png")
	shop.free(); await process_frame

func rect_data(control: Control) -> Dictionary:
	var r := control.get_global_rect()
	return {"x": r.position.x, "y": r.position.y, "w": r.size.x, "h": r.size.y,
		"disabled": control is BaseButton and control.disabled,
		"on_screen": r.position.x >= 0 and r.position.y >= 0 and r.end.x <= 960 and r.end.y <= 540}

func rect_of(data: Dictionary) -> Rect2: return Rect2(data.x, data.y, data.w, data.h)

func measure(shop: Control) -> Dictionary:
	var targets := {"reroll": rect_data(shop.reroll_btn), "next_wave": rect_data(shop.next_btn),
		"panel": rect_data(shop._panel.get_child(1).get_child(0)),
		"abilities": rect_data(shop.consumables_box), "owned_modules": rect_data(shop.owned_box.get_parent())}
	var i := 0
	for card in shop.offers_box.get_children():
		var contents: Node = card.get_child(0)
		targets["buy_%d" % i] = rect_data(contents.get_child(contents.get_child_count() - 1))
		var lock: Node = contents.get_node_or_null("LockOffer")
		if lock != null: targets["lock_%d" % i] = rect_data(lock)
		i += 1
	return targets

func append_layout(variant: String, scenario: String, state: String, targets: Dictionary) -> void:
	layouts.append({"variant": variant, "scenario": scenario, "state": state, "targets": targets})

func append_paths(variant: String, scenario: String, state: String, targets: Dictionary) -> void:
	for i in 4:
		if i < 3: transition(variant, scenario, state, targets, "purchase_to_adjacent", "buy_%d" % i, "buy_%d" % (i + 1))
		transition(variant, scenario, state, targets, "purchase_to_reroll", "buy_%d" % i, "reroll")
		transition(variant, scenario, state, targets, "reroll_to_purchase", "reroll", "buy_%d" % i)
		transition(variant, scenario, state, targets, "purchase_to_next", "buy_%d" % i, "next_wave")
		transition(variant, scenario, state, targets, "purchase_to_lock", "buy_%d" % i, "lock_%d" % i)
		transition(variant, scenario, state, targets, "lock_to_purchase", "lock_%d" % i, "buy_%d" % i)

func transition(variant: String, scenario: String, state: String, targets: Dictionary, action: String, from: String, to: String) -> void:
	if not targets.has(from) or not targets.has(to): return
	var source := rect_of(targets[from]); var target := rect_of(targets[to])
	var delta := target.get_center() - source.get_center(); var distance := delta.length()
	var unit := delta.normalized()
	var width := minf(target.size.x / maxf(absf(unit.x), 0.000001), target.size.y / maxf(absf(unit.y), 0.000001))
	rows.append({"variant": variant, "scenario": scenario, "state": state, "action": action, "from": from, "to": to,
		"distance_px": distance, "width_px": width, "id_bits": log(1.0 + distance / maxf(width, 0.000001)) / log(2.0),
		"source_disabled": targets[from].disabled, "target_disabled": targets[to].disabled, "target_on_screen": targets[to].on_screen})

func write_reports() -> void:
	var report := {"logical_viewport": [960, 540], "distance": "center-to-center logical pixels",
		"target_width": "central chord along movement unit vector u: min(rect_width/abs(ux), rect_height/abs(uy)); zero components are unbounded",
		"model": "Shannon ID = log2(1 + D/W)",
		"limitations": "Geometry only. No movement-time coefficients, human endpoint variance, throughput, reading/decision time, or controller-motor model. Baseline uses HEAD UI source with current item data to isolate layout.",
		"layouts": layouts, "transitions": rows}
	var json := FileAccess.open(OUT + "fitts-audit.json", FileAccess.WRITE); json.store_string(JSON.stringify(report, "  ")); json.close()
	var csv := FileAccess.open(OUT + "fitts-transitions.csv", FileAccess.WRITE)
	csv.store_csv_line(PackedStringArray(["variant", "scenario", "state", "action", "from", "to", "distance_px", "width_px", "id_bits", "target_on_screen"]))
	for row in rows:
		csv.store_csv_line(PackedStringArray([row.variant, row.scenario, row.state, row.action, row.from, row.to, str(row.distance_px), str(row.width_px), str(row.get("id_bits", "")), str(row.get("target_on_screen", ""))]))
	csv.close()
	var notes := FileAccess.open(OUT + "fitts-audit.md", FileAccess.WRITE)
	notes.store_string("# Shop target audit\n\n960×540 logical pixels. Shannon ID = log2(1 + D/W), using center-to-center D and the target rectangle's central chord along the approach vector for W. Results are relative pointing difficulty in bits, not observed or predicted seconds. Controller focus and keyboard shortcuts are outside this mouse model.\n\n| Layout | Scenario | Action | Mean ID (bits) |\n|---|---|---|---:|\n")
	var groups := {}
	for row in rows:
		if row.state != "before_buy" or row.action == "position_drift": continue
		var key: String = row.variant + "|" + row.scenario + "|" + row.action
		if not groups.has(key): groups[key] = []
		groups[key].append(float(row.id_bits))
	for key in groups:
		var values: Array = groups[key]; var total := 0.0
		for value in values: total += value
		notes.store_string("| %s | %.3f |\n" % [key.replace("|", " | "), total / values.size()])
	notes.store_string("\nDisabled and off-screen targets are retained in the raw geometry output and flagged. HEAD comparison uses the old shop source with current items/build fixtures, so this comparison isolates layout rather than earlier game balance. No human trials or time calibration were performed.\n")
	notes.close()
