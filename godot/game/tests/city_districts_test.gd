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
	arena.state="over";weather._process(2.0)
	check(not weather.rain.playing and not weather.thunder.playing and weather.litter.is_empty(),"weather audio and litter stop outside outdoor play")
	arena.free();print("CITY DISTRICTS / WEATHER: %d checks, %d failures"%[checks,failures]);quit(1 if failures else 0)
