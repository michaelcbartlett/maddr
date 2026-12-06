extends RefCounted
## Native-scale interior for the second arena chapter; all furniture shares its collision record.
## Same footprint as the rainy street so waves 6–10 keep the street's enemy density and escape room.
const SIZE:=Vector2(3200,2200)
const ROSE:=Vector2(1600,1260)        # compass rose on the floor (bank_floor.gdshader reads it as a uniform)
const SPAWN:=ROSE-Vector2(0,60)
const NORTH_WALL:=150.0               # wainscot line; nothing walkable or spawnable behind it
const FACADE_BOUNDS := Rect2(1100, 0, 1000, 780)
const PROP=preload("res://levels/bank_prop.gd")
const SPECS:={
	"vault":{"foot":Vector2(540,52),"height":175.0,"hp":100000.0,"material":"stone"},
	"teller":{"foot":Vector2(214,58),"height":145.0,"hp":220.0,"material":"wood"},
	"couch":{"foot":Vector2(194,60),"height":80.0,"hp":150.0,"material":"wood"},
	"coffee_table":{"foot":Vector2(132,42),"height":40.0,"hp":100.0,"material":"wood"},
	"water_cooler":{"foot":Vector2(46,30),"height":130.0,"hp":80.0,"material":"plastic"},
	"oak_panel":{"foot":Vector2(180,18),"height":125.0,"hp":650.0,"material":"wood"},
	"column":{"foot":Vector2(58,45),"height":170.0,"hp":950.0,"material":"stone"}}
# Ceiling fixtures; the floor shader draws a soft reflection under each one.
const LAMPS:=[Vector2(620,560),Vector2(1600,700),Vector2(2580,560),
	Vector2(620,1260),Vector2(2580,1260),
	Vector2(620,1900),Vector2(1600,1820),Vector2(2580,1900)]
const LIGHTING := [
	[Color("#d9d3c6"), Color("#ffe5bb"), Color("#ded8ca"), Color("#43534e"), 0.85],
	[Color("#d4d9df"), Color("#e4f2ff"), Color("#d4dbe0"), Color("#3d505f"), 0.70],
	[Color("#dacbb6"), Color("#ffd6a2"), Color("#dad0be"), Color("#554e40"), 1.05],
	[Color("#bfc8d4"), Color("#d3ecff"), Color("#cbd4d9"), Color("#344858"), 0.62],
	[Color("#c2cddd"), Color("#b8dfff"), Color("#c7d7e4"), Color("#344f66"), 1.22],
]
# Teller desks stay north of the combat floor, with enough room to pass between rows.
const TELLER_ROWS := [
	[Vector2(1150, 600), Vector2(1600, 600), Vector2(2050, 600)],
	[Vector2(1130, 560), Vector2(1600, 770), Vector2(2070, 560)],
	[Vector2(1230, 755), Vector2(1600, 490), Vector2(1970, 755)],
	[Vector2(1145, 490), Vector2(1600, 710), Vector2(2055, 830)],
	[Vector2(1120, 810), Vector2(1600, 560), Vector2(2080, 810)],
]
const INLAY_LAYOUTS := [Vector2(410, 920), Vector2(530, 840), Vector2(310, 700), Vector2(470, 610), Vector2(365, 990)]
const ARRIVALS := [SPAWN, Vector2(1950, 980), Vector2(1210, 1050), Vector2(1600, 1590), Vector2(1600, 1010)]
static func active(wave: int) -> bool:return wave>=6 and wave<=10

static func arrival(wave: int) -> Vector2:
	return ARRIVALS[clampi(wave - 6, 0, ARRIVALS.size() - 1)]

static func wave_look(wave: int) -> Dictionary:
	var stage := clampi(wave - 6, 0, LIGHTING.size() - 1)
	var row: Array = LIGHTING[stage]
	return {"ambient": row[0], "lamp": row[1], "stone": row[2], "inlay": row[3], "fixture_power": row[4], "inlay_layout": INLAY_LAYOUTS[stage]}

