extends SceneTree
## Grenade ability upgrades: Satchel-gated shop offers, stacking damage and radius.
var checks := 0
var failures := 0

func _initialize() -> void: call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok: failures += 1; push_error("FAIL: " + label)

func _run() -> void:
	var run = root.get_node("Run"); run.new_run(); run.wave = 6; run.recompute()
	var shrapnel: Dictionary = run.ITEM.grenade_shrapnel; var wide: Dictionary = run.ITEM.grenade_wide
	check(not run.item_available(shrapnel) and not run.item_available(wide), "grenade upgrades stay out of the shop without the Grenade Satchel")
	var base_damage: float = run.grenade_damage(); var base_radius: float = run.grenade_radius()
	check(is_equal_approx(base_radius, 114.0), "starting grenade radius is 114 (20%% over the old 95), got %.1f" % base_radius)
	run.consumables_owned["grenade"] = true; run.recompute()
	check(run.item_available(shrapnel) and run.item_available(wide), "both upgrades can be offered once the Satchel is owned")
	run.build.items.append_array(["grenade_shrapnel", "grenade_shrapnel", "grenade_wide"]); run.recompute()
	check(is_equal_approx(run.grenade_damage(), base_damage * 1.7), "two Shrapnel Casings stack to +70%% damage (%.1f vs %.1f)" % [run.grenade_damage(), base_damage])
	check(is_equal_approx(run.grenade_radius(), base_radius * 1.25), "Wide-Blast Charge adds 25%% radius")
	var shown := false
	for row in run.stats_rows(): shown = shown or String(row[0]).contains("Chem Beaker")
	check(shown, "the build panel lists the upgraded grenade")
	print("GRENADE UPGRADES: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
