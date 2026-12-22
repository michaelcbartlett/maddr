extends Node2D
## The single arena: a 1600x1100 floor with a theme per wave (palette, floor, props, time of day).
## Destructible props start as solid obstacles; they use the same wall records as before
## ({rect, open}) so collide_walls(), ray_len() and enemy navigation work unchanged.
const Navigation = preload("res://levels/city_navigation.gd")
const AW = Levels.AW
const AH = Levels.AH

## name, ambient (time of day), wall colour, lamp colour, floor style, prop kind, light energy
const THEMES := {
	"street":  {"name":"CITY STREETS","ambient":Color(0.62,0.64,0.72),"wall":Color("#3a4648"),"trim":Color("#ffd23c"),"lamp":Color("#ffd9a0"),"floor":"street","prop":"car"},
	"bank":    {"name":"BANK LOBBY","ambient":Color(0.76,0.72,0.66),"wall":Color("#4a3a2a"),"trim":Color("#c9a227"),"lamp":Color("#ffe2a0"),"floor":"marble","prop":"pillar"},
	"rooftop": {"name":"ROOFTOP","ambient":Color(0.42,0.47,0.68),"wall":Color("#5a5f66"),"trim":Color("#9aa3ad"),"lamp":Color("#c8d8ff"),"floor":"gravel","prop":"ac_unit"},
	"police":  {"name":"POLICE HQ","ambient":Color(0.70,0.74,0.80),"wall":Color("#2c3c5c"),"trim":Color("#4f7fd8"),"lamp":Color("#e8f4ff"),"floor":"tile","prop":"desk"},
	"museum":  {"name":"MUSEUM","ambient":Color(0.52,0.50,0.56),"wall":Color("#5a2a2a"),"trim":Color("#c9a227"),"lamp":Color("#fff0c8"),"floor":"parquet","prop":"case"},
	"harbour": {"name":"HARBOUR","ambient":Color(0.74,0.60,0.54),"wall":Color("#2a4a5a"),"trim":Color("#e8e0c8"),"lamp":Color("#ffb070"),"floor":"planks","prop":"container"},
	"train":   {"name":"TRAIN HEIST","ambient":Color(0.66,0.62,0.58),"wall":Color("#5a1e22"),"trim":Color("#c9a227"),"lamp":Color("#ffe0a8"),"floor":"train","prop":"desk"},   # heist wave only (not in ORDER)
	"spyhq":   {"name":"SPY HQ","ambient":Color(0.40,0.42,0.56),"wall":Color("#14181f"),"trim":Color("#3ae0ff"),"lamp":Color("#5af0ff"),"floor":"grid","prop":"server"},
}
const ORDER := ["street","bank","rooftop","police","museum","harbour","spyhq"]
## Prop slots keep the centre (spawn) and the edges clear, like Brotato's open arena.
const SOLID_SLOTS := [Vector2(330,260),Vector2(1270,260),Vector2(330,840),Vector2(1270,840),Vector2(800,200),Vector2(800,900)]
const LAMP_SLOTS := [Vector2(150,150),Vector2(1450,150),Vector2(150,950),Vector2(1450,950),Vector2(560,550),Vector2(1040,550)]
## Lamp bases belong on the concrete perimeter sidewalks, clear of both traffic lanes.
const ROAD_LAMP_SLOTS := [Vector2(330,70),Vector2(AW-330,70),Vector2(330,AH-50),Vector2(AW-330,AH-50),Vector2(50,330),Vector2(AW-50,330),Vector2(50,AH-330),Vector2(AW-50,AH-330)]
const STREET_SIDEWALKS := [Rect2i(16,16,AW-32,56),Rect2i(16,AH-72,AW-32,56),Rect2i(16,16,56,AH-32),Rect2i(AW-72,16,56,AH-32)]
## footprint (the solid rect) and visual height of each prop kind; props are drawn in 3/4 view by PropView
const PROP_SIZE := {"car":Vector2(120,56),"pillar":Vector2(56,56),"ac_unit":Vector2(76,54),"desk":Vector2(100,46),"case":Vector2(58,58),"container":Vector2(172,62),"server":Vector2(46,96)}
const PROP_H := {"car":20.0,"pillar":88.0,"ac_unit":30.0,"desk":22.0,"case":46.0,"container":52.0,"server":72.0}
const PROP_DAMAGE := {
	"car": {"hp":160.0, "material":"metal", "flammable":true},
	"pillar": {"hp":600.0, "material":"stone", "flammable":false},
	"ac_unit": {"hp":120.0, "material":"metal", "flammable":false},
	"desk": {"hp":80.0, "material":"wood", "flammable":true},
	"case": {"hp":240.0, "material":"glass", "flammable":false},
	"container": {"hp":360.0, "material":"metal", "flammable":false},
	"server": {"hp":140.0, "material":"metal", "flammable":true},
}
const FLOOR_IDS := ["street","marble","gravel","tile","parquet","planks","grid"]
const PropView = preload("res://levels/prop_view.gd")
const FLOOR_SHADER = preload("res://levels/floor.gdshader")
const TrainLevel = preload("res://levels/train_level.gd")
const RainyStreet = preload("res://levels/rainy_street.gd")
const ParkedVehicle = preload("res://levels/parked_vehicle.gd")
const CityDistricts = preload("res://levels/city_districts.gd")
const BankHall=preload("res://levels/bank_hall.gd")
const Prison = preload("res://levels/prison.gd")
const FinaleScenery = preload("res://levels/finale_scenery.gd")
const CityCorners = preload("res://levels/city_corners.gd")

