extends Node
## Autoload "Run": data tables, the current build, stat math and shop rules.
## Port of index.html: AMMO/FRAMES/ITEMS, baseStats(), recompute() -> S, D, CNT, genOffers(), itemAvailable().
## Data lives in res://data/*.json; this file holds only the formulas.

const DATA := "res://data/"

var AMMO: Array = []
var FRAMES: Array = []
var ITEMS: Array = []
var ITEM: Dictionary = {}
var ET: Dictionary = {}          # enemy types
var BOSSES: Dictionary = {}      # wave(int) -> boss def
var SPAWN_TABLE: Array = []
var SCALING: Dictionary = {}
var RULES: Dictionary = {}
var PARTS: Array = []            # shop offers that swap the main gun's ammo/frame (pseudo-items, see _build_parts)
const UnlocksT = preload("res://game/unlocks.gd")
var unlocks: RefCounted          # persistent starting-part unlocks (game/unlocks.gd)
const IntelT = preload("res://game/intel.gd")
var intel: RefCounted            # persistent Intel points assigned to modules to rig offer rolls (game/intel.gd)
const SaveSlotsT=preload("res://game/save_slots.gd")
var save_slots: RefCounted
var _slot_memory:={}

# ---- run state ----
## ammo/frame = the main gun's current parts (indices into AMMO/FRAMES). start = the parts the run began with;
## swapped[part] = the current part was bought in the shop (so it can be sold back / traded in).
var build := {"ammo": 0, "frame": 0, "items": [], "name": "", "off": null, "start": {"ammo": 0, "frame": 0}, "swapped": {"ammo": false, "frame": false}}
var custom_name := false
var run_serial := 0
var arm_cooldowns := {"time_freeze":0.0,"proximity_bomb":0.0,"seeker_rack":0.0,"shrink_ray":0.0,"freeze_ray":0.0}
## Teleport Pads used to be a supply; they are now a B action (item "teleport", consumables.gd place_pad).
const CONSUMABLE_IDS := ["disguise", "grenade", "shrink_pill", "enlarge_pill", "tesla_coil"]
const CONSUMABLE_NAMES := {"disguise":"Disguise", "grenade":"Grenade", "shrink_pill":"Shrinking Pill", "enlarge_pill":"Enlargement Pill", "tesla_coil":"Tesla Coil"}
const CONSUMABLE_PRICES := {"disguise":14, "grenade":10, "shrink_pill":14.0/3.0, "enlarge_pill":6, "tesla_coil":20}
var consumable_charges := {"disguise":0, "grenade":0, "shrink_pill":0, "enlarge_pill":0, "tesla_coil":0}
var selected_consumable := "disguise"
## Buy a supply kit once per run; every completed wave restores its three charges.
var consumables_owned := {}
const KIT_CHARGES := 3
## Abilities: bought once, equipped on X and Y, each on its own cooldown (seconds). Kits are the former
## supplies; boss blueprint moves (items with "action") use BossAbilities and keep their own cooldowns there.
const ABILITY_COOLDOWNS := {"disguise":16.0, "grenade":6.0, "tesla_coil":20.0, "shrink_pill":20.0, "enlarge_pill":20.0}
## {"x": id, "y": id, "x_t": n, "y_t": n}. The player assigns abilities to X or Y in the shop; stamps are kept for saves.
var ability_slots := {"x":"", "y":"", "x_t":0, "y_t":0}
const OPTIONAL_FIELDS := ["ability_slots", "free_rerolls", "tonic_luck", "tonic_wave"]   # fields absent from older checkpoints
## A shop dose is consumed on purchase, lasts through its fight and the following shop, and never stacks.
var tonic_luck := 0.0
var tonic_wave := 0

func owns_consumable(id: String) -> bool: return consumables_owned.has(id)

func melee_enabled() -> bool:return bool(ProjectSettings.get_setting("game/melee_enabled",false))
func item_enabled(it: Dictionary) -> bool:
	if it.get("hidden",false):return false   # parked for now (size pills), kept in data and code
	return melee_enabled() or (not it.has("melee") and not it.has("needs_arm"))

func owned_abilities() -> Array:
	var result: Array=CONSUMABLE_IDS.filter(func(id):return owns_consumable(id))
	for id in build.items:
		if ITEM[id].has("action") and not result.has(ITEM[id].action):result.append(ITEM[id].action)
	for id in required_weapon_abilities():
		if not result.has(id):result.append(id)
	return result

func required_weapon_abilities() -> Array:
	var result: Array=[]
	if AMMO.is_empty() or FRAMES.is_empty():return result
	for definition in [AMMO[int(build.ammo)],FRAMES[int(build.frame)]]:
		var id: String=definition.get("required_ability","")
		if id!="" and not result.has(id):result.append(id)
	return result

func can_assign_ability(id: String, slot: String) -> bool:
	if slot not in ["x","y"] or not owned_abilities().has(id):return false
	var other:="y" if slot=="x" else "x"
	return not required_weapon_abilities().has(ability_slot(slot)) or id==ability_slot(slot) or ability_slot(other)==id

func ability_required(id: String) -> bool:return required_weapon_abilities().has(id)

func ability_slot(slot: String) -> String:return String(ability_slots.get(slot,""))

func ability_name(id: String) -> String:
	if id=="reload":return "Reload"
	if CONSUMABLE_NAMES.has(id):return CONSUMABLE_NAMES[id]
	for it in ITEMS:
		if it.get("action","")==id:return it.name
	return id

## A newly gained ability drops into an empty slot; with both full the player assigns it in the shop.
func equip_ability(id: String) -> void:
	if id=="" or ability_slot("x")==id or ability_slot("y")==id:return
	if ability_slot("x")=="":assign_ability(id,"x")
	elif ability_slot("y")=="":assign_ability(id,"y")

## Puts an owned ability on X or Y. If it already sits on the other button, the two swap.
func assign_ability(id: String, slot: String) -> void:
	if not can_assign_ability(id,slot):return
	var other:="y" if slot=="x" else "x"
	if ability_slot(other)==id:ability_slots[other]=ability_slot(slot)
	ability_slots[slot]=id
	ability_slots[slot+"_t"]=int(max(ability_slots.get("x_t",0),ability_slots.get("y_t",0)))+1

## D-up / E: the X slot steps through owned abilities that are not already on Y.
func cycle_ability_x() -> void:
	if ability_required(ability_slot("x")):return
	var choices: Array=owned_abilities().filter(func(id):return id!=ability_slot("y"))
	if choices.is_empty():return
	ability_slots.x=choices[(choices.find(ability_slot("x"))+1)%choices.size()]

func _sync_ability_slots() -> void:
	var owned:=owned_abilities()
	for slot in ["x","y"]:
		if not owned.has(ability_slot(slot)):ability_slots[slot]=""
	for id in required_weapon_abilities():
		if ability_slot("x")==id or ability_slot("y")==id:continue
		var slot:="x" if ability_slot("x")=="" else ("y" if ability_slot("y")=="" else ("x" if ability_slots.x_t<=ability_slots.y_t else "y"))
		ability_slots[slot]=id
		ability_slots[slot+"_t"]=int(max(ability_slots.x_t,ability_slots.y_t))+1
	for id in owned:
		if ability_slot("x")=="" or ability_slot("y")=="":equip_ability(id)

func _retire_melee_loadout() -> void:
	if melee_enabled():return
	if intel!=null:
		for id in intel.alloc.keys():
			if ITEM.has(id) and not item_enabled(ITEM[id]):intel.clear(id)
	for id in build.items.duplicate():
		if not item_enabled(ITEM[id]):
			build.items.erase(id);scrap+=wave_price(ITEM[id].c)
	if AMMO[int(build.ammo)].has("melee"):
		var previous:=part_def("ammo",int(build.ammo))
		if _swapped("ammo") and not previous.is_empty():scrap+=wave_price(previous.c)
		build.ammo=0;build.swapped.ammo=false
	if AMMO[int(build.start.ammo)].has("melee"):build.start.ammo=0
	if build.off!=null and build.off.get("kind","gun") in ["knife","katana","whip"]:build.off=null;_rebuild_off()
	build.hands_swapped=false

func replenish_consumables() -> void:
	for id in CONSUMABLE_IDS:
		if owns_consumable(id):consumable_charges[id]=KIT_CHARGES
	if int(consumable_charges.get(selected_consumable,0))<=0:cycle_consumable()

func buy_consumable(id: String) -> bool:
	if not CONSUMABLE_IDS.has(id) or not owns_consumable(id) or int(consumable_charges[id]) >= 3: return false
	var price := wave_price(CONSUMABLE_PRICES[id])
	if scrap < price: return false
	scrap -= price; consumable_charges[id] += 1
	if int(consumable_charges.get(selected_consumable, 0)) == 0: selected_consumable = id
	return true

