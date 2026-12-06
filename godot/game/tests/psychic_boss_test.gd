extends SceneTree

const Brain = preload("res://game/psychic_boss.gd")
const Abilities = preload("res://game/boss_abilities.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func _run() -> void:
	var run := root.get_node("Run")
	var scene = load("res://game/main.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	scene.set_process(false)
	var a = scene.arena
	a.set_process(false)
	a.character_studio = true
	a.studio_outdoors = true
	a.studio_waves = true
	a.arena_run = true
	run.wave = 20
	a.start_wave()
	a.walls = []
	a.nav.configure(a.walls, Vector2(a.AW, a.AH))
	a.P.x = 1100.0
	a.P.y = 820.0
	a.P.hp = 100.0
	var e = a.make_enemy("boss", 900.0, 820.0)
	_check(e.hero == "psychic" and e.hero_name == "SANDRA SINCLAIR" and a.boss_spec().get("hold", false) and not a.boss_spec().get("optional", false), "difficulty one ends with Sandra Sinclair, who must be defeated")
	e.action_cd = 0.0
	e.tick(0.05)
	_check(e.action_phase == Brain.WINDUP and e.action_dir.is_equal_approx(Vector2.RIGHT), "windup is committed to the visible target's lane")
	a.P.y += 100.0
	e.tick(0.9)
	_check(a.P.hp == 100.0, "sidestepping the warned lane avoids damage")
	e.tick(1.0)
	a.P.y -= 100.0
	e.action_cd = 0.0
	e.tick(0.05)
	_check(e.action_phase == Brain.CLOAK and not e.visible and not e.targetable(), "cloak hides the real enemy and removes targetability")
	_check(e.psychic._projections.size() == 3 and a.enemies.size() == 1, "clear floor shows three visual-only projections")
	var life: float = e.hp
	a.hit(e, 80.0)
	_check(e.hp == life, "damage cannot leak through cloak")
	_check(a.live_foes().is_empty() and a.nearest_foe(900, 820) == null, "arena target scans ignore the cloaked caster")
	_check(Abilities.targets(a, Vector2(900, 820), 700.0).is_empty(), "seeker rockets cannot lock onto an invisible target")
	for i in 35:
		e.tick(0.05)
	_check(e.action_phase == Brain.WINDUP and e.targetable() and e.visible and e.psychic._projections.is_empty(), "attack warning exposes boss and clears fake actors")
	e.tick(0.92)
	_check(a.P.hp < 100.0 and Vector2(a.P.x, a.P.y).distance_to(Vector2(1100, 820)) > 30.0, "unavoided force resolves damage and displacement")
	e.tick(1.0)
	a.P.inv = 0.0
	a.P.x = 1030.0
	a.P.y = 820.0
	e.x = 900.0
	e.y = 820.0
	e.action_cd = 0.0
	e.tick(0.05)
	_check(e.psychic._pulse and e.action_phase == Brain.WINDUP, "close range power uses the radial warning")
	var cover_rect := Rect2(958, 765, 24, 130)
	a.walls = [{"rect": cover_rect, "open": false}]
	a.nav.configure(a.walls, Vector2(a.AW, a.AH))
	var before: float = a.P.hp
	e.tick(0.92)
	_check(a.P.hp == before, "cover breaks the telekinetic line of effect")
	run.difficulty = 2
	_check(a.boss_spec().id == "ironclad", "difficulty two retains its wave twenty boss")
	scene.free()
	await process_frame
	print("PSYCHIC BOSS: %d checks, %d failures" % [checks, failures])
	quit(failures)
