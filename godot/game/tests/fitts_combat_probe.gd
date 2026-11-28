extends SceneTree
## Diagnostic simulation, not an empirically calibrated human/player model.
## --headless --script res://game/tests/fitts_combat_probe.gd -- --character-studio
const Aim=preload("res://game/aim_model.gd")
const View=preload("res://enemies/enemy_view.gd")
var scene
var a
var run
var rows: Array=[]
var geometry: Array=[]
var rng:=RandomNumberGenerator.new()
const DT:=1.0/30.0
const PROFILES=[{"id":"perfect","a":0.0,"b":0.0,"lag":0.0,"error":0.0},
	{"id":"reference","a":0.15,"b":0.13,"lag":0.08,"error":1.0},
	{"id":"reference_wide","a":0.15,"b":0.13,"lag":0.08,"error":1.0},
	{"id":"slower","a":0.22,"b":0.19,"lag":0.16,"error":3.0}]
func _initialize():call_deferred("_run")
func _release():
	for key in ["move_right","move_left","move_up","move_down","fire","dash"]:Input.action_release(key)
func _run():
	run=root.get_node("Run");run.save_slots=preload("res://game/save_slots.gd").new(true)
	run.new_run()
	scene=load("res://game/main.tscn").instantiate();root.add_child(scene);current_scene=scene
	scene.set_process(false);a=scene.arena;a.set_process(false)
	a.character_studio=true;a.studio_waves=true;a.studio_outdoors=true;a.arena_run=true;a._studio_allow=true
	root.get_node("Controls").aim_src="pad"
	_geometry()
	for wave in [2,4,8,11,15,20]:
		for sd in [77,178]:
			for profile in PROFILES:
				var row: Dictionary=await _trial(wave,sd,profile)
				rows.append(row);print(JSON.stringify(row))
	var output={"assumptions":{"dt":DT,"difficulty":1,"seeds":[77,178],"profiles":PROFILES,
		"model":"Angular Shannon Fitts proxy: ID=log2(1+aim angle change/angular hit width). Coefficients assumed, not player measurements.",
		"build":"Starter laser; cell copies=floor(wave/4), coat copies=floor(wave/5), one fins and scope from wave 4. reference_wide adds one flare. No shop, dash, shove, or boss abilities.",
		"exposure":"First 45 seconds, wave completion, or first death; actual arena spawning, collision, AI and projectiles. Not a full-run win-rate estimate.",
		"hit_metric":"Enemy damage events per emitted bolt; may exceed one because of environmental/secondary damage. NOT shot accuracy or intended-target hit rate. No pierce/status upgrades.",
		"randomness":"Paired initial seeds; later world RNG can diverge as actions and kills diverge."},"geometry":geometry,"trials":rows}
	var file:=FileAccess.open("res://../.local/fitts-combat-results.json",FileAccess.WRITE);file.store_string(JSON.stringify(output,"  "));file.close()
	_release();scene.free();print("FITTS COMBAT PROBE COMPLETE: %d trials"%rows.size());quit()
func _geometry():
	for row in a.Roster.ENTRIES:
		run.wave=int(row[1]);var enemy=a.make_enemy(row[0],800,550)
		for distance in [120.0,280.0,480.0]:
			for flares in [0,1]:
				run.build.items=[] if flares==0 else ["flare"];run.recompute()
				var radius: float=run.shot_radius("laser")
				var bits: float=Aim.bits(enemy,radius,distance)
				geometry.append({"enemy":row[0],"wave":row[1],"distance":distance,"flares":flares,
					"width":2.0*Aim.half_width(enemy,radius,PI/2.0),"bits":bits,"acquisition":Aim.seconds(bits),"hp":enemy.max_hp,"speed":enemy.spd,
					"kill_seconds":Aim.kill_seconds(enemy,radius,distance,run.D.dmg,run.D.cd,900.0)})
		enemy.gfx.skip_corpse=true;a.enemies.erase(enemy);enemy.free()
