extends RefCounted
## Native-scale interior for the second arena chapter; all furniture shares its collision record.
## Same footprint as the rainy street so waves 6–10 keep the street's enemy density and escape room.
const SIZE:=Vector2(3200,2200)
const ROSE:=Vector2(1600,1260)        # compass rose on the floor (bank_floor.gdshader reads it as a uniform)
const SPAWN:=ROSE-Vector2(0,60)
const NORTH_WALL:=150.0               # wainscot line; nothing walkable or spawnable behind it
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
static func active(wave: int) -> bool:return wave>=6 and wave<=10
static func record(id: String,feet: Vector2) -> Dictionary:
	var spec: Dictionary=SPECS[id];var foot: Vector2=spec.foot
	return {"kind":"bank_"+id,"bank_asset":id,"rect":Rect2(feet-Vector2(foot.x/2,foot.y),foot),"color":Color.WHITE,"h":spec.height,
		"hp":spec.hp,"max_hp":spec.hp,"material":spec.material,"flammable":spec.material=="wood","broken":false,"marks":[],"burn_t":0.0,"burn_dps":0.0,"fuse":-1.0,"char":0.0,"flash":0.0,"wreck_t":0.0}
static func place(level,data: Dictionary) -> void:
	var r: Rect2=data.rect
	level.walls.append({"rect":r,"shot_rect":Rect2(r.position-Vector2(0,data.h),r.size+Vector2(0,data.h)),"open":false,"prop_index":level.props.size()})
	level.props.append(data)
	var node:=PROP.new();node.setup(data)
	(level.prop_parent if level.prop_parent!=null else level).add_child(node);level.prop_nodes.append(node)
static func furnish(level) -> void:
	var cx:=SIZE.x/2
	# North wall: wainscot either side of the vault. Panels tile edge to edge inside the side walls.
	var x:=cx-270.0-90.0
	while x+90.0>24.0:
		place(level,record("oak_panel",Vector2(x,NORTH_WALL)));place(level,record("oak_panel",Vector2(SIZE.x-x,NORTH_WALL)))
		x-=180.0
	place(level,record("vault",Vector2(cx,218)))
	# Teller line guarding the vault, with gaps wide enough to run through.
	for tx in [cx-450,cx,cx+450]:place(level,record("teller",Vector2(tx,600)))
	# Colonnades frame the central floor and give cover in each quarter without boxing the player in.
	for cy in [520.0,1980.0]:
		for col_x in [360.0,760.0,2440.0,2840.0]:place(level,record("column",Vector2(col_x,cy)))
	for col_x in [1060.0,2140.0]:place(level,record("column",Vector2(col_x,1260)))
	# Waiting lounges in the wings and along the south wall: couch facing south, table before it.
	for lx in [560.0,2640.0]:
		place(level,record("couch",Vector2(lx,1000)));place(level,record("coffee_table",Vector2(lx,1130)))
		place(level,record("couch",Vector2(lx,1420)));place(level,record("coffee_table",Vector2(lx,1550)))
	for lx in [1240.0,1960.0]:
		place(level,record("couch",Vector2(lx,1880)));place(level,record("coffee_table",Vector2(lx,2010)))
	# Water coolers against the side walls, clear of the columns.
	for wx in [70.0,SIZE.x-70.0]:
		for wy in [820.0,1700.0]:place(level,record("water_cooler",Vector2(wx,wy)))
	for edge in [Rect2(0,0,SIZE.x,NORTH_WALL-18),Rect2(0,SIZE.y-32,SIZE.x,32),Rect2(0,0,24,SIZE.y),Rect2(SIZE.x-24,0,24,SIZE.y)]:
		level.walls.append({"rect":edge,"open":false})
	level.lamps=LAMPS.duplicate()
static func facade(level) -> void:
	var data={"kind":"bank_facade","bank_asset":"facade","rect":Rect2(1100,0,1000,780),"color":Color.WHITE,"h":0.0,
		"hp":100000.0,"max_hp":100000.0,"material":"stone","flammable":false,"broken":false,"marks":[],"burn_t":0.0,"burn_dps":0.0,"fuse":-1.0,"char":0.0,"flash":0.0,"wreck_t":0.0}
	place(level,data)
