extends SceneTree
var checks:=0
var failures:=0
var shots:=0
func check(ok:bool,label:String) -> void:
	checks+=1
	if not ok:failures+=1;push_error(label)
func _initialize() -> void:call_deferred("run")
func reset_actor(actor,point:Vector3) -> void:
	actor.cancel_action();actor.dead=false;actor.health=10;actor.damage_enabled=true;actor.statuses.clear()
	actor.position=point;actor.phase="";actor.flee_rest=0;actor.shoot_cd=2;actor.impulse=Vector3.ZERO
func run() -> void:
	var run_data=root.get_node("Run")
	var scene=load("res://noir/mission_street.gd").new();root.add_child(scene);scene.set_physics_process(false)
	var actor=load("res://noir/detective_actor.gd").new();scene.add_child(actor);actor.setup(scene)
	check(actor.variant=="detective" and actor.views.size()==8,"detective loads his eight authored views")
	check(is_equal_approx(actor.health,float(run_data.ET.det.hp)*run_data.tier("hp",1)),"detective uses original health data")
	check(actor.attack_damage==float(run_data.ET.det.dmg)*run_data.tier("dmg",1),"detective uses original damage data")
	actor.revolver_fired.connect(func(_origin,_heading,_damage):shots+=1)
	scene.player.position=Vector3(0,0,2)
	await physics_frame
	if actor.combat_art_ready():
		check(actor.actions.shoot.size()==8 and actor.actions.run.size()==8 and actor.actions.backpedal.size()==8,"complete detective has shoot, run and backpedal in all views")
		for view in 8:
			reset_actor(actor,Vector3(4,0,2));actor.set_view(view);var before:=shots
			actor.begin_action("shoot")
			for tick in 60:actor.animate(1.0/60.0,Vector3.ZERO,false)
			check(shots==before+1,"one revolver shot per action in view %d"%view)
			check(actor.active_action.is_empty(),"shoot recovers in view %d"%view)
		reset_actor(actor,Vector3(1,0,2));actor.tick(.016,scene.player.position)
		check(actor.phase=="flee","detective runs when player is close")
		for tick in 150:actor.tick(1.0/60.0,scene.player.position)
		check(actor.phase!="flee","flee has a bounded duration")
		reset_actor(actor,Vector3(4,0,2));actor.shoot_cd=0
		actor.tick(.016,scene.player.position)
		check(actor.active_action=="shoot","detective steadies before shooting in range")
		check(not actor.action_contact_sent,"no projectile before the reviewed contact frame")
		for cause in ["blaster","poison","radiation","fire","electric"]:
			for view in 8:
				reset_actor(actor,Vector3(4,0,2));actor.set_view(view);actor.health=.1
				actor.take_damage(1,Vector3.ZERO,cause)
				check(actor.dead and actor.active_action==actor.death_action_for(cause),"detective %s death view %d"%[cause,view])
	else:
		check(not load("res://noir/base_cop_actor.gd").complete_variant("detective"),"unfinished art keeps detective out of live spawning")
	print("NOIR DETECTIVE: ",checks," checks, ",failures," failures")
	scene.queue_free();await process_frame;quit(1 if failures else 0)
