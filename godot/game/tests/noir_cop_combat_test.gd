extends SceneTree
var checks:=0
var failures:=0
var deaths:=0
func check(value:bool,message:String) -> void:
	checks+=1
	if not value:failures+=1;push_error(message)
func _initialize() -> void:call_deferred("run")
func reset_actor(cop:CharacterBody3D,at:=Vector3(2,0,1)) -> void:
	cop.cancel_action();cop.dead=false;cop.health=3.0;cop.death_cause="";cop.death_time=0.0
	cop.statuses.clear();cop.impulse=Vector3.ZERO;cop.velocity=Vector3.ZERO
	cop.collision_layer=2;cop.collision_mask=3;cop.position=at;cop.set_view(2)
	cop.damage_enabled=true
func run() -> void:
	var scene=load("res://noir/base_cop_street.gd").new();root.add_child(scene);scene.set_physics_process(false)
	await physics_frame
	var cop=scene.cop
	check(scene.combat_enabled and cop.damage_enabled,"complete reviewed art enables production combat")
	check(absf(scene.shot_interval()-.52/1.15)<.001,"starting laser pistol keeps the main game's cadence")
	check(scene.projectile_stats().damage==8.0 and cop.health<8.0,"starting blaster one-shots a wave-one base cop")
	check(cop.move_speed/3.6>=155.0/210*.92*.8 and cop.move_speed/3.6<=155.0/210*.92*1.2,"cop speed preserves main-game player/chaser ratio and jitter")
	check(cop.attack_damage==3.0,"opening difficulty cop damage matches main game")
	cop.died.connect(func(_cause,_at):deaths+=1)
	scene.player.position=Vector3(-6,0,2)
	reset_actor(cop)
	check(cop.take_damage(1,Vector3.FORWARD),"ordinary shot damage is accepted")
	check(cop.health==2 and not cop.dead,"nonfatal hit does not start a death")
	cop.apply_status("poison",.5,3)
	check(cop.take_damage(3,Vector3.FORWARD),"fatal blaster hit is accepted while poisoned")
	check(cop.dead and cop.death_cause=="blaster" and cop.active_action=="death-shot","killing hit overrides an earlier active poison effect")
	check(cop.statuses.is_empty(),"dead enemy stops all status tick sources")
	check(cop.impulse.dot(Vector3.FORWARD)>3 and cop.impulse.y>3,"shot supplies backward flight and lift")
	var normal_force:float=Vector2(cop.impulse.x,cop.impulse.z).length()
	check(not cop.take_damage(100,Vector3.RIGHT),"dead enemy cannot take another killing hit")
	check(deaths==1,"one death emits one kill event")
	for i in 75:cop.tick(1.0/60.0,scene.player.position)
	check(absf(cop.position.y)<.02 and cop.impulse==Vector3.ZERO,"launched corpse lands on the floor")
	check(cop.collision_layer==0 and cop.collision_mask==0,"landed corpse neither blocks shots nor traps the player")
	reset_actor(cop);cop.set_view(0)
	cop.take_damage(3,Vector3.FORWARD,"blaster",2)
	check(cop.sector==2,"fall view is selected from incoming force rather than previous facing")
	check(Vector2(cop.impulse.x,cop.impulse.z).length()>normal_force*1.5,"stronger blaster throws the body farther")
	for cause in ["poison","radiation","fire","electric"]:
		reset_actor(cop);cop.health=.1;cop.apply_status(cause,1.0,1.0);cop.tick(.26,scene.player.position)
		check(cop.dead and cop.death_cause==cause,"fatal "+cause+" tick records its own damage type")
		check(cop.active_action==cop.death_action_for(cause),"fatal "+cause+" selects the matching animation")
		check(cop.impulse==Vector3.ZERO,"status death does not borrow blaster launch physics")
	reset_actor(cop);cop.apply_status("poison",.5,.1);cop.tick(.25,scene.player.position)
	check(absf(cop.health-2.95)<.001 and cop.statuses.is_empty(),"short status duration charges only its active time")
	reset_actor(cop);cop.apply_status("poison",1,1);cop.apply_status("poison",1,1);cop.tick(.25,scene.player.position)
	check(absf(cop.health-2.75)<.001,"refreshing poison does not accidentally double its DPS")
	reset_actor(cop);cop.apply_status("poison",2,1);cop.take_damage(3,Vector3.FORWARD,"fire")
	check(cop.death_cause=="fire" and cop.active_action=="death-fire","a fire killing hit wins over an existing poison")
	reset_actor(cop)
	scene.player.position=Vector3(0,0,2);scene.facing=Vector3.FORWARD;scene._set_sector(6);scene.rig.update(0,scene.facing,scene.facing)
	cop.position=Vector3(scene.rig.muzzle().x,0,-1);cop.health=1
	await physics_frame
	scene._fire();scene._update_projectiles(.3)
	check(cop.dead and cop.death_cause=="blaster","real blaster ray damages the enemy capsule")
	check(scene.projectiles.is_empty(),"projectile stops on the first enemy hit")
	reset_actor(cop,scene.CAR_POSITION+Vector3(0,.01,-7.5))
	scene.player.position=scene.CAR_POSITION+Vector3(0,.01,7.5);scene.rig.update(0,scene.facing,scene.facing)
	await physics_frame
	scene._fire();scene._update_projectiles(.5)
	check(cop.health==3,"car blocks the blaster before the enemy behind it")
	reset_actor(cop,Vector3(0,0,-.7));scene.player.position=Vector3(0,0,.7);scene.combat_enabled=true
	scene.player_health=30;scene.player_invulnerability=0;scene.dash_t=0
	await physics_frame
	cop.action_contact.emit("baton-hit")
	var after_baton:int=30-int(cop.attack_damage)
	check(scene.player_health==after_baton,"baton contact damages a player in range and in front")
	cop.action_contact.emit("baton-hit")
	check(scene.player_health==after_baton,"player invulnerability prevents repeat damage at the same contact")
	scene.player_invulnerability=0;scene.dash_t=.1;cop.action_contact.emit("baton-hit")
	check(scene.player_health==after_baton,"dash phase avoids baton damage")
	scene.dash_t=0;scene.player.position.z=-2;cop.action_contact.emit("baton-hit")
	check(scene.player_health==after_baton,"baton attack excludes the player behind the officer")
	scene.player.position.z=.7;scene._solid_box(Vector3(0,1.5,0),Vector3(3,3,.1),Color.BLACK)
	await physics_frame
	cop.action_contact.emit("baton-hit")
	check(scene.player_health==after_baton,"baton cannot damage through a solid obstacle")
	scene.player.position=Vector3(0,0,1);reset_actor(cop,Vector3(0,0,.6))
	scene.rig.set_view(2);scene.rig.update(.01,Vector3.BACK,Vector3.BACK)
	var depth_scale:float=scene.rig.current_material.get_shader_parameter("upper_card_depth_scale")
	var torso_z:float=scene.camera.position.z+(scene.rig.sprite.global_position.z-scene.camera.position.z)*depth_scale
	check(torso_z>cop.position.z+.07,"nearby rear cop cannot slice between scientist torso and legs")
	check(cop.collision_mask&2!=0,"living cops collide with one another instead of stacking")
	check(scene.player_movement_mask(false)==3 and scene.player_movement_mask(true)==1,"normal movement respects enemies while dash phases through them and keeps world collision")
	scene.player_invulnerability=0;scene.dash_t=0;scene._take_player_damage(1)
	check(scene.rig.hurt_time>0,"accepted player damage triggers an immediate hit reaction")
	scene.rig.update(.1,Vector3.BACK,Vector3.BACK)
	check(float(scene.rig.current_material.get_shader_parameter("hit_flash"))>0,"scientist hit feedback reaches the illustrated material")
	scene.rig.update(.2,Vector3.BACK,Vector3.BACK)
	check(scene.rig.hurt_time==0 and float(scene.rig.current_material.get_shader_parameter("hit_flash"))==0,"scientist hit reaction recovers cleanly")
	# Every authored view must support every fatal damage type without falling
	# back to another direction or silently refusing a killing hit.
	for view in 8:
		for cause in ["blaster","poison","radiation","fire","electric","exhaustion"]:
			reset_actor(cop);cop.set_view(view)
			cop.take_damage(3,Vector3.ZERO,cause)
			check(cop.dead and cop.sector==view and cop.active_action==cop.death_action_for(cause),
				"view %d supports fatal %s"%[view,cause])
	print("NOIR COP COMBAT: ",checks," checks, ",failures," failures")
	scene.queue_free();await process_frame;quit(1 if failures else 0)
