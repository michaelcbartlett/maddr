extends SceneTree
## Thirty seconds of portrait gameplay, at normal simulation speed with no text overlays.
## --fixed-fps 30 --write-movie <path.avi> --script res://tools/trailer/youtube_shorts_capture.gd
## User arguments: --character-studio --preview (2s/shot), --capture-seconds N, --only-shot NAME.
const FPS := 30.0
const LENGTH := 30.0
const OUT := "res://../.local/youtube-shorts/"
const SHOTS := [
	[0.0,"street"],[5.0,"mobility"],[10.0,"bank"],
	[15.0,"ironclad"],[20.0,"beams"],[25.0,"climax"]]
const POWER := ["cell","fins","split","split","tesla","storm","orb","reactor","grenade","nuke"]
var run
var scene
var arena
var controls
var frame := 0
var ready := false
var preview := false
var limit := LENGTH
var only_shot := ""
var shot_index := -1
var shot_name := ""
var shot_start := 0.0
var data: Dictionary = {}
var random := RandomNumberGenerator.new()
var movement := Vector2.RIGHT
var route: Array = []
var route_cursor := 0
var path := PackedVector2Array()
var path_cursor := 0
var path_clock := 0.0
var stuck_clock := 0.0
var rows := PackedStringArray(["frame,time,shot,x,y,speed,normal_speed,dashing,input_strength,enemies,kills,firing"])
var stats: Dictionary = {}
var framing_rows:=PackedStringArray(["frame,shot,doctor_screen_x,doctor_screen_y,boss_screen_x,boss_screen_y"])

func _initialize() -> void:call_deferred("_setup")

func _setup() -> void:
	seed(20261130);random.seed=20261130
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_VIEWPORT
	root.content_scale_size=Vector2i(1080,1920);root.size=Vector2i(1080,1920)
	var args:=OS.get_cmdline_user_args();preview=args.has("--preview")
	if preview:limit=SHOTS.size()*2.0
	var option:=args.find("--only-shot")
	if option>=0 and option+1<args.size():only_shot=args[option+1];limit=5.0
	option=args.find("--capture-seconds")
	if option>=0 and option+1<args.size():limit=minf(limit,float(args[option+1]))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT).simplify_path())
	preload("res://enemies/enemy_sheets.gd")._cache_dir=ProjectSettings.globalize_path("res://../.local/youtube-trailer/enemy-cache").simplify_path()
	run=root.get_node("Run");run.save_slots=preload("res://game/save_slots.gd").new(true)
	run.unlocks.persist=false;run.intel.persist=false
	scene=load("res://game/main.tscn").instantiate();root.add_child(scene);current_scene=scene
	scene.set_process(false);scene._auto=0.0;scene.character_studio=true
	arena=scene.arena;arena.set_process(false)
	arena.character_studio=true;arena.studio_waves=true;arena.arena_run=true;arena.studio_outdoors=true
	arena.campaign_entry=false;arena._studio_allow=true
	scene.lab_s.set_process(false);scene.relay_s.set_process(false)
	controls=root.get_node("Controls");controls.aim_src="pad";controls.device=-1
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Music"),true)
	ready=true
	print("SHORTS CAPTURE READY: ",limit," seconds; full movement input, normal game speed; isolated saves")