func cycle_consumable() -> void:
	var current := CONSUMABLE_IDS.find(selected_consumable)
	for offset in range(1, CONSUMABLE_IDS.size()):
		var id: String = CONSUMABLE_IDS[(current + offset) % CONSUMABLE_IDS.size()]
		if int(consumable_charges[id]) > 0: selected_consumable = id; return

func spend_consumable() -> String:
	if int(consumable_charges[selected_consumable]) <= 0: cycle_consumable()
	if int(consumable_charges[selected_consumable]) <= 0: return ""
	var id := selected_consumable
	consumable_charges[id] -= 1
	if int(consumable_charges[id]) == 0: cycle_consumable()
	return id
var scrap := 0
var scrap_f := 0.0
var kills := 0
var total_scrap := 0
var wave := 1
var offers: Array = []
var reroll_cost := 0
var free_rerolls := 0
const CAPACITORS = ["capacitor","charge_capacitor","rhythm_capacitor","strong_capacitor","weak_capacitor"]
const POWER_ITEMS = ["blood_power","adrenaline_power","kinetic_power","isolated_power"]

func blaster_power_mult(hp: float,max_hp: float,moving: bool) -> float:
	var bonus:=0.0
	var ratio:=hp/maxf(1.0,max_hp)
	if ratio>=0.9:bonus+=0.3*CNT.get("blood_power",0)
	if ratio<=0.5:bonus+=0.3*CNT.get("adrenaline_power",0)
	bonus+=0.3*CNT.get("kinetic_power" if moving else "isolated_power",0)
	return 1.0+bonus

func capacitor_id() -> String:
	for i in range(build.items.size()-1,-1,-1):
		if build.items[i] in CAPACITORS:return build.items[i]
	return ""

const RESUME_FIELDS = ["build", "custom_name", "arm_cooldowns", "consumable_charges", "selected_consumable", "consumables_owned", "ability_slots", "tonic_luck", "tonic_wave", "scrap", "scrap_f", "kills", "total_scrap", "wave", "offers", "reroll_cost", "free_rerolls", "heat", "difficulty", "theme_order", "heist_wave", "bank_cracked"]

func run_snapshot() -> Dictionary:
	var snapshot: Dictionary={}
	for field in RESUME_FIELDS:
		var value: Variant=get(field)
		snapshot[field]=value.duplicate(true) if value is Dictionary or value is Array else value
	return snapshot

func valid_snapshot(snapshot: Dictionary) -> bool:
	for field in RESUME_FIELDS:
		if not snapshot.has(field):
			if field in OPTIONAL_FIELDS:continue
			return false
		var expected: int=typeof(get(field));var actual: int=typeof(snapshot[field])
		if expected in [TYPE_INT,TYPE_FLOAT]:
			if actual not in [TYPE_INT,TYPE_FLOAT] or not is_finite(float(snapshot[field])):return false
		elif expected!=actual:return false
	if snapshot.wave<1 or snapshot.wave>int(RULES.waves.last) or snapshot.difficulty<1 or snapshot.difficulty>5:return false
	if snapshot.get("tonic_luck",0.0)<0.0 or snapshot.get("tonic_luck",0.0)>float(RULES.get("luck",{}).get("tonic_points",30.0)):return false
	if snapshot.get("tonic_wave",0)<0 or snapshot.get("tonic_wave",0)>int(snapshot.wave):return false
	if float(snapshot.get("tonic_wave",0))!=float(int(snapshot.get("tonic_wave",0))):return false
	if snapshot.get("tonic_luck",0.0)>0.0:
		if int(snapshot.get("tonic_wave",0))<maxi(1,int(snapshot.wave)-1):return false
	elif int(snapshot.get("tonic_wave",0))!=0:return false
	var b: Dictionary=snapshot.build
	for part in ["ammo","frame"]:
		var table: Array=AMMO if part=="ammo" else FRAMES
		if typeof(b.get(part)) not in [TYPE_INT,TYPE_FLOAT]:return false
		if int(b[part])<0 or int(b[part])>=table.size():return false
	if not b.get("items") is Array or not b.get("start") is Dictionary or not b.get("swapped") is Dictionary:return false
	if not b.has("off") or (b.off!=null and not b.off is Dictionary):return false
	if b.off is Dictionary:
		if not b.off.get("kind","gun") is String:return false
		if b.off.get("kind","gun")=="gun":
			for part in ["ammo","frame"]:
				var table: Array=AMMO if part=="ammo" else FRAMES
				if typeof(b.off.get(part)) not in [TYPE_INT,TYPE_FLOAT]:return false
				if int(b.off[part])<0 or int(b.off[part])>=table.size():return false
		elif not ITEM.has(b.off.kind):return false
	for id in b.items:
		if not id is String or not ITEM.has(id):return false
	if not CONSUMABLE_IDS.has(snapshot.selected_consumable):return false
	for id in CONSUMABLE_IDS:
		if typeof(snapshot.consumable_charges.get(id)) not in [TYPE_INT,TYPE_FLOAT]:return false
	for offer in snapshot.offers:
		if not offer is Dictionary or not offer.get("it") is Dictionary:return false
		if typeof(offer.get("price")) not in [TYPE_INT,TYPE_FLOAT] or not offer.get("sold") is bool:return false
		if not is_finite(float(offer.price)) or offer.price < 1:return false
		if offer.has("locked") and not offer.locked is bool:return false
	return true

func restore_snapshot(snapshot: Dictionary) -> bool:
	if not valid_snapshot(snapshot):return false
	new_run()
	for field in RESUME_FIELDS:
		if not snapshot.has(field):continue
		var value: Variant=snapshot[field]
		set(field,value.duplicate(true) if value is Dictionary or value is Array else value)
	# Refresh saved item descriptions/stats; only reprice when the base cost changed.
	for offer in offers:
		offer.locked = bool(offer.get("locked", false)) and not offer.sold
		var id: String=offer.it.get("id","")
		if not offer.sold and ITEM.has(id):
			if not offer.locked and offer.it.get("c",ITEM[id].c)!=ITEM[id].c:offer.price=wave_price(ITEM[id].c)
			offer.it=ITEM[id]
	recompute()
	return true

# ---- derived ----
var S: Dictionary = {}
var D: Dictionary = {}
var CNT: Dictionary = {}

signal build_changed

func _ready() -> void:
	AMMO = _load("ammo.json")
	FRAMES = _load("frames.json")
	ITEMS = _load("items.json")
	for it in ITEMS: ITEM[it.id] = it
	var en: Dictionary = _load("enemies.json")
	ET = en.types
	for k in en.bosses: BOSSES[int(k)] = en.bosses[k]
	SPAWN_TABLE = en.spawn_table
	SCALING = en.scaling
	RULES = _load("rules.json")
	_build_parts()
	unlocks = UnlocksT.new(RULES.get("unlocks", []), is_test_process())
	unlocks.difficulty_names = DIFFICULTY
	intel = IntelT.new(RULES.get("intel", {}), is_test_process())
	save_slots=SaveSlotsT.new(is_test_process())
	recompute()

func select_save_slot(slot: int) -> bool:
	if save_slots.active_slot>0:
		if not unlocks.save() or not intel.save():save_slots.error="Could not save the current game.";return false
		_slot_memory[save_slots.active_slot]={"unlocks":unlocks,"intel":intel}
	if not save_slots.activate(slot):return false
	if not save_slots.persist and _slot_memory.has(slot):
		unlocks=_slot_memory[slot].unlocks;intel=_slot_memory[slot].intel
	else:
		unlocks=UnlocksT.new(RULES.get("unlocks",[]),true);unlocks.difficulty_names=DIFFICULTY
		intel=IntelT.new(RULES.get("intel",{}),true)
		unlocks.path=save_slots.slot_path(slot,"unlocks.json");intel.path=save_slots.slot_path(slot,"intel.json")
		unlocks.persist=save_slots.persist;intel.persist=save_slots.persist
		if save_slots.persist:unlocks.load_save();intel.load_save()
	return true

## Headless test scripts and the --autoplay/--wave hooks must not write the player's unlock save.
func delete_save_slot(slot: int) -> bool:
	var was_active: bool=save_slots.active_slot==slot
	if not save_slots.delete_slot(slot):return false
	_slot_memory.erase(slot)
	if was_active:
		unlocks=UnlocksT.new(RULES.get("unlocks",[]),true);unlocks.difficulty_names=DIFFICULTY
		intel=IntelT.new(RULES.get("intel",{}),true)
	return true

static func is_test_process() -> bool:
	var u := OS.get_cmdline_user_args()
	return OS.get_cmdline_args().has("--script") or u.has("--autoplay") or u.has("--wave")

