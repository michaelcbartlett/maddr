extends SceneTree
## Deterministic 52-second clean plate of the current arena game.
## Run with --fixed-fps 30 --write-movie <capture.avi> --script res://tools/trailer/youtube_capture.gd
## Optional user flags: -- --character-studio --preview (2 seconds per shot), --capture-seconds N.
## The --script hook gives Run non-persistent progression; SaveSlots is isolated explicitly as well.
const FPS := 30.0
const OUT := "res://../.local/youtube-trailer/"
const SHOTS := [
	[0.0,"street"], [7.0,"build"], [13.0,"mobility"], [19.0,"bank"],
	[26.0,"freeze"], [29.0,"shrink"], [32.0,"ironclad"], [39.0,"surge"], [46.0,"climax"]]
const LENGTH := 52.0
const BUILD_PARTS := ["scope","cell","fins","flare","drill","tesla_helmet","monocle","coat","boots","split","gLaser","bionic_arm","reactor"]
const POWER := ["cell","fins","split","split","tesla","storm","orb","reactor","grenade","nuke"]
var run
var scene
var arena
var controls
var frame := 0
var shot_index := -1
var shot_name := ""
var shot_start := 0.0
var ready := false
var preview := false
var limit := LENGTH
var overlay: Control
var data: Dictionary = {}
var random := RandomNumberGenerator.new()

func _initialize() -> void:
	call_deferred("_setup")

func _setup() -> void:
	seed(20261130);random.seed=20261130
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size=Vector2i(1920,1080);root.size=Vector2i(1920,1080)
	var args:=OS.get_cmdline_user_args();preview=args.has("--preview")
	if preview:limit=float(SHOTS.size())*2.0
	var at:=args.find("--capture-seconds")
	if at>=0 and at+1<args.size():limit=minf(limit,float(args[at+1]))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	# Generated atlases belong with this capture, outside the player's user-data directory.
	preload("res://enemies/enemy_sheets.gd")._cache_dir=ProjectSettings.globalize_path(OUT+"enemy-cache").simplify_path()
	run=root.get_node("Run")
	run.save_slots=preload("res://game/save_slots.gd").new(true)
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
	print("YOUTUBE CAPTURE READY: ",limit," seconds at ",FPS," fps; current arena roster; isolated saves")

func _process(_dt: float) -> bool:
	if not ready:return false
	var clock:=float(frame)/FPS
	if clock>=limit:
		_release();print("YOUTUBE CAPTURE COMPLETE: ",frame," frames");return true
	var index:=0
	for i in SHOTS.size():
		if clock>=(float(i)*2.0 if preview else float(SHOTS[i][0])):index=i
	if index!=shot_index:
		_release()
		if is_instance_valid(overlay):overlay.queue_free()
		overlay=null;data={};shot_index=index;shot_name=SHOTS[index][1]
		shot_start=float(index)*2.0 if preview else float(SHOTS[index][0])
		call("_setup_"+shot_name)
		print("SHOT ",shot_name," @ ",clock)
	var t:=clock-shot_start
	call("_tick_"+shot_name,t)
	if scene.state=="play":
		arena.P.inv=0.29+1.0/FPS;arena.P.hp=run.D.maxHp
		arena.wave_t=maxf(arena.wave_t,30.0)
		arena._process(1.0/FPS)
		# Invulnerability protects the take; keep the Doctor's normal opacity on camera.
		arena.villain.modulate.a=1.0
		arena.nums.clear();arena.banner_t=0.0;arena.ironclad_title_t=0.0;arena.surge_title_t=0.0
		scene.hud.hide()
		scene.level_music.stop()
		# Smooth camera framing follows the real player while preserving readable combat space.
		arena.cam.offset=Vector2.ZERO
		if data.has("boss") and is_instance_valid(data.boss) and not data.boss.dead:
			arena.cam.position=(Vector2(arena.P.x,arena.P.y)+Vector2(data.boss.x,data.boss.y))*0.5-Vector2(0,45)
			arena.cam.reset_smoothing()
		arena.cam.force_update_scroll()
	if not data.get("captured",false) and t>=1.25:
		data.captured=true;_save_frame(shot_name)
	frame+=1
	return false

func _save_frame(label: String) -> void:
	if DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path(OUT+"capture-"+label+".png").simplify_path())

func _release() -> void:
	for action in ["move_left","move_right","move_up","move_down","fire","fire_off","dash","shove","consume","boss_action"]:Input.action_release(action)

func _move(direction: Vector2) -> void:
	for action in ["move_left","move_right","move_up","move_down"]:Input.action_release(action)
	var v:=direction.limit_length(1.0)
	if v.x>0.0:Input.action_press("move_right",v.x)
	elif v.x<0.0:Input.action_press("move_left",-v.x)
	if v.y>0.0:Input.action_press("move_down",v.y)
	elif v.y<0.0:Input.action_press("move_up",-v.y)

