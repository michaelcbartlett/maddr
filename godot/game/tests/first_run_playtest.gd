extends "res://game/tests/economy_playtest.gd"
## Full-run sensitivity experiment, not calibrated human win rates.
## --headless --script res://game/tests/first_run_playtest.gd -- --full-game
##   --seeds 77,178,902 --skills expert,reference,slower --profiles offense --policy spend --tag sample
const AimModel = preload("res://game/aim_model.gd")
const SKILLS = {
	"fixed": {"a": 0.15, "b": 0.0, "lag": 0.08, "error": 0.0},
	"expert": {"a": 0.10, "b": 0.08, "lag": 0.05, "error": 0.5},
	"reference": {"a": 0.15, "b": 0.13, "lag": 0.08, "error": 1.0},
	"slower": {"a": 0.22, "b": 0.19, "lag": 0.16, "error": 3.0}
}
var skill := "reference"
var policy := "spend"
var progress := "fresh"
var aim_rng := RandomNumberGenerator.new()
var aim_bias := 0.0
var details := {}
var fingerprints := {}
var violations: Array = []
var navigation_seconds := -1.0
var defense_seconds := -1.0
var defense_clock := 0.0

func _run() -> void:
	if not OS.get_cmdline_user_args().has("--full-game"):
		push_error("Pass --full-game: the shipped demo ends at 15, this experiment measures the full run.")
		quit(1); return
	run = root.get_node("Run")
	run.save_slots = preload("res://game/save_slots.gd").new(true)
	# Recorded audio variants use real-time throttling and global RNG. Keep their cosmetic draws
	# out of accelerated gameplay; synth fallback remains available and has its own generator.
	var sfx = root.get_node("Sfx")
	for group in sfx.GROUPS: sfx._groups[group] = []
	scene = load("res://game/main.tscn").instantiate(); root.add_child(scene); current_scene = scene
	# All combat advances explicitly below. Do not let UI/visual scripts also run on host frames.
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	scene.fit.hide()   # Hidden canvases cannot consume gameplay RNG in draw callbacks.
	scene.set_process(false); arena = scene.arena; arena.set_process(false)
	scene.character_studio = true; arena.character_studio = true; arena.studio_waves = true
	arena.studio_outdoors = true; arena.arena_run = true; arena.campaign_entry = false; arena._studio_allow = true
	isolate_study_input()
	output_dir = ProjectSettings.globalize_path(arg("--output-dir", "res://../.local/first-run-balance"))
	DirAccess.make_dir_recursive_absolute(output_dir); tag = arg("--tag", "sample")
	policy = arg("--policy", "spend")
	progress = arg("--progress", "fresh")
	if progress not in ["fresh", "funded"]:
		push_error("Unknown progression profile"); quit(1); return
	if policy not in ["original", "spend"]:
		push_error("Unknown shopping policy"); quit(1); return
	for file in ["project.godot", "data/rules.json", "data/items.json", "data/enemies.json", "data/ammo.json", "data/frames.json", "game/run.gd", "game/intel.gd", "game/unlocks.gd", "game/main.gd", "game/arena.gd", "game/arena_roster.gd", "game/boss_abilities.gd", "game/enemy.gd", "game/enemy_tactics.gd", "game/aim_model.gd", "game/shot_geometry.gd", "game/shove.gd", "game/phase_dash.gd", "game/consumables.gd", "game/mobility_status.gd", "enemies/enemy_view.gd", "enemies/enemy_corpse.gd", "levels/arena_level.gd", "game/tests/first_run_playtest.gd", "game/tests/economy_playtest.gd"]:
		if not FileAccess.file_exists("res://" + file): continue
		fingerprints[file] = FileAccess.get_file_as_string("res://" + file).sha256_text()
	var last_wave := clampi(int(arg("--waves", "20")), 1, 20)
	for requested_skill in arg("--skills", "reference").split(","):
		if not SKILLS.has(requested_skill):
			push_error("Unknown aim profile: " + requested_skill); quit(1); return
		skill = requested_skill
		for profile in arg("--profiles", "offense").split(","):
			for sd in arg("--seeds", "77").split(","):
				var enemy_script = load("res://game/enemy.gd")
				enemy_script._feel_rng.seed = int(sd) + 12000
				aim_rng.seed = int(sd) + 4000; details.clear(); movement = Vector2.ZERO
				var start := rows.size()
				var result: Dictionary = await super.trial(int(sd), profile, last_wave)
				if result.outcome == "boss_timeout": result.outcome = "probe_time_limit"
				result.skill = skill; result.policy = policy; result.progress = progress
				result.navigation_seconds = navigation_seconds; result.defense_seconds = defense_seconds
				result.banked_intel = run.intel.total(); result.unbanked_intel = run.intel.pending
				result.depot_funded = ["reinforced_clone", "focused_emitter", "stabilized_clone"].filter(func(id): return run.module_unlocked(id))
				result.demo_cleared = result.waves_cleared >= 15
				for index in range(start, rows.size()):
					var row: Dictionary = rows[index]
					row.skill = skill; row.policy = policy
					row.telemetry = details.get(int(row.wave), {}).duplicate(true)
					row.telemetry.boss_defeated = run.unlocks.bosses.has(int(row.wave))
					if int(row.telemetry.get("actual_wave", -1)) != int(row.wave): violations.append("Wave label mismatch")
					var accounted: int = row.bank_before_wave + row.earned - row.shop.spent - row.shop.reroll_spent
					if accounted != int(row.bank_after_shop): violations.append("Scrap conservation failed")
					row.scrap_conserved = accounted == int(row.bank_after_shop)
				trials.append(result); write_report()
				print("FIRST RUN ", JSON.stringify(result))
	release(); scene.free()
	print("FIRST RUN COMPLETE: %d trials; %d wave samples; %d invariant failures" % [trials.size(), rows.size(), violations.size()])
	quit(0 if violations.is_empty() else 1)

