extends "res://game/tests/first_run_playtest.gd"
## Longitudinal real-combat campaigns. Meta state comes only from preceding actual attempts.
## --headless --path godot --script res://game/tests/progression_campaign_playtest.gd --
##   --full-game --campaign-seeds 77,178,902 --attempts 6 --skills reference,slower,expert
##   --profiles defense --waves 20 --tag longitudinal
const PROJECTS := ["reinforced_clone", "focused_emitter", "stabilized_clone"]
const PROJECT_COSTS := [15, 20, 40]
const UNLOCK_FIELDS := ["best_wave", "bosses", "unlocked", "highest_difficulty", "heists", "banks"]
const INTEL_FIELDS := ["unspent", "alloc", "investments"]
var carried_profile: Dictionary = {}
var campaigns: Array = []
var campaign_id := ""
var attempt_number := 0
var start_stats: Dictionary = {}
var attempt_bosses: Dictionary = {}
var observed_boss: Variant = null
var profile_restores := 0
var report_ready := false

func _run() -> void:
	if not OS.get_cmdline_user_args().has("--full-game"):
		push_error("Pass --full-game: these campaigns measure the full 20-wave run.")
		quit(1); return
	var requested_skills := arg("--skills", "reference,slower,expert").split(",")
	var requested_profiles := arg("--profiles", "defense").split(",")
	var requested_seeds := arg("--campaign-seeds", "77,178,902").split(",")
	var attempt_count := int(arg("--attempts", "6"))
	var last_wave := clampi(int(arg("--waves", "20")), 1, 20)
	if attempt_count < 1:
		push_error("--attempts must be positive"); quit(1); return
	for requested_skill in requested_skills:
		if not SKILLS.has(requested_skill):
			push_error("Unknown aim profile: " + requested_skill); quit(1); return
	for profile in requested_profiles:
		if profile not in ["offense", "defense", "economy"]:
			push_error("Unknown shop profile: " + profile); quit(1); return
	for sd in requested_seeds:
		if not sd.is_valid_int():
			push_error("Invalid campaign seed: " + sd); quit(1); return
	run = root.get_node("Run")
	run.save_slots = load("res://game/save_slots.gd").new(true)
	if run.unlocks.persist or run.intel.persist:
		push_error("Campaign requires in-memory test profiles"); quit(1); return
	# Suppress cosmetic draws governed by real-time audio throttling, as in first_run_playtest.
	var sfx = root.get_node("Sfx")
	for group in sfx.GROUPS: sfx._groups[group] = []
	scene = load("res://game/main.tscn").instantiate(); root.add_child(scene); current_scene = scene
	scene.fit.hide()
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	scene.set_process(false); arena = scene.arena; arena.set_process(false)
	scene.character_studio = true; arena.character_studio = true; arena.studio_waves = true
	arena.studio_outdoors = true; arena.arena_run = true; arena.campaign_entry = false; arena._studio_allow = true
	isolate_study_input()
	policy = "spend"; progress = "longitudinal"
	output_dir = ProjectSettings.globalize_path("res://../.local/difficulty-study")
	DirAccess.make_dir_recursive_absolute(output_dir); tag = arg("--tag", "longitudinal")
	for source_dir in ["data", "game", "enemies", "character", "levels", "fx", "ui"]:
		fingerprint_sources(source_dir)
	fingerprints["project.godot"] = FileAccess.get_file_as_string("res://project.godot").sha256_text()
	for index in PROJECTS.size():
		if run.unlock_cost(PROJECTS[index]) != PROJECT_COSTS[index]:
			violations.append("Project cost differs from study specification: " + PROJECTS[index])
	report_ready = true
	for requested_skill in requested_skills:
		skill = requested_skill
		for profile in requested_profiles:
			for sd in requested_seeds:
				var campaign_seed := int(sd)
				campaign_id = "%s-%s-%d" % [skill, profile, campaign_seed]
				run.unlocks.reset(); run.intel.reset()
				carried_profile = capture_profile()
				var campaign := {"id": campaign_id, "skill": skill, "profile": profile, "seed": campaign_seed, "attempts": [], "initial_profile": carried_profile.duplicate(true)}
				campaigns.append(campaign)
				for index in attempt_count:
					attempt_number = index + 1
					var sd_attempt := campaign_seed + attempt_number * 1009
					var prior_profile := carried_profile.duplicate(true)
					if not same_profile(capture_profile(), prior_profile): violations.append(campaign_id + ": preceding actual profile diverged before funding")
					var previous_bank := bank_from_profile(prior_profile)
					var funding: Array = invest_between_attempts() if index > 0 else []
					var funding_paid := 0
					for payment in funding: funding_paid += int(payment.paid)
					carried_profile = capture_profile()
					var starting_profile := carried_profile.duplicate(true)
					var starting_bank := bank_from_profile(starting_profile)
					var funding_conserved := previous_bank - funding_paid == starting_bank
					if not funding_conserved: violations.append(campaign_id + ": funding Intel conservation failed")
					var enemy_script = load("res://game/enemy.gd")
					enemy_script._feel_rng.seed = sd_attempt + 12000
					aim_rng.seed = sd_attempt + 4000; details.clear(); movement = Vector2.ZERO
					start_stats.clear(); attempt_bosses.clear(); observed_boss = null
					var start_row := rows.size()
					var restore_before := profile_restores
					var result: Dictionary = await super.trial(sd_attempt, profile, last_wave)
					var ending_profile := capture_profile()
					var ending_bank := bank_from_profile(ending_profile)
					var banked_this_attempt: int = run.intel.earned_run
					var bank_conserved := starting_bank + banked_this_attempt == ending_bank
					if not bank_conserved: violations.append(campaign_id + ": earned Intel conservation failed")
					if restore_before + 1 != profile_restores: violations.append(campaign_id + ": profile restoration hook did not run exactly once")
					if not same_profile(starting_profile, carried_profile): violations.append(campaign_id + ": prepared profile unexpectedly mutated")
					var module_purchases: Array = []
					var all_purchases: Array = []
					var seconds := 0.0
					var reached_wave := 0
					for row_index in range(start_row, rows.size()):
						var row: Dictionary = rows[row_index]
						row.campaign_id = campaign_id; row.attempt = attempt_number; row.skill = skill
						row.policy = policy; row.telemetry = details.get(int(row.wave), {}).duplicate(true)
						var encounter: Dictionary = attempt_bosses.get(int(row.wave), {})
						row.telemetry.boss_defeated_this_attempt = bool(encounter.get("defeated", false))
						var accounted: int = row.bank_before_wave + row.earned - row.shop.spent - row.shop.reroll_spent
						row.scrap_conserved = accounted == int(row.bank_after_shop)
						if not row.scrap_conserved: violations.append(campaign_id + ": scrap conservation failed")
						seconds += float(row.seconds); reached_wave = maxi(reached_wave, int(row.wave))
						for purchase in row.shop.purchases:
							var actual: Dictionary = purchase.duplicate(true); actual.wave = row.wave
							all_purchases.append(actual)
							if actual.id in PROJECTS:
								actual.funded_at_start = int(starting_profile.intel.investments.get(actual.id, 0)) >= run.unlock_cost(actual.id)
								if not actual.funded_at_start or not starting_profile.unlocks.unlocked.has("item:" + actual.id):
									violations.append(campaign_id + ": purchased progression module without its preceding discovery and funding")
								module_purchases.append(actual)
					var reached_bosses: Array = []; var defeated_bosses: Array = []
					for boss_wave in attempt_bosses:
						if bool(attempt_bosses[boss_wave].get("seen", false)): reached_bosses.append(boss_wave)
						if bool(attempt_bosses[boss_wave].get("defeated", false)): defeated_bosses.append(boss_wave)
					reached_bosses.sort(); defeated_bosses.sort()
					var discoveries: Array = []
					for discovery in ending_profile.unlocks.unlocked:
						if not starting_profile.unlocks.unlocked.has(discovery): discoveries.append(discovery)
					var cutoff: bool = result.outcome == "boss_timeout"
					if cutoff: result.outcome = "simulation_cutoff"
					result.merge({"campaign_id": campaign_id, "attempt": attempt_number, "campaign_seed": campaign_seed,
						"skill": skill, "policy": policy, "progress": progress, "max_wave": reached_wave,
						"seconds": snappedf(seconds, 0.01), "simulation_cutoff": cutoff,
						"game_failure": result.outcome == "death", "bank_before_funding": previous_bank,
						"start_intel": starting_bank, "end_intel": ending_bank, "actual_earned_run": banked_this_attempt,
						"pending_unbanked_intel": run.intel.pending, "funding_paid": funding_paid, "funding_actions": funding,
						"investments_start": starting_profile.intel.investments.duplicate(true),
						"investments_end": ending_profile.intel.investments.duplicate(true),
						"new_discoveries": discoveries, "boss_reached": reached_bosses, "boss_defeated": defeated_bosses,
						"boss_encounters": attempt_bosses.duplicate(true), "funded_module_purchases": module_purchases,
						"all_purchases": all_purchases, "start_stats": start_stats.duplicate(true),
						"intel_conserved": bank_conserved, "funding_conserved": funding_conserved,
						"profile_start": starting_profile, "profile_end": ending_profile,
						"demo_cleared": int(result.waves_cleared) >= 15}, true)
					trials.append(result); campaign.attempts.append(result)
					# This deep copy is the only meta-state source for the following attempt.
					carried_profile = ending_profile.duplicate(true)
					write_report()
					print("CAMPAIGN ATTEMPT ", JSON.stringify(result))
				campaign.final_profile = carried_profile.duplicate(true)
				var lifetime_earned := 0; var lifetime_paid := 0
				for result in campaign.attempts:
					lifetime_earned += int(result.actual_earned_run); lifetime_paid += int(result.funding_paid)
				campaign.total_banked_intel_earned = lifetime_earned; campaign.total_research_paid = lifetime_paid
				campaign.final_spendable_intel = bank_from_profile(carried_profile)
				campaign.all_intel_accounted_for = lifetime_earned - lifetime_paid == int(campaign.final_spendable_intel)
				if not campaign.all_intel_accounted_for: violations.append(campaign_id + ": lifetime Intel conservation failed")
				write_report()
	release(); scene.free()
	print("CAMPAIGN PLAYTEST COMPLETE: %d campaigns; %d attempts; %d wave samples; %d invariant failures" % [campaigns.size(), trials.size(), rows.size(), violations.size()])
	quit(0 if violations.is_empty() else 1)