var theme_id := "street"
var theme: Dictionary = THEMES.street
var walls: Array = []
var props: Array = []          # [{rect, kind, color}]
var lamps: Array = []          # world positions of theme lights
var prop_parent: Node          # the arena's y-sorted actor layer (props sort with the villain and cops)
var prop_nodes: Array = []     # PropView nodes: solid props + street lamp posts
var decor: Array = []          # floor details baked into the floor that the ambient layer animates ({pos, kind})
var navigation = Navigation.new()
var size := Vector2(AW, AH)    # world size of the current theme (the train heist is longer than the arena)
var spawn := Levels.SPAWN       # where the villain starts the wave
var _floors := {}
var _floor_sprite: Sprite2D
var _floor_tiles: Array[Sprite2D] = []
var water_texture: Texture2D
var objective_site: Node2D
var finale_scenery: FinaleScenery
var corner_ground: Node2D       # painted lots under the street-corner props
var parking_seed := -1
const FLOOR_TILE_WIDTH := 2048  # The long train exceeds common GPU texture width limits.

func _ready() -> void:
	_floor_sprite = Sprite2D.new(); _floor_sprite.centered = false; _floor_sprite.z_index = -10; add_child(_floor_sprite)
	var m := ShaderMaterial.new(); m.shader = FLOOR_SHADER; _floor_sprite.material = m
	_floor_tiles.append(_floor_sprite)

static func theme_for_wave(wave: int, order: Array = ORDER) -> String:
	return order[(maxi(1,wave)-1) % order.size()]

func build(id: String, wave := 1) -> void:
	_clear_scenery()
	theme_id = id if THEMES.has(id) else "street"; theme = THEMES[theme_id].duplicate()
	if _floor_sprite == null: _ready()
	for tile in _floor_tiles:tile.scale=Vector2.ONE
	for tile in _floor_tiles:
		if tile.material == null:
			var material := ShaderMaterial.new(); material.shader = FLOOR_SHADER; tile.material = material
	decor.clear()
	size = TrainLevel.size() if theme_id == "train" else Vector2(AW, AH)
	spawn = TrainLevel.spawn() if theme_id == "train" else Levels.SPAWN
	if not _floors.has(theme_id):
		var image: Image = TrainLevel.make_floor() if theme_id == "train" else _make_floor(theme_id)
		var textures: Array = []
		for x in range(0,image.get_width(),FLOOR_TILE_WIDTH):
			textures.append(ImageTexture.create_from_image(image.get_region(Rect2i(x,0,mini(FLOOR_TILE_WIDTH,image.get_width()-x),image.get_height()))))
		_floors[theme_id] = {"tiles":textures,"decor":decor.duplicate()}
	var tiles: Array = _floors[theme_id].tiles
	while _floor_tiles.size() < tiles.size():
		var tile := Sprite2D.new(); tile.centered = false; tile.z_index = -10
		tile.material = _floor_sprite.material.duplicate(); add_child(tile); _floor_tiles.append(tile)
	for i in _floor_tiles.size():
		_floor_tiles[i].visible = i < tiles.size()
		if i < tiles.size(): _floor_tiles[i].texture = tiles[i]; _floor_tiles[i].position = Vector2(i*FLOOR_TILE_WIDTH,0)
	decor = _floors[theme_id].decor.duplicate()
	walls.clear(); props.clear(); lamps.clear()
	for n in prop_nodes: n.queue_free()
	prop_nodes.clear()
	if theme_id == "train":
		TrainLevel.build(self)
		navigation.configure(walls, size)
		_update_floor_material(); queue_redraw()
		return
	var prop_size: Vector2 = PROP_SIZE[theme.prop]
	var rng := RandomNumberGenerator.new(); rng.seed = hash(theme_id)+wave*37
	for i in SOLID_SLOTS.size():
		var c: Vector2 = SOLID_SLOTS[i]
		var s := prop_size
		if i >= 4 and theme.prop in ["container", "car"]: s = Vector2(prop_size.y, prop_size.x)   # the north/south pair is turned
		var rect := Rect2(c - s / 2.0, s)
		var p := {"rect": rect, "kind": theme.prop, "color": _prop_color(rng), "h": PROP_H[theme.prop], "flip": rng.randf() < 0.5,
			"police": theme.prop == "car" and i in [1, 4], "variant": i}
		props.append(p)
		var durability: Dictionary = PROP_DAMAGE[p.kind]
		p.merge({"hp":durability.hp, "max_hp":durability.hp, "material":durability.material, "flammable":durability.flammable,
			"broken":false, "marks":[], "burn_t":0.0, "burn_dps":0.0, "fuse":-1.0, "char":0.0, "flash":0.0, "wreck_t":0.0})
		var wall: Dictionary={"rect":rect,"open":false,"prop_index":i}
		if p.kind=="car":wall.shot_rect=Rect2(rect.position-Vector2(0,p.h),rect.size+Vector2(0,p.h))
		walls.append(wall)
		_spawn_prop(p)
	for p in (ROAD_LAMP_SLOTS if theme_id == "street" else LAMP_SLOTS):
		lamps.append(p)
		if theme.floor in ["street", "planks"]: _spawn_streetlight(p)
	if theme_id=="street":CityDistricts.dress(self,wave,false)
	navigation.configure(walls, size)
	_update_floor_material()
	queue_redraw()