func _load(f: String) -> Variant:
	var txt := FileAccess.get_file_as_string(DATA + f)
	var v: Variant = JSON.parse_string(txt)
	if v == null: push_error("bad json: " + f)
	return v

# =============== BUILD / STATS ===============
static func base_stats() -> Dictionary:
	return {"dmg": 0.0, "dmgMul": 1.0, "dmgPct": 0.0, "cd": 1.0, "atkSpd": 0.0, "range": 300.0, "rangeAdd": 0.0, "width": 10.0, "widthPct": 0.0,
		"shots": 1, "spread": 0.0, "pierce": 0, "drill": 0,
		"shoveBurn":0.0,"shovePoison":0.0,"shoveFrost":0.0,"shoveShock":0.0,"dashBurn":0.0,"dashPoison":0.0,"dashFrost":0.0,"dashShock":0.0,
		"shoveRadiation":0.0,"dashRadiation":0.0,"grenadeDmgPct":0.0,"grenadeRadiusPct":0.0,
		"burn": 0.0, "acid": 0.0, "poison": 0.0, "bleed": 0.0, "sick": 0.0, "freeze": 0.0, "mind": 0.0, "mindDur": 6.0, "minionMul": 1.0,
		"chain": 0, "chainMul": 1.0, "execute": 0.0, "explode": 0.0, "bomb": 0.0, "remote": 0.0, "boomMul": 1.0, "lifesuck": 0.0, "frozenMul": 1.0,
		"sustain": 0, "maxHp": 30.0, "regen": 0.0, "armor": 0.0, "hitProtection": 0.0, "speed": 210.0, "speedPct": 0.0, "dashCooldownPct": 0.0, "dashDistancePct": 0.0, "shoveDamage":0.0,"shovePushPct":0.0,"shoveAreaPct":0.0,"shoveArcAdd":0.0,"pickup": 70.0, "pickupPct": 0.0,
		"scrapPct": 0.0, "dropPct": 0.0, "luck": 0.0, "burnSpread": 0.0, "poisonSpread": 0.0, "orbs": 0, "moon": 0, "crit": 0.05, "meleeSpd": 0.0, "meleeReach": 0.0, "meleeDmg": 0.0, "burnMul": 1.0, "poisonMul": 1.0, "lightningMul": 1.0, "rad": 0.0, "radMul": 1.0, "ebola":0.0, "aimGuide": 0, "beam": 0, "guns": []}

static func apply_def(s: Dictionary, def: Dictionary) -> void:
	if def.has("set"):
		for k in def.set: s[k] = def.set[k]
	if def.has("add"):
		for k in def.add:
			if typeof(s[k]) == TYPE_INT: s[k] = int(s[k] + def.add[k])
			else: s[k] = s[k] + float(def.add[k])
	if def.has("mul"):
		for k in def.mul: s[k] = s[k] * float(def.mul[k])
	if def.has("gun"): (s.guns as Array).append(def.gun)

func ammo_id(i: int = -1) -> String:
	return AMMO[build.ammo if i < 0 else i].id

## True when the main gun fires the Shock Grapple (game/grapple.gd) instead of shots.
func has_hook() -> bool: return ammo_id() == "hook"

func has_primary_melee() -> bool: return AMMO[build.ammo].has("melee")

## ---- hand loadout ----
## A melee primary and a melee weapon on the Bionic Arm can trade hands (main hand = manual sweep, arm = auto swing).
## build.hands_swapped only flips which hand holds which owned weapon; ownership, selling and trade-ins are unchanged.
func _arm_melee_kind() -> String:
	if build.off == null: return ""
	var kind: String = build.off.get("kind", "gun")
	return kind if ITEM.has(kind) and ITEM[kind].get("arm", "") == kind and ITEM[kind].has("melee") else ""

func can_swap_hands() -> bool:
	return has_primary_melee() and _arm_melee_kind() != "" and _arm_melee_kind() != String(AMMO[build.ammo].melee)

func hands_swapped() -> bool: return bool(build.get("hands_swapped", false)) and can_swap_hands()

func swap_hands() -> bool:
	if not can_swap_hands(): return false
	build.hands_swapped = not hands_swapped()
	if not custom_name: build.name = weapon_name()
	recompute()
	return true

## Melee kind in the main hand ("" for a ranged primary).
func primary_kind() -> String:
	if not has_primary_melee(): return ""
	return _arm_melee_kind() if hands_swapped() else String(AMMO[build.ammo].melee)

## Id the main hand draws/fires with: the primary melee kind, or the gun's ammo id.
func primary_weapon_id() -> String: return primary_kind() if has_primary_melee() else ammo_id()

## build.off as actually mounted on the arm (with the hands swap applied).
func arm_off() -> Variant:
	return {"kind": String(AMMO[build.ammo].melee)} if hands_swapped() else build.off

## Owned things that can go in the Bionic Arm slot, newest first, one entry per id.
func arm_options() -> Array:
	var out: Array = []
	if CNT.get("bionic_arm", 0) == 0: return out
	for i in range(build.items.size() - 1, -1, -1):
		var id: String = build.items[i]
		if (id == "offhand" or ITEM[id].has("arm")) and not out.has(id): out.append(id)
	return out

## Mount an owned arm item (makes it the newest so _rebuild_off() and later sales keep it).
func mount_arm(id: String) -> bool:
	if not arm_options().has(id): return false
	build.items.remove_at(build.items.rfind(id)); build.items.append(id)
	_rebuild_off(); recompute()
	return true

## The arm item currently mounted ("" for none / bare fist).
func mounted_arm_id() -> String:
	if build.off == null: return ""
	var kind: String = build.off.get("kind", "gun")
	if kind == "gun": return "offhand"
	for it in ITEMS:
		if it.get("arm", "") == kind: return it.id
	return ""

## The rear (off-hand) gun shoots the next ammo after the main gun's. The grapple is main-gun only.
func off_ammo() -> int:
	var i: int = build.ammo
	for step in AMMO.size():
		i = (i + 1) % AMMO.size()
		if AMMO[i].id != "hook" and not AMMO[i].has("melee"): return i
	return 0

func recompute(emit := true) -> void:
	_retire_melee_loadout()
	_sync_ability_slots()
	var installed:=capacitor_id()
	if installed!="":
		build.items=build.items.filter(func(id):return id not in CAPACITORS)
		build.items.append(installed)
	S = base_stats(); CNT = {}
	apply_def(S, AMMO[build.ammo])
	if not has_primary_melee(): apply_def(S, FRAMES[build.frame])
	(S.guns as Array).push_front(ammo_id())
	for id in build.items:
		apply_def(S, ITEM[id]); CNT[id] = CNT.get(id, 0) + 1
	S.luck += tonic_luck
	if has_primary_melee(): S.guns = [primary_weapon_id()]
	var is_laser := ammo_id() == "laser"
	D = {
		"dmg": maxf(1.0, S.dmg * S.dmgMul * (1.0 + S.dmgPct) * (1.0 + 0.1 * S.drill if is_laser else 1.0)),
		"cd": maxf(0.07, S.cd / (1.0 + S.atkSpd)),
		"range": S.range + S.rangeAdd,
		"width": S.width * (1.0 + S.widthPct),
		"shots": mini(9, S.shots),
		"speed": maxf(42.0,S.speed * (1.0 + S.speedPct)),
		"dashCooldown": clampf(0.75*(1.0+float(S.dashCooldownPct)),0.3,3.0),
		"dashDistance": clampf(170.0*(1.0+float(S.dashDistancePct)),68.0,425.0),
		"pickup": S.pickup * (1.0 + S.pickupPct),
		"maxHp": maxi(10, roundi(S.maxHp)),
		"hitProtection": maxf(0.0,1.0+float(S.hitProtection)),
	}
	D.pf = clampf(D.cd / 0.6, 0.3, 1.5) / sqrt(D.shots)   # proc scaling for fast / multi-shot weapons
	if emit:
		for offer in offers:
			if offer.get("locked", false) and (offer.sold or not item_available(offer.it)): offer.locked = false
		build_changed.emit()

## Brotato's normal-mode hit grace, scaled by the build's Hit Protection stat.
## Use damage after armor, as a fraction of maximum (not current) health.
func hit_protection_duration(damage_taken: float) -> float:
	var base := clampf(0.4 * maxf(0.0,damage_taken) / maxf(1.0,float(D.maxHp)) / 0.15,0.2,0.4)
	return base * float(D.hitProtection)

## Half-width of a fired shot. Upgrades scale the frame's own size, so the floor never swallows one.
func shot_radius(type: String) -> float:
	var base := maxf(6.0, float(S.width) / 2.2) if type == "razor" else maxf(3.0, float(S.width) / 3.5)
	return base * (1.0 + float(S.widthPct))

