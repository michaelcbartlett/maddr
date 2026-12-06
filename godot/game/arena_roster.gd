extends RefCounted
## Only imported replacements enter the arena; legacy enemies stay in legacy modes.
const Edited=preload("res://enemies/edited_art.gd")
const ENTRIES := [
	["cop",1,10.0,"cop"],["k9",2,4.0,"dog"],["swat_shield",3,2.0,"swat_shield"],
	["det",4,3.0,"det"],["medic",7,0.8,"medic"],["brute",8,1.8,"brute"],["drone",11,1.6,"drone"],
	["fbi",14,1.5,"fbi"],["undercover",15,2.0,"undercover"],["police_captain",16,0.7,"police_captain"]]

# Cadence multipliers average 1.0 over each cycle so waves keep their baseline pressure.
const PATTERNS := [
	{"cadence": [0.92, 1.08], "weights": {"cop": 1.3, "medic": 1.4}, "escort": 0.25, "directed": false},
	{"cadence": [0.62, 1.38], "weights": {"k9": 1.8, "drone": 1.6}, "escort": 0.35, "directed": true},
	{"cadence": [0.76, 0.80, 1.44], "weights": {"swat_shield": 1.8, "brute": 1.6, "police_captain": 1.4}, "escort": 0.8, "directed": true},
	{"cadence": [1.26, 0.88, 0.74, 1.12], "weights": {"det": 1.7, "fbi": 1.6, "undercover": 1.5}, "escort": 0.65, "directed": false},
]

static func remaining(a, type: String) -> int:
	var limit := int(Run.ET[type].get("max_alive", 9999))
	var alive: int = a.enemies.filter(func(enemy): return not enemy.dead and enemy.type == type).size()
	var pending: int = a.markers.filter(func(marker): return marker.type == type).size()
	return maxi(0, limit - alive - pending)

static func available(a,wave: int) -> Array:
	return ENTRIES.filter(func(row):
		if wave<int(row[1]):return false
		if row[0]=="k9" and not a.arena_dog_ready:return false
		if row[0]=="swat_shield" and not a.arena_swat_ready:return false
		if remaining(a, row[0]) == 0:return false
		return Edited.has(row[3],"idle"))

static func pick(a, wave: int, rng: RandomNumberGenerator, weights: Dictionary) -> String:
	var entries:=available(a,wave)
	# Guaranteed appearances take priority over the wave's weighted roster.
	for row in entries:
		if row[0]!="cop" and not a.roster_spawned.has(row[0]):return row[0]
	if entries.is_empty(): return ""
	var chances := PackedFloat32Array()
	for row in entries:
		chances.append(float(row[2]) * float(weights.get(row[0], 1.0)))
	return entries[rng.rand_weighted(chances)][0]
static func boss_for(wave: int,difficulty: int) -> Variant:
	if wave==5:return {"id":"ironclad","hp":1.2,"base_hp":1500.0,"speed":1.75,"name":"CAPTAIN IRONCLAD","optional":true,"time_multiplier":2.2}
	if wave==10:return {"id":"surge","hp":1.5,"base_hp":1300.0,"name":"STATIC SURGE","hold":true}
	if wave == 20 and difficulty == 1:
		# Sandra Sinclair (codename Mirage) is the difficulty-1 final boss: "hold" keeps wave 20 open until she is
		# defeated, so the run is won only by beating her (she never escapes on the timer).
		return {"id": "psychic", "hp": 1.0, "base_hp": 2320.0, "name": "SANDRA SINCLAIR", "hold": true}
	if wave==20:return {"id":"ironclad","hp":1.6,"base_hp":3200.0,"speed":2.0,"stage":2,"name":"CAPTAIN IRONCLAD — OVERDRIVE","optional":true,"time_multiplier":2.0}
	if difficulty>1 and wave==15 and Edited.has("hero_witch","idle"):return {"id":"witch","hp":0.85,"base_hp":1800.0,"name":"DR. VIOLET HEX"}
	return null
