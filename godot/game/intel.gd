extends RefCounted
## Science (shown to players as "Science"; the code, save file and rules key keep the old name "intel"): a meta
## currency that outlives runs (like game/unlocks.gd). Cops sometimes drop a Science dossier;
## collected dossiers remain at risk until the round is survived. Banked points can fund discovered blueprints
## or be assigned to shop modules to "rig the depot": every assigned point on a
## module raises its weight whenever offers are rolled. Points can be moved freely: removing one returns it to the
## unspent pool. Rules live in data/rules.json "intel"; progress is saved to user://intel.json.
##
## Test runs keep everything in memory only (same rule as unlocks); tests that check saving set `path`/`persist`.

const SAVE_PATH := "user://intel.json"
const VERSION := 2
const DEVELOPMENT_COST_MULTIPLIER := 5

var path := SAVE_PATH
var persist := true
var rules: Dictionary = {}
var unspent := 0                  # unassigned points
var alloc: Dictionary = {}     # item id -> points assigned (> 0 only)
var earned_run := 0            # points collected during the current run (cleared by begin_run)
var pending := 0               # carried this round; banked only by surviving the round, never saved
var investments: Dictionary = {}   # permanent blueprint funding, paid from banked unspent Intel
var depot_reservation := ""         # funded module requested in the opening shops of each run

func _init(intel_rules: Dictionary = {}, test_mode := false) -> void:
	rules = intel_rules
	if test_mode: persist = false
	else: load_save()

func begin_run() -> void: earned_run = 0; pending = 0

func collect_pending(n := 1) -> void: pending += maxi(0,n)
func discard_pending() -> void: pending = 0

## One successful clear banks its carried dossiers and guaranteed clear reward in one save.
## If saving fails, keep the pending Intel for a retry without granting spendable credit.
func bank_pending(clear_bonus := 0) -> bool:
	var amount := pending + maxi(0,clear_bonus)
	if amount <= 0:return true
	var before := unspent;var earned_before := earned_run;var carried := pending
	unspent += amount;earned_run += amount;pending=0
	if save():return true
	unspent=before;earned_run=earned_before;pending=carried
	return false

func investment(id: String) -> int:return int(investments.get(id,0))
func blueprint_funded(id: String,cost: int) -> bool:return cost<=0 or investment(id)>=cost

## Debit and permanent progress share a single JSON transaction; funding never equips the item.
func invest(id: String,amount: int,cost: int) -> bool:
	if id=="" or amount<=0 or cost<=0:return false
	var before := investment(id)
	var paid := mini(amount,mini(unspent,maxi(0,cost-before)))
	if paid<=0:return false
	unspent-=paid;investments[id]=before+paid
	if save():return true
	unspent+=paid
	if before>0:investments[id]=before
	else:investments.erase(id)
	return false

func per_point() -> float: return float(rules.get("weight_per_point", 0.25))
func max_per_item() -> int: return maxi(1, int(rules.get("max_points_per_item", 8)))

func points(id: String) -> int: return int(alloc.get(id, 0))
func assigned() -> int:
	var n := 0
	for k in alloc: n += int(alloc[k])
	return n
func total() -> int: return unspent + assigned()

## Offer-roll weight multiplier for an item: 1 + points * weight_per_point (points are capped per item).
func weight(id: String) -> float:
	return 1.0 + mini(points(id), max_per_item()) * per_point()

## Banks collected dossiers. Returns false only if the save can't be written (the points are still kept in memory).
func collect(n := 1) -> bool:
	if n <= 0: return true
	unspent += n; earned_run += n
	return save()

## Moves `delta` points onto (+) or off (-) an item. Refuses when out of unspent points, over the per-item cap, or
## removing points the item doesn't have. Returns true if anything changed.
func assign(id: String, delta: int) -> bool:
	if delta == 0 or id == "": return false
	var cur := points(id)
	var next := clampi(cur + delta, 0, max_per_item())
	if next > cur: next = mini(next, cur + unspent)
	if next == cur: return false
	unspent -= next - cur
	if next == 0: alloc.erase(id)
	else: alloc[id] = next
	save()
	return true

## Returns every point on an item to the unspent pool.
func clear(id: String) -> bool: return assign(id, -points(id))

## Returns every assigned point to the unspent pool.
func clear_all() -> bool:
	if alloc.is_empty(): return false
	unspent = total(); alloc = {}
	save()
	return true

func reset() -> void:
	unspent = 0; alloc = {}; earned_run = 0; pending=0;investments={}; depot_reservation = ""
	save()

func set_depot_reservation(id: String) -> bool:
	var previous := depot_reservation
	depot_reservation = id
	if save(): return true
	depot_reservation = previous
	return false

func save() -> bool:
	if not persist: return true
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null: push_warning("intel: can't write " + path); return false
	f.store_string(JSON.stringify({"version": VERSION, "unspent": unspent, "alloc": alloc, "investments":investments,
		"depot_reservation":depot_reservation}, "  "))
	f.flush()
	return f.get_error() == OK

func load_save() -> void:
	unspent = 0; alloc = {}; earned_run = 0; pending=0;investments={}; depot_reservation = ""
	if not FileAccess.file_exists(path): return
	var j := JSON.new()
	if j.parse(FileAccess.get_file_as_string(path)) != OK or not (j.data is Dictionary):
		push_warning("intel: ignoring unreadable " + path); return
	var v: Dictionary = j.data
	unspent = maxi(0, int(v.get("unspent", 0)))
	if v.get("depot_reservation") is String: depot_reservation = v.depot_reservation
	var a: Variant = v.get("alloc", {})
	if a is Dictionary:
		for k in a:
			# over-cap allocations (rules changed since the save) refund the excess instead of losing it
			var n := maxi(0, int(a[k]))
			var kept := mini(n, max_per_item())
			unspent += n - kept
			if k is String and kept > 0: alloc[k] = kept
	var funded: Variant=v.get("investments",{})
	var funding_scale := DEVELOPMENT_COST_MULTIPLIER if int(v.get("version",1)) < 2 else 1
	if funded is Dictionary:
		for id in funded:
			var value: Variant=funded[id]
			if id is String and typeof(value) in [TYPE_INT,TYPE_FLOAT] and is_finite(float(value)) and float(value)>0.0:
				investments[id]=int(value)*funding_scale