## Main gun's direct damage per second (every pellet hits, crits averaged in; no DOTs or procs).
func main_gun_dps() -> float:
	return D.dmg * D.shots * (1.0 + S.crit) / D.cd

## Fractional change in main_gun_dps() if this ammo/frame part offer were bought (0.25 = +25%).
func part_dps_change(it: Dictionary) -> float:
	var before := main_gun_dps(); var keep: int = build[it.swap]
	var s0 := S; var d0 := D; var c0 := CNT
	var slots_before: Dictionary=ability_slots.duplicate(true)
	build[it.swap] = int(it.idx); recompute(false)
	var after := main_gun_dps()
	build[it.swap] = keep; S = s0; D = d0; CNT = c0; ability_slots=slots_before
	return after / maxf(0.001, before) - 1.0

func weapon_name() -> String:
	if has_primary_melee():
		var noun: String = AMMO[build.ammo].noun
		for d in AMMO:
			if d.get("melee", "") == primary_kind(): noun = d.noun
		return "The Diabolical " + noun
	return "The Diabolical %s %s" % [AMMO[build.ammo].noun, FRAMES[build.frame].noun]

func display_name() -> String:
	return build.name if build.name != "" else weapon_name()

func worn_core() -> String:
	for i in range(build.items.size() - 1, -1, -1):
		var id: String = build.items[i]
		if id.begins_with("core_"): return id.substr(5)
	return ""

func wave_len(w: int, include_heist := true) -> float:
	var duration := float(RULES.waves.len.get(str(w), RULES.waves.len_default))
	return float(RULES.heist.get("duration", duration)) if include_heist and is_heist_wave(w) else duration

func boss_for(w: int) -> Variant:
	return BOSSES.get(w, null)

# =============== FLOW ===============
## Every run starts with Laser (0) + Ray Pistol (0); the design screen may then pick unlocked parts (set_start).
func new_run() -> void:
	run_serial += 1
	build = {"ammo": 0, "frame": 0, "items": [], "name": "", "off": null, "start": {"ammo": 0, "frame": 0}, "swapped": {"ammo": false, "frame": false}}
	unlocks.begin_run(); intel.begin_run()
	custom_name = false; scrap = 0; scrap_f = 0.0; kills = 0; total_scrap = 0; wave = 1
	offers = []; reroll_cost = first_reroll_cost(); free_rerolls = 0
	arm_cooldowns = {"time_freeze":0.0,"proximity_bomb":0.0,"seeker_rack":0.0,"shrink_ray":0.0,"freeze_ray":0.0}
	consumable_charges = {"disguise":0, "grenade":0, "shrink_pill":0, "enlarge_pill":0, "tesla_coil":0}; selected_consumable = "disguise"; consumables_owned = {}
	ability_slots = {"x":"", "y":"", "x_t":0, "y_t":0}
	tonic_luck = 0.0; tonic_wave = 0
	set_difficulty(1); theme_order = []
	heist_wave = pick_heist_wave(); bank_cracked = false
	recompute()

## Design screen: choose an unlocked starting part (part = "ammo" | "frame"). Locked parts are refused.
func set_start(part: String, i: int) -> bool:
	if part == "frame" and has_primary_melee(): return false
	var table: Array = AMMO if part == "ammo" else FRAMES
	if i < 0 or i >= table.size() or not unlocks.is_unlocked(part, table[i].id): return false
	if table[i].get("no_start", false): return false   # shop-only (the Shock Whip is a rare shop find, never a starting weapon)
	if part=="ammo" and table[i].has("melee") and not melee_enabled():return false
	build[part] = i; build.start[part] = i; build.swapped[part] = false
	recompute()
	return true

## Unlock hooks (main.gd on wave start, arena.gd on boss kill). Return the newly unlocked part keys.
func note_wave_reached(w: int) -> Array:
	unlocks.note_difficulty_wave(difficulty, w)
	return unlocks.note_wave(w)
func note_boss_defeated(w: int) -> Array: return unlocks.note_boss(w)

func note_ironclad_progress(fraction: float) -> Array:
	return unlocks.note_ironclad_progress(fraction) if wave==5 else []

func unlock_cost(id: String) -> int:return maxi(0,int(unlocks.rule_for("item",id).get("intel_cost",0)))

func module_unlocked(id: String) -> bool:
	return ITEM.has(id) and unlocks.is_unlocked("item",id) and intel.blueprint_funded(id,unlock_cost(id))

func invest_unlock(id: String,amount: int) -> bool:
	if not ITEM.has(id) or not item_enabled(ITEM[id]) or not unlocks.is_unlocked("item",id):return false
	return intel.invest(id,amount,unlock_cost(id))

func depot_unlock_rows() -> Array:
	var result: Array=[]
	for rule in unlocks.rules:
		if rule.part=="item" and rule.id in ["reinforced_clone","focused_emitter","stabilized_clone"]:
			var goal: String=unlocks.requirement("item",rule.id)
			if unlocks.is_unlocked("item",rule.id) and not module_unlocked(rule.id):goal="Invest %d / %d Intel" % [intel.investment(rule.id),unlock_cost(rule.id)]
			result.append({"id":rule.id,"name":ITEM[rule.id].name,"effect":ITEM[rule.id].desc,"earned":module_unlocked(rule.id),"requirement":goal})
	return result

func depot_unlock_summary() -> String:
	var names: PackedStringArray=[]
	for row in depot_unlock_rows():
		if row.earned:names.append(row.name)
	return " · ".join(names)

## "Bullets (start)", "Focusing Lens (shop)"... for an unlock key like "ammo:bullet" / "item:lens".
func part_name(k: String) -> String:
	var bits := k.split(":")
	if bits[0] == "item": return ITEM[bits[1]].name if ITEM.has(bits[1]) else k
	var table: Array = AMMO if bits[0] == "ammo" else FRAMES
	for d in table:
		if d.id == bits[1]: return d.name
	return k

## Scrap a pickup of value v would pay right now (same multipliers as gain_scrap, without banking it).
func scrap_value(v: float) -> float:
	return v * float(RULES.get("economy",{}).get("income_multiplier",0.15)) * (1.0 + S.scrapPct) * payout_mult()

## Loot left on the floor when a wave ends pays this fraction (rules.json economy.leftover_rate).
func leftover_rate() -> float:
	return clampf(float(RULES.get("economy",{}).get("leftover_rate", 1.0)), 0.0, 1.0)

func gain_scrap(v: float) -> int:
	scrap_f += v * float(RULES.get("economy",{}).get("income_multiplier",0.15)) * (1.0 + S.scrapPct) * payout_mult()
	var n := floori(scrap_f); scrap_f -= n; scrap += n; total_scrap += n
	return n

## Brotato-style loot roll: a downed cop drops scrap only this often (bosses always drop). Base from
## rules.json economy.drop_chance, raised/lowered by the dropPct stat from modules. A drop is worth 1/base_chance
## so the expected income at the base chance matches the old always-drop economy.
func drop_chance() -> float:
	return luck_chance(clampf(float(RULES.economy.get("drop_chance", 1.0)) + float(S.get("dropPct", 0.0)), 0.05, 1.0))

func effective_luck() -> float: return maxf(0.0, float(S.get("luck", 0.0)))

## At most two effective rolls: diminishing returns improve random rewards without guaranteeing them.
## The same monotone transform preserves shop cumulative-threshold ordering and zero/one probabilities.
func luck_chance(base: float) -> float:
	var chance := clampf(base, 0.0, 1.0)
	var points := effective_luck()
	if points <= 0.0 or chance <= 0.0 or chance >= 1.0: return chance
	var scale := maxf(1.0, float(RULES.get("luck", {}).get("diminishing_scale", 100.0)))
	return 1.0 - pow(1.0 - chance, 1.0 + points / (scale + points))

func luck_description() -> String:
	return "Improves scrap drops, random blueprint drops, Intel and shop rarity. Progression requirements still apply."

## Called only when entering combat; leaving the dose's fight keeps its following shop lucky.
func begin_wave_luck() -> void:
	if tonic_luck > 0.0 and wave > tonic_wave:
		tonic_luck = 0.0; tonic_wave = 0
		recompute()

func drop_value_mult() -> float:
	return 1.0 / maxf(0.05, float(RULES.economy.get("drop_chance", 1.0)))

## Intel dossiers dropped by a kill (rules.json "intel"): bosses drop boss_drop; cops drop one with drop_chance
## from min_wave on. `roll` is a uniform 0..1 random number (passed in so tests can be deterministic).
func intel_drops(is_boss: bool, roll: float, w: int = -1) -> int:
	var r: Dictionary = RULES.get("intel", {})
	if (wave if w < 0 else w) < int(r.get("min_wave", 1)): return 0
	if is_boss: return int(r.get("boss_drop", 0))
	return 1 if roll < luck_chance(float(r.get("drop_chance", 0.0))) else 0

