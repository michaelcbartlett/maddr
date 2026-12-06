extends RefCounted
## Empty street block, sized for the 128px scientist. No encounter geometry.
const SIZE := Vector2i(3200,2200)
const SPAWN := Vector2(1600,1160)
const NORTH := 870
const SOUTH := 1330
const WEST := 1400
const EAST := 1800
const WATER_LEVEL_BIAS := 0.08  # Separate pools with broader stretches of damp asphalt.
const Vehicles = preload("res://levels/parked_vehicle.gd")
const PARKING_GAP := 44.0  # Space for the enlarged player's 35.2 unit diameter.
const NIGHT_LOOKS := [
	[Color("#97a5c6"), Color("#ffdbad"), 0.72, 0.70],
	[Color("#9dafc7"), Color("#ffdfba"), 0.48, 1.05],
	[Color("#8b9dbb"), Color("#d5e5ff"), 1.05, 1.20],
	[Color("#a3a1be"), Color("#ffcb93"), 0.64, 0.85],
	[Color("#8799b6"), Color("#efcea8"), 1.26, 1.40],
]
const RETURN_LOOKS := [
	[Color("#9eb5c6"), Color("#cfe7ed"), 0.86, 1.24],
	[Color("#a8b8c4"), Color("#ffe0ad"), 0.55, 1.10],
	[Color("#adbacd"), Color("#dce8ff"), 0.70, 1.35],
	[Color("#c0b3bc"), Color("#ffe3c5"), 0.38, 0.85],
	[Color("#cec2bd"), Color("#ffe7ca"), 0.24, 0.70],
]
const DRAINS := [Vector2i(1240, 881), Vector2i(1952, 1316), Vector2i(1416, 1460), Vector2i(1784, 719)]
static var _water: Image
static var _wet_cells := {}

static func wave_look(wave: int, visual_seed: int) -> Dictionary:
	var row: Array = NIGHT_LOOKS[wave - 1] if wave <= 5 else RETURN_LOOKS[wave - 11]
	var rng := RandomNumberGenerator.new()
	rng.seed = visual_seed
	var amount := float(row[2]) * rng.randf_range(0.90, 1.10)
	return {"ambient": row[0], "lamp": row[1], "rain": amount, "wind": float(row[3]) * rng.randf_range(0.9, 1.1),
		"wind_dir": -1.0 if rng.randf() < 0.5 else 1.0, "wet": 0.72 + amount * 0.23}

static func water_image() -> Image:
	if _water!=null: return _water
	_water=Image.create(SIZE.x/4,SIZE.y/4,false,Image.FORMAT_RF)
	var noise:=FastNoiseLite.new(); noise.seed=231123; noise.frequency=0.008
	noise.noise_type=FastNoiseLite.TYPE_SIMPLEX_SMOOTH; noise.fractal_octaves=3
	for y in _water.get_height():
		for x in _water.get_width():
			var value:=clampf(noise.get_noise_2d(x*4.0,y*6.0)*0.5+0.5-WATER_LEVEL_BIAS,0.0,1.0)
			_water.set_pixel(x,y,Color(value,0,0))
			if value>0.525: _wet_cells[Vector2i(x/16,y/16)]=true
	return _water

static func water_near(rect: Rect2) -> bool:
	water_image()
	for y in range(floori(rect.position.y/64.0),ceili(rect.end.y/64.0)+1):
		for x in range(floori(rect.position.x/64.0),ceili(rect.end.x/64.0)+1):
			if _wet_cells.has(Vector2i(x,y)): return true
	return false

static func lamp_positions() -> Array:
	var out: Array = []
	for x in [300,820,1340,1860,2380,2900]:
		out.append(Vector2(x,NORTH-16)); out.append(Vector2(x,SOUTH+28))
	for y in [240,570,1710,2080]:
		out.append(Vector2(WEST-62,y)); out.append(Vector2(EAST+62,y))
	return out

static func crosswalks() -> Array[Rect2]:
	return [Rect2(WEST,NORTH-92,EAST-WEST,64),Rect2(WEST,SOUTH+28,EAST-WEST,64),
		Rect2(WEST-92,NORTH,64,SOUTH-NORTH),Rect2(EAST+28,NORTH,64,SOUTH-NORTH)]