func prepare_trial_profile() -> void:
	if progress == "funded":
		# Repeat profile: discovered three projects, banked 16 Intel on prior clears, and invested it.
		# No extra combat stats, starting items or scrap. Eligible modules must still be bought.
		run.note_wave_reached(5)
		for id in ["focused_emitter", "stabilized_clone"]: run.unlocks.collect_blueprint(id)
		run.unlocks.bank_pending()   # their blueprints were dropped and kept by clearing the wave
		run.intel.collect(16)
		for id in ["reinforced_clone", "focused_emitter", "stabilized_clone"]:
			if not run.invest_unlock(id, run.unlock_cost(id)): violations.append("Counterfactual blueprint funding failed")

func isolate_study_input() -> void:
	# A connected controller used in another game must not move, aim or vibrate this bot.
	for action in ACTIONS + ["aim_left", "aim_right", "aim_up", "aim_down"]:
		if InputMap.has_action(action): InputMap.action_erase_events(action)
	root.get_node("Controls").device = -1
	root.get_node("Controls").aim_src = "pad"

func wave_time_limit() -> float:
	return float(arena.wave_dur) + float(arg("--overtime-limit", "300"))

func bot_step(profile: String) -> void:
	root.get_node("Controls").device = -1
	root.get_node("Controls").aim_src = "pad"
	arena.hide()   # _start_wave shows it again; keep every measured canvas hidden before yielding.
	arena.fx_layer.hide()   # CanvasLayer visibility is independent of its Node2D parent.
	arena.process_mode = Node.PROCESS_MODE_DISABLED   # main._show re-enables this at every wave.
	var wave: int = run.wave
	if not details.has(wave):
		defense_clock = 0.0
		details[wave] = {"actual_wave": wave, "start_dps": run.main_gun_dps(), "start_hp": run.D.maxHp,
			"start_items": run.build.items.duplicate(), "start_luck": run.effective_luck() if run.has_method("effective_luck") else 0,
			"boss_seen": false, "boss_max_hp": 0.0, "boss_hp_last_seen": 0.0, "aim_bits_total": 0.0, "aim_acquisitions": 0}
	var info: Dictionary = details[wave]
	if is_instance_valid(arena.boss):
		info.boss_seen = true; info.boss_max_hp = arena.boss.max_hp; info.boss_hp_last_seen = arena.boss.hp
	var old_target = target
	var old_aim: float = arena.P.aim
	var old_wait := acquisition_total
	# Reuse collision-aware movement, normal dash/shove and owned abilities. Replace only aiming.
	super.bot_step(profile)
	acquisition_total = old_wait
	Input.action_release("fire"); Input.action_release("fire_off")
	if not is_instance_valid(target) or target.dead: return
	var shape: Dictionary = View.hurt_shape(target)
	var delta: Vector2 = (shape.high + shape.low) * 0.5 - arena.villain.muzzle_global(0)
	var parameters: Dictionary = SKILLS[skill]
	if target != old_target:
		var width := 2.0 * atan(AimModel.half_width(target, run.shot_radius(run.ammo_id()), delta.angle()) / maxf(1.0, delta.length()))
		var flick := absf(wrapf(delta.angle() - old_aim, -PI, PI))
		var bits := log(1.0 + flick / maxf(0.001, width)) / log(2.0)
		acquire = float(parameters.a) + float(parameters.b) * bits
		aim_bias = deg_to_rad(aim_rng.randfn(0.0, float(parameters.error)))
		info.aim_bits_total += bits; info.aim_acquisitions += 1
	# Parent already decrements acquisition on retained targets.
	else: acquire += DT
	acquire = maxf(0.0, acquire - DT)
	var weight := 1.0 if float(parameters.lag) <= 0.0 else 1.0 - exp(-DT / float(parameters.lag))
	arena.P.aim = lerp_angle(old_aim, delta.angle() + aim_bias, weight)
	if acquire <= 0.0:
		Input.action_press("fire")
		if run.build.off != null and run.build.off.get("kind", "") == "gun": Input.action_press("fire_off")
		# Charge must actually be released to fire; rhythm needs a fresh press after its cue.
		if run.capacitor_id() == "charge_capacitor":
			if float(arena.laser_charge.get(0, 0.0)) >= 1.5: Input.action_release("fire")
			if float(arena.laser_charge.get(-1, 0.0)) >= 1.5: Input.action_release("fire_off")
		elif run.capacitor_id() == "rhythm_capacitor":
			# Wait for the cue, but recover with a normal shot if target acquisition missed it.
			if arena.rhythm_clock.has(0) and float(arena.rhythm_clock[0]) < arena.rhythm_beat(0) - arena.RHYTHM_WINDOW: Input.action_release("fire")
			if arena.rhythm_clock.has(-1) and float(arena.rhythm_clock[-1]) < arena.rhythm_beat(-1) - arena.RHYTHM_WINDOW: Input.action_release("fire_off")
		_weapon_trigger("fire",0,run.ammo_id())
		if run.build.off!=null and run.build.off.get("kind","")=="gun":_weapon_trigger("fire_off",-1,run.ammo_id(run.build.off.ammo))
		if run.ability_required("reload") and arena.weapon_fire.rounds==0:
			for slot in ["x","y"]:
				if run.ability_slot(slot)=="reload":arena.use_ability_slot(slot)
	else: acquisition_total += DT

