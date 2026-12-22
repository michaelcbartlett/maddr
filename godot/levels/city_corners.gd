extends Node2D
## Fills the four pavement blocks around the crossroads: shops with an alley, a park, a car park or a market.
## A wide strip along every kerb stays clear and every lot is open on at least three sides, so there is always
## somewhere to run. Buildings only stand on the two north blocks, where their fronts face the road.
const Prop = preload("res://levels/scenery_prop.gd")
const Furniture = preload("res://levels/street_furniture.gd")
const BLOCKS := [Rect2(24, 40, 1234, 660), Rect2(1942, 40, 1234, 660), Rect2(40, 1500, 1200, 660), Rect2(1960, 1500, 1200, 660)]   # NW NE SW SE
const SHOPS := ["shop_diner", "shop_pawn", "shop_laundromat", "shop_grocer"]
## Lots per wave, in BLOCKS order. The first visit (1-5) is a shopping street; the return (11-15) is a rougher side of town.
const FIRST := [["shops", "shops", "park", "lot"], ["shops", "shops", "market", "park"], ["shops", "corner_lot", "lot", "park"],
	["corner_lot", "shops", "park", "market"], ["shops", "shops", "park", "park"]]
const RETURN := [["park", "corner_lot", "lot", "market"], ["corner_lot", "market", "lot", "lot"], ["market", "park", "market", "lot"],
	["lot", "corner_lot", "park", "lot"], ["corner_lot", "lot", "market", "park"]]
var _patches: Array = []

static func plan(wave: int) -> Array:
	return RETURN[clampi(wave - 11, 0, 4)] if wave >= 11 else FIRST[clampi(wave - 1, 0, 4)]

static func dress(level, wave: int, layout_seed: int, blocked := Rect2()) -> void:
	if not Prop.ready_for("tree"): return
	var ground: Node2D = load("res://levels/city_corners.gd").new()
	ground.z_index = -9; ground.name = "CityCorners"
	level.add_child(ground); level.corner_ground = ground
	var rng := RandomNumberGenerator.new(); rng.seed = hash([layout_seed, wave, "corners"])
	var shops := SHOPS.duplicate()
	for i in range(shops.size() - 1, 0, -1):
		var j := rng.randi_range(0, i); var swap = shops[i]; shops[i] = shops[j]; shops[j] = swap
	var lots := plan(wave)
	for i in 4:
		var block: Rect2 = BLOCKS[i]
		match lots[i]:
			"shops": ground._shops(level, block, shops, blocked, 2)
			"corner_lot":
				# The lot takes whatever the shop leaves on the crossroads side.
				var used: float = Prop.SPECS[shops[0]].width + 100.0
				ground._shops(level, block, shops, blocked, 1)
				ground._lot(level, Rect2(block.position + Vector2(used if i % 2 == 0 else 0.0, 60), Vector2(block.size.x - used, 560)), rng, blocked)
			"park": ground._park(level, block, rng, blocked)
			"lot": ground._lot(level, block.grow_individual(-60, -50, -60, -30), rng, blocked)
			"market": ground._market(level, block, rng, blocked)
	ground.queue_redraw()

static func _free(level, rect: Rect2, blocked: Rect2, gap := 40.0) -> bool:
	if blocked.has_area() and blocked.grow(80).intersects(rect): return false
	if rect.grow(130).has_point(level.spawn): return false
	return not level.walls.any(func(w): return not w.open and (w.rect as Rect2).grow(gap).intersects(rect))

func _prop(level, id: String, feet: Vector2, blocked: Rect2, gap := 40.0) -> bool:
	if not _free(level, Prop.footprint(id, feet), blocked, gap): return false
	Prop.place(level, id, feet); return true

func _street(level, id: String, feet: Vector2, blocked: Rect2) -> void:
	var data := Furniture.record(id, feet)
	if not _free(level, data.rect, blocked): return
	level.walls.append({"rect": data.rect, "open": false, "prop_index": level.props.size()})
	level.props.append(data); level._spawn_prop(data)

## One or two shopfronts facing the road, with an alley between them and a lane behind.
func _shops(level, block: Rect2, shops: Array, blocked: Rect2, count: int) -> void:
	var west := block.position.x < 1600.0
	var feet_y := block.end.y - 90.0
	for i in count:
		var id: String = shops.pop_front()
		shops.append(id)
		var half: float = Prop.SPECS[id].width * 0.5
		# The first shop hugs the far edge of the block, the second the crossroads side.
		var at_left := (i == 0) == west
		var x := block.position.x + half if at_left else block.end.x - half
		_prop(level, id, Vector2(x, feet_y), blocked, 60.0)
	if count == 2: _street(level, "dumpster", Vector2(block.position.x + (420 if west else 780), 130), blocked)

func _park(level, block: Rect2, rng: RandomNumberGenerator, blocked: Rect2) -> void:
	var lawn := block.grow_individual(-50, -40, -50, -30)
	if blocked.has_area() and blocked.grow(80).intersects(lawn): return
	_patches.append({"kind": "park", "rect": lawn})
	var c := lawn.get_center()
	_prop(level, "fountain", c + Vector2(0, 46), blocked)
	for side in [-1, 1]:
		for row in [-1, 1]:
			_prop(level, "tree", c + Vector2(side * rng.randi_range(340, 430), 40 + row * rng.randi_range(170, 215)), blocked)
			_prop(level, "hedge", c + Vector2(side * rng.randi_range(200, 235), row * 235 + 20), blocked)
		_street(level, "bench", c + Vector2(side * 270, 30), blocked)
	_prop(level, "tree", c + Vector2(rng.randi_range(-40, 40), -170), blocked)

