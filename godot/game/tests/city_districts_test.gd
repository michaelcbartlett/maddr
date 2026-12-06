extends SceneTree
var checks:=0
var failures:=0
class DistrictLevel extends RefCounted:
	var props: Array=[]
	var walls: Array=[]
	var lamps: Array=[]
	var spawn:=Vector2(1600,1160)
	var theme:={"name":"street"}
	func _spawn_prop(_p):pass
class Stage extends Node2D:
	var ambient:=CanvasModulate.new()
	var state:="play"
	func _ready():add_child(ambient);ambient.color=Color(0.35,0.4,0.5)
func _initialize():call_deferred("_run")
func check(ok: bool,label: String):
	checks+=1
	if not ok:failures+=1;push_error(label)
func _run():
	var districts=load("res://levels/city_districts.gd")
	var furniture=load("res://levels/street_furniture.gd")
	var names:={}
	for wave in range(1,5):
		var stage=DistrictLevel.new();districts.dress(stage,wave,true)
		names[stage.theme.name]=true
		check(stage.props.size()>=5,"district has distinct street dressing")
		for i in stage.props.size():
			var p: Dictionary=stage.props[i]
			check(stage.walls[i].prop_index==i and stage.walls[i].rect==p.rect,"art and collision share one footprint")
			check(not p.rect.grow(180).has_point(stage.spawn),"combat spawn remains clear")
			check(p.hp>0 and p.has("flammable"),"scenery supports existing destruction rules")
			var roads := [Rect2(0,870,3200,460),Rect2(1400,0,400,2200)]
			check(not roads.any(func(r):return r.intersects(p.rect)),"street furniture stays on the pavement")
			if p.city_asset=="planter_side":
				check(p.rect.size==Vector2(36,100) and p.curb_axis=="vertical","side planter art and collision follow the vertical curb")
	check(names.size()==4,"four waves have four outdoor district identities")
	var weather_profiles := {}
	var district_layouts := {}
	for wave in [1,2,3,4,5,11,12,13,14,15]:
		var look := RainyStreet.wave_look(wave, 918)
		weather_profiles[look.ambient] = true
		check(look == RainyStreet.wave_look(wave, 918), "street weather is stable for the same seed")
		var dressed := DistrictLevel.new()
		if wave == 5: dressed.walls.append({"rect": BankHall.FACADE_BOUNDS, "open": false})
		districts.dress(dressed,wave,true,false,918)
		district_layouts[dressed.theme.name] = true
		var safe := true
		for i in dressed.props.size():
			var p: Dictionary = dressed.props[i]
			for j in range(i):
				safe = safe and not p.rect.grow(RainyStreet.PARKING_GAP).intersects(dressed.props[j].rect)
			safe = safe and not p.rect.grow(180).has_point(dressed.spawn)
		check(safe, "district landmarks preserve the spawn and walking gaps")
	check(weather_profiles.size() == 10 and district_layouts.size() == 5, "street waves use distinct weather and revisit all four district layouts plus the bank exterior")
	check(RainyStreet.wave_look(5,918).rain > RainyStreet.wave_look(15,918).rain * 4.0, "the late streets lighten to a drizzle after the downpour")
	for id in furniture.SPECS:
		var tex=furniture.texture(id)
		check(tex.get_width()==furniture.SPECS[id].width,"native prop sprite scale: "+id)
	var arena=Stage.new();root.add_child(arena)
	var weather=load("res://fx/street_weather.gd").new();arena.add_child(weather);weather.set_process(false)
	weather.configure(arena,{"theme_id":"rainy_street","theme":{"floor":"street"}});weather.view=Rect2(0,0,960,540)
	check(weather.rain.stream!=null and weather.rain.stream.loop and weather.thunder.stream!=null,"real rain loop and separate thunder recording load")
	var before: Color=arena.ambient.color;weather.flash();var delay: float=weather.thunder_delay
	weather._process(0.02)
	check(arena.ambient.color!=before and weather.thunder_events==0,"lightning precedes thunder")
	weather._process(delay+0.01)
	check(weather.thunder_events==1 and arena.ambient.color==before,"delayed thunder fires after the flash has faded")
	for i in 300:weather._process(1.0/60.0)
	check(weather.litter.size()>0 and weather.litter.size()<=weather.MAX_LITTER,"wind animates a bounded litter population")
	var windy: Dictionary = {"floor":"street", "rain":0.48, "wind":1.4, "wind_dir":-1.0}
	weather.configure(arena,{"theme_id":"rainy_street","theme":windy})
	weather._process(1.0)
	var x: float = weather.litter[0].p.x
	weather._process(0.2)
	check(weather.litter[0].p.x < x and weather.rain_strength == windy.rain,"a seeded weather profile changes the rain strength and the direction of litter")
	arena.state="over";weather._process(2.0)
	check(not weather.rain.playing and not weather.thunder.playing and weather.litter.is_empty(),"weather audio and litter stop outside outdoor play")
	arena.free();print("CITY DISTRICTS / WEATHER: %d checks, %d failures"%[checks,failures]);quit(1 if failures else 0)

const RainyStreet = preload("res://levels/rainy_street.gd")
const BankHall = preload("res://levels/bank_hall.gd")
