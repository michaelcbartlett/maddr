extends SceneTree
## Difficulty 1 ends with Sandra Sinclair (the "psychic" boss) on wave 20 in the isotope lab. She must be defeated:
## the wave timer never lets her escape, and defeating her ends the run as a win through main.gd's real flow.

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

func _frames(arena, n: int) -> void:
	for i in n: arena._process(0.05)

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
	run.new_run()
	run.set_difficulty(1)
	run.wave = int(run.RULES.finale.to)
	scene._start_wave()
	await process_frame
	_check(run.wave == 20 and scene.state == "play", "wave 20 starts")
	_check(arena.level == "isotope_lab" and not arena.arena_level.objective_site._sample.active, "the final fight is in the isotope lab, with the isotope already taken")
	var spec: Dictionary = arena.boss_spec()
	_check(spec.id == "psychic" and spec.name == "SANDRA SINCLAIR" and spec.get("hold", false), "difficulty 1's wave 20 boss is Sandra Sinclair and must be defeated")
	_check(run.unlocks.difficulty_available(2), "reaching wave 20 on difficulty 1 unlocks difficulty 2")

	# Spawn her through the normal boss path (marker at the empty isotope cradle).
	arena.wave_t = arena.wave_dur - 3.5
	_frames(arena, 1)
	var marker = arena.markers.filter(func(m): return m.type == "boss")
	_check(not marker.is_empty() and Vector2(marker[0].x, marker[0].y).distance_to(Heist.Lab.ISOTOPE) < 100.0 and not arena.in_wall(marker[0].x, marker[0].y, 20), "she arrives at the empty isotope cradle on clear floor")
	arena.markers.clear()
	var sandra = arena.make_enemy("boss", Heist.Lab.ISOTOPE.x, Heist.Lab.ISOTOPE.y + 60.0)
	arena.boss = sandra
	_check(sandra.hero == "psychic" and sandra.hero_name == "SANDRA SINCLAIR", "the boss banner and name use Sandra Sinclair")

	# The clock running out does not end the wave or the run while she is alive.
	arena.P.inv = 999.0
	arena.wave_t = 0.05
	_frames(arena, 20)
	_check(not sandra.dead and arena.state == "play" and scene.state == "play", "she never escapes on the timer: the wave stays open")
	_check(not arena.banner_txt.contains("ESCAPED"), "no escape banner")

	# Defeating her clears wave 20 and wins the run.
	arena.hit(sandra, 1.0e9, {})
	_check(sandra.dead and arena.banner_txt.contains("SANDRA SINCLAIR DEFEATED"), "defeating her shows her defeat banner")
	_check(run.unlocks.is_unlocked("item", "hypno") and arena.banner_txt.contains("Hypno Disc"), "Sandra's signature blueprint is secured on the winning hit")
	_frames(arena, 60)
	await process_frame
	_check(scene.state == "over", "defeating her ends the run")
	_check(scene.over_title.text in ["CITY CONQUERED!", "ARENA CLEARED!"], "the run ends as a win (got %s)" % scene.over_title.text)
	_check(run.unlocks.bosses.has(20), "her defeat is recorded as the wave-20 boss reward")

	# Difficulty 2 keeps its own wave 20 boss.
	run.set_difficulty(2)
	_check(arena.boss_spec().id == "ironclad", "difficulty 2 keeps Ironclad on wave 20")
	await process_frame; await process_frame
	scene.free()
	await process_frame
	print("SANDRA FINAL: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