func _process(_dt: float) -> bool:
	if not ready:return false
	var clock:=float(frame)/FPS
	if clock>=limit:
		_release();_report();print("YOUTUBE CAPTURE COMPLETE: ",frame," frames; portrait short");return true
	var index:=0
	for i in SHOTS.size():
		if clock>=(i*2.0 if preview else float(SHOTS[i][0])):index=i
	if only_shot!="":
		for i in SHOTS.size():
			if SHOTS[i][1]==only_shot:index=i
	if index!=shot_index:
		_release();data={};shot_index=index;shot_name=SHOTS[index][1]
		shot_start=0.0 if only_shot!="" else (index*2.0 if preview else float(SHOTS[index][0]))
		call("_setup_"+shot_name)
		print("SHOT ",shot_name," @ ",clock)
	var t:=clock-shot_start
	call("_tick_"+shot_name,t)
	var before:=Vector2(arena.P.x,arena.P.y)
	var was_dashing: bool=arena.dash.active() or arena.dash.buffer_t>0.0
	arena.P.inv=0.29+1.0/FPS;arena.P.hp=run.D.maxHp;arena.wave_t=maxf(arena.wave_t,30.0)
	arena._process(1.0/FPS)
	arena.villain.modulate.a=1.0
	arena.nums.clear();arena.banner_t=0.0;arena.ironclad_title_t=0.0;arena.surge_title_t=0.0
	scene.hud.hide();scene.level_music.stop()
	var after:=Vector2(arena.P.x,arena.P.y)
	var actual_speed:=before.distance_to(after)*FPS
	if actual_speed<30.0:stuck_clock+=1.0/FPS
	else:stuck_clock=0.0
	_camera()
	_record(clock,actual_speed,was_dashing or arena.dash.active())
	if not data.get("captured",false) and t>=1.25:
		data.captured=true;_save_frame(shot_name)
	frame+=1
	return false

func _save_frame(label: String) -> void:
	if DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path(OUT+"capture-"+label+".png").simplify_path())

func _record(clock: float,speed: float,dashing: bool) -> void:
	var strength: float=controls.move_vec().length()
	rows.append("%d,%.4f,%s,%.3f,%.3f,%.3f,%.3f,%d,%.4f,%d,%d,%d"%[frame,clock,shot_name,arena.P.x,arena.P.y,speed,run.D.speed,int(dashing),strength,arena.live_foes().size(),run.kills,int(controls.firing())])
	var screen: Vector2=arena.villain.get_global_transform_with_canvas().origin
	var boss_screen:=Vector2(-1,-1)
	if data.has("boss") and is_instance_valid(data.boss) and not data.boss.dead:
		boss_screen=arena.get_canvas_transform()*Vector2(data.boss.x,data.boss.y)
	framing_rows.append("%d,%s,%.2f,%.2f,%.2f,%.2f"%[frame,shot_name,screen.x,screen.y,boss_screen.x,boss_screen.y])
	if not stats.has(shot_name):stats[shot_name]={"frames":0,"distance":0.0,"regular_frames":0,"regular_speed":0.0,"idle_frames":0,"dash_frames":0,"input_failures":0}
	var s: Dictionary=stats[shot_name]
	s.frames+=1;s.distance+=speed/FPS
	if speed<30.0:s.idle_frames+=1
	if dashing:s.dash_frames+=1
	else:s.regular_frames+=1;s.regular_speed+=speed
	if strength<0.98:s.input_failures+=1

func _report() -> void:
	var file:=FileAccess.open(ProjectSettings.globalize_path(OUT+"telemetry.csv").simplify_path(),FileAccess.WRITE)
	file.store_string("\n".join(rows));file.close()
	file=FileAccess.open(ProjectSettings.globalize_path(OUT+"framing.csv").simplify_path(),FileAccess.WRITE)
	file.store_string("\n".join(framing_rows));file.close()
	for name in stats:
		var s: Dictionary=stats[name]
		s.mean_regular_speed=s.regular_speed/maxi(1,s.regular_frames)
		s.idle_percent=100.0*s.idle_frames/maxi(1,s.frames)
		print("MOVEMENT ",name," mean regular speed=",snappedf(s.mean_regular_speed,0.1)," distance=",snappedf(s.distance,0.1)," idle%=",snappedf(s.idle_percent,0.1)," dash_frames=",s.dash_frames," weak_input_frames=",s.input_failures)
		if s.mean_regular_speed<140.0 or s.idle_percent>15.0:push_warning("Movement review needed: "+name)
	file=FileAccess.open(ProjectSettings.globalize_path(OUT+"movement-summary.json").simplify_path(),FileAccess.WRITE)
	file.store_string(JSON.stringify(stats,"\t"));file.close()

