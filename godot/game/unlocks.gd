extends RefCounted
## Meta-progression (Dead Cells style): progress that outlives a run and opens alternative STARTING parts and shop modules.
## Every run still starts with Laser + Ray Pistol by default; unlocked parts can be picked on the design screen instead.
## Rules live in data/rules.json "unlocks"; progress is saved to user://unlocks.json.
## Unlockables drop as blueprints from the enemies listed in each rule's "drops" (see Run.blueprint_drops). A grabbed
## blueprint is `pending` until the wave is cleared (bank_pending) and lost on death (discard_pending); once banked it
## is "discovered" (is_unlocked) and shows in the Science menu, where Run.part_ready also requires its science_cost.
##
## Test runs (`--script`, or the `--autoplay` / `--wave` hooks) never touch the player's save: they start empty and
## keep progress in memory only. Tests that check saving set `path` and `persist` themselves.

const SAVE_PATH := "user://unlocks.json"
const VERSION := 2
## Rules that already needed funding before blueprint drops (save version 1); every other v1 unlock is grandfathered.
const V1_FUNDED := ["item:reinforced_clone", "item:focused_emitter", "item:stabilized_clone"]

var path := SAVE_PATH
var persist := true
var best_wave := 0             # highest wave started in any run
var bosses: Array = []         # waves whose boss has been defeated (ints)
var unlocked: Array = []       # part keys, e.g. "ammo:bullet", "frame:rifle"
var fresh: Array = []          # keys unlocked during the current run (cleared by begin_run)
var pending: Array = []        # blueprints grabbed this wave: kept only if the wave is cleared, never saved
var prefunded: Array = []      # keys unlocked before Science funding existed (v1 saves): usable without funding
var rules: Array = []          # [{part, id, science_cost, drops: [{from, chance, min_wave}], need: {case|heist|bank}}]
var highest_difficulty := 1
var heists: Array = []         # difficulty levels (1..5) on which the train heist's vault was reached
var banks: Array = []          # difficulty levels (1..5) on which the bank vault was opened
var difficulty_names: Array = []   # set by Run (for requirement text)
var fresh_difficulty := 0
var _rules_by_key := {}

func _init(unlock_rules: Array = [], test_mode := false) -> void:
	rules = unlock_rules
	var pools := {}
	for rule in rules:
		_rules_by_key[key(rule.part, rule.id)] = rule
		for entry in rule.get("drops", []):
			var source: String = entry.from
			var pool: int = rule.get("pool", 0)
			var group_key := key(source, str(pool))
			if pool != 0 and pools.has(group_key):
				pools[group_key].rules.append(rule)
				continue
			var group := {"entry": entry, "rules": [rule]}
			if not _drop_index.has(source): _drop_index[source] = []
			_drop_index[source].append(group)
			if pool != 0: pools[group_key] = group
	if test_mode: persist = false
	else: load_save()

static func key(part: String, id: String) -> String: return part + ":" + id

func is_unlocked(part: String, id: String) -> bool:
	return rule_for(part, id).is_empty() or unlocked.has(key(part, id))

func rule_for(part: String, id: String) -> Dictionary:
	return _rules_by_key.get(key(part, id), {})

## Display names for drop sources in requirement text (enemy type ids and boss hero ids).
const SOURCE_NAMES := {"cop":"Cops", "k9":"K9 Units", "det":"Detectives", "riot":"Riot Police", "drone":"Police Drones",
	"swat":"SWAT", "undercover":"Undercover Cops", "interceptor":"Interceptors", "swat_shield":"SWAT Shields",
	"robodog":"Robo-Dogs", "guard":"Guards", "tank":"Tanks", "vex_sentry":"Vex Sentries", "vex_mine":"Vex Mines",
	"brute":"Brutes", "medic":"Medics", "police_captain":"Police Captains", "fbi":"FBI Agents",
	"ironclad":"Captain Ironclad", "surge":"Static Surge", "viper":"Velvet Viper", "glacia":"Glacia",
	"vex":"Dr. Violet Vex", "paragon":"Omega Paragon", "witch":"Dr. Violet Hex", "psychic":"Sandra Sinclair"}

static func source_name(source: String) -> String: return SOURCE_NAMES.get(source, source.capitalize())

var _drop_index := {}   # source -> drop groups, keeping live references to rules and odds

func drop_groups(source: String) -> Array: return _drop_index.get(source, [])

## Drop entries of every unlock rule for one enemy source: [{part, id, chance, min_wave}].
func drops_from(source: String) -> Array:
	var out: Array = []
	for group in drop_groups(source):
		var d: Dictionary = group.entry
		for rule in group.rules:
			out.append({"part":rule.part, "id":rule.id, "pool":int(rule.get("pool", 0)), "chance":float(d.get("chance", 0.0)),
				"min_wave":maxi(blueprint_min_wave(rule), blueprint_min_wave(d)),
				"min_difficulty":maxi(int(rule.get("min_difficulty", 1)), int(d.get("min_difficulty", 1)))})
	return out

