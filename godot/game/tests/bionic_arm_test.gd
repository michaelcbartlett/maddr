extends SceneTree
## The default arm shoves. A purchased blade and orb add distinct attacks to the same slot.
const DT := 1.0 / 60.0
var run
var scene
var a
var checks := 0
var failures := 0

func _initialize() -> void: call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + label)

func fund(id: String, part := "item") -> void:
	run.unlocks.collect_blueprint(id, part)
	run.unlocks.bank_pending()
	var cost: int = run.unlock_cost(id, part)
	run.intel.collect(cost)
	check(run.invest_unlock(id, cost, part), "develop " + id)

func buy(it: Dictionary, quality := 1, orb := false) -> bool:
	run.scrap = 2000
	run.offers = [{"it":it, "price":50, "quality":quality, "sold":false}]
	return run.buy(0, orb)

func stage() -> void:
	scene._start_wave()
	a.walls = []
	a.nav.configure([], Vector2(a.AW, a.AH))
	a.spawn_t = 1000
	a.civ_t = 1000
	a.crate_t = 1000
	a.P.x = 800
	a.P.y = 550
	a.P.aim = 0.0
	a.gun_cd[0] = 0.0
	a._sync_villain()

func dog(at: Vector2):
	var enemy = a.make_enemy("k9", at.x, at.y)
	enemy.hp = 500
	enemy.max_hp = 500
	return enemy