## Scrap per cop kill falls off with the wave: kill counts grow ~15x over a run while prices only
## double, so without this the bank snowballs. Crates, cash and boss drops are not affected.
func kill_scrap_mult(w: int = -1) -> float:
	return 1.0 / (1.0 + float(RULES.economy.get("kill_scrap_falloff", 0.0)) * ((wave if w < 0 else w) - 1))

# =============== SHOP ===============
## One pseudo-item per ammo/frame, priced from rules.json "parts". Not in ITEMS/ITEM: they never go into build.items.
func _build_parts() -> void:
	PARTS = []
	var pr: Dictionary = RULES.get("parts", {})
	for part in ["ammo", "frame"]:
		var table: Array = AMMO if part == "ammo" else FRAMES
		var prices: Dictionary = pr.get("ammo" if part == "ammo" else "frames", {})
		for i in table.size():
			var d: Dictionary = table[i]
			if not prices.has(d.id): continue
			PARTS.append({"id": "part_%s_%s" % [part, d.id], "swap": part, "idx": i, "t": int(prices[d.id].t), "c": int(prices[d.id].c),
				"ic": "💥" if part == "ammo" else "🔧", "name": d.name,
				"desc": ("NEW PRIMARY · " if d.has("melee") else ("NEW AMMO · " if part == "ammo" else "NEW FRAME · ")) + d.desc,
				"look": "Replaces your main gun's %s" % part})

func part_def(part: String, i: int) -> Dictionary:
	for p in PARTS:
		if p.swap == part and p.idx == i: return p
	return {}

func _swapped(part: String) -> bool: return bool(build.get("swapped", {}).get(part, false))
func _start_part(part: String) -> int: return int(build.get("start", {}).get(part, 0))

## A part is offered only if it isn't already on the gun and isn't the run's starting part
## (selling a bought part puts the starting part back, so buying it would be pointless).
func part_available(it: Dictionary) -> bool:
	if it.swap=="ammo" and AMMO[int(it.idx)].has("melee") and not melee_enabled():return false
	if it.swap == "frame" and has_primary_melee(): return false
	if it.swap == "ammo" and owns_ammo(String(AMMO[int(it.idx)].id)): return false
	return int(build[it.swap]) != int(it.idx) and _start_part(it.swap) != int(it.idx)

## Ammo carried by the primary, an installed extra barrel, or the off-hand gun.
## Meta unlocks are choices for future builds, rather than ammo carried by this build.
func owns_ammo(id: String) -> bool:
	if ammo_id()==id:return true
	for item in build.items:
		if ITEM[item].get("gun","")==id:return true
	return build.off!=null and build.off.get("kind","gun")=="gun" and AMMO[int(build.off.get("ammo",0))].id==id

func owned_ammo_offer(it: Dictionary) -> bool:
	if it.get("swap","")=="ammo":return owns_ammo(String(AMMO[int(it.idx)].id)) or _start_part("ammo")==int(it.idx)
	return it.has("gun") and owns_ammo(String(it.gun))

## Run.wave is the NEXT combat wave while shopping; all depot math uses the completed wave.
func shop_wave() -> int: return maxi(1, wave - 1)

func wave_price(c: float, w: int = -1) -> int:
	return maxi(1, roundi(c * (1.0 + RULES.shop.price_growth * ((shop_wave() if w < 0 else maxi(1, w)) - 1))))

## Scrap you get back for the part currently on the gun when it's replaced or sold (0 for a starting part).
func part_trade_in(part: String) -> int:
	if not _swapped(part): return 0
	var d := part_def(part, int(build[part]))
	return 0 if d.is_empty() else maxi(1, floori(wave_price(d.c) * SELL_RATE))

func item_available(it: Dictionary) -> bool:
	if not item_enabled(it):return false
	if it.id=="repulsor_rings" and shove_arc()>=359.99:return false
	if it.has("luck_dose") and tonic_luck>0.0 and tonic_wave>=wave:return false
	if it.has("max_count") and int(CNT.get(it.id, 0)) >= int(it.max_count): return false
	if shop_wave() < int(it.get("min_wave", 1)): return false
	match String(it.get("requires_effect", "")):
		"poison":
			if not (S.poison or S.shovePoison or S.dashPoison): return false
		"radiation":
			if not (S.rad or S.shoveRadiation or S.dashRadiation): return false
		"bleed":
			if not S.bleed: return false
	if it.id in CAPACITORS and (capacitor_id()==it.id or not has_laser()): return false
	if it.id in POWER_ITEMS and CNT.get(it.id,0)>0:return false
	if it.id == "telescope" and aim_guide_level() >= 2: return false
	if it.has("swap"): return part_available(it)
	if it.has("consumable"): return not owns_consumable(it.consumable)
	if it.has("action") and build.items.has(it.id): return false
	if it.id == "tesla_helmet" and CNT.get("tesla_helmet", 0) > 0: return false
	if not module_unlocked(it.id): return false
	var unlock_rule: Dictionary = unlocks.rule_for("item", it.id)
	if wave < int(unlock_rule.get("min_wave", 1)): return false
	if it.id=="bionic_arm" and CNT.get("bionic_arm",0)>0: return false
	if (it.id=="offhand" or it.has("arm")) and CNT.get("bionic_arm",0)==0: return false
	if it.has("needs_arm") and CNT.get("bionic_arm",0)==0 and not has_primary_melee(): return false
	if it.id == "offhand" and build.off != null and build.off.get("kind","gun")=="gun": return false
	if it.has("arm") and build.off!=null and build.off.get("kind","gun")==it.arm: return false
	if it.id == "sustain" and (not (S.guns as Array).has("laser") or S.sustain >= 2 or not S.beam): return false
	# spread modules only make sense once the effect is on the gun
	if it.id == "napalm" and not (S.burn or S.shoveBurn or S.dashBurn): return false
	if it.id == "spores" and not (S.poison or S.shovePoison or S.dashPoison): return false
	# damage amplifiers only appear once their effect is in the build
	if it.id == "bellows" and not (S.burn or S.shoveBurn or S.dashBurn): return false
	if it.id == "venom" and not (S.poison or S.shovePoison or S.dashPoison): return false
	if it.id == "geiger" and not (S.rad or S.shoveRadiation or S.dashRadiation): return false
	if it.id == "payraise" and not S.mind: return false
	# grenade upgrades only appear once the Grenade Satchel ability is owned
	if it.id in ["grenade_shrapnel", "grenade_wide"] and not owned_abilities().has("grenade"): return false
	if it.id == "windings" and not (S.chain or S.shoveShock or S.dashShock or CNT.get("tesla_helmet",0) > 0 or has_hook()): return false
	# Focusing Lens: laser bolts -> piercing beam. Meta-unlocked (reach wave 5), one copy, only with a laser equipped.
	if it.id == "lens" and (not unlocks.is_unlocked("item", "lens") or S.beam or not has_laser()): return false
	if it.id in ["split","split_mk2"] and (D.shots >= 9 or has_hook() or has_primary_melee()): return false
	if it.has("gun") and owns_ammo(String(it.gun)): return false
	if it.id in ["gLaser", "gBullet", "gRazor"] and has_primary_melee(): return false
	if it.id in ["gLaser", "gBullet", "gRazor"] and (S.guns as Array).size() >= 4: return false
	return true

## Grenade ability blast: base damage scales with gun damage; Shrapnel Casing and Wide-Blast Charge stack.
func grenade_damage() -> float: return (38.0 + D.dmg * 1.5) * (1.0 + float(S.grenadeDmgPct))
func grenade_radius() -> float: return 114.0 * sqrt(float(S.boomMul)) * (1.0 + float(S.grenadeRadiusPct))

## Any laser on the villain: main gun, an extra Laser Emitter, or the off-hand gun.
func has_laser() -> bool:
	if (S.guns as Array).has("laser"): return true
	return build.off != null and build.off.get("kind", "gun") == "gun" and AMMO[int(build.off.get("ammo", 0))].id == "laser"

func aim_guide_level() -> int:
	return clampi(int(CNT.get("telescope",0)),0,2)

## Cumulative thresholds, checked from legendary down. Subtraction gives disjoint slot odds.
## Intel biases items within a tier; it never bypasses the rarity gates.
func shop_tier_chances(w: int = -1) -> Array:
	var completed := shop_wave() if w < 0 else maxi(1, w)
	var thresholds: Array = [0.0, 1.0, 0.0, 0.0, 0.0]
	for tier in range(2, 5):
		var rule: Dictionary = RULES.shop.rarity[str(tier)]
		thresholds[tier] = luck_chance(clampf((completed - int(rule.min_wave) + 1) * float(rule.per_wave), 0.0, float(rule.cap)))
	return [0.0, 1.0 - thresholds[2], thresholds[2] - thresholds[3], thresholds[3] - thresholds[4], thresholds[4]]

