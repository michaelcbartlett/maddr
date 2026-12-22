extends SceneTree
## Shots that land on enemies are audible, and crowds, beams and damage over time stay under control.
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("_run")
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok: failures += 1; push_error(label)

func _run() -> void:
	var run = root.get_node("Run"); run.save_slots = load("res://game/save_slots.gd").new(true); run._slot_memory.clear()
	var scene = load("res://game/main.tscn").instantiate(); root.add_child(scene); current_scene = scene
	scene.set_process(false); var a = scene.arena; a.set_process(false)
	await scene._select_game(1)
	scene._start_wave(); a.teleport_arrival.reset(a); a.walls = []; a.nav.configure([], Vector2(a.AW, a.AH))
	run.S.crit = 0.0; run.S.lifesuck = 0.0
	var sounds = root.get_node("Sfx")
	var names := ["laser_hit", "bullet_hit", "metal_hit", "crit_hit", "enemy_death", "machine_death"]
	for group in names: check(sounds._variants(group).size() >= 3, group + " has several recordings")
	var quiet := func():
		for group in names: sounds._last.erase(group)
	var heard := func() -> Array: return names.filter(func(group): return sounds._last.has(group))
	var clear := func():   # as the arena does between waves, so no corpses outlive the scene
		for e in a.enemies: e.gfx.skip_corpse = true; e.queue_free()
		a.enemies.clear()
	var spawn := func(kind: String):
		clear.call()
		var e = a.make_enemy(kind, a.P.x + 200, a.P.y); e.arrival_t = 0.0; e.hp = 1000.0; e.max_hp = 1000.0
		return e
	var shot := {"source": 0, "proc": true, "kx": 0.4, "ky": 0.0}
	var laser := shot.merged({"laser": true})

	var cop = spawn.call("cop")
	quiet.call(); a.hit(cop, 5.0, laser); check(heard.call() == ["laser_hit"], "a laser hit sizzles")
	quiet.call(); a.hit(cop, 5.0, shot); check(heard.call() == ["bullet_hit"], "a bullet hit thumps")
	quiet.call(); a.hit(cop, 5.0, shot.merged({"crit": true})); check(heard.call() == ["bullet_hit", "crit_hit"], "a critical adds an accent")
	var channel: int = sounds._next
	for i in 8: a.hit(cop, 5.0, shot)
	check(sounds._next == channel, "a burst of simultaneous hits is throttled to one sound")
	quiet.call(); a.hit(cop, 5.0, {"element": "radiation", "source": 0}); a.hit(cop, 5.0)
	check(heard.call().is_empty(), "status and indirect damage stay quiet")

	# A real projectile in flight, well beyond point-blank range.
	cop = spawn.call("cop"); quiet.call(); a.projs.clear()
	a.projs.append({"type": "bolt", "x": cop.x - 80.0, "y": a.body_middle(cop).y, "vx": 900.0, "vy": 0.0, "r": 4.0, "dmg": 5.0, "mul": 1.0, "pierce": 0,
		"life": 1.0, "hit": {}, "spin": 0.0, "bounces": 0, "trail": PackedVector2Array(), "color": Color.RED, "source": 0, "shot": 0})
	for i in 20: a._update_projs(1.0 / 60.0)
	check(cop.hp < 1000.0 and heard.call() == ["laser_hit"], "a laser bolt is heard when it lands at range")

	var swat = spawn.call("swat_shield"); swat.aim_dir = Vector2.LEFT
	quiet.call(); a.hit(swat, 5.0, laser); check(heard.call() == ["metal_hit"], "a blocked shot clangs off the shield")
	swat.aim_dir = Vector2.RIGHT
	quiet.call(); a.hit(swat, 5.0, laser); check(heard.call() == ["laser_hit"], "a shot from behind reaches the body")

	var drone = spawn.call("drone"); quiet.call(); a.hit(drone, 5.0, shot); check(heard.call() == ["metal_hit"], "robots sound metallic")
	quiet.call(); a.hit(drone, 1e6, shot); check(drone.dead and heard.call().has("machine_death") and not heard.call().has("enemy_death"), "robots break instead of crying out")
	cop = spawn.call("cop"); quiet.call(); a.hit(cop, 1e6, laser); check(cop.dead and heard.call().has("enemy_death"), "a kill is heard")
	cop = spawn.call("cop"); cop.ally = true; quiet.call(); a.kill(cop); check(heard.call().is_empty(), "an ally's death is not a kill cue")

	# Sustained beam: one loop instead of a cue per tick, ending soon after contact does.
	cop = spawn.call("cop"); quiet.call()
	a.hit(cop, 1.0, laser.merged({"beam": true, "pfm": 0.2}))
	check(heard.call().is_empty(), "beam ticks play no one-shot hits")
	a.beam_audio.update(a, true, 1.0 / 60.0)
	var contact = a.beam_audio._contact
	check(contact != null and contact.stream.loop_mode == AudioStreamWAV.LOOP_FORWARD and a.beam_audio._contact_t > 0.0, "beam contact runs a loop")
	for i in 12: a.beam_audio.update(a, true, 1.0 / 60.0)
	check(not contact.playing and a.beam_audio._contact_t == 0.0, "the sizzle stops when the beam leaves the target")
	a.beam_audio.touch(); a.beam_audio.reset(); check(a.beam_audio._contact_t == 0.0, "a reset clears beam contact")
	# Effect cues rotate through their takes, tuned ones hold their pitch, and a free voice is always preferred.
	for player in sounds._players: player.stop()
	check(sounds._cue_takes("boom").size() >= 3 and sounds._cue_takes("hurt").size() >= 3, "common cues have several takes")
	var previous := -1; var repeated := false
	for i in 12:
		sounds._last.erase("boom"); sounds.play("boom")
		if sounds._last_variant.boom == previous: repeated = true
		previous = sounds._last_variant.boom
	check(not repeated, "a cue never plays the same take twice running")
	sounds.play("key"); check(sounds._players[posmod(sounds._next - 1, sounds._players.size())].pitch_scale == 1.0, "musical cues stay in tune")
	for player in sounds._players: player.stop()
	sounds._next = 0; sounds.play("win"); sounds._next = 0; sounds.play("hurt")
	check(sounds._players[0].stream == sounds._streams["win"], "a new effect does not cut off a sting while voices are free")
	for cue in sounds.P: check(not sounds._cue_takes(cue).is_empty(), cue + " plays a recording, not the fallback synth")
	check(AudioServer.get_bus_effect_count(AudioServer.get_bus_index("SFX")) == 1 and AudioServer.get_bus_effect_count(0) == 1, "the mix is protected from clipping")
	for player in sounds._players: player.stop(); player.stream = null
	clear.call(); await process_frame; scene.free(); await process_frame
	print("HIT SOUNDS: %d checks, %d failures" % [checks, failures]); quit(1 if failures else 0)