func fingerprint_sources(source_dir: String) -> void:
	var base := "res://" + source_dir
	for filename in DirAccess.get_files_at(base):
		if filename.get_extension() in ["gd", "json", "tscn", "tres", "gdshader"]:
			var relative := source_dir.path_join(filename)
			fingerprints[relative] = FileAccess.get_file_as_string("res://" + relative).sha256_text()
	for directory in DirAccess.get_directories_at(base):
		if not directory.begins_with("."): fingerprint_sources(source_dir.path_join(directory))

func capture_profile() -> Dictionary:
	var saved := {"unlocks": {}, "intel": {}}
	for field in UNLOCK_FIELDS:
		var value: Variant = run.unlocks.get(field)
		saved.unlocks[field] = value.duplicate(true) if value is Array or value is Dictionary else value
	for field in INTEL_FIELDS:
		var value: Variant = run.intel.get(field)
		saved.intel[field] = value.duplicate(true) if value is Array or value is Dictionary else value
	return saved

func same_profile(left: Dictionary, right: Dictionary) -> bool:
	return left == right

func bank_from_profile(saved: Dictionary) -> int:
	var total := int(saved.intel.unspent)
	for id in saved.intel.alloc: total += int(saved.intel.alloc[id])
	return total

func prepare_trial_profile() -> void:
	# Parent clears these two objects before calling this hook. Restore precisely the preceding
	# actual attempt's persistent schema, preserving partial funding and every discovery.
	for field in UNLOCK_FIELDS:
		var value: Variant = carried_profile.unlocks[field]
		run.unlocks.set(field, value.duplicate(true) if value is Array or value is Dictionary else value)
	for field in INTEL_FIELDS:
		var value: Variant = carried_profile.intel[field]
		run.intel.set(field, value.duplicate(true) if value is Array or value is Dictionary else value)
	if not same_profile(capture_profile(), carried_profile): violations.append(campaign_id + ": profile roundtrip failed")
	profile_restores += 1