func _release() -> void:
	for action in ["move_left","move_right","move_up","move_down","fire","fire_off","dash","shove","consume","boss_action"]:Input.action_release(action)

func _move(direction: Vector2) -> void:
	for action in ["move_left","move_right","move_up","move_down"]:Input.action_release(action)
	# A full unit vector survives the circular controller deadzone at full strength.
	var v:=direction.normalized() if direction.length_squared()>0.0001 else movement
	movement=v
	if v.x>0.0:Input.action_press("move_right",v.x)
	elif v.x<0.0:Input.action_press("move_left",-v.x)
	if v.y>0.0:Input.action_press("move_down",v.y)
	elif v.y<0.0:Input.action_press("move_up",-v.y)

func _route(points: Array) -> void:
	route=points.duplicate();route_cursor=0;path.clear();path_cursor=0;path_clock=0.0;stuck_clock=0.0

func _travel(target:=Vector2.INF) -> void:
	var here:=Vector2(arena.P.x,arena.P.y)
	if target==Vector2.INF:
		if route.is_empty():_move(Vector2.RIGHT);return
		if here.distance_to(route[route_cursor])<52.0:
			route_cursor=(route_cursor+1)%route.size();path_clock=0.0
		target=route[route_cursor]
	path_clock-=1.0/FPS
	var next: Vector2=target
	if not arena.nav.clear_segment(here,target,arena.P.r+5.0):
		if path_clock<=0.0:
			path=arena.nav.path(here,target);path_cursor=0;path_clock=0.3
		while path_cursor<path.size() and here.distance_to(path[path_cursor])<25.0:path_cursor+=1
		if path_cursor<path.size():next=path[path_cursor]
	var direction: Vector2=(next-here).normalized()
	# Pick a clear tangent before a collision can turn a run into a stationary shot.
	if stuck_clock>0.15 or not arena.nav.clear_segment(here,here+direction*50.0,arena.P.r+3.0):
		var best:=direction;var score:=-10000.0
		for angle in [0.5,-0.5,1.0,-1.0,1.57,-1.57,2.2,-2.2,PI]:
			var candidate:=direction.rotated(angle)
			if not arena.nav.clear_segment(here,here+candidate*95.0,arena.P.r+5.0):continue
			var value:=candidate.dot((target-here).normalized())
			if value>score:score=value;best=candidate
		direction=best;path_clock=0.0
	_move(direction)

func _fire(enabled:=true) -> void:
	if enabled:Input.action_press("fire")
	else:Input.action_release("fire")

func _nearest():
	var target=null;var score:=INF;var start:=Vector2(arena.P.x,arena.P.y)
	for e in arena.live_foes():
		if e.civ:continue
		var at:=Vector2(e.x,e.y);var value:=start.distance_squared_to(at)
		if not arena.nav.clear_segment(start,at,1.0):value+=500000.0
		if value<score:score=value;target=e
	return target

func _aim() -> void:
	var e=_nearest()
	if e!=null:arena.P.aim=(Vector2(e.x,e.y-24)-arena.villain.shoulder_global()).angle()
	else:arena.P.aim=movement.angle()

func _dash(t: float,interval:=2.0,offset:=0.6) -> void:
	var phase:=floori((t-offset)/interval)
	if t<offset or phase<=int(data.last_dash):return
	var here:=Vector2(arena.P.x,arena.P.y)
	if arena.nav.clear_segment(here,here+movement*190.0,arena.P.r+5.0):
		arena.dash.press();data.last_dash=phase

