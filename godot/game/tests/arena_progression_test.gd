extends SceneTree
var failures := 0
func _initialize() -> void: call_deferred("_run")
func check(ok: bool, label: String) -> void:
	if not ok: failures += 1; push_error(label)
func _run() -> void:
	# This regression exercises the full campaign; the public demo has its own ending test.
	ProjectSettings.set_setting("game/demo_enabled",false)
	var scene = load("res://game/main.tscn").instantiate(); root.add_child(scene); current_scene = scene
	scene.set_process(false); scene.arena.set_process(false)
	var run = root.get_node("Run")
	await scene._select_game(1)
	check(scene.arena.arena_run and scene.arena.opening_mission == null, "default menu entry uses the current-style arena")
	for wave in [1, 2, 3, 4, 10, 19, 20]:
		run.wave = wave; scene._start_wave()
		check(scene.arena.wave_t > 0, "wave timer is active")
		check(not scene.arena.in_wall(scene.arena.P.x, scene.arena.P.y, 28), "each arrival stays clear of cover")
		for i in 30: scene.arena.spawn_group()
		var approved: Array=scene.arena.Roster.available(scene.arena,wave).map(func(row):return row[0])
		# Support caps may be reached by these markers; all eligible rows remain approved.
		for marker in scene.arena.markers: check(scene.arena.Roster.ENTRIES.any(func(row):return row[0]==marker.type and wave>=row[1]), "only approved replacements spawn at their introduction wave")
		if wave==1:check(scene.arena.markers.all(func(m):return m.type=="cop"),"wave one keeps only base cops")
		if wave<4:check(scene.arena.markers.all(func(m):return m.type!="det"),"detectives wait until wave four")
		if wave>=2:check(scene.arena.markers.any(func(m):return m.type=="k9"),"dogs join the approved roster from wave two")
		if wave<3:check(scene.arena.markers.all(func(m):return m.type!="swat_shield"),"shield Chargers wait until wave three")
		if wave>=3:check(scene.arena.markers.any(func(m):return m.type=="swat_shield"),"shield Charger introduction is guaranteed from wave three")
		if wave>=4:check(scene.arena.markers.any(func(m):return m.type=="det"),"detective introduction is guaranteed from wave 4")
	scene.arena.arena_dog_ready=true
	for wave in [1,2]:
		run.wave=wave;scene._start_wave()
		for i in 30:scene.arena.spawn_group()
		check(scene.arena.markers.any(func(m):return m.type=="k9")==bool(wave>=2),"approved dogs first join on wave 2")
	scene.arena.arena_dog_ready=false
	run.wave=2;scene._start_wave()
	for i in 30:scene.arena.spawn_group()
	check(scene.arena.markers.all(func(m):return m.type=="cop"),"dog readiness switch can still disable dogs")
	scene.arena.arena_dog_ready = true
	var rhythms := {}
	var layouts := {}
	var mixed := false
	for layout_seed in [29, 179, 580, 901, 1539, 2290, 4127, 6793]:
		run.site_layout_seed = layout_seed
		run.wave = 11
		scene._start_wave()
		var arena = scene.arena
		check(not arena.in_wall(arena.P.x, arena.P.y, 28), "seeded street layouts keep their district arrival clear")
		rhythms[str(arena._wave_pattern.cadence)] = true
		layouts[str(arena.arena_level.props.map(func(p): return [p.kind, p.rect]))] = true
		for i in 16:
			arena.markers.clear()
			arena.spawn_group()
			if not arena.markers.is_empty():
				var first: String = arena.markers.front().type
				mixed = mixed or arena.markers.any(func(m): return m.type != first)
		await process_frame
	check(rhythms.size() >= 3 and mixed, "run seeds vary reinforcement rhythms and produce mixed squads")
	check(layouts.size() == 8, "the same street wave gets distinct layouts across run seeds")
	run.wave = 19; scene._on_cleared()
	check(scene.state == "shop" and run.wave == 20, "wave 19 leads to the final shop")
	scene._start_wave(); scene._on_cleared()
	check(scene.state == "over" and scene.over_title.text == "ARENA CLEARED!", "wave 20 completes the arena run")
	await process_frame;await process_frame;scene.free();await process_frame
	print("ARENA PROGRESSION: %d failures" % failures); quit(1 if failures else 0)
