extends RefCounted
## Reusable outdoor encounter dressing: all use the existing city roads and open centre.
const Furniture=preload("res://levels/street_furniture.gd")
const DISTRICTS := [
	{"name":"COMMERCIAL BLOCK","props":["bus_shelter","newspaper","bench","bench","planter","planter","payphone","newspaper"],
		"arrival": Vector2(2090, 1160),
		"landmarks":[["bus_shelter", Vector2(2030, 1435)], ["newspaper", Vector2(2166, 1435)], ["payphone", Vector2(2256, 1435)]]},
	{"name":"RESIDENTIAL STREETS","props":["bench","planter","bench","bench","planter","planter","payphone","newspaper"],
		"arrival": Vector2(975, 1150),
		"landmarks":[["planter", Vector2(1130, 1445)], ["bench", Vector2(944, 1445)], ["planter", Vector2(760, 1445)]]},
	{"name":"SERVICE LANES","props":["dumpster","dumpster","dumpster","dumpster","payphone","planter","payphone","newspaper"],
		"arrival": Vector2(2200, 1015),
		"landmarks":[["dumpster", Vector2(2050, 790)], ["dumpster", Vector2(2205, 790)], ["dumpster", Vector2(2360, 790)]]},
	{"name":"BANK APPROACH","props":["planter","bench","bus_shelter","planter","planter","planter","payphone","newspaper"],
		"arrival": Vector2(1600, 965),
		"landmarks":[["planter", Vector2(1250, 863)], ["planter", Vector2(1950, 863)], ["bench", Vector2(1070, 850)], ["bench", Vector2(2130, 850)]]},
]
static func district(wave: int, district_seed := -1) -> Dictionary:
	var index := posmod(wave - 1, DISTRICTS.size())
	if district_seed < 0: return DISTRICTS[index]
	var order := DISTRICTS.duplicate()
	var rng := RandomNumberGenerator.new()
	rng.seed = district_seed
	for i in range(order.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap: Dictionary = order[i]
		order[i] = order[j]
		order[j] = swap
	return order[index]

static func placements(wave: int, big: bool, mission := false, district_seed := -1) -> Array:
	var result: Array=[]
	if mission:
		for block in 5:
			var types: Array=district(block+1).props
			result.append(Furniture.record(types[0],Vector2(block*640+100,1020)))
			result.append(Furniture.record(types[1],Vector2(block*640+425,1320)))
		return result
	# Horizontal furniture follows the north/south kerbs. Narrow utility objects
	# and end-on planters occupy the side kerbs, away from the four crossings.
	var points := [Vector2(1220,820),Vector2(1980,820),Vector2(1190,1420),Vector2(2010,1420),Vector2(1340,730),Vector2(1860,1580),Vector2(980,820),Vector2(2220,1400)] if big else [Vector2(180,140),Vector2(1410,140),Vector2(190,1010),Vector2(1400,1010),Vector2(90,570),Vector2(1510,570),Vector2(600,110),Vector2(1000,1030)]
	var district_data := DISTRICTS[3] if big and wave == 5 and district_seed >= 0 else district(wave, district_seed)
	# Lay out each district's recognizable streetside group before adding smaller props.
	if big and district_seed >= 0:
		for landmark in district_data.landmarks:
			result.append(Furniture.record(landmark[0], landmark[1]))
	var types: Array = district_data.props
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([district_seed, wave])
	for i in points.size():
		var side := i in [4,5]
		var point: Vector2 = points[i]
		if district_seed >= 0:
			point += Vector2(0, rng.randi_range(-44, 44)) if side else Vector2(rng.randi_range(-72, 72), 0)
		result.append(Furniture.record(types[i],point,side and types[i]=="planter"))
	return result

static func dress(level, wave: int, big: bool, mission := false, district_seed := -1) -> void:
	if not FileAccess.file_exists(Furniture.DIR+"bench.png") and not ResourceLoader.exists(Furniture.DIR+"bench.png"):return
	var gap := 44.0 if big and not mission else 20.0
	for data in placements(wave,big,mission,district_seed):
		var rect: Rect2=data.rect
		if rect.grow(180).has_point(level.spawn):continue
		if level.props.any(func(p):return p.rect.grow(gap).intersects(rect)):continue
		if level.walls.any(func(w):return not w.open and w.rect.grow(gap if big and not mission else 12.0).intersects(rect)):continue
		if level.lamps.any(func(p):return rect.grow(24).has_point(p)):continue
		if big and not mission and preload("res://levels/rainy_street.gd").crosswalks().any(func(c):return c.grow(18).intersects(rect)):continue
		level.walls.append({"rect":rect,"open":false,"prop_index":level.props.size()})
		level.props.append(data);level._spawn_prop(data)
	if not mission:
		level.theme.name = "NORTHSTAR BANK EXTERIOR" if big and wave == 5 and district_seed >= 0 else district(wave, district_seed).name