func _shove(t: float) -> void:
	var phase:=int(t/1.15)
	var e=_nearest()
	if e!=null and phase>int(data.last_shove) and Vector2(e.x-arena.P.x,e.y-arena.P.y).length()<130.0:
		arena.shove.press();data.last_shove=phase

func _camera() -> void:
	var at:=Vector2(arena.P.x,arena.P.y)
	var world_width:=450.0
	var desired:=at+movement*45.0+Vector2(20,50)
	if data.has("boss") and is_instance_valid(data.boss) and not data.boss.dead:
		var boss_at:=Vector2(data.boss.x,data.boss.y)
		world_width=clampf(absf(boss_at.x-at.x)+210.0,450.0,680.0)
		desired=at+(boss_at-at).limit_length(450.0)*0.44+Vector2(12,45)
	if not data.get("framed",false):
		data.camera=desired;data.framed=true
	else:data.camera=Vector2(data.camera).lerp(desired,0.13)
	# The leash keeps dashes readable and reserves room for the Shorts controls.
	data.camera.x=clampf(data.camera.x,at.x-world_width*0.5+70.0,at.x+world_width*0.5-70.0)
	arena.cam.zoom=Vector2.ONE*(1080.0/world_width)
	arena.cam.position=data.camera;arena.cam.offset=Vector2.ZERO;arena.cam.reset_smoothing();arena.cam.force_update_scroll()

func _begin(wave: int,items: Array,ammo:="laser",weapon:="pistol",zoom:=1.12,at:=Vector2(1300,1100)) -> void:
	run.new_run();run.unlocks.highest_difficulty=5;run.set_difficulty(1);run.wave=wave
	run.build.items=[]
	for id in items:
		if run.ITEM.has(id):run.build.items.append(id)
	run.build.ammo=maxi(0,run.AMMO.find_custom(func(p):return p.id==ammo))
	run.build.frame=maxi(0,run.FRAMES.find_custom(func(p):return p.id==weapon))
	run.build.off=null;run._rebuild_off();run.recompute()
	scene._start_wave();scene._show("play");scene.hud.hide();scene.level_music.stop()
	arena.spawn_t=100000.0;arena.civ_t=100000.0;arena.crate_t=100000.0
	arena.P.boss_spawned=true;arena.banner_t=0.0;arena.siren_t=0.0
	if arena.teleport_arrival!=null:arena.teleport_arrival.reset(arena)
	arena.P.x=at.x;arena.P.y=at.y
	arena.cam.zoom=Vector2.ONE*2.4;arena.cam.position=at;arena.cam.reset_smoothing();arena.cam.force_update_scroll()
	arena.villain.set_items();arena._sync(0.0)
	data.center=at;data.camera=at;data.last_reinforcement=-1;data.last_dash=-1;data.last_shove=-1;data.last_grenade=-1
	_route([Vector2(2100,1100),Vector2(1600,1550),Vector2(1250,1100),Vector2(1600,700)])

func _enemy(kind: String,at: Vector2,hp:=-1.0):
	if arena.in_wall(at.x,at.y,25.0):return null
	var e=arena.make_enemy(kind,at.x,at.y)
	if hp>0.0:e.hp=hp;e.max_hp=hp
	e.arrival_t=0.0
	return e

func _crowd(kinds: Array,count: int,radius:=260.0,hp:=-1.0) -> void:
	var center:=Vector2(arena.P.x,arena.P.y)
	for i in count:
		var angle:=i*TAU/count+random.randf_range(-0.15,0.15)
		_enemy(kinds[i%kinds.size()],center+Vector2.from_angle(angle)*(radius+random.randf_range(-35,35)),hp)

func _replenish(t: float,kinds: Array,count:=5) -> void:
	var phase:=int(t/1.1)
	if phase<=int(data.last_reinforcement):return
	data.last_reinforcement=phase
	var near:=0;var here:=Vector2(arena.P.x,arena.P.y)
	for e in arena.live_foes():
		if Vector2(e.x,e.y).distance_to(here)<650.0:near+=1
		elif not e.boss:e.gfx.skip_corpse=true;e.dead=true
	if near<17:_crowd(kinds,count,245.0)