static func blueprint_min_wave(route: Dictionary) -> int:
	return maxi(int(route.get("min_wave", 1)), int(route.get("drop_min_wave", 1)))

static func meets_blueprint_gate(route: Dictionary, wave: int, difficulty: int) -> bool:
	return wave >= blueprint_min_wave(route) and difficulty >= int(route.get("min_difficulty", 1))

## 0.05 -> "5%", 0.005 -> "0.5%", 0.0001 -> "0.01%".
static func percent(chance: float) -> String:
	var text := String.num(chance * 100.0, 4)
	if text.ends_with(".0"): text = text.left(-2)
	return text + "%"

## Human-readable requirement, e.g. "Blueprint drops from Cops (5%)" / "Open the bank vault on MENACE".
func requirement(part: String, id: String) -> String:
	var r := rule_for(part, id)
	if r.is_empty(): return ""
	var need: Dictionary = r.get("need", {})
	if need.has("heist"):
		var level := int(need.heist)
		var tier: String = difficulty_names[level - 1] if level - 1 < difficulty_names.size() else "difficulty %d" % level
		return "Reach the vault car in the train heist on %s" % tier
	if need.has("bank"):
		var level := int(need.bank)
		var tier: String = difficulty_names[level - 1] if level - 1 < difficulty_names.size() else "difficulty %d" % level
		return "Open the bank vault on %s" % tier
	var routes: PackedStringArray = []
	if r.has("reach_wave"): routes.append("Reach wave %d" % int(r.reach_wave))
	if r.has("boss_reward"):
		if r.has("rematch_chance"):
			routes.append("%s chance for defeating %s again after your first win" % [percent(float(r.rematch_chance)), source_name(r.boss_reward)])
		else:
			routes.append("Guaranteed for defeating %s" % source_name(r.boss_reward))
	if r.has("drops"):
		var sources: PackedStringArray = []
		for d in r.drops:
			var bit := "%s (%s)" % [source_name(String(d.from)), percent(float(d.chance))]
			bit += _blueprint_gate_text(d, r)
			sources.append(bit)
		routes.append(("Shared blueprint pool from " if r.has("pool") else "Blueprint drops from ") + ", ".join(sources))
	if r.has("ironclad_damage"): routes.append("Deal %s damage to wave-5 Ironclad and survive the wave" % percent(float(r.ironclad_damage)))
	if need.has("case"): routes.append("Hidden in museum research cases")
	var gate := _blueprint_gate_text(r).strip_edges()
	if not gate.is_empty(): routes.append(gate.left(1).to_upper() + gate.substr(1))
	return "\n".join(routes)

func _blueprint_gate_text(route: Dictionary, base := {}) -> String:
	var text := ""
	var wave := blueprint_min_wave(route)
	var level := int(route.get("min_difficulty", 1))
	if wave > blueprint_min_wave(base): text += " from wave %d" % wave
	if level > int(base.get("min_difficulty", 1)):
		var name: String = difficulty_names[level - 1] if level <= difficulty_names.size() else "difficulty %d" % level
		text += " on %s or higher" % name
	return text

func begin_run() -> void: fresh = []; pending = []; fresh_difficulty = 0

func difficulty_available(level: int) -> bool:
	return level >= 1 and level <= highest_difficulty

func note_difficulty_wave(level: int, wave: int) -> bool:
	if wave < 20 or level < 1 or level >= 5 or not difficulty_available(level) or highest_difficulty >= level + 1: return false
	highest_difficulty = level + 1
	if not save(): highest_difficulty = level; return false
	fresh_difficulty = highest_difficulty
	return true

## Train heist (game/train_heist.gd): reaching the vault car on a difficulty unlocks that difficulty's reward(s)
## once. Returns the newly unlocked keys (empty when already earned or the save can't be written).
func note_heist(level: int) -> Array:
	var got: Array = []
	for r in rules:
		var k := key(r.part, r.id)
		if int(r.get("need", {}).get("heist", 0)) == level and not unlocked.has(k): got.append(k)
	var first := not heists.has(level)
	if first: heists.append(level)
	if got.is_empty() and not first: return []
	unlocked.append_array(got)
	if not save():
		for k in got: unlocked.erase(k)
		if first: heists.erase(level)
		return []
	fresh.append_array(got)
	return got

## Bank robbery (game/bank_vault.gd): opening the vault on a difficulty unlocks that difficulty's bank reward once.
func note_bank(level: int) -> Array:
	var got: Array = []
	for r in rules:
		var k := key(r.part, r.id)
		if int(r.get("need", {}).get("bank", 0)) == level and not unlocked.has(k): got.append(k)
	var first := not banks.has(level)
	if first: banks.append(level)
	if got.is_empty() and not first: return []
	unlocked.append_array(got)
	if not save():
		for k in got: unlocked.erase(k)
		if first: banks.erase(level)
		return []
	fresh.append_array(got)
	return got

