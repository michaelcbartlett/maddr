extends SceneTree
## Street corners: every wave fills its four blocks, nothing overlaps, the kerbs stay open and no spot is a trap.
const Corners = preload("res://levels/city_corners.gd")
const Street = preload("res://levels/rainy_street.gd")
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("_run")
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok: failures += 1; push_error(label)

func _run() -> void:
	ProjectSettings.set_setting("game/demo_enabled", false)
	var run = root.get_node("Run"); run.save_slots = load("res://game/save_slots.gd").new(true); run.unlocks.persist = false
	var scene = load("res://game/main.tscn").instantiate(); root.add_child(scene); current_scene = scene
	scene.set_process(false); var a = scene.arena; a.set_process(false)
	a.character_studio = true; a.studio_outdoors = true; a.studio_waves = true; a.arena_run = true
	var plans := {}
	for run_index in 3:
		run.new_run()
		for wave in [1, 2, 3, 4, 5, 11, 12, 13, 14, 15]:
			run.wave = wave; scene._start_wave()
			var level = a.arena_level; var tag := "run %d wave %d" % [run_index, wave]
			plans[str(Corners.plan(wave))] = true
			check(level.corner_ground != null and level.corner_ground._patches.size() >= (1 if wave == 5 else 2), tag + " has painted lots")
			var scenery: Array = level.prop_nodes.filter(func(n): return n is Node2D and n.get("record") != null and n.record is Dictionary and Corners.Prop.SPECS.has(n.record.get("kind", "")))
			check(scenery.size() >= 3, tag + " has corner scenery (%d)" % scenery.size())
			var wanted := 0
			for lot in Corners.plan(wave).slice(0, 2): wanted += {"shops": 2, "corner_lot": 1}.get(lot, 0)
			var built := scenery.filter(func(n): return n.record.kind.begins_with("shop")).size()
			if wave != 5: check(built == wanted, tag + " builds every planned shop (%d of %d)" % [built, wanted])
			for i in scenery.size():
				for j in i: check(not (scenery[i].record.rect as Rect2).intersects(scenery[j].record.rect), tag + " scenery never overlaps")
			# The strips either side of the main road hold only the usual street furniture.
			for y in [790.0, 1450.0]:
				for x in range(120, 3100, 90):
					check(not scenery.any(func(n): return (n.record.rect as Rect2).grow(20).has_point(Vector2(x, y))), tag + " kerbs stay clear")
			for x in range(100, 3150, 190):
				for y in [90, 300, 520, 700, 1480, 1700, 1900, 2110]:
					if a.in_wall(x, y, 30.0): continue
					check(not a.nav.path(level.spawn, Vector2(x, y)).is_empty(), tag + " (%d, %d) can be reached" % [x, y])
			check(not a.in_wall(level.spawn.x, level.spawn.y, 36.0), tag + " arrival is open")
	check(plans.size() == 10, "all ten street waves lay the corners out differently")
	scene.free(); await process_frame
	print("CITY CORNERS: %d checks, %d failures" % [checks, failures]); quit(1 if failures else 0)