func build_blank() -> void:
	_clear_scenery()
	if _floor_sprite == null: _ready()
	for tile in _floor_tiles:tile.scale=Vector2.ONE
	theme_id = "blank"
	theme = {"name":"CHARACTER STUDIO","ambient":Color(0.82,0.82,0.82),
		"wall":Color("#303944"),"trim":Color("#39434f"),"lamp":Color.WHITE,"floor":"blank","prop":""}
	size = Vector2(AW,AH); spawn = Levels.SPAWN
	walls.clear(); props.clear(); lamps.clear(); decor.clear()
	for node in prop_nodes: node.queue_free()
	prop_nodes.clear()
	if not _floors.has("blank"):
		var image := Image.create(AW,AH,false,Image.FORMAT_RGBA8)
		image.fill(Color("#303944"))
		# A faint reference grid makes translation and foot sliding visible.
		for x in range(0,AW,64): image.fill_rect(Rect2i(x,0,1,AH),Color("#343e49"))
		for y in range(0,AH,64): image.fill_rect(Rect2i(0,y,AW,1),Color("#343e49"))
		_floors.blank = ImageTexture.create_from_image(image)
	for i in _floor_tiles.size(): _floor_tiles[i].visible = i == 0
	_floor_sprite.texture = _floors.blank; _floor_sprite.position = Vector2.ZERO; _floor_sprite.material = null
	# One street light to walk around, so his normal-mapped shading can be judged.
	theme.lamp = Color("#ffd9a0")
	var post := spawn+Vector2(120,-10)
	lamps.append(post)
	_spawn_streetlight(post,STUDIO_LAMP_SCALE)
	navigation.configure(walls,size); queue_redraw()

func build_bank_hall(layout_seed := -1, wave := 6) -> void:
	_clear_scenery()
	if _floor_sprite==null:_ready()
	theme_id="bank_hall";theme={"name":"NORTHSTAR BANK","ambient":Color(0.88,0.87,0.83),"wall":Color("#67472c"),"trim":Color("#c2a66b"),"lamp":Color("#ffe8bb"),"floor":"marble","prop":""}
	var look := BankHall.wave_look(wave)
	theme.merge(look, true)
	size=BankHall.SIZE;spawn=BankHall.arrival(wave);walls.clear();props.clear();lamps.clear();decor.clear()
	for node in prop_nodes:node.queue_free()
	prop_nodes.clear()
	for tile in _floor_tiles:tile.visible=tile==_floor_sprite
	var image:=Image.create(1,1,false,Image.FORMAT_RGBA8);image.fill(Color.WHITE)
	_floor_sprite.texture=ImageTexture.create_from_image(image);_floor_sprite.position=Vector2.ZERO;_floor_sprite.scale=size
	var material:=ShaderMaterial.new();material.shader=preload("res://levels/bank_floor.gdshader")
	material.set_shader_parameter("world_size",size);material.set_shader_parameter("rose_center",BankHall.ROSE)
	material.set_shader_parameter("ceiling_lamps", PackedVector2Array(BankHall.LAMPS))
	material.set_shader_parameter("ceiling_lamp_count", BankHall.LAMPS.size())
	material.set_shader_parameter("fixture_tint", theme.lamp)
	material.set_shader_parameter("fixture_power", theme.fixture_power)
	material.set_shader_parameter("stone_tint", theme.stone)
	material.set_shader_parameter("inlay_tint", theme.inlay)
	material.set_shader_parameter("inlay_layout", theme.inlay_layout)
	_floor_sprite.material = material
	water_texture=null
	BankHall.furnish(self, layout_seed, wave);navigation.configure(walls,size);queue_redraw()