static func parking_layout(seed_value: int, blocked := Rect2(), spawn := SPAWN, open_stretches := false) -> Array:
	var rng:=RandomNumberGenerator.new(); rng.seed=seed_value
	var open_north := rng.randi_range(0, 2) + rng.randi_range(0, 1) * 4 if open_stretches else -3
	var open_south := rng.randi_range(0, 2) + rng.randi_range(0, 1) * 4 if open_stretches else -3
	var slots: Array=[]
	var curb_x := [224, 530, 836, 1142, 2058, 2364, 2670, 2976]
	for i in curb_x.size():
		if i < open_north or i > open_north + 1:
			slots.append({"at":Vector2(curb_x[i],NORTH+104),"view":"left"})
		if i < open_south or i > open_south + 1:
			slots.append({"at":Vector2(curb_x[i],SOUTH-92),"view":"right"})
	for y in [200,520,1700,2000]:
		slots.append({"at":Vector2(WEST+85,y),"view":"front"})
		slots.append({"at":Vector2(EAST-85,y),"view":"rear"})
	for i in range(slots.size()-1,0,-1):
		var j:=rng.randi_range(0,i); var slot=slots[i]; slots[i]=slots[j]; slots[j]=slot
	var ids: Array=[]
	for data in Vehicles.catalog(): ids.append(data.id)
	for i in range(ids.size()-1,0,-1):
		var j:=rng.randi_range(0,i); var id=ids[i]; ids[i]=ids[j]; ids[j]=id
	ids.append("police-sedan") # At least two cruisers, with staggered live lightbars.
	var weighted: Array=["boxy-sedan","boxy-sedan","compact-hatchback","compact-hatchback","grand-wagoneer","pickup","cargo-van","police-sedan","delorean"]
	var result: Array=[]; var count:=rng.randi_range(16,20)
	var crossings := crosswalks()
	var lamps := lamp_positions()
	var inset := Rect2(Vector2.ZERO, Vector2(SIZE)).grow(-72)
	for slot in slots:
		if result.size()>=count: break
		var id: String=ids[result.size()] if result.size()<ids.size() else weighted[rng.randi_range(0,weighted.size()-1)]
		var shift := rng.randi_range(-8, 8)
		var offset := Vector2(shift, 0) if slot.view in ["left", "right"] else Vector2(0, shift)
		var size := Vehicles.footprint(id, slot.view).round()
		for center in [slot.at + offset, slot.at]:
			var rect := Rect2((center - size / 2.0).round(), size)
			if not inset.encloses(rect) or rect.grow(PARKING_GAP).has_point(spawn): continue
			if blocked.has_area() and blocked.grow(PARKING_GAP).intersects(rect): continue
			if crossings.any(func(c): return c.grow(16).intersects(rect)): continue
			if result.any(func(p): return p.rect.grow(PARKING_GAP).intersects(rect)): continue
			if lamps.any(func(p): return rect.grow(PARKING_GAP + 14.0).has_point(p)): continue
			result.append({"rect":rect,"view":slot.view,"vehicle_id":id,"siren_phase":rng.randf_range(0,0.9)})
			break
	return result