func _lot(level, area: Rect2, rng: RandomNumberGenerator, blocked: Rect2) -> void:
	if blocked.has_area() and blocked.grow(80).intersects(area): return
	_patches.append({"kind": "lot", "rect": area})
	var ids := ["boxy-sedan", "compact-hatchback", "grand-wagoneer", "pickup", "cargo-van", "delorean"]
	var stalls := floori(area.size.x / 150.0)
	for row in 2:
		for i in stalls:
			if rng.randf() < 0.52: continue   # empty stalls are the gaps to run through
			var id: String = ids[rng.randi_range(0, ids.size() - 1)]
			var view := "front" if row == 0 else "rear"
			var body: Vector2 = level.ParkedVehicle.footprint(id, view)
			var at := Vector2(area.position.x + (i + 0.5) * area.size.x / stalls, area.position.y + 95 if row == 0 else area.end.y - 95)
			var rect := Rect2(at - body / 2.0, body)
			if _free(level, rect, blocked, 34.0): level.place_vehicle({"vehicle_id": id, "view": view, "rect": rect, "siren_phase": 0.0})

func _market(level, block: Rect2, rng: RandomNumberGenerator, blocked: Rect2) -> void:
	var square := block.grow_individual(-60, -40, -60, -30)
	if blocked.has_area() and blocked.grow(80).intersects(square): return
	_patches.append({"kind": "market", "rect": square})
	for row in 2:
		for i in 4:
			if rng.randf() < 0.2: continue
			_prop(level, "market_stall", Vector2(square.position.x + 150 + i * 260 + rng.randi_range(-18, 18), square.position.y + 210 + row * 270), blocked)
	for x in [square.position.x + 60, square.end.x - 60]: _street(level, "planter", Vector2(x, square.end.y - 60), blocked)

func _draw() -> void:
	for patch in _patches:
		var r: Rect2 = patch.rect
		match patch.kind:
			"park": _draw_park(r)
			"lot": _draw_lot(r)
			"market": _draw_market(r)

func _draw_park(r: Rect2) -> void:
	draw_rect(r.grow(10), Color("#59636a")); draw_rect(r.grow(4), Color("#262f33")); draw_rect(r, Color("#2f4a38"))
	var rng := RandomNumberGenerator.new(); rng.seed = 4711
	for i in 900:   # tufts of grass
		var at := r.position + Vector2(rng.randf() * (r.size.x - 8), rng.randf() * (r.size.y - 6))
		draw_rect(Rect2(at.floor(), Vector2(2, 4) if i % 3 else Vector2(6, 2)), [Color("#3a5b43"), Color("#274031"), Color("#44684b")][i % 3])
	var c := r.get_center(); var path := Color("#6c6a62"); var rim := Color("#4b4a45")
	for strip in [Rect2(r.position.x, c.y - 46, r.size.x, 92), Rect2(c.x - 46, r.position.y, 92, r.size.y)]: draw_rect(strip.grow(4).intersection(r), rim)
	draw_circle(c, 176, rim)
	for strip in [Rect2(r.position.x, c.y - 46, r.size.x, 92), Rect2(c.x - 46, r.position.y, 92, r.size.y)]: draw_rect(strip, path)
	draw_circle(c, 172, path)
	for i in 260:
		var at := r.position + Vector2(rng.randf() * r.size.x, rng.randf() * r.size.y)
		if absf(at.x - c.x) < 42 or absf(at.y - c.y) < 42 or at.distance_to(c) < 166: draw_rect(Rect2(at.floor(), Vector2(4, 2)), Color("#7d7b72") if i % 2 else Color("#5b5953"))

func _draw_lot(r: Rect2) -> void:
	draw_rect(r.grow(8), Color("#657079")); draw_rect(r, Color("#1f2a34"))
	var stalls := floori(r.size.x / 150.0); var paint := Color("#a9b0ae", 0.75)
	for i in stalls + 1:
		var x := roundf(r.position.x + i * r.size.x / stalls)
		draw_rect(Rect2(clampf(x - 2, r.position.x, r.end.x - 4), r.position.y, 4, 190), paint)
		draw_rect(Rect2(clampf(x - 2, r.position.x, r.end.x - 4), r.end.y - 190, 4, 190), paint)
	for side in [-1, 1]:   # one-way arrows down the middle lane
		var at := r.get_center() + Vector2(side * r.size.x * 0.25, 0)
		draw_rect(Rect2(at - Vector2(30, 4), Vector2(48, 8)), paint)
		draw_colored_polygon(PackedVector2Array([at + Vector2(18, -14), at + Vector2(38, 0), at + Vector2(18, 14)]), paint)

func _draw_market(r: Rect2) -> void:
	draw_rect(r.grow(8), Color("#5e5550")); draw_rect(r, Color("#3b3230"))
	for y in range(0, int(r.size.y), 24):   # brick paving
		var shift := 0 if (y / 24) % 2 == 0 else 26
		for x in range(-shift, int(r.size.x), 52):
			var brick := Rect2(r.position + Vector2(x + 1, y + 1), Vector2(50, 22)).intersection(r)
			if brick.has_area(): draw_rect(brick, [Color("#51433f"), Color("#4a3d3b"), Color("#584944")][absi(x * 7 + y * 3) % 3])