func _fire(enabled: bool) -> void:
	if enabled:Input.action_press("fire")
	else:Input.action_release("fire")

func _aim_nearest() -> bool:
	var target=null;var distance:=1000000.0
	for e in arena.live_foes():
		if e.civ:continue
		var d:=Vector2(e.x-arena.P.x,e.y-arena.P.y).length_squared()
		if d<distance:target=e;distance=d
	if target==null:return false
	arena.P.aim=(Vector2(target.x,target.y-28)-arena.villain.shoulder_global()).angle()
	return true

func _begin(wave: int,items: Array,ammo:="laser",weapon:="pistol",zoom:=1.35,position:=Vector2(1600,1160)) -> void:
	run.new_run();run.unlocks.highest_difficulty=5;run.set_difficulty(1)
	run.wave=wave;run.build.items=[]
	for id in items:
		if run.ITEM.has(id):run.build.items.append(id)
	run.build.ammo=maxi(0,run.AMMO.find_custom(func(part):return part.id==ammo))
	run.build.frame=maxi(0,run.FRAMES.find_custom(func(part):return part.id==weapon))
	run.build.off=null;run._rebuild_off();run.recompute()
	scene._start_wave();scene._show("play");scene.hud.hide();scene.level_music.stop()
	arena.spawn_t=100000.0;arena.civ_t=100000.0;arena.crate_t=100000.0
	arena.P.boss_spawned=true;arena.banner_t=0.0;arena.siren_t=0.0
	if arena.teleport_arrival!=null:arena.teleport_arrival.reset(arena)
	arena.P.x=position.x;arena.P.y=position.y
	arena.cam.zoom*=zoom;arena.cam.position=position;arena.cam.reset_smoothing();arena.cam.force_update_scroll()
	arena.villain.set_items();arena._sync(0.0)
	data.center=position;data.last_reinforcement=-1;data.ability=false

func _enemy(kind: String,position: Vector2,hp:=70.0,speed:=0.65):
	if arena.in_wall(position.x,position.y,24.0):return null
	var enemy=arena.make_enemy(kind,position.x,position.y)
	if enemy==null:return null
	enemy.hp=hp;enemy.max_hp=hp;enemy.spd*=speed;enemy.arrival_t=0.0
	return enemy

func _crowd(kinds: Array,count: int,radius:=240.0,hp:=70.0,speed:=0.65) -> void:
	var center:=Vector2(arena.P.x,arena.P.y)
	for i in count:
		var angle:=float(i)/float(count)*TAU+random.randf_range(-0.12,0.12)
		var distance:=radius+random.randf_range(-45,45)
		_enemy(kinds[i%kinds.size()],center+Vector2.from_angle(angle)*distance,hp,speed)

func _replenish(t: float,kinds: Array,count:=5,hp:=60.0) -> void:
	var phase:=int(t/2.0)
	if phase>int(data.last_reinforcement):
		data.last_reinforcement=phase
		if arena.live_foes().size()<14:_crowd(kinds,count,260.0,hp,0.55)

func _setup_street() -> void:
	_begin(4,["cell","fins","coat"],"laser","pistol",1.25)
	_crowd(["cop","cop","det","k9"],10,245.0,40.0,0.5)
func _tick_street(t: float) -> void:
	_move(Vector2(cos(t*0.8),sin(t*0.8))*0.38);_fire(_aim_nearest())
	_replenish(t,["cop","det","k9"],4,35.0)

func _setup_build() -> void:
	scene._show("none");run.new_run();run.build.items=[];run.build.off=null;run.recompute()
	overlay=load("res://ui/villain_preview.gd").new(3.5,Vector2(960,540))
	overlay.size=Vector2(960,540);scene.fit.add_child(overlay);overlay.set_process(false)
	data.step=-1
func _tick_build(t: float) -> void:
	var step:=mini(BUILD_PARTS.size()-1,int(t/(0.14 if preview else 0.35)))
	if step!=int(data.step):
		data.step=step
		var id: String=BUILD_PARTS[step]
		if run.ITEM.has(id):run.build.items.append(id)
		run._rebuild_off();run.recompute()
		overlay.view.set_items()
	overlay._process(1.0/FPS)

func _setup_mobility() -> void:
	_begin(4,["cell","fins","dash_shock","shove_shock","repulsor_rings","repulsor_rings","repulsor_rings","repulsor_rings","repulsor_rings"],"laser","pistol",1.4)
	_crowd(["cop","det","swat_shield"],12,195.0,170.0,0.25)
	data.last_dash=-1;data.last_shove=-1