func tier_weights(w: int) -> Dictionary:
	var odds := shop_tier_chances(w)
	return {1: odds[1], 2: odds[2], 3: odds[3], 4: odds[4]}

func roll_shop_tier(w: int = -1) -> int:
	var odds := shop_tier_chances(w)
	var roll := randf()
	for tier in range(4, 0, -1):
		roll -= float(odds[tier])
		if roll < 0.0: return tier
	return 1

func reroll_step(w: int = -1) -> int:
	return maxi(1, floori((shop_wave() if w < 0 else maxi(1, w)) * float(RULES.shop.reroll_step_wave)))

func first_reroll_cost(w: int = -1) -> int:
	var completed := shop_wave() if w < 0 else maxi(1, w)
	return floori(completed * float(RULES.shop.reroll_wave)) + reroll_step(completed)

## Each purchase discounts this shelf's next reroll by one quarter, rounded up to whole scrap.
## Full-shelf price escalation is separate, so buying an item cannot erase prior paid rerolls.
func current_reroll_cost() -> int:
	if free_rerolls > 0: return 0
	if not bool(RULES.shop.get("purchase_reroll_discount", true)): return reroll_cost
	var bought := offers.filter(func(o): return o.sold).size()
	var count := maxi(1, int(RULES.shop.offers))
	return ceili(reroll_cost * maxf(0.0, 1.0 - float(bought) / count))

func free_rerolls_per_wave() -> int:
	var amount := 0
	for id in build.items: amount += int(ITEM[id].get("shop_rerolls", 0))
	return amount

func toggle_offer_lock(i: int) -> bool:
	if i < 0 or i >= offers.size() or offers[i].sold or not item_available(offers[i].it): return false
	offers[i].locked = not offers[i].get("locked", false)
	return true

## Prefer new stock; only allow a repeat when the eligible pool cannot fill a slot otherwise.
func _fresh_pool(pool: Array, previous_ids: Array) -> Array:
	var fresh := pool.filter(func(it): return not previous_ids.has(it.id))
	return pool if fresh.is_empty() else fresh

func gen_offers(preserve_locked := true, avoid_previous := false) -> void:
	var previous := offers
	var previous_ids: Array = previous.map(func(o): return o.it.id) if avoid_previous else []
	var held: Dictionary = {}
	var picked: Array = []
	var has_part := false
	var w := shop_wave()
	var count := int(RULES.shop.offers)
	var support_ids: Array = RULES.shop.get("early_support_ids", [])
	var has_support := false
	if preserve_locked:
		for i in mini(previous.size(), count):
			var o: Dictionary = previous[i]
			if o.get("locked", false) and not o.sold and item_available(o.it) and not picked.has(o.it.id):
				held[i] = o; picked.append(o.it.id)
				has_part = has_part or o.it.has("swap")
				has_support = has_support or support_ids.has(o.it.id)
	offers = []
	for i in count:
		if held.has(i):
			offers.append(held[i]); continue
		var tier := roll_shop_tier(w)
		var pool: Array = []
		# The last replaceable slot guarantees one useful foundation in the opening shops.
		var last_free := true
		for later in range(i + 1, count):
			if not held.has(later): last_free = false; break
		if w <= int(RULES.shop.get("early_support_through", 0)) and not has_support and last_free:
			pool = ITEMS.filter(func(it): return support_ids.has(it.id) and int(it.t) <= tier and item_available(it) and not picked.has(it.id))
		# At most one part, including a locked part; a rolled tier can offer a cheaper-tier part.
		if pool.is_empty() and w >= int(RULES.parts.min_wave) and not has_part and randf() < float(RULES.parts.chance):
			pool = PARTS.filter(func(it): return int(it.t) <= tier and part_available(it) and not picked.has(it.id))
		if pool.is_empty():
			pool = ITEMS.filter(func(it): return int(it.t) <= tier and item_available(it) and not picked.has(it.id))
			pool = _fresh_pool(pool, previous_ids)
			# An empty rare pool falls back to its nearest populated lower tier, never above the roll.
			for fallback in range(tier, 0, -1):
				var same_tier := pool.filter(func(it): return int(it.t) == fallback)
				if not same_tier.is_empty(): pool = same_tier; break
		else: pool = _fresh_pool(pool, previous_ids)
		if pool.is_empty(): continue
		var it: Dictionary = weighted_pick(pool)
		offers.append({"it": it, "price": wave_price(it.c, w), "sold": false, "locked": false})
		picked.append(it.id)
		has_part = has_part or it.has("swap")
		has_support = has_support or support_ids.has(it.id)

## Picks one entry from an offer pool, weighted by the Intel points assigned to each module (game/intel.gd).
## With no points assigned this is a uniform pick. Use it anywhere modules are rolled.
func weighted_pick(pool: Array) -> Dictionary:
	if pool.is_empty(): return {}
	var tot := 0.0
	for it in pool: tot += intel.weight(String(it.get("id", "")))
	var r := randf() * tot
	for it in pool:
		r -= intel.weight(String(it.get("id", "")))
		if r < 0.0: return it
	return pool[-1]

## Chance that an item is among the very next pick from `pool` (for the Intel screen's odds readout).
func pick_share(pool: Array, id: String) -> float:
	var tot := 0.0
	for it in pool: tot += intel.weight(String(it.get("id", "")))
	return intel.weight(id) / tot if tot > 0.0 and pool.any(func(it): return it.get("id", "") == id) else 0.0

func open_shop_for_next_wave() -> void:
	wave += 1
	reroll_cost = first_reroll_cost()
	free_rerolls = free_rerolls_per_wave()
	gen_offers(true, true)

func buy(i: int) -> bool:
	if i < 0 or i >= offers.size(): return false
	var o: Dictionary = offers[i]
	if o.it.has("swap"): return _buy_part(o)
	if o.sold or scrap < o.price or not item_available(o.it): return false
	scrap -= o.price; o.sold = true; o.locked = false
	if o.it.has("luck_dose"):
		tonic_luck = minf(float(o.it.luck_dose), float(RULES.get("luck",{}).get("tonic_points",30.0)))
		tonic_wave = wave
		recompute(); _restock_if_bought_out()
		return true
	if o.it.has("consumable"):   # an ability kit: owned for the run, equipped on X or Y, used on a cooldown
		var id: String = o.it.consumable
		consumables_owned[id] = true; equip_ability(id); recompute()
		_restock_if_bought_out()
		return true
	if o.it.has("action"): equip_ability(o.it.action)
	if o.it.id in CAPACITORS:build.items=build.items.filter(func(id):return id not in CAPACITORS)
	build.items.append(o.it.id)
	free_rerolls += int(o.it.get("shop_rerolls", 0))
	if o.it.id == "offhand":
		build.off = {"kind":"gun","ammo": off_ammo(), "frame": 0, "items": []}
	elif o.it.has("arm"): build.off = {"kind":o.it.arm}
	if o.it.id == "offhand" or o.it.has("arm"): build.hands_swapped = false   # a new weapon goes on the arm (the shop then offers the swap)
	recompute()
	_restock_if_bought_out()
	return true

## Buying the shelf out grants a refill without spending scrap or increasing the paid reroll price.
func _restock_if_bought_out() -> void:
	if offers.size() == int(RULES.shop.offers) and offers.all(func(o): return o.sold or not item_available(o.it)):
		gen_offers(true, true)

## Swap the main gun's ammo/frame. A bought part being replaced is traded in for its sell refund
## (counted towards the price); a starting part is just dropped.
func _buy_part(o: Dictionary) -> bool:
	var part: String = o.it.swap
	var back := part_trade_in(part)
	if o.sold or scrap + back < o.price or not part_available(o.it): return false
	scrap += back - o.price; o.sold = true; o.locked = false
	build[part] = int(o.it.idx)
	if not build.has("swapped"): build.swapped = {"ammo": false, "frame": false}
	build.swapped[part] = true
	if part == "ammo": build.hands_swapped = false
	if not custom_name: build.name = weapon_name()
	recompute()
	_restock_if_bought_out()
	return true

## ---- recycling (shop only): 25% of the current price, rounded down ----
## The rate keeps an early locked bargain from turning into a profitable late-game sale.
const SELL_RATE := 0.25

func sell_price(id: String) -> int:
	if id.begins_with("part:"): return part_trade_in(id.substr(5))
	var it: Dictionary = ITEM[id]
	return maxi(1, floori(wave_price(it.c) * SELL_RATE))

