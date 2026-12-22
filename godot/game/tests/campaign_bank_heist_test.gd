extends SceneTree
## The optional vault robbery in the campaign bank (waves 6-10) and the civilians on the street and in the lobby.
## Uses its own save file; the player's user://unlocks.json is never touched.
const Bank = preload("res://levels/bank_hall.gd")
const SAVE := "user://campaign_bank_selftest.json"
var checks := 0
var failures := 0
var run
var scene
var a

func _initialize() -> void: call_deferred("_run")
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok: failures += 1; push_error(label)

func _start(wave: int) -> void:
	run.wave = wave; scene._start_wave()
	a.spawn_t = 1000; a.crate_t = 1000; a.P.inv = 1000
	for e in a.enemies: if not e.civ: e.dead = true

func _civilians() -> Array: return a.enemies.filter(func(e): return e.civ and not e.dead)

func _go(at: Vector2) -> void:
	a.P.x = at.x; a.P.y = at.y; a.bank_vault.update(a, 0.016)

func _run() -> void:
	ProjectSettings.set_setting("game/demo_enabled", false)
	seed(77)
	run = root.get_node("Run"); run.save_slots = load("res://game/save_slots.gd").new(true)
	run.unlocks.path = SAVE; run.unlocks.persist = true; run.unlocks.reset(); run.new_run()
	scene = load("res://game/main.tscn").instantiate(); root.add_child(scene); current_scene = scene
	scene.set_process(false); a = scene.arena; a.set_process(false)
	a.character_studio = true; a.studio_outdoors = true; a.studio_waves = true; a.arena_run = true
	var bv = a.bank_vault

	# ---- who shows up where ----
	_start(2)
	check(_civilians().size() == int(run.RULES.civilians.street) and not bv.active, "pedestrians walk the street, with no robbery there")
	check(_civilians().all(func(e): return not e.bank), "pedestrians can run off the edge of the street")
	check(a.wave_sprite_kinds(2).has("civ_suit"), "civilian art is loaded before the wave starts")
	for i in 40: a._update_civilians(1.0)
	check(_civilians().size() <= int(run.RULES.civilians.street), "pedestrians never crowd the street")
	_start(17)
	check(_civilians().is_empty() and a.civilian_cap(17) == 0, "finale sites have no bystanders")

	# ---- the robbery is optional ----
	for wave in range(6, 11):
		_start(wave)
		check(bv.active and bv.hall and _civilians().size() == int(run.RULES.civilians.bank), "wave %d offers the vault and has customers" % wave)
		check(_civilians().all(func(e): return not a.in_wall(e.x, e.y, e.r) and e.bank), "customers stand on open floor, locked in")
		check(not a.in_wall(bv.door.x, bv.door.y, a.P.r), "the vault's doorstep is walkable")
		check(a.nav.path(a.arena_level.spawn, bv.door).size() > 0, "the vault can be reached")
	_start(6); a.wave_t = 0.0; a.enemies.filter(func(e): return e.boss).map(func(e): e.dead = true)
	a._update_play(0.016)
	check(a.state == "clear", "ignoring the robbery never holds up the wave")

	# ---- first vault: a blueprint ----
	_start(7)
	bv.update(a, 0.016)
	check(bv.holder != null and bv.target() == Vector2.INF, "someone has the key, and the HUD does not give them away")
	check(run.bank_blueprint_waiting(), "the first vault still holds a blueprint")
	var holder = bv.holder
	_go(Vector2(holder.x + holder.r, holder.y))
	check(bv.has_key and not holder.dead and not holder.has_key, "catching the holder takes the key without harming them")
	check(bv.has_key and bv.target() == bv.door, "the pointer leads to the vault")
	_go(bv.door + Vector2(0, 20))
	check(bv.opened and bv.unlocked and bv.reward == "vault_plating" and bv.payout == 0, "the first vault gives the rare blueprint")
	check(run.unlocks.is_unlocked("item", "vault_plating") and run.build.items.has("vault_plating"), "the blueprint is saved and a copy is fitted")
	var vault = a.arena_level.prop_nodes.filter(func(n): return n.get("kind") == "bank_vault")[0]
	check(vault.sprite.texture == vault.Art.texture("vault_open"), "the vault door stands open")
	check(a.state == "play", "the wave carries on afterwards")
	_start(8)
	check(not bv.active, "one robbery per run")
	check(a.arena_level.prop_nodes.filter(func(n): return n.get("kind") == "bank_vault")[0].sprite.texture == vault.Art.texture("vault_open"), "the vault stays open for the rest of the run")

	# ---- later runs: scrap ----
	run.new_run(); _start(9); bv.update(a, 0.016)
	check(bv.active and not run.bank_blueprint_waiting(), "a new run brings the vault back, now full of scrap")
	bv.holder.dead = true; bv.update(a, 0.016)
	check(bv.key_pos != null and bv.target() == bv.key_pos, "the key also falls if its holder is dropped, and the pointer marks it")
	_go(bv.key_pos); _go(bv.door + Vector2(0, 20))
	var cash: Array = a.pickups.filter(func(p): return p.has("cash"))
	var total: float = cash.reduce(func(sum, p): return sum + p.v, 0.0)
	check(bv.payout == run.bank_payout() and bv.payout >= 200 and absf(total - bv.payout) < 0.5, "a repeat vault spills a large payout (%d)" % bv.payout)
	check(cash.all(func(p): return p.vy > 0.0), "the cash flies into the lobby, not into the wall")

	# ---- civilian art ----
	for kind in EnemyArt.CIVPALS:
		check(EnemyArt.sheet("civ_" + kind).frames.has("idle"), "civ_%s has art" % kind)

	run.unlocks.reset(); DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	print("CAMPAIGN BANK HEIST: %d checks, %d failures" % [checks, failures])
	scene.free(); await process_frame
	quit(1 if failures else 0)
