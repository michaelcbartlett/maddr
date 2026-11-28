extends RefCounted
## Reusable outdoor encounter dressing: all use the existing city roads and open centre.
const Furniture=preload("res://levels/street_furniture.gd")
const DISTRICTS := [
	{"name":"COMMERCIAL BLOCK","props":["bus_shelter","newspaper","bench","bench","planter","planter","payphone","newspaper"]},
	{"name":"RESIDENTIAL STREETS","props":["bench","planter","bench","bench","planter","planter","payphone","newspaper"]},
	{"name":"SERVICE LANES","props":["dumpster","dumpster","dumpster","dumpster","payphone","planter","payphone","newspaper"]},
	{"name":"BANK APPROACH","props":["planter","bench","bus_shelter","planter","planter","planter","payphone","newspaper"]},
]
static func district(wave: int) -> Dictionary:
	return DISTRICTS[posmod(wave-1,DISTRICTS.size())]

static func placements(wave: int, big: bool, mission := false) -> Array:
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
	var types: Array=district(wave).props
	for i in points.size():
		var side := i in [4,5]
		result.append(Furniture.record(types[i],points[i],side and types[i]=="planter"))
	return result

static func dress(level, wave: int, big: bool, mission := false) -> void:
	if not FileAccess.file_exists(Furniture.DIR+"bench.png") and not ResourceLoader.exists(Furniture.DIR+"bench.png"):return
	for data in placements(wave,big,mission):
		var rect: Rect2=data.rect
		if rect.grow(180).has_point(level.spawn):continue
		if level.props.any(func(p):return p.rect.grow(20).intersects(rect)):continue
		if level.walls.any(func(w):return not w.open and w.rect.grow(12).intersects(rect)):continue
		if level.lamps.any(func(p):return rect.grow(24).has_point(p)):continue
		if big and not mission and preload("res://levels/rainy_street.gd").crosswalks().any(func(c):return c.grow(18).intersects(rect)):continue
		level.walls.append({"rect":rect,"open":false,"prop_index":level.props.size()})
		level.props.append(data);level._spawn_prop(data)
	if not mission:level.theme.name=district(wave).name