func _combat(t: float,kinds: Array,dash_interval:=2.0) -> void:
	_travel();_aim();_fire();_dash(t,dash_interval);_shove(t);_replenish(t,kinds)

func _grenade(t: float,offset:=0.5) -> void:
	if t>offset and int(data.last_grenade)<0:
		arena.consumables.use_ability(arena,"grenade");data.last_grenade=0

func _setup_street() -> void:
	_begin(4,["cell","fins","coat"],"laser","pistol",1.1,Vector2(1050,1100))
	_route([Vector2(2100,1100),Vector2(1600,1510),Vector2(1100,1100)])
	_crowd(["cop","det","k9"],13,240.0)
func _tick_street(t: float) -> void:_combat(t,["cop","det","k9"],2.2)

func _setup_scattergun() -> void:
	_begin(11,["cell","fins","split","grenade"],"bullet","blunder",1.18,Vector2(1900,1110))
	_route([Vector2(1300,1110),Vector2(1600,600),Vector2(1900,1110)])
	_crowd(["cop","det","brute","k9"],15,220.0)
func _tick_scattergun(t: float) -> void:_combat(t,["cop","det","k9"],2.2)

func _setup_mobility() -> void:
	_begin(4,["cell","fins","dash_shock","shove_shock","repulsor_rings","repulsor_rings","repulsor_rings","repulsor_rings","repulsor_rings"],"laser","pistol",1.16,Vector2(1500,1100))
	_route([Vector2(1950,1100),Vector2(1600,1530),Vector2(1300,1100),Vector2(1600,650)])
	_crowd(["cop","det","swat_shield"],15,150.0)
func _tick_mobility(t: float) -> void:_combat(t,["cop","det","swat_shield"],1.3)

func _bank_route() -> void:_route([Vector2(1800,980),Vector2(1920,1470),Vector2(1400,1620),Vector2(1280,980),Vector2(1390,760)])
func _setup_bank() -> void:
	_begin(8,["cell","fins","split","tesla","bionic_arm","gLaser"],"laser","repeater",1.08,Vector2(1390,760))
	_bank_route();_crowd(["cop","det","medic","brute","swat_shield"],16,230.0)
func _tick_bank(t: float) -> void:_combat(t,["cop","medic","brute"],1.8);_grenade(t)

func _setup_freeze() -> void:
	_begin(9,["bionic_arm","freeze_ray","fins","cell"],"laser","pistol",1.2,Vector2(1500,1200))
	_route([Vector2(1900,1430),Vector2(1470,1590),Vector2(1300,1080)])
	_crowd(["cop"],9,125.0,350.0)
	for i in 80:_aim();arena.P.inv=1.0;arena._process(1.0/FPS)
	arena.nums.clear()
func _tick_freeze(t: float) -> void:
	var target=null;var nearest:=INF;var here:=Vector2(arena.P.x,arena.P.y)
	for e in arena.live_foes():
		var distance:=here.distance_to(Vector2(e.x,e.y))
		if e.frozen_t>0.0 and e.slide==Vector2.ZERO and distance<nearest:target=e;nearest=distance
	if target!=null:_travel(Vector2(target.x,target.y))
	else:_travel()
	_aim();_fire(target==null);_replenish(t,["cop","det"],4)

func _setup_shrink() -> void:
	_begin(4,["bionic_arm","shrink_ray","cell"],"laser","pistol",1.2,Vector2(1500,1100))
	_route([Vector2(1950,1110),Vector2(1600,1520),Vector2(1250,1110)])
	_crowd(["cop"],9,130.0,60.0)
	for i in 80:_aim();arena.P.inv=1.0;arena._process(1.0/FPS)
	arena.nums.clear()