## "" if the item can be sold, otherwise the reason (shown in the shop).
## Owned things in the shop list: build.items ids plus "part:ammo" / "part:frame" for the main gun's parts.
func sell_block_reason(id: String) -> String:
	if id.begins_with("part:"):
		var part := id.substr(5)
		if _swapped(part): return ""
		return "Starting %s" % part
	if not build.items.has(id): return "Not installed"
	if id == "bionic_arm":
		var deps: Array = []
		for d in build.items:
			if d == "offhand" or ITEM[d].has("arm"):
				if not deps.has(ITEM[d].name): deps.append(ITEM[d].name)
		if not deps.is_empty(): return "Mounted: " + ", ".join(deps)
	if id == "lens" and CNT.get("lens", 0) == 1 and CNT.has("sustain"): return "Sustained Beam installed"
	return ""

func sell(id: String) -> int:
	if sell_block_reason(id) != "": return 0
	if id.begins_with("part:"):
		# selling a bought part puts the run's starting part back on the gun
		var part := id.substr(5); var got := part_trade_in(part)
		build[part] = _start_part(part); build.swapped[part] = false; build.hands_swapped = false
		if not custom_name: build.name = weapon_name()
		scrap += got
		recompute()
		return got
	var refund := sell_price(id)
	build.items.remove_at(build.items.rfind(id))   # remove one copy (the newest)
	if id == "offhand" or ITEM[id].has("arm"): _rebuild_off()
	scrap += refund
	recompute()
	return refund

## Kind the arm will hold after _rebuild_off(): the newest owned slot item.
func _rebuilt_kind() -> String:
	for i in range(build.items.size() - 1, -1, -1):
		var id: String = build.items[i]
		if id == "offhand": return "gun"
		if ITEM[id].has("arm"): return ITEM[id].arm
	return ""

## The arm slot holds the most recently bought slot item that is still owned (same rule as buy()).
func _rebuild_off() -> void:
	var prev = build.off
	if prev == null or prev.get("kind", "gun") != _rebuilt_kind(): build.hands_swapped = false
	build.off = null
	for i in range(build.items.size() - 1, -1, -1):
		var id: String = build.items[i]
		if id == "offhand":
			if prev != null and prev.get("kind", "gun") == "gun": build.off = prev
			else: build.off = {"kind": "gun", "ammo": off_ammo(), "frame": 0, "items": []}
			return
		if ITEM[id].has("arm"):
			build.off = {"kind": ITEM[id].arm}
			return

func reroll() -> bool:
	var cost := current_reroll_cost()
	if scrap < cost or offers.is_empty(): return false
	if offers.all(func(o): return not o.sold and o.get("locked", false) and item_available(o.it)): return false
	if free_rerolls > 0: free_rerolls -= 1
	else:
		scrap -= cost
		if cost > 0: reroll_cost += reroll_step()
	gen_offers(true, true)
	return true

# =============== STATS TEXT ===============
func equipped_action() -> String:
	for i in range(build.items.size() - 1,-1,-1):
		var it: Dictionary = ITEM[build.items[i]]
		if it.has("action"): return it.action
	return ""

func arm_name(kind: String) -> String:
	for it in ITEMS:
		if it.get("arm","") == kind: return it.name
	return kind

## Bare bionic fist: what the arm swings when no melee weapon is mounted.
const FIST_MELEE := {"reach":58.0,"arc":0.4,"swing":0.26,"cd":0.72,"dmg":10.0,"scale":0.35,"knock":130.0,"targets":1,"proc":false}

## Manual main-hand melee is independent of the automatic bionic arm.
func primary_melee_spec() -> Dictionary:
	if not melee_enabled():return {}
	if not has_primary_melee(): return {}
	var kind: String = primary_kind()
	var spec: Dictionary = ITEM[kind].melee.duplicate()
	spec.kind = kind; spec.proc = true
	spec.dmg *= 2.5; spec.scale = 1.75; spec.cd *= 0.6
	return _scaled_melee(spec)

## Auto-swing stats for the arm slot: the mounted melee weapon, the bare fist, or {} when the arm is busy or absent.
func melee_spec() -> Dictionary:
	if CNT.get("bionic_arm",0) == 0: return {}
	# The common arm protects its owner while empty even when optional melee weapons are retired.
	if build.off == null: return _scaled_melee(FIST_MELEE.duplicate())
	if not melee_enabled():return {}
	var kind: String = arm_off().get("kind","gun")
	for it in ITEMS:
		if it.get("arm","") == kind and it.has("melee"):
			var spec: Dictionary = it.melee.duplicate(); spec.kind = kind; spec.proc = true
			return _scaled_melee(spec)
	return {}

## Melee upgrades: attack speed shortens swing + cooldown, reach and damage scale directly.
func _scaled_melee(spec: Dictionary) -> Dictionary:
	var speed: float = 1.0 + float(S.meleeSpd)
	spec.cd = maxf(0.12, float(spec.cd) / speed); spec.swing = maxf(0.08, float(spec.swing) / sqrt(speed))
	spec.reach = float(spec.reach) * (1.0 + float(S.meleeReach))
	spec.dmg = float(spec.dmg) * (1.0 + float(S.meleeDmg)); spec.scale = float(spec.scale) * (1.0 + float(S.meleeDmg))
	return spec

func shove_arc() -> float:return rad_to_deg(preload("res://game/shove.gd").half_arc(S))*2.0

func stats_rows() -> Array:
	## [label, value, is_effect]
	var r: Array = []
	var pct := func(v): return str(roundi(v * 100)) + "%"
	r.append(["Push arc", "%d°" % roundi(shove_arc()), false])
	if has_primary_melee():
		var main := primary_melee_spec()
		r.append(["Swing damage", "%.1f" % (main.dmg + D.dmg * main.scale), false])
		r.append(["Blade reach", str(roundi(main.reach)), false])
		r.append(["Control", "Sweep stick / mouse", false])
	else:
		r.append(["Damage", "%.1f" % D.dmg, false]); r.append(["Fire rate", "%.2f/s" % (1.0 / D.cd), false])
		r.append(["Range", str(roundi(D.range)), false]); r.append(["Shot width", str(roundi(D.width)), false])
	if D.shots > 1: r.append(["Shots per fire", str(D.shots), false])
	if S.guns.size() > 1: r.append(["Guns", " + ".join(S.guns), false])
	if has_laser(): r.append(["Laser", "beam" if S.beam else "bolt", false])
	if CNT.get("capacitor",0)>0: r.append(["Capacitor", "2.5× laser · 1.5s charge", false])
	elif capacitor_id()!="": r.append(["Capacitor", ITEM[capacitor_id()].name, false])
	r.append(["Pierce", "∞" if ammo_id() == "laser" and S.beam else str(S.pierce), false])
	r.append(["Loot drop", pct.call(drop_chance()), false])
	r.append(["Luck", "%d%s" % [roundi(effective_luck()), " · tonic" if tonic_luck>0.0 else ""], false])
	if build.off != null:
		var kind: String = arm_off().get("kind","gun")
		var label: String = AMMO[build.off.ammo].name+" · rear fire" if kind=="gun" else arm_name(kind)
		var spec := melee_spec()
		if not spec.is_empty(): label += " · auto melee %.2fs" % float(spec.cd)
		r.append(["Arm slot",label,false])
	elif CNT.get("bionic_arm",0)>0: r.append(["Arm slot","Auto punch · %.2fs cooldown" % float(melee_spec().cd),false])
	if equipped_action() != "": r.append(["B action", ITEM[equipped_action()].name, false])
	if S.burn: r.append(["🔥 Burn", "%.1f/s" % S.burn, true])
	if S.acid: r.append(["🧫 Chem burn", "%.1f/s" % S.acid, true])
	if S.burnSpread: r.append(["🔥 Fire spread", pct.call(S.burnSpread) + "/s", true])
	if S.poison: r.append(["☠ Poison", "%s/s·stack" % str(S.poison), true])
	if S.poisonSpread: r.append(["☠ Poison spread", pct.call(S.poisonSpread) + "/s", true])
	if S.bleed: r.append(["🩸 Bleed", "%.1f/s·stack" % S.bleed, true])
	if S.sick: r.append(["🦠 Sickness", pct.call(S.sick), true])
	if S.ebola: r.append(["🦠 Ebola Ammo", "%.0f/s · infectious bodies" % (4.0*S.ebola), true])
	if S.freeze: r.append(["🧊 Chill", pct.call(S.freeze), true])
	for prefix in ["shove","dash"]:
		for effect in ["Burn","Poison","Frost","Shock","Radiation"]:
			var value:=float(S[prefix+effect])
			if value<=0.0:continue
			var amount: String=pct.call(value)+" chill" if effect=="Frost" else (str(value)+" dose" if effect=="Radiation" else str(value)+(" dmg" if effect=="Shock" else "/s"))
			r.append([("Shove " if prefix=="shove" else "Dash trail ")+effect.to_lower(),amount,true])
	if owned_abilities().has("grenade") and (S.grenadeDmgPct or S.grenadeRadiusPct):
		r.append(["💣 Grenade", "%.0f dmg · %.0f radius" % [grenade_damage(), grenade_radius()], true])
	if S.mind: r.append(["🌀 Mind control", pct.call(S.mind), true])
	if S.chain: r.append(["⚡ Chain jumps", str(S.chain), true])
	if CNT.get("tesla_helmet", 0): r.append(["⚡ Helmet", "3 dmg · 110 radius · 3 foes", true])
	if S.explode: r.append(["💣 Explode", pct.call(S.explode), true])
	if S.bomb: r.append(["⏰ Time bomb", pct.call(S.bomb), true])
	if S.remote: r.append(["📡 Remote mine", pct.call(S.remote), true])
	if S.execute: r.append(["💀 Disintegrate <", pct.call(S.execute), true])
	if S.lifesuck: r.append(["💉 Life suck", pct.call(S.lifesuck), true])
	if S.orbs: r.append(["🟢 Orbs", str(S.orbs), true])
	if S.moon: r.append(["🌕 Moon laser", str(S.moon), true])
	if S.crit > 0.051: r.append(["🧐 Crit", pct.call(S.crit), true])
	r.append(["Max HP", str(D.maxHp), false])
	if S.regen: r.append(["Regen", "%.1f/s" % S.regen, false])
	if S.armor: r.append(["Armor", str(S.armor), false])
	var protection_pct := roundi((float(D.hitProtection)-1.0)*100.0)
	r.append(["Hit protection", "%s%d%% · %.2f–%.2fs" % ["+" if protection_pct>0 else "",protection_pct,0.2*float(D.hitProtection),0.4*float(D.hitProtection)], false])
	r.append(["Speed", str(roundi(D.speed)), false])
	r.append(["Dash cooldown", "%.2fs" % float(D.dashCooldown), false])
	var dash_pct := roundi(float(S.dashDistancePct)*100.0)
	r.append(["Dash distance", "%s%d%% · %d" % ["+" if dash_pct>0 else "",dash_pct,roundi(D.dashDistance)], false])
	if S.scrapPct: r.append(["Scrap bonus", "+" + pct.call(S.scrapPct), false])
	return r

