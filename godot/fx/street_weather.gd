extends Node2D
## Quiet real rain, sparse gust-blown paper, lightning followed by delayed thunder.
const RAIN_PATH := "res://audio/weather/rain_loop.ogg"
const THUNDER_PATH := "res://audio/weather/thunder.ogg"
const RAIN_DB := -24.0
const THUNDER_DB := -23.0
const MAX_LITTER := 18
var rain: AudioStreamPlayer
var thunder: AudioStreamPlayer
var arena
var outdoors := false
var view := Rect2()
var clock := 0.0
var litter: Array=[]
var rng := RandomNumberGenerator.new()
var next_flash := 14.0
var flash_age := 99.0
var thunder_delay := -1.0
var base_ambient := Color.WHITE
var litter_clock := 0.0
var thunder_events := 0
var rain_strength := 1.0
var wind_strength := 1.0
var wind_direction := 1.0

func _ready() -> void:
	rain=AudioStreamPlayer.new();rain.bus="Ambience";rain.volume_db=-60.0;add_child(rain)
	thunder=AudioStreamPlayer.new();thunder.bus="Ambience";thunder.volume_db=THUNDER_DB;add_child(thunder)

func configure(owner_arena, level) -> void:
	arena=owner_arena;outdoors=level.theme.floor=="street"
	rain_strength = float(level.theme.get("rain", 1.0))
	wind_strength = float(level.theme.get("wind", 1.0))
	wind_direction = float(level.theme.get("wind_dir", 1.0))
	if outdoors and rain.stream==null:
		rain.stream=Sfx.recording(RAIN_PATH)
		if rain.stream!=null:rain.stream.loop=true
		thunder.stream=Sfx.recording(THUNDER_PATH)
	rng.seed=Run.wave_seed("street effects") if level.theme.has("rain") else hash(level.theme_id)+Run.wave*101
	clock = 0.0
	next_flash = rng.randf_range(10.0, 18.0) / maxf(0.25, rain_strength)
	flash_age=99.0;thunder_delay=-1.0;litter.clear();litter_clock=0.0
	base_ambient=arena.ambient.color
	if not outdoors:thunder.stop()

func flash() -> void:
	base_ambient=arena.ambient.color;flash_age=0.0;thunder_delay=rng.randf_range(1.0,3.0)
	next_flash=rng.randf_range(18.0,35.0) / maxf(0.25, rain_strength)

func _process(dt: float) -> void:
	var active: bool = outdoors and is_instance_valid(arena) and arena.is_visible_in_tree() and arena.state=="play" and is_visible_in_tree()
	if rain!=null:
		if active and rain.stream!=null and not rain.playing and DisplayServer.get_name()!="headless":rain.play()
		var volume := RAIN_DB + linear_to_db(rain_strength)
		rain.volume_db=move_toward(rain.volume_db,volume if active else -60.0,dt*24.0)
		if not active and rain.volume_db<=-59.0:rain.stop()
	if not active:
		if is_instance_valid(arena) and flash_age<0.4:arena.ambient.color=base_ambient
		flash_age=99.0;thunder_delay=-1.0;litter.clear();thunder.stop();queue_redraw();return
	clock+=dt;next_flash-=dt
	if next_flash<=0.0:flash()
	if flash_age<0.4:
		flash_age+=dt
		var strength := maxf(0.0,1.0-flash_age/0.09)*0.38*minf(1.0, rain_strength)
		if flash_age>0.16:strength=maxf(strength,maxf(0.0,1.0-(flash_age-0.16)/0.12)*0.2)
		arena.ambient.color=base_ambient.lerp(Color(0.9,0.95,1.0),strength)
		if flash_age>=0.4:arena.ambient.color=base_ambient
	if thunder_delay>=0.0:
		thunder_delay-=dt
		if thunder_delay<0.0 and thunder.stream!=null:
			thunder_events+=1
			thunder.pitch_scale=rng.randf_range(0.88,1.05);thunder.volume_db=THUNDER_DB+rng.randf_range(-3.0,0.0)
			if DisplayServer.get_name()!="headless":thunder.play()
	var gust := pow(maxf(0.0,sin(clock*0.37)),4.0)
	litter_clock+=dt*(0.7+gust*1.6)*wind_strength
	while litter_clock>=1.0:
		litter_clock-=1.0
		if litter.size()<MAX_LITTER and view.size.x>0.0:
			var entry := view.position.x - 20.0 if wind_direction > 0.0 else view.end.x + 20.0
			litter.append({"p":Vector2(entry,rng.randf_range(view.position.y,view.end.y)),"v":rng.randf_range(35.0,60.0),"life":rng.randf_range(8.0,13.0),"phase":rng.randf()*TAU,"kind":rng.randi_range(0,2)})
	for piece in litter:
		piece.life-=dt;piece.v=lerpf(piece.v,(45.0+gust*130.0)*wind_strength,minf(1.0,dt*1.8))
		piece.p+=Vector2(piece.v*wind_direction,sin(clock*2.0+piece.phase)*12.0)*dt
	litter=litter.filter(func(p):return p.life>0.0 and view.grow(100.0).has_point(p.p))
	queue_redraw()

func _draw() -> void:
	for piece in litter:
		var lift := 2.0+absf(sin(clock*3.0+piece.phase))*9.0
		draw_set_transform(piece.p + Vector2(1, 3), 0.0, Vector2(1, 0.4))
		draw_circle(Vector2.ZERO,4.0,Color(0,0,0,0.18))
		draw_set_transform(piece.p-Vector2(0,lift),sin(clock*1.7+piece.phase)*0.9,Vector2(1,maxf(0.25,absf(cos(clock*3.0+piece.phase)))))
		var col: Color = [Color("#aaa99d"),Color("#8c999f"),Color("#89725e")][piece.kind]
		col.a=minf(0.7,float(piece.life)*0.2)
		if piece.kind == 0:
			draw_rect(Rect2(-6,-3,12,7),col)
			draw_line(Vector2(-4,0),Vector2(3,0),Color(0.2,0.23,0.26,col.a*0.65),1.0)
		else:
			draw_colored_polygon(PackedVector2Array([Vector2(-6,-2),Vector2(3,-4),Vector2(6,0),Vector2(3,3),Vector2(-5,2)]), col)
			draw_line(Vector2(-3,1),Vector2(3,-1),col.lightened(0.28),1.0)
		draw_set_transform(Vector2.ZERO)