func _tick_shrink(t: float) -> void:
	var target=null;var nearest:=INF;var here:=Vector2(arena.P.x,arena.P.y)
	for e in arena.live_foes():
		var distance:=here.distance_to(Vector2(e.x,e.y))
		if e.shrunk_t>0.0 and e.stomp_cd<=0.0 and distance<nearest:target=e;nearest=distance
	if target!=null:_travel(Vector2(target.x,target.y))
	else:_travel()
	_aim();_fire(target==null);_replenish(t,["cop","k9"],4)

func _boss(wave: int,at: Vector2) -> void:
	_begin(wave,["cell","fins","scope","coat","split"],"laser","repeater",1.05,at)
	data.boss=arena.make_enemy("boss",at.x+260,at.y-60);arena.boss=data.boss;data.boss.arrival_t=0.0
	_crowd(["cop","medic" if wave==10 else "swat_shield"],8,290.0)
func _setup_ironclad() -> void:_boss(5,Vector2(1500,1110))
func _setup_surge() -> void:_boss(10,Vector2(1500,1200))
func _tick_boss(t: float) -> void:
	var boss=data.boss
	var at:=Vector2(arena.P.x,arena.P.y)
	var away: Vector2=(at-Vector2(boss.x,boss.y)).normalized()
	var side:=away.orthogonal()
	var distance:=at.distance_to(Vector2(boss.x,boss.y))
	var direction: Vector2=(side+away*(0.8 if distance<190.0 else (-0.4 if distance>320.0 else 0.0))).normalized()
	_travel(at+direction*240.0)
	arena.P.aim=(Vector2(boss.x,boss.y-28)-arena.villain.shoulder_global()).angle();_fire()
	_dash(t,1.8,0.8);boss.hp=maxf(boss.hp,boss.max_hp*0.4)
	_replenish(t,["cop","det"],4)
func _tick_ironclad(t: float) -> void:_tick_boss(t)
func _tick_surge(t: float) -> void:_tick_boss(t)

func _setup_beams() -> void:
	_begin(14,["cell","fins","lens","sustain","split","storm"],"laser","pistol",1.06,Vector2(1600,750))
	_route([Vector2(1600,1450),Vector2(2100,1100),Vector2(1450,1050)])
	_crowd(["cop","det","fbi","drone"],18,230.0)
func _tick_beams(t: float) -> void:_combat(t,["cop","det","fbi"],2.0)

func _setup_grenades() -> void:
	_begin(9,["cell","fins","split","grenade","storm","tesla"],"razor","repeater",1.08,Vector2(1800,980))
	_route([Vector2(1850,1550),Vector2(1380,1500),Vector2(1280,980),Vector2(1800,980)])
	_crowd(["cop","medic","brute","swat_shield"],18,220.0)
func _tick_grenades(t: float) -> void:_combat(t,["cop","brute","medic"],1.65);_grenade(t,0.3)

func _setup_escalation() -> void:
	_begin(15,POWER,"laser","blunder",1.05,Vector2(1150,1100))
	_route([Vector2(2050,1100),Vector2(1600,1550),Vector2(1250,1100)])
	_crowd(["cop","det","swat_shield","brute","drone","fbi","undercover"],22,235.0)
func _tick_escalation(t: float) -> void:_combat(t,["cop","det","fbi","undercover"],1.65);_grenade(t)

func _setup_climax() -> void:
	_begin(15,POWER+["moon","gLaser","bionic_arm","dash_shock"],"laser","repeater",1.03,Vector2(1600,1500))
	_route([Vector2(1600,700),Vector2(2050,1100),Vector2(1200,1100)])
	_crowd(["cop","det","swat_shield","brute","drone","fbi","undercover"],24,250.0)
	arena.moon_t=0.2
func _tick_climax(t: float) -> void:_combat(t,["cop","det","fbi","undercover"],1.4);_grenade(t,0.4)