## Grabbing a physical blueprint only carries it: the wave must be cleared (bank_pending) before it is discovered.
## Returns true when the blueprint was picked up (false: no blueprint route, already discovered or already carried).
func can_collect_blueprint(part: String, id: String) -> bool:
	var r := rule_for(part, id)
	return (r.has("drops") or r.has("boss_reward") or r.get("need", {}).has("case")) and not is_unlocked(part, id) and not is_pending(part, id)

func collect_blueprint(id: String, part := "item") -> bool:
	if not can_collect_blueprint(part, id): return false
	pending.append(key(part, id))
	return true

func is_pending(part: String, id: String) -> bool: return pending.has(key(part, id))

## Wave cleared: carried blueprints become discovered (listed in the Science menu). Returns the newly discovered keys.
## If the save can't be written they stay carried for the next attempt.
func bank_pending() -> Array:
	return discover_blueprints(pending)

## Boss rewards are secured immediately. Any unrelated pickups stay at risk until the wave is cleared.
func discover_blueprints(keys: Array) -> Array:
	var got := keys.filter(func(k): return not unlocked.has(k))
	if got.is_empty(): return []
	unlocked.append_array(got)
	if not save():
		for k in got: unlocked.erase(k)
		return []
	for k in got: pending.erase(k)
	fresh.append_array(got)
	return got

## Death (or quitting the run) loses every blueprint carried this wave.
func discard_pending() -> void: pending = []

func note_wave(w: int) -> Array:
	var advanced := w > best_wave
	best_wave = maxi(best_wave, w)
	var discoveries := discover_blueprints(_milestone_rewards())
	if advanced and discoveries.is_empty(): save()
	return discoveries

func _milestone_rewards() -> Array:
	var keys: Array = []
	for rule in rules:
		if (rule.has("reach_wave") and best_wave >= int(rule.reach_wave)) or (rule.has("boss_win_wave") and bosses.has(int(rule.boss_win_wave))):
			keys.append(key(rule.part, rule.id))
	return keys

## Combat research is carried like regular pickups and only banked on a clear.
func note_ironclad_progress(fraction: float) -> Array:
	var rule := rule_for("item", "focused_emitter")
	if not rule.has("ironclad_damage"): return []
	var threshold: float = rule.ironclad_damage
	if (fraction >= threshold or is_equal_approx(fraction, threshold)) and collect_blueprint("focused_emitter"):
		return ["item:focused_emitter"]
	return []

func note_boss(w: int) -> Array:
	if bosses.has(w): return []
	bosses.append(w)
	save()
	return []

func reset() -> void:
	best_wave = 0; bosses = []; unlocked = []; fresh = []; pending = []; prefunded = []; heists = []; banks = []
	highest_difficulty = 1
	fresh_difficulty = 0
	save()

func save() -> bool:
	if not persist: return true
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null: push_warning("unlocks: can't write " + path); return false
	f.store_string(JSON.stringify({"version": VERSION, "best_wave": best_wave, "bosses": bosses, "unlocked": unlocked, "highest_difficulty":highest_difficulty, "heists": heists, "banks": banks, "prefunded": prefunded}, "  "))
	f.flush()
	return f.get_error() == OK

func load_save() -> void:
	best_wave = 0; bosses = []; unlocked = []; fresh = []; pending = []; prefunded = []; heists = []; banks = []
	highest_difficulty = 1; fresh_difficulty = 0
	if not FileAccess.file_exists(path): return
	var j := JSON.new()   # (JSON.parse_string would log an engine error for a damaged file)
	if j.parse(FileAccess.get_file_as_string(path)) != OK or not (j.data is Dictionary):
		push_warning("unlocks: ignoring unreadable " + path); return
	var v: Dictionary = j.data
	highest_difficulty = clampi(int(v.get("highest_difficulty", 1)), 1, 5)
	best_wave = int(v.get("best_wave", 0))
	for b in v.get("bosses", []): bosses.append(int(b))
	for h in v.get("heists", []):
		if not heists.has(int(h)): heists.append(int(h))
	for b in v.get("banks", []):
		if not banks.has(int(b)): banks.append(int(b))
	for k in v.get("unlocked", []):
		if k is String and not unlocked.has(k): unlocked.append(k)
	# Existing records already prove these milestones, including old Surge wins.
	for k in _milestone_rewards():
		if not unlocked.has(k): unlocked.append(k)
	for k in v.get("prefunded", []):
		if k is String and unlocked.has(k) and not prefunded.has(k): prefunded.append(k)
	# v1 saves predate Science funding: parts and modules already unlocked stay usable without paying again.
	if int(v.get("version", 1)) < 2:
		for k in unlocked:
			if not V1_FUNDED.has(k) and not prefunded.has(k): prefunded.append(k)