func invest_between_attempts() -> Array:
	var payments: Array = []
	for id in PROJECTS:
		var cost: int = run.unlock_cost(id)
		var before: int = run.intel.investment(id)
		if before >= cost: continue
		# Preserve project order and require its real discovery; no synthetic milestones.
		if run.intel.unspent <= 0: break
		if not run.unlocks.is_unlocked("item", id): continue
		var amount := mini(int(run.intel.unspent), cost - before)
		var bank_before: int = run.intel.total()
		if not run.invest_unlock(id, amount):
			violations.append(campaign_id + ": actual project investment refused: " + id); break
		var paid: int = bank_before - run.intel.total()
		payments.append({"id": id, "requested": amount, "paid": paid, "investment_before": before,
			"investment_after": run.intel.investment(id), "cost": cost, "discovered": true,
			"fully_funded": run.module_unlocked(id)})
		if paid != amount or run.intel.investment(id) - before != paid:
			violations.append(campaign_id + ": project debit mismatch: " + id)
		if run.intel.investment(id) < cost: break
	return payments

func bot_step(profile: String) -> void:
	if start_stats.is_empty():
		start_stats = {"hp": arena.P.hp, "max_hp": run.D.maxHp, "damage": run.D.dmg,
			"scrap": run.scrap, "build": run.build.duplicate(true), "difficulty": run.difficulty}
		if not is_equal_approx(float(run.D.maxHp), 30.0) or not is_equal_approx(float(run.D.dmg), 8.0) or not is_equal_approx(float(arena.P.hp), 30.0):
			violations.append(campaign_id + ": attempt does not start at Doctor 30 HP / 8 damage")
		if run.scrap != 0 or not run.build.items.is_empty() or run.build.ammo != 0 or run.build.frame != 0 or run.build.off != null:
			violations.append(campaign_id + ": nondefault starter or starting grant")
		if not run.intel.alloc.is_empty(): violations.append(campaign_id + ": unexpected depot rigging")
	observed_boss = arena.boss if is_instance_valid(arena.boss) else null
	if is_instance_valid(observed_boss):
		var wave: int = run.wave
		if not attempt_bosses.has(wave): attempt_bosses[wave] = {"seen": true, "defeated": false, "max_hp": observed_boss.max_hp, "min_hp_seen": observed_boss.hp}
		attempt_bosses[wave].min_hp_seen = minf(float(attempt_bosses[wave].min_hp_seen), float(observed_boss.hp))
	super.bot_step(profile)

