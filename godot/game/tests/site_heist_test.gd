extends SceneTree

const Heist = preload("res://game/site_heist.gd")
var failures := 0
var checks := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, message: String) -> void:
	checks += 1
	if ok: return
	failures += 1
	push_error(message)

func _move(arena, to: Vector2) -> void:
	arena.P.x = to.x
	arena.P.y = to.y
	arena.site_heist.update(arena, 0.05)

func _check_lab_layout(arena) -> void:
	for route in [Heist.Lab.INBOUND_ROUTE, Heist.Lab.ACCESS_ROUTE, Heist.Lab.OUTBOUND_ROUTE]:
		for i in range(1, route.size()):
			_check(arena.nav.clear_segment(route[i - 1], route[i], arena.P.r + 8), "Painted route is clear from %s to %s" % [route[i - 1], route[i]])
	for fixture in arena.arena_level.prop_nodes:
		if not fixture.ART.has(fixture.kind): continue
		var sprite: Rect2 = fixture.art_bounds()
		sprite.position += fixture.position
		_check(not sprite.intersects(Heist.Lab.RESEARCH_AISLE) and not sprite.intersects(Heist.Lab.SERVICE_AISLE), "Tall prop art stays out of circulation lanes")
		if fixture.kind.begins_with("bench") or fixture.kind.begins_with("analyzer"):
			_check(Heist.Lab.ANALYSIS.encloses(sprite) or Heist.Lab.PREP.encloses(sprite), "Workstations are inside instrumentation or specimen prep")

func _lab_pattern(arena) -> Array:
	return arena.arena_level.prop_nodes.map(func(fixture): return [fixture.kind, fixture.position])