static func record(id: String,feet: Vector2) -> Dictionary:
	var spec: Dictionary=SPECS[id];var foot: Vector2=spec.foot
	return {"kind":"bank_"+id,"bank_asset":id,"rect":Rect2(feet-Vector2(foot.x/2,foot.y),foot),"color":Color.WHITE,"h":spec.height,
		"hp":spec.hp,"max_hp":spec.hp,"material":spec.material,"flammable":spec.material=="wood","broken":false,"marks":[],"burn_t":0.0,"burn_dps":0.0,"fuse":-1.0,"char":0.0,"flash":0.0,"wreck_t":0.0}
static func place(level,data: Dictionary) -> void:
	var r: Rect2=data.rect
	level.walls.append({"rect":r,"shot_rect":Rect2(r.position-Vector2(0,data.h),r.size+Vector2(0,data.h)),"open":false,"prop_index":level.props.size()})
	level.props.append(data)
	var node:=PROP.new();node.setup(data, level.lamps)
	(level.prop_parent if level.prop_parent!=null else level).add_child(node);level.prop_nodes.append(node)
static func furnish(level, layout_seed := -1, wave := 6) -> void:
	var cx:=SIZE.x/2
	var rng := RandomNumberGenerator.new()
	rng.seed = layout_seed
	level.lamps = LAMPS.duplicate()
	# North wall: wainscot either side of the vault. Panels tile edge to edge inside the side walls.
	var x:=cx-270.0-90.0
	while x+90.0>24.0:
		place(level,record("oak_panel",Vector2(x,NORTH_WALL)));place(level,record("oak_panel",Vector2(SIZE.x-x,NORTH_WALL)))
		x-=180.0
	place(level,record("vault",Vector2(cx,218)))
	# Teller line guarding the vault, with gaps wide enough to run through.
	for base in TELLER_ROWS[clampi(wave - 6, 0, TELLER_ROWS.size() - 1)]:
		var feet: Vector2 = base
		if layout_seed >= 0:
			feet += Vector2(rng.randi_range(-38, 38), rng.randi_range(-28, 28))
		place(level, record("teller", feet))
	# Colonnades frame the central floor and give cover in each quarter without boxing the player in.
	for cy in [520.0,1980.0]:
		for col_x in [360.0,760.0,2440.0,2840.0]:place(level,record("column",Vector2(col_x,cy)))
	for col_x in [1060.0,2140.0]:place(level,record("column",Vector2(col_x,1260)))
	# The six lounge pairs move within their bays while the vault lanes and compass rose stay clear.
	for bay in [Vector2(560, 1000), Vector2(560, 1420), Vector2(2640, 1000), Vector2(2640, 1420), Vector2(1240, 1880), Vector2(1960, 1880)]:
		var feet: Vector2 = bay
		if layout_seed >= 0:
			feet += Vector2(rng.randi_range(-160, 160), rng.randi_range(-85, 85))
		place(level, record("couch", feet))
		place(level, record("coffee_table", feet + Vector2(0, 130)))
	# Leave a walking lane between the cooler and the side wall, beyond the floor inlay.
	for wx in [164.0,SIZE.x-164.0]:
		for wy in [820.0,1700.0]:place(level,record("water_cooler",Vector2(wx,wy)))
	for edge in [Rect2(0,0,SIZE.x,NORTH_WALL-18),Rect2(0,SIZE.y-32,SIZE.x,32),Rect2(0,0,24,SIZE.y),Rect2(SIZE.x-24,0,24,SIZE.y)]:
		level.walls.append({"rect":edge,"open":false})
static func facade(level) -> void:
	var data={"kind":"bank_facade","bank_asset":"facade","rect":FACADE_BOUNDS,"color":Color.WHITE,"h":0.0,
		"hp":100000.0,"max_hp":100000.0,"material":"stone","flammable":false,"broken":false,"marks":[],"burn_t":0.0,"burn_dps":0.0,"fuse":-1.0,"char":0.0,"flash":0.0,"wreck_t":0.0}
	place(level,data)