func set_stick(axis: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = 0
	event.axis = axis
	event.axis_value = value
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func check_melee() -> void:
	check(not run.item_available(run.ITEM.bionic_arm), "Bionic Arm needs a developed blueprint")
	fund("bionic_arm")
	if not run.CNT.has("bionic_arm"):
		check(buy(run.ITEM.bionic_arm), "purchase the Bionic Arm after development")
	fund("knife")
	fund("katana")
	# A fully funded blueprint may grant a test copy to the active run.
	for id in ["knife", "katana"]:
		if run.CNT.has(id): run.sell(id)
	stage()
	check(run.melee_spec().is_empty() and run.build.off == null, "an empty arm has no automatic attack")
	check(run.stats_rows().any(func(row): return row[0] == "Arm slot" and row[1] == "Shove"), "stats show Shove for an empty arm")
	var start := Vector2(861, 550)
	var foe = dog(start)
	for frame in 60: a._update_melee(DT)
	check(foe.hp == 500, "standing near a foe with the empty arm causes no damage")
	a.shove.press()
	for frame in 25: a.shove.update(a, DT, run, false, 0.0)
	check(foe.x > start.x + 50 and foe.hp == 500, "the shove displaces a foe")
	check(buy(run.ITEM.knife, 2), "a developed knife can be purchased and mounted")
	check(run.melee_spec().kind == "knife" and run.melee_spec().cd < run.ITEM.knife.melee.cd, "rare knife has its own improved cadence")
	stage()
	foe = dog(a.villain.off_shoulder_global() + Vector2(29, 0))
	for frame in 60: a._update_melee(DT)
	check(foe.hp < 500, "the mounted knife attacks nearby foes")
	check(buy(run.ITEM.katana, 4), "a developed sword can be purchased and mounted")
	check(run.melee_spec().kind == "katana" and run.melee_spec().reach > run.ITEM.knife.melee.reach, "sword reaches farther than knife")
	check(run.mount_arm("knife"), "the depot can swap back to the knife")
	run.sell("katana")
	run.sell("knife")
	check(run.melee_spec().is_empty() and not run.has_primary_melee(), "selling both blades returns to shove with the ranged primary")

func check_orb() -> void:
	fund(run.ORB_UPGRADE)
	if run.CNT.has(run.ORB_UPGRADE): run.sell(run.ORB_UPGRADE)
	check(buy(run.ITEM[run.ORB_UPGRADE], 4) and run.orb_mounted(), "buy and mount an epic Serpentine Orb Arm")
	check(run.orb_derived.dmg > run.D.dmg, "epic arm increases base orb damage")
	var main_cd: float = run.D.cd
	var orb_cd: float = run.orb_derived.cd
	check(buy(run.ITEM.fins, 3, true), "shop installs firing upgrade on the orb")
	check(is_equal_approx(run.D.cd, main_cd) and run.orb_derived.cd < orb_cd, "orb rate increases independently")
	orb_cd = run.orb_derived.cd
	check(buy(run.ITEM.fins, 2) and run.D.cd < main_cd and is_equal_approx(orb_cd, run.orb_derived.cd), "main rate increases independently")
	var old_hp: float = run.D.maxHp
	check(buy(run.ITEM.coat, 1, true) and run.D.maxHp > old_hp and run.CNT.has("coat"), "body upgrades still apply to the Doctor")
	fund("bullet", "ammo")
	var bullets: Dictionary = run.PARTS.filter(func(it): return it.swap == "ammo" and run.AMMO[int(it.idx)].id == "bullet")[0]
	check(buy(bullets, 2, true), "orb accepts the same unlockable ammo as the main gun")
	check(run.ammo_id() == "laser" and run.orb_stats.guns[0] == "bullet", "orb ammo swap leaves main ammo equipped")
	var snapshot: Dictionary = run.run_snapshot()
	run.new_run()
	check(run.restore_snapshot(snapshot), "run snapshot restores a mounted orb")
	check(run.orb_mounted() and run.orb_counts.get("fins", 0) == 1 and run.orb_part_quality("ammo") == 2, "restored orb retains upgrades, ammo, and rarity")
	var shop = scene.shop_s
	shop.refresh()
	check(shop.weapon_target_btn.visible, "owning the orb enables the depot selector")
	shop.weapon_target_btn.pressed.emit()
	check(shop.target_orb and shop.stats_box.get_child(0).get_child(1).text == "Bullets", "orb depot view shows its actual fitted ammo")
	stage()
	var controls := root.get_node("Controls")
	controls.device = 0
	controls.aim_src = "pad"
	set_stick(JOY_AXIS_LEFT_X, 1.0)
	set_stick(JOY_AXIS_RIGHT_Y, -1.0)
	for frame in 3: a._update_play(DT)
	set_stick(JOY_AXIS_LEFT_X, 0.0)
	set_stick(JOY_AXIS_RIGHT_Y, 0.0)
	check(a.P.x > 800 and a.projs.any(func(p): return p.source == 0 and p.vx > 0 and absf(p.vy) < 1.0), "movement fires the main gun in the left-stick direction")
	check(a.projs.any(func(p): return a.orb_arm.owns_source(p.source) and p.type == "bullet" and p.vy < 0 and absf(p.vx) < 20.0), "the independent orb fires its own ammo on a perpendicular heading")
	fund("revolver", "frame")
	var revolver: Dictionary = run.PARTS.filter(func(it): return it.swap == "frame" and run.FRAMES[int(it.idx)].id == "revolver")[0]
	check(buy(revolver, 2, true), "orb accepts a rare Revolver frame")
	stage()
	a.orb_arm.rounds = 0
	a.orb_arm.tick(a, 0.25, true, false)
	check(a.orb_arm.rounds == 0 and a.projs.is_empty(), "an empty Orb Arm Revolver waits for manual Reload")
	var reload_slot := "x" if run.ability_slot("x") == "reload" else "y"
	check(a.use_ability_slot(reload_slot), "the equipped Reload action starts the Orb Arm reload")
	check(is_equal_approx(a.ability_cooldown("reload"), 0.17) and is_equal_approx(a.ability_cooldown_max("reload"), 0.17), "rare Orb Arm Revolver uses the quality-adjusted duration in gameplay and the HUD")
	a.orb_arm.tick(a, 0.1, true, false)
	check(a.orb_arm.rounds == 0 and a.projs.is_empty(), "Orb Arm cannot fire mid-reload")
	a.orb_arm.tick(a, 0.1, true, false)
	check(a.orb_arm.rounds == 5 and a.projs.size() == 1, "Orb Arm refills and resumes firing after the short reload")
	check(run.sell("orb:part:frame") > 0, "selling the orb frame restores its starter frame")
	check(run.sell(run.ORB_UPGRADE) == 0, "upgraded orb is protected from accidental sale")
	check(run.sell("orb:part:ammo") > 0 and run.orb_stats.guns[0] == "laser", "selling the orb ammo restores its starter laser")
	check(run.sell("orb:fins") > 0 and run.sell(run.ORB_UPGRADE) > 0 and not run.orb_mounted(), "orb modules refund and the cleared mount can be sold")

func _run() -> void:
	seed(7319)
	run = root.get_node("Run")
	run.save_slots = preload("res://game/save_slots.gd").new(true)
	scene = load("res://game/main.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	a = scene.arena
	a._studio_allow = true
	scene.character_studio = true
	a.character_studio = true
	a.studio_outdoors = true
	a.studio_waves = true
	a.arena_run = true
	a.campaign_entry = false
	run.unlocks.reset()
	run.intel.reset()
	run.new_run()
	check_melee()
	check_orb()
	await process_frame
	scene.free()
	print("BIONIC ARM TESTS: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