func _weapon_trigger(action: String, source: int, ammo: String) -> void:
	var held: bool=arena.weapon_fire.main_held if source==0 else arena.weapon_fire.off_held
	if ammo=="pulse":
		var cd: float=arena.gun_cd[0] if source==0 else arena.P.off_cd
		if held or cd>DT:Input.action_release(action)
	elif ammo=="recall_disc":
		var discs: Array=arena.weapon_fire.active_discs(arena,source)
		if not discs.is_empty() and (held or discs[0].returning or float(discs[0].flight_left)>0.0):Input.action_release(action)

func sample_playtest_frame() -> void:
	# Corpses carry real Ebola infection and launch/collision behavior. Advance them with
	# simulated time, rather than freezing them or using host-frame timing.
	for corpse in get_nodes_in_group("enemy_corpses"):
		if not corpse.is_queued_for_deletion(): corpse._process(DT)
		if corpse.is_queued_for_deletion(): corpse.free()

func movement_decision_interval() -> float:
	if navigation_seconds < 0.0: navigation_seconds = maxf(DT, float(arg("--navigation-seconds", "0.13")))
	return navigation_seconds

func defensive_decision_ready() -> bool:
	if defense_seconds < 0.0: defense_seconds = maxf(0.0, float(arg("--defense-seconds", "0")))
	defense_clock -= DT
	if defense_clock > 0.0: return false
	defense_clock = defense_seconds
	return true

func item_value(it: Dictionary, profile: String, wave: int) -> float:
	var value := super.item_value(it, profile, wave)
	if policy == "original": return value
	if float(it.get("add", {}).get("maxHp", 0)) < 0 and float(run.D.maxHp) + float(it.add.maxHp) < 30.0: return 0.0
	for stat in it.get("mul", {}):
		var effect: String = {"poisonMul":"poison", "radMul":"rad", "burnMul":"burn", "minionMul":"mind", "boomMul":"explode"}.get(stat, "")
		if effect != "" and float(run.S.get(effect, 0)) > 0.0: value += (float(it.mul[stat]) - 1.0) * 0.35
	if it.id == "trauma_rig": value += 0.25
	if float(it.get("add", {}).get("luck", 0)) > 0: value += float(it.add.luck) / 100.0 * (1.5 if profile == "economy" else 0.5)
	if float(it.get("add", {}).get("shoveArcAdd", 0)) > 0:
		value += minf(float(it.add.shoveArcAdd), 360.0 - run.shove_arc()) / 360.0 * (0.65 if profile == "defense" else 0.35)
	if it.has("luck_dose"): value += 0.05
	return value

