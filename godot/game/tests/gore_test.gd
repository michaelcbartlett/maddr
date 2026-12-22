extends SceneTree
## Gore: spray, stains, pools, gib rules, machines bleed oil, caps and reset. --render-check also saves a screenshot.
const SCIENTIST = preload("res://character/scientist_sprites.gd")

var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("_run")
func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok: failures += 1; push_error("FAIL: " + label)

func _run() -> void:
	var run = root.get_node("Run"); run.new_run()
	var scene = load("res://game/main.tscn").instantiate(); root.add_child(scene); current_scene = scene
	scene.set_process(false); var a = scene.arena; a.set_process(false); scene._start_wave()
	run.S.crit = 0.0; run.S.lifesuck = 0.0
	var g = a.gore
	var make := func(kind: String, at: Vector2):
		return a.make_enemy(kind, a.P.x + at.x, a.P.y + at.y)
	var cop = make.call("cop", Vector2(90, 0)); cop.hp = 20.0; cop.max_hp = 20.0
	a.hit(cop, 5.0, {"kx": 1.0, "ky": 0.0})
	_check(g.drops.size() >= 8 and g.drops.all(func(d): return d.c == g.FLESH), "a wound sprays more blood")
	for i in 60: g.update(1.0 / 30)
	_check(g.drops.is_empty() and not g.batches.is_empty(), "drops land as stains")
	var sounds = root.get_node("Sfx")
	sounds._last.erase("enemy_death")
	a.hit(cop, 16.0)
	_check(cop.dead and g.pools.size() == 1 and g.pools[0].r >= cop.r * 2.7 and g.gibs.is_empty(), "an ordinary kill leaves a larger pool")
	_check(sounds._last.has("enemy_death"), "an ordinary kill plays a death recording")
	_check(not cop.gfx.get("skip_corpse", false), "an ordinary kill keeps the corpse")
	var torn = make.call("cop", Vector2(-90, 0)); a.explode(torn.x, torn.y, torn.max_hp * 4.0, 40.0, Color.ORANGE)
	_check(torn.dead and g.gibs.size() >= 14 and torn.gfx.get("skip_corpse", false), "explosive overkill throws more gibs")
	g.reset()
	a._sync_villain()
	var k9 = make.call("k9", Vector2(70, 0)); k9.hp = 20.0; k9.max_hp = 20.0
	a.hit(k9, 1.0)
	_check(g.drops.is_empty(), "living dogs do not bleed")
	k9.frozen_t = 2.0; k9.bomb_t = 3.0; k9.disint = true
	var kills: int = run.kills
	var start := Vector2(k9.x, k9.y)
	a.hit(k9, 100.0, {"gib": true, "element": "fire"})
	a.hit(k9, 100.0)
	_check(k9.dead and not k9.targetable() and k9.retreat_t > 0.0 and run.kills == kills + 1, "dog retreats immediately and counts once")
	_check(k9.frozen_t == 0.0 and k9.bomb_t == 0.0 and g.drops.is_empty() and g.pools.is_empty() and g.gibs.is_empty(), "dog retreat bypasses fatal status effects and gore")
	a.time += 0.1; a._sync(0.1)
	_check(k9.x > start.x and k9.gfx.state == "run", "the dog runs away from the player")
	for i in 32: a.time += 0.05; a._sync(0.05)
	_check(not a.enemies.has(k9) and k9.gfx.skip_corpse, "the retreat despawns without a corpse")
	g.reset()
	var dog = make.call("robodog", Vector2(0, 90)); a.hit(dog, dog.max_hp * 3.0)
	_check(g.pools.is_empty() and g.drops.all(func(d): return d.c == g.OIL), "machines spill oil, never blood")
	g.reset()
	var ash = make.call("cop", Vector2(0, -90)); ash.disint = true; a.kill(ash)
	_check(g.drops.is_empty() and g.pools.is_empty(), "a vaporized body leaves no blood")
	var at := Vector2(a.P.x, a.P.y)
	for i in 900:
		g.spray(at, 10, Vector2.ZERO, 3, 100, g.FLESH); g.stain(at, 2, g.FLESH); g.pool(at, 9); g.burst(at, 9, Vector2.ZERO, 1, g.MEAT, g.FLESH)
	_check(g.drops.size() <= g.MAX_DROPS and g.gibs.size() <= g.MAX_GIBS and g.pools.size() <= g.MAX_POOLS and g.batches.size() <= g.MAX_BATCHES, "every list is capped")
	var began := Time.get_ticks_usec()
	for i in 30: g.update(1.0 / 60)
	print("gore update at caps: %.2f ms" % ((Time.get_ticks_usec() - began) / 30000.0))
	g.reset()
	_check(g.drops.is_empty() and g.batches.is_empty() and g.pools.is_empty(), "reset clears everything")
	a.P.inv = 0.0; a.P.hp = 100.0; a.hurt_player(10)
	_check(not g.drops.is_empty(), "the doctor bleeds too")
	g.reset()
	a._sync_villain()
	for colors in [g.OIL, g.FLESH]:
		g.spray(at - Vector2(25, 0), 34.0, Vector2.RIGHT, 1, 0.0, colors)
		g.drops.back().z = 34.0
		g.drops.back().v = Vector2(1000, 0)
		g.update(0.05)
		_check((g.coat_blood > 0.0) == (colors == g.FLESH), "only airborne blood stains the coat on contact")
	var coverage: float = g.coat_blood
	g.update(5.0)
	a._sync_villain()
	_check(g.coat_blood == coverage and a.villain.rig.body.material != null, "blood coverage persists and reaches the coat material")
	var dance_frames: int = SCIENTIST.data().reactions.cackle
	var dance_fps: float = SCIENTIST.REACTION_FPS.cackle
	var synced_frames := true
	a.P.flinch_t = 0.0
	a.P.cackle_t = 1.0
	for frame in dance_frames:
		a.time = (frame + 0.25) / dance_fps
		a._sync_villain()
		var body: Sprite2D = a.villain.rig.body
		synced_frames = synced_frames and body.texture == SCIENTIST.reaction("cackle", a.time)
		synced_frames = synced_frames and body.material.get_shader_parameter("coat_mask_frame") == frame
	_check(synced_frames, "every dance frame uses its matching blood mask")
	var coat_mask: Image = a.villain.rig.CACKLE_COAT_MASK.get_image()
	_check(coat_mask.get_pixel(3 * 128 + 94, 44).r > 0.5 and coat_mask.get_pixel(32, 107).r > 0.5, "the mask covers raised sleeves and low coat tails")
	_check(coat_mask.get_pixel(35, 29).r < 0.5 and coat_mask.get_pixel(3 * 128 + 57, 93).r < 0.5, "the mask excludes hair and trousers")
	a.P.cackle_t = 0.0
	a._sync_villain()
	_check(a.villain.rig.body.material.get_shader_parameter("coat_mask_frame") == -1, "the dance mask clears when the pose ends")
	a.start_wave()
	a._sync_villain()
	_check(g.coat_blood == 0.0 and a.villain.rig.body.material == null, "the next wave starts with a clean coat")
	if "--render-check" in OS.get_cmdline_user_args():
		g.reset()
		for i in 6:
			var e = make.call("cop", Vector2(110, 0).rotated(i * TAU / 6))
			if i % 2: a.explode(e.x, e.y, e.max_hp * 4.0, 30.0, Color.ORANGE)
			else: a.hit(e, e.max_hp * 1.1)
		for i in 60: g.update(1.0 / 60)
		a.booms.clear(); a.parts.clear(); a.nums.clear()
		var last = make.call("cop", Vector2(60, 50)); a.hit(last, last.max_hp * 3.0, {"kx": 1.0})
		for i in 8: g.update(1.0 / 60)
		g.coat_blood = 0.82
		a._sync(0.016); scene.pause_s.visible = false; scene.hud.visible = false
		for i in 4: await process_frame; scene.pause_s.visible = false
		root.get_texture().get_image().save_png("res://test-results/gore.png")
		a.P.cackle_t = 1.0; a.time = 3.25 / dance_fps; a.banner_t = 0.0
		a._sync_villain(); a.ground.queue_redraw(); a.fx_top.queue_redraw()
		await process_frame; await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://test-results/gore-dance.png")
	_blood_gear_checks(a, run)
	print("gore: %d checks, %d failures" % [checks, failures]); quit(1 if failures else 0)