func _trial(wave: int,sd: int,profile: Dictionary) -> Dictionary:
	_release();seed(sd);rng.seed=sd+4000;a._cop_variant_rng.seed=sd+9000;run.new_run();run.set_difficulty(1);run.wave=wave
	run.build.items=[]
	for i in wave/4:run.build.items.append("cell")
	for i in wave/5:run.build.items.append("coat")
	if wave>=4:run.build.items.append_array(["fins","scope"])
	if profile.id=="reference_wide":run.build.items.append("flare")
	run.recompute();a.start_wave();scene.state="play"
	var target=null;var acquire:=0.0;var cooldown:=0.0;var elapsed:=0.0
	var taken:=0.0;var shots:=0;var contacts:=0;var switches:=0;var aiming:=0.0;var peak:=0;var blocked:=0
	var k0: int=run.kills;var error:=0.0
	while elapsed<45.0 and a.state=="play":
		var pos:=Vector2(a.P.x,a.P.y);var foes: Array=a.live_foes()
		var push:=Vector2.ZERO
		for enemy in foes:
			var away:=pos-Vector2(enemy.x,enemy.y);var length:=away.length()
			if length>0.01 and length<260.0:push+=away/length*(260.0-length)/260.0
		for bullet in a.ebul:
			var away:=pos-Vector2(bullet.x,bullet.y);var length:=away.length()
			if length>0.01 and length<90.0:push+=away/length*0.8
		push+=(Vector2(a.AW,a.AH)*0.5-pos)/900.0
		var move: Vector2=(push+Vector2(-push.y,push.x)*0.35).limit_length(1.0)
		for pair in [["move_right",move.x],["move_left",-move.x],["move_down",move.y],["move_up",-move.y]]:
			Input.action_release(pair[0])
			if pair[1]>0.05:Input.action_press(pair[0],pair[1])
		if not is_instance_valid(target) or target.dead or Vector2(target.x,target.y).distance_to(pos)>run.D.range+80 or not _visible(target):
			target=null
			var nearest:=INF
			for enemy in foes:
				var distance:=pos.distance_to(Vector2(enemy.x,enemy.y))
				if distance<nearest and distance<float(run.D.range)+80.0 and _visible(enemy):target=enemy;nearest=distance
			if target!=null:
				var delta:=Vector2(target.x,target.y)-pos
				var center: Vector2=(View.hurt_shape(target).high+View.hurt_shape(target).low)*0.5
				var aim_delta: Vector2=center-a.villain.muzzle_global(0)
				var width:=2.0*atan(Aim.half_width(target,run.shot_radius("laser"),aim_delta.angle())/maxf(1.0,delta.length()))
				var flick:=absf(wrapf(aim_delta.angle()-a.P.aim,-PI,PI))
				acquire=float(profile.a)+float(profile.b)*log(1.0+flick/maxf(0.001,width))/log(2.0)
				error=deg_to_rad(rng.randfn(0.0,float(profile.error)));switches+=1
		if is_instance_valid(target) and not target.dead:
			var shape: Dictionary=View.hurt_shape(target)
			var desired: float=((shape.high+shape.low)*0.5-a.villain.muzzle_global(0)).angle()+error
			var weight:=1.0 if float(profile.lag)==0 else 1.0-exp(-DT/float(profile.lag))
			a.P.aim=lerp_angle(a.P.aim,desired,weight)
		acquire=maxf(0.0,acquire-DT);cooldown=maxf(0.0,cooldown-DT)
		if acquire>0.0:aiming+=DT
		if is_instance_valid(target) and not target.dead and acquire<=0.0 and cooldown<=0.0:
			var origin: Vector2=a.villain.muzzle_global(0)
			var old_size: int=a.projs.size()
			a.fire_gun("laser",a.P.aim,1.0,origin.x,origin.y,null,a.P.x,a.P.y-20.0)
			var count: int=a.projs.size()-old_size;shots+=count
			if count==0:blocked+=1
			cooldown=float(run.D.cd)
		var health:={}
		for enemy in foes:health[enemy]=enemy.hp
		var hp: float=a.P.hp
		a._process(DT);elapsed+=DT
		taken+=maxf(0.0,hp-a.P.hp)
		for enemy in health:
			if is_instance_valid(enemy) and enemy.hp<float(health[enemy]):contacts+=1
		peak=maxi(peak,a.live_foes().size())
		# Let deferred enemy/corpse cleanup run, without advancing gameplay in real time.
		if int(elapsed/DT)%90==0:await process_frame
	var result={"wave":wave,"seed":sd,"profile":profile.id,"seconds":snappedf(elapsed,0.01),"survived_window":a.P.hp>0.0,
		"kills":run.kills-k0,"damage_taken":snappedf(taken,0.1),"max_hp":run.D.maxHp,"shots":shots,"contacts":contacts,
		"damage_events_per_bolt":snappedf(float(contacts)/maxi(1,shots),0.001),"switches":switches,"aim_wait":snappedf(aiming,0.1),"peak_enemies":peak,"barrel_blocked":blocked}
	await process_frame
	return result

func _visible(enemy) -> bool:
	var origin: Vector2=a.villain.muzzle_global(0)
	var shape: Dictionary=View.hurt_shape(enemy)
	var delta: Vector2=(shape.high+shape.low)*0.5-origin
	var direction:=delta.normalized()
	return a.ray_len(origin.x,origin.y,direction.x,direction.y,delta.length())>=delta.length()-1.0