func shop(profile: String, wave: int) -> Dictionary:
	if policy == "original": return super.shop(profile, wave)
	var result := {"purchases": [], "spent": 0, "reroll_spent": 0, "rerolls": 0, "free_rerolls": 0, "locked": ""}
	for decision in 24:
		var best := -1; var best_score := 0.0
		for index in run.offers.size():
			var offer: Dictionary = run.offers[index]
			if offer.sold or not run.item_available(offer.it): continue
			var price: int = offer.price - (run.part_trade_in(offer.it.swap) if offer.it.has("swap") else 0)
			if price > run.scrap: continue
			var score := item_value(offer.it, profile, wave) / maxf(1.0, price)
			if score > best_score: best = index; best_score = score
		if best >= 0:
			var id: String = run.offers[best].it.id; var before: int = run.scrap
			if run.buy(best):
				result.spent += before - run.scrap; result.purchases.append({"id": id, "cost": before - run.scrap}); continue
		var fee := effective_reroll()
		# Keep enough cash for a common purchase after refreshing.
		if fee > 0 and (result.rerolls >= 4 or run.scrap < fee + run.wave_price(14)): break
		var before: int = run.scrap
		if not run.reroll(): break
		result.rerolls += 1; result.reroll_spent += before - run.scrap
		if before == run.scrap: result.free_rerolls += 1
	return result

func write_report() -> void:
	if output_dir == "": return
	var report := {"fingerprints": fingerprints, "skills": SKILLS, "progress": progress, "violations": violations, "runs": trials, "waves": rows,
		"assumptions": {"difficulty": 1, "full_game": true, "fresh": "Unlocks and Intel reset each trial; normal within-run rewards allowed. No health, money, damage or item grants.",
		"model": "Angular Shannon acquisition proxy: a+b*log2(1+angle_change/angular_hit_width). Assumed coefficients and per-target Gaussian aim bias, not calibrated mouse or controller data.",
		"movement": "Same collision-aware 16-heading pickup/threat planner, with exact threat knowledge. Navigation and defensive input polling intervals are independent from aim settings. All arena/UI/FX canvases hidden; automatic scene/arena processing disabled; arena and gameplay corpses advance explicitly at30Hz. Recorded sound variants suppressed to isolate gameplay RNG from real-time audio throttling.",
		"navigation_seconds": navigation_seconds, "defense_seconds": defense_seconds,
		"economy": "Actual combat earnings and actual shops. Original policy or positive-value spending with at most four affordable paid rerolls. Spending does not optimize every synergy.",
		"health": "Actual game restores full HP each wave. Wave 5 can clear on survival. Wave 10 requires defeating Surge, including in overtime.",
		"limits": "Bot outcomes are not human first-attempt clear percentages. Seeds initialize RNG streams, but actions and cache/lifecycle history can diverge. Fresh means zero previous unlocks/Intel; funded is a counterfactual that discovered three depot blueprints and spent 16 previously banked Intel to fund them. No free combat stats/items/scrap. Bot leaves newly banked Intel unspent during a trial. Probe stops after wave duration plus overtime_limit, not a game-imposed boss timeout. Boss-wave seizure/collection fractions are incomplete for early kills. Demo milestone measured at15 without ending full run.", "overtime_limit": float(arg("--overtime-limit", "300"))}}
	var file := FileAccess.open(output_dir.path_join(tag + ".json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "  ")); file.close()
	file = FileAccess.open(output_dir.path_join(tag + ".csv"), FileAccess.WRITE)
	file.store_csv_line(PackedStringArray(["skill", "profile", "seed", "wave", "completed", "hp_end", "max_hp", "damage_taken", "earned", "spent", "reroll_spent", "bank", "purchases", "aim_wait", "boss_seen", "boss_defeated"]))
	for row in rows:
		var info: Dictionary = row.get("telemetry", {})
		file.store_csv_line(PackedStringArray([str(row.get("skill", skill)), row.profile, str(row.seed), str(row.wave), str(row.completed), str(row.hp_end), str(row.max_hp), str(row.damage_taken), str(row.earned), str(row.shop.spent), str(row.shop.reroll_spent), str(row.bank_after_shop), str(row.shop.purchases.size()), str(row.aim_wait), str(info.get("boss_seen", false)), str(info.get("boss_defeated", false))]))
	file.close()