func sample_playtest_frame() -> void:
	super.sample_playtest_frame()
	# The parent calls this immediately after advancing real combat, before queued frees.
	# Keep the pre-frame boss reference, since arena.boss is cleared in the real kill path.
	if is_instance_valid(observed_boss):
		var wave: int = run.wave
		# Wave cleanup marks a boss who escaped as dead without dealing damage.
		if float(observed_boss.hp) <= 0.0:
			if not attempt_bosses.has(wave): attempt_bosses[wave] = {"seen": true, "max_hp": observed_boss.max_hp}
			attempt_bosses[wave].defeated = true; attempt_bosses[wave].min_hp_seen = 0.0

func write_report() -> void:
	if not report_ready or output_dir == "": return
	var report := {"fingerprints": fingerprints, "engine": Engine.get_version_info(), "arguments": OS.get_cmdline_user_args(),
		"skills": SKILLS, "project_order": PROJECTS, "project_costs": PROJECT_COSTS,
		"violations": violations, "campaigns": campaigns, "attempts": trials, "waves": rows,
		"assumptions": {"difficulty": 1, "dt": DT, "full_game": true, "starting_body": "Doctor, default Laser/Ray Pistol, 30 HP, 8 damage, zero items and scrap every attempt.",
			"meta": "Independent empty profile per campaign. Only actual preceding attempts supply discoveries and banked Intel. All persistent fields are deep-copied through the parent's profile hook. Funding uses Run.invest_unlock between attempts at costs of 15/20/40 Science after discovery. Partial investments persist. Funded modules still require actual shop purchase.",
			"seed": "attempt_seed = campaign_seed + (one-based attempt number)*1009; gameplay, aim and cosmetic feel RNG streams initialized per attempt. Actions and lifecycle history can cause later divergence.",
			"movement": "Inherited collision-aware 16-heading planner with exact nearby threat knowledge, pickup seeking, automatic dash/shove and owned abilities. Navigation and defensive decisions are gated by the reported simulated-time intervals; threat planning remains strong. Skills alter aiming only and are not calibrated human competence levels.",
			"navigation_seconds": float(arg("--navigation-seconds", "0.13")), "defense_seconds": float(arg("--defense-seconds", "0")),
			"source_manifest": "SHA-256 of runtime scripts/scenes/resources under data, game, enemies, character, levels, fx, ui plus project.godot, captured before attempts. Static artwork and import caches are excluded.",
			"shopping": "Inherited first_run positive-value spend policy and actual shop offers/prices; at most four affordable paid rerolls. No forced appearances or purchases.",
			"intel_conservation": "Per attempt: end bank = start bank + actual Intel.earned_run. Between attempts: start bank = preceding end bank - paid project funding. Allocations stay empty. Pending Intel is reported separately and never carried into another attempt.",
			"outcome": "Death is game failure; simulation_cutoff means the probe's wave-duration-plus-overtime cap, not a game loss. wave_limit is deliberate shorter probing. Boss victories are sampled from the actual current encounter's dead/HP state, independent of cumulative unlock achievements.",
			"limits": "Automated sensitivity study, not human win rates or a controlled estimate of progression's causal benefit; attempt seeds differ. Actual game fully restores HP between waves. Wave-20 survival may clear without defeating its optional boss.",
			"overtime_limit": float(arg("--overtime-limit", "300"))}}
	var basename := "campaign-" + tag
	var file := FileAccess.open(output_dir.path_join(basename + ".json"), FileAccess.WRITE)
	if file == null: push_error("Could not open campaign JSON report"); return
	file.store_string(JSON.stringify(report, "  ")); file.close()
	file = FileAccess.open(output_dir.path_join(basename + ".csv"), FileAccess.WRITE)
	if file == null: push_error("Could not open campaign CSV report"); return
	file.store_csv_line(PackedStringArray(["campaign", "skill", "profile", "campaign_seed", "attempt", "attempt_seed", "max_wave", "waves_cleared", "outcome", "seconds", "bank_before_funding", "funding_paid", "start_intel", "actual_earned_run", "end_intel", "pending_intel", "investments", "new_discoveries", "boss_reached", "boss_defeated", "funded_module_purchases", "scrap_earned", "purchase_spend", "reroll_spend", "ending_scrap", "intel_conserved", "funding_conserved"]))
	for result in trials:
		file.store_csv_line(PackedStringArray([result.campaign_id, result.skill, result.profile, str(result.campaign_seed), str(result.attempt), str(result.seed), str(result.max_wave), str(result.waves_cleared), result.outcome, str(result.seconds), str(result.bank_before_funding), str(result.funding_paid), str(result.start_intel), str(result.actual_earned_run), str(result.end_intel), str(result.pending_unbanked_intel), JSON.stringify(result.investments_end), JSON.stringify(result.new_discoveries), JSON.stringify(result.boss_reached), JSON.stringify(result.boss_defeated), JSON.stringify(result.funded_module_purchases), str(result.total_earned), str(result.purchase_spend), str(result.reroll_spend), str(result.ending_scrap), str(result.intel_conserved), str(result.funding_conserved)]))
	file.close()