func _run() -> void:
	ProjectSettings.set_setting("game/demo_enabled", false)
	var run = root.get_node("Run")
	var scene = load("res://game/main.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	scene.set_process(false)
	var arena = scene.arena
	arena.set_process(false)
	arena.character_studio = true
	arena.studio_outdoors = true
	arena.studio_waves = true
	arena.arena_run = true
	var heist = arena.site_heist
	run.new_run()
	var finale_wave: int = run.RULES.finale.to

	run.wave = 12
	scene._start_wave()
	_check(arena.level == "rainy_street" and heist.stage == Heist.Stage.INACTIVE, "The regular street waves do not start either finale objective")
	run.wave = int(run.RULES.finale.from)
	scene._start_wave()
	_check(arena.level == "isotope_lobby", "The isotope chapter begins at reception")
	run.wave = finale_wave - 2
	scene._start_wave()
	_check(arena.level == "isotope_lab" and heist.stage == Heist.Stage.INACTIVE, "Difficulty 1 visits the open lab before the objective wave")
	var arrangement := _lab_pattern(arena)
	_check(arrangement.size() >= 45 and arrangement.filter(func(prop): return prop[0].ends_with("_side")).size() == 2, "The full-size annex includes dense equipment bays and two side-facing workstations")
	_check(arrangement.filter(func(prop): return prop[0] == "pod").size() == 8, "Containment has eight pods in two banks")
	run.wave = finale_wave - 1
	scene._start_wave()
	_check(arena.level == "isotope_lab" and arena.wave_t >= Heist.MIN_DURATION, "Wave 19 begins the timed isotope heist")
	_check(_lab_pattern(arena) == arrangement, "Entering a new lab wave keeps the same equipment arrangement")
	var snapshot: Dictionary = run.run_snapshot()
	run.site_layout_seed = 81 if run.site_layout_seed != 81 else 82
	scene._start_wave()
	_check(_lab_pattern(arena) != arrangement, "A different seed changes the lab arrangement")
	_check(run.restore_snapshot(snapshot), "The wave checkpoint restores its seed")
	scene._start_wave()
	_check(_lab_pattern(arena) == arrangement, "Reloading a checkpoint restores the same lab arrangement")
	_check_lab_layout(arena)
	_check(arena.nav.path(Heist.Lab.SPAWN, Heist.Lab.ISOTOPE).is_empty(), "Containment starts locked")
	_move(arena, Heist.Lab.EXIT)
	_check(heist.stage == Heist.Stage.ACCESS, "Early arrival at the extraction bay does not advance the objective")
	_move(arena, Heist.Lab.CONTROL)
	_check(heist.stage == Heist.Stage.TARGET and not arena.nav.path(Heist.Lab.CONTROL, Heist.Lab.ISOTOPE).is_empty(), "Decon console opens the route to the sample")
	_move(arena, Heist.Lab.ISOTOPE)
	_check(heist.stage == Heist.Stage.EXTRACT and not arena.arena_level.objective_site._sample.active, "The isotope is visibly removed and ready for extraction")
	var before: int = run.scrap
	var payout := floori(run.scrap_f + run.scrap_value(Heist.REWARD))
	_move(arena, Heist.Lab.EXIT)
	_move(arena, Heist.Lab.EXIT)
	_check(heist.stage == Heist.Stage.COMPLETE and arena.state == "clear" and run.scrap == before + payout, "Sample extraction clears the wave and pays exactly once")
	for i in 34: arena._process(0.05)
	_check(scene.state == "shop" and run.wave == finale_wave, "The isotope handoff advances to the elevator wave")
	scene._start_wave()
	_check(arena.level == "isotope_lab" and arena.boss_spec().id == "psychic" and not heist.in_progress() and not arena.arena_level.objective_site._sample.active, "Sandra Sinclair's final fight is back in the lab, with the isotope already taken")

	_check(run.unlocks.difficulty_available(2), "Reaching the first finale unlocks difficulty 2")
	scene._enter_lab()
	scene._launch_from_lab()
	_check(scene.state == "difficulty", "The full game offers unlocked difficulties before a new arena run")
	scene._close_difficulty()
	_check(scene.state == "lab" and scene.lab_s.phase == "idle", "Back returns to a usable lab chamber")
	scene._launch_from_lab()
	scene.difficulty_s._pick(2)
	_check(scene.state == "play" and run.difficulty == 2, "The native difficulty picker can start route 2")
	run.wave = 14
	scene._start_wave()
	_check(arena.level == "rainy_street" and heist.stage == Heist.Stage.INACTIVE and arena.arena_level.objective_site == null, "Difficulty 2 also retains the regular street waves")
	run.wave = finale_wave - 1
	scene._start_wave()
	_check(arena.level == "prison" and heist.stage == Heist.Stage.INACTIVE, "Difficulty 2 survives the prison arena before the rescue")
	run.wave = finale_wave
	scene._start_wave()
	_check(arena.level == "prison" and is_instance_valid(heist.inmate), "Difficulty 2 ends with the prison rescue")
	_check(arena.nav.path(Heist.Prison.CONTROL, Heist.Prison.CELL).is_empty(), "The cell starts locked")
	_move(arena, Heist.Prison.CONTROL)
	_check(heist.stage == Heist.Stage.TARGET and not arena.nav.path(Heist.Prison.CONTROL, Heist.Prison.CELL).is_empty(), "The cell console opens a walkable route")
	_move(arena, Heist.Prison.CELL)
	_check(heist.stage == Heist.Stage.EXTRACT, "Reaching the inmate starts the escort")
	before = run.scrap
	payout = floori(run.scrap_f + run.scrap_value(Heist.REWARD))
	_move(arena, Heist.Prison.EXIT)
	_check(heist.stage == Heist.Stage.EXTRACT and run.scrap == before, "The Doctor cannot extract without the inmate")
	for i in 400:
		heist.update(arena, 0.05)
		if heist.stage == Heist.Stage.COMPLETE: break
	_check(heist.stage == Heist.Stage.COMPLETE and arena.state == "clear" and run.scrap == before + payout, "The inmate can navigate the cellblock and yard and extract once")

	scene._start_wave()
	_check(heist.stage == Heist.Stage.ACCESS and is_instance_valid(heist.inmate), "Restarting the wave restores its closed gate and inmate")
	before = run.scrap
	arena.wave_t = 0.01
	arena._update_play(0.05)
	_check(heist.stage == Heist.Stage.MISSED and arena.state == "clear" and not is_instance_valid(heist.inmate) and run.scrap == before, "Lockdown misses the rescue and awards no heist scrap")
	scene.free()
	await process_frame
	print("SITE HEISTS: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