func _blood_gear_checks(a, run) -> void:
	var shoes: Dictionary = run.ITEM.absorbent_shoes
	var boots: Dictionary = run.ITEM.clotting_boots
	_check(run.wave == 1 and run.item_available(shoes) and run.item_available(boots), "both blood items are base shop stock")
	run.scrap = 100
	run.offers = [{"it": shoes, "price": 16, "sold": false}, {"it": boots, "price": 16, "sold": false}]
	_check(run.buy(0) and run.buy(1), "both items can be bought together")
	a.gore.reset()
	var foot := Vector2(a.P.x, a.P.y)
	var target = a.make_enemy("cop", foot.x + 120.0, foot.y)
	target.hp = 100.0; target.max_hp = 100.0
	a.gore.pool(foot, 40.0)
	a.hit(target, 20.0)
	a.P.hp = 30.0; a.P.inv = 0.0
	a.hurt_player(14.0)
	_check(is_equal_approx(target.hp, 73.0) and a.P.hp == 20.0, "blood underfoot grants both bonuses on real hits")
	a.P.y += 25.0
	a.hit(target, 20.0)
	a.P.hp = 30.0; a.P.inv = 0.0
	a.hurt_player(14.0)
	_check(not a.standing_in_blood() and is_equal_approx(target.hp, 53.0) and a.P.hp == 16.0, "both bonuses end as soon as the player leaves the pool")