## Arena-run finale (waves 16–20): one of the old wave themes rebuilt at the street's 3200x2200 footprint,
## twice the old arena, so the last chapter keeps the street's escape room and enemy density. Floor pixels
## are doubled to match the studio's 2x character scale.
const FINALE_SCALE := 2
func build_finale(id: String, title := "", wave := 16, layout_seed := -1) -> void:
	_clear_scenery()
	if _floor_sprite == null: _ready()
	theme_id = id if THEMES.has(id) and id != "train" else "museum"; theme = THEMES[theme_id].duplicate()
	if title != "": theme.name = title
	size = Vector2(AW, AH) * FINALE_SCALE; spawn = Levels.SPAWN * FINALE_SCALE; water_texture = null
	if FinaleScenery.LOOKS.has(theme_id):
		finale_scenery = FinaleScenery.new(theme_id, size)
		add_child(finale_scenery)
	walls.clear(); props.clear(); lamps.clear()
	for node in prop_nodes: node.queue_free()
	prop_nodes.clear()
	var key := "finale_" + theme_id
	if not _floors.has(key):
		decor.clear()
		var image := _make_floor(theme_id, finale_scenery != null)
		image.resize(int(size.x), int(size.y), Image.INTERPOLATE_NEAREST)
		var textures: Array = []
		for x in range(0, image.get_width(), FLOOR_TILE_WIDTH):
			textures.append(ImageTexture.create_from_image(image.get_region(Rect2i(x,0,mini(FLOOR_TILE_WIDTH,image.get_width()-x),image.get_height()))))
		var scaled: Array = []
		for d in decor:
			var copy: Dictionary = d.duplicate(); copy.pos = d.pos * FINALE_SCALE; scaled.append(copy)
		_floors[key] = {"tiles":textures, "decor":scaled}
	var tiles: Array = _floors[key].tiles
	decor = _floors[key].decor.duplicate()
	while _floor_tiles.size() < tiles.size():
		var tile := Sprite2D.new(); tile.centered = false; tile.z_index = -10; add_child(tile); _floor_tiles.append(tile)
	for i in _floor_tiles.size():
		var tile: Sprite2D = _floor_tiles[i]; tile.visible = i < tiles.size(); tile.scale = Vector2.ONE
		if not tile.visible: continue
		tile.texture = tiles[i]; tile.position = Vector2(i * FLOOR_TILE_WIDTH, 0)
		var material := ShaderMaterial.new(); material.shader = FLOOR_SHADER; tile.material = material
	var prop_size: Vector2 = PROP_SIZE[theme.prop] * FINALE_SCALE
	var rng := RandomNumberGenerator.new(); rng.seed = layout_seed if layout_seed >= 0 else hash(theme_id) + wave * 37
	for i in SOLID_SLOTS.size():
		var slot: Vector2 = SOLID_SLOTS[i]
		if layout_seed >= 0:
			# Keep the centre, dock lights and perimeter lanes clear of cover.
			var shift := Vector2(rng.randi_range(-125, 125), rng.randi_range(-65, 65))
			if i < 4 and finale_outdoor(): shift.y = rng.randi_range(-40, 40)
			slot += shift
		var c := slot * FINALE_SCALE
		var s := prop_size
		if i >= 4 and theme.prop == "container": s = Vector2(prop_size.y, prop_size.x)   # the north/south pair is turned
		var rect := Rect2(c - s / 2.0, s)
		var p := {"rect": rect, "kind": theme.prop, "color": _prop_color(rng), "h": PROP_H[theme.prop] * FINALE_SCALE, "flip": rng.randf() < 0.5, "variant": i}
		var durability: Dictionary = PROP_DAMAGE[p.kind]
		p.merge({"hp":durability.hp, "max_hp":durability.hp, "material":durability.material, "flammable":durability.flammable,
			"broken":false, "marks":[], "burn_t":0.0, "burn_dps":0.0, "fuse":-1.0, "char":0.0, "flash":0.0, "wreck_t":0.0})
		walls.append({"rect":rect, "shot_rect":Rect2(rect.position-Vector2(0,p.h),rect.size+Vector2(0,p.h)), "open":false, "prop_index":props.size()})
		props.append(p); _spawn_prop(p)
	# Indoors the even overhead light comes from the ambient (no pools without a visible source); the dock keeps posts.
	if finale_outdoor():
		for slot in LAMP_SLOTS:
			var post: Vector2 = slot * FINALE_SCALE
			lamps.append(post); _spawn_streetlight(post, STUDIO_LAMP_SCALE)
	navigation.configure(walls, size); _update_floor_material(); queue_redraw()

## Finale themes that show lamp posts and get pooled street lighting.
func finale_outdoor() -> bool: return theme.floor == "planks"

func build_rainy_street(mission := false, wave := 1, layout_seed := -1, district_seed := -1, look := {}) -> void:
	_clear_scenery()
	if _floor_sprite == null: _ready()
	for tile in _floor_tiles:tile.scale=Vector2.ONE
	theme_id = "rainy_street"
	theme = {"name":"RAINY STREETS","ambient":STUDIO_TIMES[0],"wall":Color("#303944"),
		"trim":Color("#a39a71"),"lamp":Color("#ffd9a0"),"floor":"street","prop":""}
	theme.merge(look, true)
	size = Vector2(RainyStreet.SIZE); spawn = RainyStreet.SPAWN
	walls.clear(); props.clear(); lamps.clear(); decor.clear()
	if not mission:
		for at in RainyStreet.DRAINS:
			decor.append({"pos": Vector2(at), "kind": "grate"})
	for node in prop_nodes: node.queue_free()
	prop_nodes.clear()
	if not _floors.has(theme_id):
		var image := RainyStreet.make_floor(); var textures: Array = []
		for x in range(0,image.get_width(),FLOOR_TILE_WIDTH):
			textures.append(ImageTexture.create_from_image(image.get_region(Rect2i(x,0,mini(FLOOR_TILE_WIDTH,image.get_width()-x),image.get_height()))))
		_floors[theme_id] = {"tiles": textures, "water": ImageTexture.create_from_image(RainyStreet.water_image())}
	var textures: Array = _floors[theme_id].tiles
	water_texture = _floors[theme_id].water
	while _floor_tiles.size()<textures.size():
		var tile := Sprite2D.new(); tile.centered = false; tile.z_index = -10; add_child(tile); _floor_tiles.append(tile)
	for i in _floor_tiles.size():
		var tile: Sprite2D = _floor_tiles[i]; tile.visible = i<textures.size()
		if not tile.visible: continue
		tile.texture = textures[i]; tile.position = Vector2(i*FLOOR_TILE_WIDTH,0)
		var material := ShaderMaterial.new(); material.shader = FLOOR_SHADER; tile.material = material
	lamps = RainyStreet.lamp_positions()
	if wave==5 and not mission:lamps=lamps.filter(func(at):return not BankHall.FACADE_BOUNDS.has_point(at))
	if mission:
		lamps.clear()
		for x in range(200,3200,520):
			lamps.append(Vector2(x,1005))
			lamps.append(Vector2(x+110,1328))
	for post in lamps:
		_spawn_streetlight(post,STUDIO_LAMP_SCALE)
	var parking_slots: Array
	if mission:
		spawn = Vector2(95,1100)
		walls.append({"rect":Rect2(0,0,size.x,991), "open":false})
		walls.append({"rect":Rect2(0,1300,size.x,size.y-1300), "open":false})
		parking_slots = []
		# Diner turnout, delivery chicane, split crossing, alley throat, final cordon.
		var formations := [
			["police-sedan","left",480,1042],
			["cargo-van","left",826,1034], ["police-sedan","front_left",1152,1247],
			["police-sedan","right",1595,1146],
			["compact-hatchback","left",2180,1255], ["police-sedan","right",2180,1037],
			["police-sedan","front_right",2724,1043], ["police-sedan","rear_left",3048,1256]
		]
		for slot in formations:
			var body := ParkedVehicle.footprint(slot[0],slot[1])
			var center := Vector2(slot[2],slot[3])
			parking_slots.append({"vehicle_id":slot[0], "view":slot[1], "rect":Rect2(center-body/2,body), "siren_phase":parking_slots.size()*0.21})
	else:
		if parking_seed < 0 and layout_seed < 0: parking_seed = randi()
		var facade := BankHall.FACADE_BOUNDS if wave == 5 else Rect2()
		if wave == 5: spawn = Vector2(1600, 1000)
		elif not look.is_empty(): spawn = CityDistricts.district(wave, district_seed).arrival
		var seed_value := layout_seed if layout_seed >= 0 else parking_seed + wave * 37
		parking_slots = RainyStreet.parking_layout(seed_value, facade, spawn, layout_seed >= 0)
	for parking in parking_slots: place_vehicle(parking)
	if wave==5 and not mission:BankHall.facade(self)
	CityDistricts.dress(self, wave, true, mission, district_seed)
	if not mission and layout_seed >= 0: CityCorners.dress(self, wave, layout_seed, BankHall.FACADE_BOUNDS if wave == 5 else Rect2())
	navigation.configure(walls,size); _update_floor_material(); queue_redraw()

