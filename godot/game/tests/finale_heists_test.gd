extends SceneTree
## The rooftop, police HQ and spy HQ heists: every room is reachable, the locked room opens at the control,
## and taking the item to the exit clears the wave and pays once.
const Heist = preload("res://game/site_heist.gd")
const Site = preload("res://levels/finale_site.gd")
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("_run")
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok: failures += 1; push_error(label)

func _run() -> void:
	ProjectSettings.set_setting("game/demo_enabled", false)
	var run = root.get_node("Run"); run.save_slots = load("res://game/save_slots.gd").new(true); run.unlocks.persist = false; run.new_run()
	var scene = load("res://game/main.tscn").instantiate(); root.add_child(scene); current_scene = scene
	scene.set_process(false); var a = scene.arena; a.set_process(false)
	a.character_studio = true; a.studio_outdoors = true; a.studio_waves = true; a.arena_run = true
	var heist = a.site_heist
	for pair in [[3, "rooftop"], [4, "police"], [5, "spyhq"]]:
		var id: String = pair[1]; var data: Dictionary = Site.SITES[id]
		for layout in [1, 7, 42, 999]:
			run.difficulty = pair[0]; run.site_layout_seed = layout
			run.wave = 17; scene._start_wave()
			var room_names := {}
			for room in data.rooms:
				var spot: Vector2 = a.safe_landing((room[1] as Rect2).get_center(), 24.0, Vector2.INF)
				room_names[heist.site.zone_label(spot)] = true
				check(spot.is_finite() and not a.nav.path(data.spawn, spot).is_empty(), "%s: %s can be reached (layout %d)" % [id, room[0], layout])
			check(room_names.size() == data.rooms.size(), "%s: every room is named" % id)
			for at in [data.spawn, data.control, data.target, data.exit]: check(not a.in_wall(at.x, at.y, 24.0), "%s: %s is open floor (layout %d)" % [id, at, layout])
			for door in data.doors + [data.gate]: check(not a.in_wall(door.get_center().x, door.get_center().y, 40.0), "%s: doorway %s is clear" % [id, door])
			# Losing any one doorway (a horde in it) still leaves a way round to every open room.
			for door in data.doors:
				a.walls.append({"rect": door, "open": false}); a.nav.configure(a.walls, Vector2(a.AW, a.AH))
				for room in data.rooms:
					if (room[1] as Rect2).has_point(data.target): continue
					var spot: Vector2 = a.safe_landing((room[1] as Rect2).get_center(), 24.0, Vector2.INF)
					check(not a.nav.path(data.spawn, spot).is_empty(), "%s: %s has a second way out past %s" % [id, room[0], door])
				a.walls.pop_back()
		run.wave = 20; scene._start_wave()
		check(heist.stage == Heist.Stage.ACCESS and a.wave_t >= Heist.MIN_DURATION, "%s: the objective starts on wave 20" % id)
		check(a.nav.path(data.control, data.target).is_empty(), "%s: the room starts locked" % id)
		for at in [data.exit, data.control, data.target]:
			a.P.x = at.x; a.P.y = at.y; heist.update(a, 0.05)
			if at == data.exit: check(heist.stage == Heist.Stage.ACCESS, "%s: the exit does nothing early" % id)
			if at == data.control: check(heist.stage == Heist.Stage.TARGET and not a.nav.path(data.control, data.target).is_empty(), "%s: the control opens the room" % id)
		check(heist.stage == Heist.Stage.EXTRACT and not heist.site.item.visible, "%s: the item is taken" % id)
		check(not a.nav.path(data.target, data.exit).is_empty(), "%s: there is a way out" % id)
		var before: int = run.scrap; a.P.x = data.exit.x; a.P.y = data.exit.y; heist.update(a, 0.05); heist.update(a, 0.05)
		check(heist.stage == Heist.Stage.COMPLETE and a.state == "clear" and run.scrap > before, "%s: escaping clears the wave and pays" % id)
		scene._start_wave(); a.enemies.clear(); a.wave_t = 0.01; a._update_play(0.05)
		check(heist.stage == Heist.Stage.MISSED, "%s: running out of time misses the heist" % id)
	scene.free(); await process_frame
	print("FINALE HEISTS: %d checks, %d failures" % [checks, failures]); quit(1 if failures else 0)
