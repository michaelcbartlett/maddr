extends SceneTree
## Default-game Bionic Arm: a purchased bare fist protects a stationary player without firing.
const DT := 1.0 / 60.0
const ACTIONS := ["move_left", "move_right", "move_up", "move_down", "fire", "fire_off", "dash", "shove", "consume", "boss_action", "detonate"]
var run: Node
var scene
var a
var checks := 0
var failures := 0

func _initialize() -> void: call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok: failures += 1; push_error("FAIL: " + label)

func release() -> void:
	for action in ACTIONS: Input.action_release(action)

func buy(id: String) -> bool:
	var price: int = run.wave_price(run.ITEM[id].c)
	run.scrap = price
	run.offers = [{"it":run.ITEM[id], "price":price, "sold":false}]
	return run.buy(0)

func setup(arm := true) -> void:
	release(); run.new_run(); run.unlocks.reset(); run.intel.reset()
	if arm: check(buy("bionic_arm"), "common Bionic Arm can be bought through the normal shop")
	scene._start_wave(); a.walls = []; a.nav.configure([], Vector2(a.AW, a.AH))
	a.spawn_t = 1000; a.civ_t = 1000; a.crate_t = 1000
	a.P.x = 800; a.P.y = 550; a.P.aim = 0.0
	run.S.crit = 0.0; a._sync_villain()

func dog(at: Vector2, hp := 500.0):
	var enemy = a.make_enemy("k9", at.x, at.y)
	enemy.hp = hp; enemy.max_hp = hp
	return enemy

func melee(seconds: float) -> void:
	for frame in ceili(seconds / DT): a._update_melee(DT)

func world(seconds: float) -> void:
	for frame in ceili(seconds / DT): a._process(DT)

func _run() -> void:
	seed(7319)
	run = root.get_node("Run"); run.save_slots = preload("res://game/save_slots.gd").new(true)
	scene = load("res://game/main.tscn").instantiate(); root.add_child(scene); current_scene = scene
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	a = scene.arena; a._studio_allow = true
	scene.character_studio = true; a.character_studio = true; a.studio_outdoors = true
	a.studio_waves = true; a.arena_run = true; a.campaign_entry = false
	root.get_node("Controls").aim_src = "pad"
	check(not run.melee_enabled(), "regression runs with the shipped melee setting disabled")
	setup(false)
	check(run.item_available(run.ITEM.bionic_arm), "Bionic Arm remains available in the default shop")
	var unarmed = dog(a.villain.off_shoulder_global() + Vector2(35, 0))
	melee(1.0)
	check(unarmed.hp == unarmed.max_hp, "a new run receives no automatic fist before buying the arm")

	# Run normal enemy movement, bite attacks and combat updates; hold no input and keep normal player HP.
	for heading in [0.0, PI * 0.5, PI, -PI * 0.5]:
		setup()
		var start := Vector2(a.P.x, a.P.y)
		var attacker = dog(start + Vector2.from_angle(heading) * 190.0, 60.0)
		var start_distance: float = start.distance_to(Vector2(attacker.x, attacker.y))
		world(1.8)
		if not attacker.dead and attacker.hp == 60.0:
			print("UNHIT DOG ", {"heading":heading,"player":start,"dog":Vector2(attacker.x,attacker.y),"shoulder":a.villain.off_shoulder_global(),"distance":a.villain.off_shoulder_global().distance_to(Vector2(attacker.x,attacker.y)),"melee_t":a.P.melee_t,"melee_cd":a.P.melee_cd})
		check(attacker.dead or attacker.hp < 60.0, "standing player auto-punches an approaching dog from angle %.2f" % heading)
		check(start.distance_to(Vector2(attacker.x, attacker.y)) < start_distance, "dog actually approaches during full combat updates")
		check(Vector2(a.P.x, a.P.y) == start and not Input.is_action_pressed("fire") and not Input.is_action_pressed("fire_off"), "automatic protection needs neither movement nor held fire")
		check(a.P.hp > 0.0, "standing player survives the dog approach with normal health")

	setup()
	check(not run.melee_spec().is_empty() and run.build.off == null, "purchasing an empty arm enables its bare fist")
	check(run.stats_rows().any(func(row): return row[0] == "Arm slot" and row[1].contains("Auto punch")), "stats identify the bare arm's automatic punch")
	var target = dog(a.villain.off_shoulder_global() + Vector2(35, 0))
	var hit_times: Array[float] = []; var before: float = target.hp
	for frame in 135:
		a._update_melee(DT)
		if target.hp < before:
			hit_times.append((frame + 1) * DT); before = target.hp
	check(hit_times.size() >= 3, "bare fist repeats attacks while a foe remains in reach")
	if hit_times.size() >= 2:
		check(hit_times[1] - hit_times[0] >= 0.72 - DT, "automatic punches respect their normal cooldown")
		check(hit_times[1] - hit_times[0] <= 0.72 + DT * 2.0, "a ready fist does not wait for another input")

	setup()
	var origin: Vector2 = a.villain.off_shoulder_global()
	var ally = dog(origin + Vector2(25, 0)); ally.ally = true
	var civilian = a.make_enemy("civ", origin.x + 30, origin.y); civilian.hp = 500; civilian.max_hp = 500
	melee(1.0)
	check(ally.hp == 500 and civilian.hp == 500 and a.P.melee_t == 0.0, "allies and civilians neither trigger nor receive automatic punches")

	setup()
	origin = a.villain.off_shoulder_global()
	var blocked = dog(origin + Vector2(30, 0))
	a.walls = [{"rect":Rect2(origin + Vector2(10, -8), Vector2(8, 16)), "open":false}]
	melee(0.4)
	check(blocked.hp == 500 and a.P.melee_t == 0.0, "a wall blocks fist target acquisition and damage")
	var reachable = dog(origin + Vector2(0, 40))
	melee(0.5)
	check(reachable.hp < 500 and blocked.hp == 500, "a nearer blocked foe cannot starve a reachable target")

	for mount in ["offhand", "time_freeze", "proximity_bomb", "seeker_rack", "shrink_ray", "freeze_ray"]:
		setup()
		if mount == "seeker_rack":
			run.unlocks.collect_blueprint(mount); run.wave = 5
		check(buy(mount), "owned arm can buy and mount " + mount)
		target = dog(a.villain.off_shoulder_global() + Vector2(35, 0))
		melee(1.0)
		check(target.hp == 500 and run.melee_spec().is_empty(), "mounted " + mount + " excludes the bare fist")
		check(run.sell(mount) > 0 and run.build.off == null and not run.melee_spec().is_empty(), "selling " + mount + " restores the bare fist")

	setup()
	for id in ["knife", "katana", "whip", "servos", "extender", "knuckles", "berserker"]:
		check(not run.item_available(run.ITEM[id]), "primary and mounted melee content stays disabled: " + id)
	check(run.primary_melee_spec().is_empty() and not run.has_primary_melee(), "automatic fist does not enable a primary melee weapon")
	check(run.unlocks.persist == false and run.intel.persist == false, "arm regression keeps player progression in memory")
	release(); scene.free()
	print("BIONIC ARM TESTS: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