func place_vehicle(parking: Dictionary) -> void:
	var data: Dictionary=parking.duplicate(true)
	data.merge({"kind":"car","color":Color.WHITE,"police":data.vehicle_id=="police-sedan","h":ParkedVehicle.BODY_HEIGHT,
			"hp":160.0,"max_hp":160.0,"material":"metal","flammable":true,"broken":false,
		"marks":[],"burn_t":0.0,"burn_dps":0.0,"fuse":-1.0,"char":0.0,"flash":0.0,"wreck_t":0.0})
	walls.append({"rect":data.rect,"shot_rect":Rect2(data.rect.position-Vector2(0,data.h),data.rect.size+Vector2(0,data.h)),"open":false,"prop_index":props.size()}); props.append(data)
	var vehicle:=ParkedVehicle.new(); vehicle.setup(data)
	(prop_parent if prop_parent!=null else self).add_child(vehicle); prop_nodes.append(vehicle)

## Mount a custom backdrop and register its ordinary wall and prop records.
func build_objective_site(site: Node2D) -> void:
	_clear_scenery()
	if _floor_sprite == null: _ready()
	for tile in _floor_tiles: tile.hide()
	for node in prop_nodes: node.queue_free()
	prop_nodes.clear()
	walls.clear(); props.clear(); lamps.clear(); decor.clear()
	water_texture = null
	theme_id = site.site_id
	theme = site.site_theme.duplicate()
	size = site.site_size
	spawn = site.site_spawn
	objective_site = site
	site.z_index = -10
	add_child(site)
	site.furnish(self)
	navigation.configure(walls, size)
	queue_redraw()

func _clear_scenery() -> void:
	if objective_site != null:
		objective_site.hide()
		objective_site.queue_free()
		objective_site = null
	if corner_ground != null:
		corner_ground.hide(); corner_ground.queue_free(); corner_ground = null
	if finale_scenery != null:
		finale_scenery.hide()
		finale_scenery.queue_free()
		finale_scenery = null

func build_prison() -> void:
	build_objective_site(Prison.new())

func release_prison_cell() -> void:
	if objective_site is Prison and objective_site.release_cell():
		navigation.configure(walls, size)

const STUDIO_LAMP_SCALE := 1.9   # in proportion to the 128px scientist
const StreetlightArt=preload("res://levels/streetlight_art.gd")
const STUDIO_LAMP_BULB := StreetlightArt.BULB_OFFSET*STUDIO_LAMP_SCALE
const STUDIO_TIMES := [Color(0.58,0.63,0.76),Color(0.69,0.60,0.65),Color(0.88,0.87,0.84)]   # blue night, warm dusk, daylight

func shatter_case(p: Dictionary) -> void:
	break_prop(p)

func break_prop(p: Dictionary) -> void:
	p.broken = true; p.hp = 0.0; p.h = 0.0
	for wall in walls:
		if wall.get("prop_index", -1) == props.find(p): wall.open = true
	navigation.configure(walls, size)
	_update_floor_material()

func _spawn_prop(p: Dictionary) -> void:
	var n := PropView.new(); n.setup(p, theme)
	(prop_parent if prop_parent != null else self).add_child(n); prop_nodes.append(n)

func _spawn_streetlight(post: Vector2, size_scale := 1.0) -> void:
	_spawn_prop({"rect":Rect2(post-Vector2.ONE,Vector2(2,2)),"kind":"lamp_post","color":Color("#2a3038"),"h":64.0})
	var node: Node2D=prop_nodes[-1]; node.position=post; node.scale=Vector2.ONE*size_scale
	# Match the replacement sprite's small metal foot, independently of its tall pole and fixture.
	walls.append({"rect":Rect2(post+StreetlightArt.FOOTPRINT.position*size_scale,StreetlightArt.FOOTPRINT.size*size_scale),
		"open":false,"kind":"lamp_post"})