# =============== DIFFICULTY (picked after the design screen) ===============
# Like Brotato's danger levels: a constant for the whole run. Heat is the fixed value of the pick.
const DIFFICULTY := ["PETTY CROOK","NUISANCE","MENACE","SUPERVILLAIN","ARCH-NEMESIS"]
const DIFFICULTY_FLAVOR := ["Mall cops and parking wardens. A gentle start.","The precinct takes you seriously now.",
	"Every squad car in town has your photo.","SWAT is on speed dial. They hit hard.","The whole force, at full strength. Good luck."]
const OPENING_HEAT := [0.0,1.5,3.0,4.5,6.0]
## Per-tier multipliers (index = stars-1). Each tier moves several dials at once so the jump is felt:
## Petty Crook is forgiving (soft hits, sparse cops), Arch-Nemesis is fast, dense, and hits twice as hard.
## HP stays low enough at every tier that the starting gun still one-shots a wave-1 cop.
## Payout falls as spawns rise, so harder tiers aren't simply richer (more cops = more drops already).
const TIER := {
	"hp":     [0.85, 1.0, 1.1, 1.2, 1.3],
	"dmg":    [0.6, 1.0, 1.25, 1.5, 1.7],
	"spawn":  [0.75, 1.0, 1.25, 1.45, 1.6],
	"speed":  [0.92, 1.0, 1.06, 1.11, 1.15],
	"payout": [1.0, 1.0, 0.95, 0.92, 0.9],
	"unlock": [0, 0, 1, 2, 3],   # tougher cop types show up this many waves earlier
}
const LevelTheme = preload("res://levels/arena_level.gd")
var heat := 0.0
var difficulty := 1          # 1..5
var theme_order: Array = []  # wave themes for this run (cosmetic only)

func difficulty_name(stars: int = -1) -> String: return DIFFICULTY[clampi((difficulty if stars<0 else stars)-1,0,4)]
func set_difficulty(level: int) -> bool:
	if not unlocks.difficulty_available(level): return false
	difficulty = level; heat = OPENING_HEAT[difficulty-1]
	return true
func tier(key: String, level: int = -1) -> float:
	return float(TIER[key][clampi((difficulty if level < 0 else level) - 1, 0, 4)])
## Cop HP multiplier.
func tough_mult() -> float: return tier("hp")
## Cop damage multiplier.
func damage_mult() -> float: return tier("dmg")
## Spawn-rate multiplier (also scales group size).
func spawn_mult() -> float: return tier("spawn")
## Cop move-speed multiplier.
func speed_mult() -> float: return tier("speed")
## Scrap/cash multiplier.
func payout_mult() -> float: return tier("payout")
func payout_for(level: int) -> float: return tier("payout", level)

# =============== TRAIN HEIST (game/train_heist.gd) ===============
## One wave per run (picked from rules.json heist.waves, never a boss wave) is the train heist: reach the vault car
## before the wave timer runs out to win this difficulty's reward (heist.rewards[difficulty-1]).
var heist_wave := 0
var bank_cracked := false   # the bank vault opens once per run (game/bank_vault.gd)

func pick_heist_wave() -> int:
	var waves: Array = RULES.get("heist", {}).get("waves", []).filter(func(w): return boss_for(int(w)) == null)
	return int(waves.pick_random()) if not waves.is_empty() else 0

func is_heist_wave(w: int = -1) -> bool: return heist_wave > 0 and (wave if w < 0 else w) == heist_wave

## Item id of the heist reward for a difficulty (1..5).
func heist_reward(level: int = -1) -> String:
	var rewards: Array = RULES.get("heist", {}).get("rewards", [])
	var i := (difficulty if level < 0 else level) - 1
	return str(rewards[i]) if i >= 0 and i < rewards.size() else ""

## The villain cracked the vault: unlock this difficulty's reward for good (first time only) and bolt a free copy
## onto the gun for the rest of the run. Returns {id, unlocked: bool}.
func claim_heist() -> Dictionary:
	var id := heist_reward()
	var got: Array = unlocks.note_heist(difficulty)
	if id != "" and ITEM.has(id):
		build.items.append(id); recompute()
	return {"id": id, "unlocked": got.has("item:" + id)}

## Item id of the bank vault reward for a difficulty (1..5).
func bank_reward(level: int = -1) -> String:
	var rewards: Array = RULES.get("bank", {}).get("rewards", [])
	var i := (difficulty if level < 0 else level) - 1
	return str(rewards[i]) if i >= 0 and i < rewards.size() else ""

## The villain opened the bank vault: unlock this difficulty's bank reward for good (first time only) and bolt a
## free copy onto the gun for the rest of the run. Returns {id, unlocked: bool}.
func claim_bank() -> Dictionary:
	var id := bank_reward()
	var got: Array = unlocks.note_bank(difficulty)
	if id != "" and ITEM.has(id):
		build.items.append(id); recompute()
	return {"id": id, "unlocked": got.has("item:" + id)}

## Arena run finale (rules.json finale): the last waves move to the heist picked by the run's difficulty.
func is_finale_wave(w: int = -1) -> bool:
	var f: Dictionary = RULES.get("finale", {})
	var at := wave if w < 0 else w
	return not f.is_empty() and at >= int(f.from) and at <= int(f.to)

## Theme id of the difficulty's final heist (arena_level.THEMES key).
func finale_theme(level: int = -1) -> String:
	var themes: Array = RULES.get("finale", {}).get("themes", [])
	return str(themes[clampi((difficulty if level < 0 else level) - 1, 0, themes.size() - 1)]) if not themes.is_empty() else ""

func finale_name(level: int = -1) -> String:
	var names: Array = RULES.get("finale", {}).get("names", [])
	return str(names[clampi((difficulty if level < 0 else level) - 1, 0, names.size() - 1)]) if not names.is_empty() else ""

## Wave 1 is always the street; the rest of the themes are shuffled per run.
func theme_for_wave(w: int) -> String:
	if is_heist_wave(w): return "train"
	if theme_order.is_empty():
		var rest: Array = LevelTheme.ORDER.slice(1); rest.shuffle()
		theme_order = [LevelTheme.ORDER[0]] + rest
	return LevelTheme.theme_for_wave(w,theme_order)