static func make_floor() -> Image:
	var image := Image.create(SIZE.x,SIZE.y,false,Image.FORMAT_RGBA8)
	image.fill(Color("#303944"))
	var rng := RandomNumberGenerator.new(); rng.seed = 237119
	# Broad concrete pavements, understated slab joints and raised kerbs.
	for y in range(0,SIZE.y,56):
		for x in range(0,SIZE.x,64):
			image.fill_rect(Rect2i(x+1,y+1,62,54).intersection(Rect2i(Vector2i.ZERO,SIZE)),
				[Color("#353f49"),Color("#37414b"),Color("#323c46")][rng.randi()%3])
	image.fill_rect(Rect2i(0,NORTH-10,SIZE.x,SOUTH-NORTH+20),Color("#657079"))
	image.fill_rect(Rect2i(WEST-10,0,EAST-WEST+20,SIZE.y),Color("#657079"))
	image.fill_rect(Rect2i(0,NORTH-3,SIZE.x,SOUTH-NORTH+6),Color("#111b25"))
	image.fill_rect(Rect2i(WEST-3,0,EAST-WEST+6,SIZE.y),Color("#111b25"))
	image.fill_rect(Rect2i(0,NORTH,SIZE.x,SOUTH-NORTH),Color("#222e39"))
	image.fill_rect(Rect2i(WEST,0,EAST-WEST,SIZE.y),Color("#222e39"))
	# Sparse fine grain reads as asphalt without competing with the character.
	for i in 36000:
		var p := Vector2i(rng.randi_range(0,SIZE.x-3),rng.randi_range(0,SIZE.y-3))
		if (p.y>NORTH and p.y<SOUTH) or (p.x>WEST and p.x<EAST):
			image.fill_rect(Rect2i(p,Vector2i(2,2)),[Color("#27343f"),Color("#1d2934")][rng.randi()%2])
	var paint := Color("#a39a71")
	for x in range(32,SIZE.x-72,128):
		if x>WEST-200 and x<EAST+120: continue
		image.fill_rect(Rect2i(x,1091,64,3),paint); image.fill_rect(Rect2i(x,1105,64,3),paint)
	for y in range(20,SIZE.y-72,128):
		if y>NORTH-180 and y<SOUTH+100: continue
		image.fill_rect(Rect2i(1592,y,3,64),paint); image.fill_rect(Rect2i(1606,y,3,64),paint)
	# Four crosswalks with worn paint and a clear open intersection.
	for x in range(WEST+30,EAST-30,42):
		image.fill_rect(Rect2i(x,NORTH-92,22,64),Color("#8b979f"))
		image.fill_rect(Rect2i(x,SOUTH+28,22,64),Color("#8b979f"))
	for y in range(NORTH+30,SOUTH-30,44):
		image.fill_rect(Rect2i(WEST-92,y,64,22),Color("#8b979f"))
		image.fill_rect(Rect2i(EAST+28,y,64,22),Color("#8b979f"))
	for i in 1600:
		var p := Vector2i(rng.randi_range(WEST-100,EAST+100),rng.randi_range(NORTH-100,SOUTH+100))
		if image.get_pixelv(p)==Color("#8b979f"): image.fill_rect(Rect2i(p,Vector2i(2,1)),Color("#596775"))
	# Utility covers and drain grates break up the road surface at street scale.
	for at in [Vector2i(1130, 1144), Vector2i(1548, 1023), Vector2i(1646, 1192), Vector2i(2110, 1064), Vector2i(1520, 1565)]:
		for y in range(-15, 16):
			for x in range(-21, 22):
				var radius := Vector2(x / 21.0, y / 15.0).length()
				if radius > 1.0: continue
				var metal := Color("#48535a") if radius > 0.83 else Color("#232c34")
				if radius < 0.73 and posmod(x + y, 7) < 2: metal = Color("#3f4b52")
				image.set_pixelv(at + Vector2i(x, y), metal)
	for at in DRAINS:
		image.fill_rect(Rect2i(at - Vector2i(19, 6), Vector2i(38, 12)), Color("#101821"))
		image.fill_rect(Rect2i(at - Vector2i(19, 6), Vector2i(38, 2)), Color("#5c6970"))
		for bar in range(-15, 17, 5):
			image.fill_rect(Rect2i(at.x + bar, at.y - 4, 2, 9), Color("#3f4d56"))
	# Kerb seams keep the street from reading as a flat painted rectangle.
	for x in range(0,SIZE.x,64):
		if x>=WEST-16 and x<=EAST+16: continue
		for y in [NORTH-9,SOUTH+4]: image.fill_rect(Rect2i(x,y,2,6),Color("#29333f"))
	for y in range(0,SIZE.y,64):
		if y>=NORTH-16 and y<=SOUTH+16: continue
		for x in [WEST-9,EAST+4]: image.fill_rect(Rect2i(x,y,6,2),Color("#29333f"))
	return image