## Floor shader: per-theme animation, bump from the albedo, prop shadows and wall occlusion.
func _update_floor_material() -> void:
	for tile in _floor_tiles:
		if not tile.visible: continue
		var m: ShaderMaterial = tile.material
		m.set_shader_parameter("theme_id", FLOOR_IDS.find(theme.floor))
		m.set_shader_parameter("finale_scenery", finale_scenery != null)
		m.set_shader_parameter("world_size", size)
		m.set_shader_parameter("floor_origin", tile.position)
		m.set_shader_parameter("floor_size", tile.texture.get_size())
		var nearby := props.filter(func(p): return p.rect.intersects(Rect2(tile.position,tile.texture.get_size()).grow(128)))
		var rects: Array = []; var hs: Array = []
		for i in 8:
			var r: Rect2 = nearby[i].rect if i < nearby.size() else Rect2(-999,-999,1,1)
			rects.append(Vector4(r.position.x,r.position.y,r.end.x,r.end.y)); hs.append(nearby[i].h if i < nearby.size() else 0.0)
		m.set_shader_parameter("prop_rects",rects); m.set_shader_parameter("prop_h",PackedFloat32Array(hs))
		m.set_shader_parameter("prop_count",mini(nearby.size(),8)); m.set_shader_parameter("lamp_col",theme.lamp)
		m.set_shader_parameter("street_preview",theme_id=="rainy_street")
		m.set_shader_parameter("use_water_map",theme_id=="rainy_street")
		if theme_id=="rainy_street":
			m.set_shader_parameter("water_map",water_texture); m.set_shader_parameter("water_world_size",size)
			m.set_shader_parameter("rain_strength", theme.get("rain", 1.0))
			m.set_shader_parameter("wet_sheen", theme.get("wet", 1.0))
		var positions := PackedVector2Array()
		for i in 24: positions.append(lamps[i] if i<lamps.size() else Vector2(-9999,-9999))
		m.set_shader_parameter("street_lamps",positions)
		m.set_shader_parameter("street_lamp_count",mini(lamps.size(),24) if theme_id=="rainy_street" else 0)

func _prop_color(rng: RandomNumberGenerator) -> Color:
	match theme.prop:
		"car": return [Color("#b83232"),Color("#2f5fb8"),Color("#d8c040"),Color("#e8e8e8"),Color("#3a8a4a")][rng.randi() % 5]
		"container": return [Color("#b8452a"),Color("#2a6ab8"),Color("#3a8a5a"),Color("#c89a2a")][rng.randi() % 4]
	return theme.trim

## Beam and bolt reflections use the actual visual endpoints, never gameplay hits.
## Updating shader uniforms cannot emit a shot or repeat its damage.
func update_wet_reflections(beams: Array, projectiles: Array, clock: float, emitters: Array=[]) -> void:
	if theme.floor not in ["street","marble"]: return
	var rays: Array[Vector4] = []; var colors := PackedVector4Array()
	for beam in beams:
		if rays.size()>=16: break
		if float(beam.get("t",0.0))<=0.0: continue
		rays.append(Vector4(beam.x1,beam.y1,beam.x2,beam.y2))
		var color: Color = beam.col
		colors.append(Vector4(color.r,color.g,color.b,clampf(float(beam.t)/maxf(float(beam.m),0.001),0.0,1.0)))
	for shot in projectiles:
		if rays.size()>=16: break
		if shot.get("type","")!="bolt" or float(shot.get("life",0.0))<=0.0: continue
		var head := Vector2(shot.x,shot.y)
		var tail := head-Vector2(shot.vx,shot.vy).normalized()*28.0
		rays.append(Vector4(tail.x,tail.y,head.x,head.y))
		var color: Color = shot.get("color",Color("#ff4a4a"))
		colors.append(Vector4(color.r,color.g,color.b,1.0))
	var count := rays.size()
	while rays.size()<16: rays.append(Vector4.ZERO); colors.append(Vector4.ZERO)
	var glow_points:=PackedVector4Array(); var glow_colors:=PackedVector4Array()
	for emitter in emitters.slice(0,8):
		glow_points.append(Vector4(emitter.pos.x,emitter.pos.y,28.0,12.0))
		var color: Color=emitter.col
		glow_colors.append(Vector4(color.r,color.g,color.b,clampf(float(emitter.e)/1.5,0.0,1.0)))
	var glow_count:=glow_points.size()
	while glow_points.size()<8: glow_points.append(Vector4.ZERO); glow_colors.append(Vector4.ZERO)
	for tile in _floor_tiles:
		if not tile.visible or tile.material==null: continue
		var material: ShaderMaterial = tile.material
		material.set_shader_parameter("wet_rays",rays)
		material.set_shader_parameter("wet_ray_colors",colors)
		material.set_shader_parameter("wet_ray_count",count)
		material.set_shader_parameter("preview_clock",clock)
		material.set_shader_parameter("wet_glow_points",glow_points)
		material.set_shader_parameter("wet_glow_colors",glow_colors)
		material.set_shader_parameter("wet_glow_count",glow_count)

# ---------------- floors (baked once per theme) ----------------
static func _blend(g: Image, r: Rect2i, c: Color) -> void:
	r = r.intersection(Rect2i(0, 0, g.get_width(), g.get_height()))
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			g.set_pixel(x, y, g.get_pixel(x, y).blend(c))