func _tick_mobility(t: float) -> void:
	var center: Vector2=data.center
	var towards:=center+Vector2(cos(t*1.3)*90,sin(t*1.3)*60)-Vector2(arena.P.x,arena.P.y)
	_move(towards.normalized()*0.6)
	_aim_nearest();_fire(fmod(t,1.8)<0.7)
	var dash_phase:=int((t+0.2)/1.8)
	if dash_phase>int(data.last_dash):arena.dash.press();data.last_dash=dash_phase
	var shove_phase:=int((t+0.8)/1.8)
	if shove_phase>int(data.last_shove):arena.shove.press();data.last_shove=shove_phase
	_replenish(t,["cop","det"],4,100.0)

func _setup_bank() -> void:
	_begin(8,["cell","fins","split","tesla","bionic_arm","gLaser"],"laser","repeater",1.1,Vector2(1390,680))
	_crowd(["cop","det","medic","brute","swat_shield"],13,270.0,65.0,0.45)
func _tick_bank(t: float) -> void:
	_move(Vector2(sin(t*0.9),cos(t*0.9))*0.42);_fire(_aim_nearest())
	_replenish(t,["cop","medic","brute"],4,55.0)
	if not data.ability and t>1.2:arena.consumables.use_ability(arena,"grenade");data.ability=true

func _setup_freeze() -> void:
	_begin(9,["bionic_arm","freeze_ray","fins"],"laser","pistol",1.55,Vector2(1600,1200))
	_crowd(["cop"],6,140.0,500.0,0.05)
	for i in 90:_aim_nearest();arena.P.inv=1;arena._process(1.0/FPS)
	arena.nums.clear()
func _tick_freeze(t: float) -> void:
	_fire(false);_aim_nearest()
	var target=null
	for e in arena.live_foes():
		if e.frozen_t>0:target=e;break
	if target!=null and t>0.4:_move((Vector2(target.x,target.y)-Vector2(arena.P.x,arena.P.y)).normalized()*0.7)
	else:_move(Vector2.ZERO)

func _setup_shrink() -> void:
	_begin(4,["bionic_arm","shrink_ray","boots"],"laser","pistol",1.5)
	_crowd(["cop"],6,145.0,600.0,0.05)
	for i in 90:_aim_nearest();arena.P.inv=1;arena._process(1.0/FPS)
	arena.nums.clear()
func _tick_shrink(t: float) -> void:
	_fire(false);_aim_nearest()
	var target=null
	for e in arena.live_foes():
		if e.shrunk_t>0:target=e;break
	if target!=null and t>0.3:_move((Vector2(target.x,target.y)-Vector2(arena.P.x,arena.P.y)).normalized()*0.75)
	else:_move(Vector2.ZERO)

func _setup_ironclad() -> void:
	_begin(5,["cell","fins","scope","coat"],"laser","pistol",1.2)
	data.boss=arena.make_enemy("boss",1850,1110);arena.boss=data.boss;data.boss.arrival_t=0
	_crowd(["cop","swat_shield"],5,300.0,80.0,0.3)
func _setup_surge() -> void:
	_begin(10,["cell","fins","tesla","split","coat"],"laser","repeater",1.2,Vector2(1600,1200))
	data.boss=arena.make_enemy("boss",1840,1160);arena.boss=data.boss;data.boss.arrival_t=0
	_crowd(["cop","medic","brute"],5,300.0,100.0,0.3)
func _tick_boss(t: float) -> void:
	var boss=data.boss
	if not is_instance_valid(boss) or boss.dead:return
	var away:=Vector2(arena.P.x-boss.x,arena.P.y-boss.y)
	var tangent:=away.normalized().orthogonal()*(-1.0 if fmod(t,3.0)>1.5 else 1.0)
	_move(tangent*0.6+away.normalized()*(0.5 if away.length()<200.0 else -0.15))
	arena.P.aim=(Vector2(boss.x,boss.y-30)-arena.villain.shoulder_global()).angle();_fire(true)
	boss.hp=maxf(boss.hp,boss.max_hp*0.4)
func _tick_ironclad(t: float) -> void:_tick_boss(t)
func _tick_surge(t: float) -> void:_tick_boss(t)

func _setup_climax() -> void:
	_begin(15,POWER,"laser","blunder",1.1)
	_crowd(["cop","det","swat_shield","brute","drone","fbi","undercover"],20,260.0,50.0,0.45)
	arena.moon_t=0.15
func _tick_climax(t: float) -> void:
	_move(Vector2(sin(t),cos(t))*0.45);_fire(_aim_nearest())
	_replenish(t,["cop","det","fbi","undercover"],6,45.0)
	if not data.ability and t>0.6:arena.consumables.use_ability(arena,"grenade");data.ability=true
