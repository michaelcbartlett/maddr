extends SceneTree
## Current arena must award the same persistent progression as the preserved campaign.
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("_run")
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok: failures += 1; push_error(label)
func _run() -> void:
	var run = root.get_node("Run")
	run.save_slots = load("res://game/save_slots.gd").new(true)
	run.unlocks.reset(); run.intel.reset(); run.new_run()
	var scene = load("res://game/main.tscn").instantiate(); root.add_child(scene); current_scene = scene
	scene.set_process(false); scene.arena.set_process(false)
	scene.character_studio = true
	var arena = scene.arena
	arena.character_studio = true; arena.studio_waves = true; arena.arena_run = true; arena._studio_allow = true
	run.wave = 4; scene._start_wave()
	check(not run.unlocks.is_unlocked("ammo", "bullet"), "Reaching a wave no longer unlocks starting parts by itself")
	check(run.unlocks.best_wave == 4, "Current arena records furthest reached wave")
	run.wave = 5; scene._start_wave()
	check(not run.unlocks.is_unlocked("item", "lens"), "Reaching a wave no longer unlocks shop modules by itself")
	# A guaranteed Intel roll proves the live kill path, independently of random seed.
	var original_chance: float = run.RULES.intel.drop_chance
	run.RULES.intel.drop_chance = 1.0
	var foe = arena.make_enemy("cop", arena.P.x + 100, arena.P.y)
	arena.hit(foe, 100000.0, {})
	var dossiers: Array = arena.pickups.filter(func(p): return p.has("intel"))
	check(dossiers.size() == 1, "Current arena kills drop Intel")
	for dossier in dossiers: dossier.x = arena.P.x; dossier.y = arena.P.y
	arena.drop_blueprint("ammo:bullet", Vector2(arena.P.x, arena.P.y))
	for pickup in arena.pickups:
		if pickup.get("blueprint", "") == "bullet": pickup.x = arena.P.x; pickup.y = arena.P.y
	arena._process(1.0 / 30.0)
	check(run.unlocks.is_pending("ammo", "bullet") and not run.unlocks.is_unlocked("ammo", "bullet"), "Arena blueprints stay at risk until round clear")
	check(run.intel.pending == 1 and run.intel.total() == 0, "Arena Intel stays at risk until round clear")
	arena.end_wave()
	while arena.state == "clear": arena._process(1.0 / 30.0)
	var banked: int = 1 + int(run.RULES.intel.get("wave_clear", 1))
	check(run.intel.pending == 0 and run.intel.total() == banked, "Round clear banks collected Science and its clear reward")
	check(run.unlocks.is_unlocked("ammo", "bullet") and run.unlocks.pending.is_empty(), "Round clear secures the carried blueprint")
	run.RULES.intel.drop_chance = original_chance
	arena.drop_blueprint("disint", Vector2(arena.P.x + 100, arena.P.y))
	run.wave = 6; scene._start_wave()
	check(arena.pickups.any(func(p): return p.get("blueprint", "") == "disint"), "Uncollected arena blueprint carries to next wave")
	run.new_run(); scene._start_wave()
	check(not arena.pickups.any(func(p): return p.has("blueprint")), "Blueprint on ground cannot carry into another run")
	check(run.unlocks.is_unlocked("ammo", "bullet") and run.intel.total() == banked, "Starting another run preserves banked progression")
	await process_frame; scene.free()
	print("FRESH RUN PROGRESSION: %d checks; %d failures" % [checks, failures]); quit(1 if failures else 0)