func _make_floor(id: String, has_finale_scenery := false) -> Image:
	var t: Dictionary = THEMES[id]
	var g := Image.create(AW, AH, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new(); rng.seed = hash(id) + 17
	var ri := func(a: int, b: int) -> int: return rng.randi_range(a, b)
	match t.floor:
		"street":
			g.fill(Color("#232c2e"))
			var speck := [Color("#283234"), Color("#1f2729"), Color("#2b3537"), Color("#202a2b")]
			for i in 9000: g.fill_rect(Rect2i(ri.call(0, AW) & ~3, ri.call(0, AH) & ~3, 4, 4), speck[rng.randi() % 4])
			g.fill_rect(Rect2i(0, AH / 2 - 90, AW, 180), Color("#1b2224")); g.fill_rect(Rect2i(AW / 2 - 90, 0, 180, AH), Color("#1b2224"))
			for x in range(0, AW, 60):
				if absi(x + 20 - AW / 2) > 100: g.fill_rect(Rect2i(x, AH / 2 - 3, 32, 6), Color("#d8c040"))
			for y in range(0, AH, 60):
				if absi(y + 20 - AH / 2) > 100: g.fill_rect(Rect2i(AW / 2 - 3, y, 6, 32), Color("#d8c040"))
			for i in range(-80, 80, 20):
				var cw := Color("#c8ccd0")
				g.fill_rect(Rect2i(AW / 2 + i, AH / 2 - 130, 10, 34), cw); g.fill_rect(Rect2i(AW / 2 + i, AH / 2 + 96, 10, 34), cw)
				g.fill_rect(Rect2i(AW / 2 - 130, AH / 2 + i, 34, 10), cw); g.fill_rect(Rect2i(AW / 2 + 96, AH / 2 + i, 34, 10), cw)
			# sidewalks along the walls: concrete slabs with a kerb
			for side in STREET_SIDEWALKS:
				g.fill_rect(side, Color("#4a5052"))
				for y in range(side.position.y, side.end.y, 28):
					for x in range(side.position.x, side.end.x, 28):
						g.fill_rect(Rect2i(x + 1, y + 1, 26, 26), [Color("#5a6062"), Color("#555b5d"), Color("#5e6466")][rng.randi() % 3])
			g.fill_rect(Rect2i(72, 72, AW - 144, 4), Color("#8a9092")); g.fill_rect(Rect2i(72, AH - 76, AW - 144, 4), Color("#8a9092"))
			g.fill_rect(Rect2i(72, 72, 4, AH - 144), Color("#8a9092")); g.fill_rect(Rect2i(AW - 76, 72, 4, AH - 144), Color("#8a9092"))
			# cracks and oil stains
			for i in 26:
				var p := Vector2(ri.call(90, AW - 90), ri.call(90, AH - 90)); var a := rng.randf() * TAU
				for k in ri.call(8, 22):
					a += rng.randf_range(-0.6, 0.6); p += Vector2.from_angle(a) * 2.0
					g.fill_rect(Rect2i(int(p.x), int(p.y), 2, 2), Color("#141a1b"))
			for i in 12:
				var x: int = ri.call(120, AW - 120); var y: int = ri.call(120, AH - 120)
				for k in 6: _blend(g, Rect2i(x + ri.call(-14, 10), y + ri.call(-8, 6), ri.call(10, 22), ri.call(6, 12)), Color(0.05, 0.04, 0.08, 0.25))
			for i in 14:   # storm drains (the ambient layer puffs steam out of these)
				var x: int = ri.call(100, AW - 100); var y: int = ri.call(100, AH - 100)
				g.fill_rect(Rect2i(x - 13, y - 13, 26, 26), Color("#3a4244")); g.fill_rect(Rect2i(x - 12, y - 12, 24, 24), Color("#0c1011"))
				for k in range(-8, 9, 4): g.fill_rect(Rect2i(x - 10, y + k, 20, 2), Color("#3a4648"))
				decor.append({"pos": Vector2(x, y), "kind": "grate"})
		"marble":
			for y in range(0, AH, 40):
				for x in range(0, AW, 40): g.fill_rect(Rect2i(x, y, 40, 40), Color("#d8d2c4") if ((x + y) / 40) % 2 else Color("#bdb6a6"))
			for i in 1800: _blend(g, Rect2i(ri.call(0, AW), ri.call(0, AH), ri.call(2, 10), 1), [Color(1, 1, 1, 0.18), Color(0.47, 0.43, 0.35, 0.12)][rng.randi() % 2])
			g.fill_rect(Rect2i(16, 500, AW - 32, 100), Color("#8a1a22")); g.fill_rect(Rect2i(16, 500, AW - 32, 4), Color("#c9a227")); g.fill_rect(Rect2i(16, 596, AW - 32, 4), Color("#c9a227"))
		"gravel":
			g.fill(Color("#3d4046"))
			for i in 16000: g.fill_rect(Rect2i(ri.call(0, AW), ri.call(0, AH), 2, 2), [Color("#4a4d54"), Color("#32353a"), Color("#555960")][rng.randi() % 3])
			for p in [Vector2i(560, 380), Vector2i(1040, 720), Vector2i(560, 720), Vector2i(1040, 380)]:   # skylights
				g.fill_rect(Rect2i(p.x - 40, p.y - 26, 80, 52), Color("#6a7480")); g.fill_rect(Rect2i(p.x - 36, p.y - 22, 72, 44), Color("#2a3a5a"))
				_blend(g, Rect2i(p.x - 30, p.y - 18, 16, 36), Color(0.8, 0.9, 1.0, 0.25))
			for x in range(40, AW - 40, 120): g.fill_rect(Rect2i(x, 60, 3, AH - 120), Color(0.2, 0.21, 0.24))   # tar seams
			if not has_finale_scenery:
				_ring(g, Rect2i(800 - 60, 550 - 60, 120, 120), Color("#e8e0c8"), 6); g.fill_rect(Rect2i(800 - 20, 550 - 34, 8, 68), Color("#e8e0c8")); g.fill_rect(Rect2i(800 + 12, 550 - 34, 8, 68), Color("#e8e0c8")); g.fill_rect(Rect2i(800 - 20, 547, 40, 6), Color("#e8e0c8"))   # helipad H
		"tile":
			var tile_light := Color("#798698") if has_finale_scenery else Color("#a8b4c2")
			var tile_dark := Color("#737f91") if has_finale_scenery else Color("#9eaab8")
			g.fill(Color("#5d6778") if has_finale_scenery else Color("#9aa6b4"))
			for y in range(0, AH, 32):
				for x in range(0, AW, 32):
					g.fill_rect(Rect2i(x, y, 31, 31), tile_light if ((x + y) / 32) % 2 else tile_dark)
			for i in 900: _blend(g, Rect2i(ri.call(0, AW), ri.call(0, AH), ri.call(2, 6), ri.call(1, 3)), Color(0.2, 0.24, 0.3, 0.12))
			if not has_finale_scenery:
				g.fill_rect(Rect2i(AW / 2 - 70, AH / 2 - 70, 140, 140), Color("#2c3c5c")); _ring(g, Rect2i(AW / 2 - 56, AH / 2 - 56, 112, 112), Color("#ffd23c"), 4)   # badge
		"parquet":
			g.fill(Color("#5a3a22"))
			for y in range(0, AH, 24):
				var off := (y / 24) % 2 * 48
				for x in range(-off, AW, 96): g.fill_rect(Rect2i(x + 1, y + 1, 94, 22), [Color("#6a4628"), Color("#644226"), Color("#704a2c")][rng.randi() % 3])
			_ring(g, Rect2i(120, 120, AW - 240, AH - 240), Color("#8a1a22"), 10)
		"planks":
			g.fill(Color("#5a4630"))
			for y in range(0, AH, 20):
				for x in range(-ri.call(0, 140), AW, 140): g.fill_rect(Rect2i(x + 1, y + 1, 138, 18), [Color("#7a6040"), Color("#6e5638"), Color("#826846")][rng.randi() % 3])
			for i in 400: g.fill_rect(Rect2i(ri.call(0, AW), ri.call(0, AH), 2, 2), Color("#3a2a1a"))   # nails
			g.fill_rect(Rect2i(16, AH - 70, AW - 32, 54), Color("#1a4a6a"))   # water at the south edge
			for i in 220: _blend(g, Rect2i(ri.call(16, AW - 40), ri.call(AH - 68, AH - 22), ri.call(8, 24), 2), Color(0.7, 0.9, 1.0, 0.25))
			g.fill_rect(Rect2i(16, AH - 74, AW - 32, 4), Color("#e8e0c8"))
		"grid":
			var panel := Color("#1d2836") if has_finale_scenery else Color("#0e1218")
			var seam := Color("#293e4c") if has_finale_scenery else Color("#16303a")
			g.fill(panel)
			for x in range(0, AW, 64): g.fill_rect(Rect2i(x, 0, 1, AH), seam)
			for y in range(0, AH, 64): g.fill_rect(Rect2i(0, y, AW, 1), seam)
			for i in 30:
				var y: int = ri.call(1, AH / 64 - 1) * 64; var x: int = ri.call(0, AW / 64 - 4) * 64
				g.fill_rect(Rect2i(x, y, 64 * ri.call(2, 6), 2), Color("#1f8aa0"))   # data traces
			if not has_finale_scenery:
				_ring(g, Rect2i(AW / 2 - 90, AH / 2 - 90, 180, 180), Color("#3ae0ff"), 2); _ring(g, Rect2i(AW / 2 - 60, AH / 2 - 60, 120, 120), Color("#1f8aa0"), 2)
	# border wall with trim
	if has_finale_scenery: return g
	var wc: Color = t.wall; var trim: Color = t.trim
	g.fill_rect(Rect2i(0, 0, AW, 16), wc); g.fill_rect(Rect2i(0, AH - 16, AW, 16), wc); g.fill_rect(Rect2i(0, 0, 16, AH), wc); g.fill_rect(Rect2i(AW - 16, 0, 16, AH), wc)
	for x in range(0, AW, 40): g.fill_rect(Rect2i(x, 4, 20, 8), trim); g.fill_rect(Rect2i(x + 10, AH - 12, 20, 8), trim)
	for y in range(0, AH, 40): g.fill_rect(Rect2i(4, y, 8, 20), trim); g.fill_rect(Rect2i(AW - 12, y + 10, 8, 20), trim)
	return g

static func _ring(g: Image, r: Rect2i, c: Color, w: int) -> void:
	g.fill_rect(Rect2i(r.position.x, r.position.y, r.size.x, w), c); g.fill_rect(Rect2i(r.position.x, r.end.y - w, r.size.x, w), c)
	g.fill_rect(Rect2i(r.position.x, r.position.y, w, r.size.y), c); g.fill_rect(Rect2i(r.end.x - w, r.position.y, w, r.size.y), c)

# ---------------- floor fixtures (props themselves are PropView nodes in the actor layer) ----------------
func _draw() -> void:
	if theme.floor == "grid":
		for p in lamps: draw_rect(Rect2(p.x - 12, p.y - 3, 24, 6), Color("#1a2a33")); draw_rect(Rect2(p.x - 10, p.y - 1, 20, 2), theme.lamp)
